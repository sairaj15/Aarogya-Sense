// lib/features/ai_report/view/ai_report_page.dart
import 'dart:async';
import 'dart:convert';

import 'package:aarogya_sense/features/ai_report/model/coach_result.dart';
import 'package:aarogya_sense/features/ai_report/service/coach_service.dart';
import 'package:aarogya_sense/features/health_dashboard/model/health_data_model.dart';
import 'package:aarogya_sense/features/health_dashboard/service/health_data_service.dart';
import 'package:aarogya_sense/features/authentication/viewmodel/auth_view_model.dart';
import 'package:aarogya_sense/services/ai_service.dart';
import 'package:aarogya_sense/services/ai_merge.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AIReportPage extends StatefulWidget {
  const AIReportPage({Key? key}) : super(key: key);

  @override
  State<AIReportPage> createState() => _AIReportPageState();
}

class _AIReportPageState extends State<AIReportPage> {
  final CoachService _coach = const CoachService();
  CoachResult? _result;
  bool _loading = false;
  final AIService _aiService = AIService();

  // RTDB insight state
  Map<String, dynamic>? _lastInsightRaw;
  String _lastInsightSource = 'RULES';

  // listener
  StreamSubscription<DatabaseEvent>? _insightSub;
  DatabaseReference? _insightRef;

  @override
  void initState() {
    super.initState();
    _computeDemoReport();
    Future.delayed(const Duration(milliseconds: 500), _computeHybridFromLive);
  }

  @override
  void dispose() {
    _insightSub?.cancel();
    super.dispose();
  }

  void _computeDemoReport() {
    final now = DateTime.now();
    final demoWindow = List<HealthDataModel>.generate(8, (i) {
      return HealthDataModel(
        timestamp: now.subtract(Duration(minutes: (8 - i) * 5)),
        heartRate: 80 + i,
        spo2: 97 - (i % 3).toDouble(),
        glucose: 110 + (i % 4) * 5.0,
        steps: 4000 + i * 500,
        temperature: 36.5 + (i % 2) * 0.1,
        stressScore: (30 + i).toDouble(),
      );
    });
    final demoResult = _coach.evaluateWindow(demoWindow);
    setState(() => _result = demoResult);
  }

  Future<void> _computeHybridFromLive() async {
    setState(() => _loading = true);
    try {
      final authVM = Provider.of<AuthViewModel>(context, listen: false);
      final healthSvc = Provider.of<HealthDataService>(context, listen: false);
      final uid = authVM.user?.uid;

      debugPrint('AIReport: _computeHybridFromLive start, uid=$uid');

      if (uid == null || uid.isEmpty) {
        debugPrint('AIReport: no uid, aborting.');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sign in to generate AI report.')),
          );
        }
        return;
      }

      final window = await healthSvc.getRecentWindow(uid, 10);
      debugPrint('AIReport: window length = ${window.length}');

      if (window.isEmpty) {
        debugPrint(
          'AIReport: no live vitals found (window empty). Keeping demo.',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No recent vitals available. Showing demo report.'),
            ),
          );
        }
        return;
      }

      // local rules result
      final local = _coach.evaluateWindow(window);
      debugPrint('AIReport: local summary="${local.summary}"');

      // call AI (callable Cloud Function via AIService)
      Map<String, dynamic>? llm;
      try {
        final vitalsJson = window.map((w) => w.toJson()).toList();
        debugPrint(
          'AIReport: sending vitals preview: ${vitalsJson.take(2).toList()} (total ${vitalsJson.length})',
        );
        llm = await _aiService.composeAIReport(
          vitals: vitalsJson,
          voiceNote: '',
        );
        debugPrint('AIReport: LLM returned: $llm');
      } catch (e) {
        debugPrint(
          'AIReport: LLM call failed: $e — falling back to local rules.',
        );
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('AI service error: $e')));
        }
        llm = null;
      }

      // merge local + llm
      final merged = mergeLocalAndLLM(local, llm);
      if (mounted) setState(() => _result = merged);

      // fetch latest insight from RTDB and start realtime listener
      await _fetchLatestInsightForUserRTDB(uid);
      _startRealtimeInsightListener(uid);
    } catch (e, st) {
      debugPrint('AI report compute error: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Report error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // RTDB: fetch latest insight (one-time)
  Future<void> _fetchLatestInsightForUserRTDB(String uid) async {
    try {
      final ref = FirebaseDatabase.instance.ref('users/$uid/insights');
      final snap = await ref.orderByChild('createdAt').limitToLast(1).get();
      if (!snap.exists) {
        _lastInsightRaw = null;
        _lastInsightSource = 'RULES';
        if (mounted) setState(() {});
        return;
      }
      final v = snap.value;
      if (v is Map) {
        // There should be a single child map
        final entry = v.entries.last.value;
        _lastInsightRaw = Map<String, dynamic>.from(
          (entry as Map).map((k, value) => MapEntry(k.toString(), value)),
        );
        _lastInsightSource = (_lastInsightRaw?['source'] ?? 'rules').toString();
      } else if (v is List && v.isNotEmpty) {
        final entry = v.last;
        _lastInsightRaw = Map<String, dynamic>.from(entry as Map);
        _lastInsightSource = (_lastInsightRaw?['source'] ?? 'rules').toString();
      } else {
        _lastInsightRaw = null;
        _lastInsightSource = 'RULES';
      }
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('RTDB fetch failed: $e');
    }
  }

  // RTDB: start realtime listener to update immediately when server pushes insight
  void _startRealtimeInsightListener(String uid) {
    try {
      // cancel previous
      _insightSub?.cancel();
      _insightRef = FirebaseDatabase.instance.ref('users/$uid/insights');
      _insightSub = _insightRef!
          .orderByChild('createdAt')
          .limitToLast(1)
          .onValue
          .listen(
            (event) {
              final v = event.snapshot.value;
              if (v is Map) {
                final entry = v.entries.last.value;
                _lastInsightRaw = Map<String, dynamic>.from(
                  (entry as Map).map(
                    (k, value) => MapEntry(k.toString(), value),
                  ),
                );
                _lastInsightSource = (_lastInsightRaw?['source'] ?? 'rules')
                    .toString();
                if (mounted) setState(() {});
              } else if (v is List && v.isNotEmpty) {
                final entry = v.last;
                _lastInsightRaw = Map<String, dynamic>.from(entry as Map);
                _lastInsightSource = (_lastInsightRaw?['source'] ?? 'rules')
                    .toString();
                if (mounted) setState(() {});
              }
            },
            onError: (err) {
              debugPrint('Insight listener error: $err');
            },
          );
    } catch (e) {
      debugPrint('Start listener failed: $e');
    }
  }

  Widget _buildResult() {
    if (_result == null) return const Center(child: Text('No report'));
    final r = _result!;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // header + source chip
          Row(
            children: [
              Expanded(
                child: Text(
                  r.summary,
                  style: Theme.of(context).textTheme.titleLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              Chip(label: Text('Source: ${_lastInsightSource.toUpperCase()}')),
            ],
          ),
          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(label: Text('Severity: ${r.severity.toUpperCase()}')),
              Chip(label: Text('Confidence: ${(r.confidence * 100).toInt()}%')),
            ],
          ),
          const SizedBox(height: 12),

          if (_lastInsightRaw != null)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Latest insight (stored):',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text('summary: ${_lastInsightRaw?['summary'] ?? '-'}'),
                    const SizedBox(height: 6),
                    Text('severity: ${_lastInsightRaw?['severity'] ?? '-'}'),
                    const SizedBox(height: 6),
                    Text(
                      'confidence: ${_lastInsightRaw?['confidence'] ?? '-'}',
                    ),
                    const SizedBox(height: 8),
                    ExpansionTile(
                      title: const Text('Show raw JSON'),
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Text(
                            const JsonEncoder.withIndent(
                              '  ',
                            ).convert(_lastInsightRaw),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          Text('Evidence:', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...r.reasons.map(
            (e) => ListTile(
              dense: true,
              leading: const Icon(Icons.fiber_manual_record, size: 10),
              title: Text(e),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Actions & Recommendations:',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ...r.actions.map(
            (a) => ListTile(
              dense: true,
              leading: const Icon(Icons.arrow_right),
              title: Text(a),
            ),
          ),
          const SizedBox(height: 16),

          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Saved report to history (demo)'),
                    ),
                  );
                },
                icon: const Icon(Icons.save),
                label: const Text('Save Report'),
              ),
              OutlinedButton.icon(
                onPressed: _computeHybridFromLive,
                icon: const Icon(Icons.refresh),
                label: const Text('Recompute (live)'),
              ),
              ElevatedButton(
                onPressed: _manualAiDebug,
                child: const Text('Debug AI'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Manual debug: call AIService and show raw result in UI (no Firestore wait)
  Future<void> _manualAiDebug() async {
    try {
      final authVM = Provider.of<AuthViewModel>(context, listen: false);
      final healthSvc = Provider.of<HealthDataService>(context, listen: false);
      final uid = authVM.user?.uid;
      if (uid == null) return;
      final window = await healthSvc.getRecentWindow(uid, 10);
      if (window.isEmpty) {
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('No vitals found')));
        return;
      }
      final vitalsJson = window.map((w) => w.toJson()).toList();
      final raw = await _aiService.composeAIReport(
        vitals: vitalsJson,
        voiceNote: '',
      );
      // show raw as lastInsight so UI shows it immediately
      _lastInsightRaw = raw;
      _lastInsightSource = raw?['source'] ?? 'AI-RAW';
      if (mounted) setState(() {});
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Manual AI test completed (check logs)'),
          ),
        );
    } catch (e) {
      debugPrint('Manual AI test failed: $e');
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Manual AI test failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authVM = Provider.of<AuthViewModel>(context);
    final healthSvc = Provider.of<HealthDataService>(context, listen: false);
    final uid = authVM.user?.uid;

    return FutureBuilder<HealthDataModel?>(
      future: uid != null ? healthSvc.getLatestSample(uid) : Future.value(null),
      builder: (context, snapshot) {
        final latest = snapshot.data;
        final latestHr = latest?.heartRate?.toString() ?? '-';
        final latestSpo2 = latest?.spo2 != null
            ? latest!.spo2!.toStringAsFixed(0)
            : '-';

        return Scaffold(
          appBar: AppBar(title: const Text('AI Health Report')),
          body: Padding(
            padding: const EdgeInsets.all(16.0),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(child: Icon(Icons.person)),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Patient',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Latest vitals: HR $latestHr • SpO₂ $latestSpo2',
                              ),
                            ],
                          ),
                          const Spacer(),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Expanded(child: _buildResult()),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
