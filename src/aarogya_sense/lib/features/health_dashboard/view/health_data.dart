import 'package:aarogya_sense/core/shimmer/health_data_shimmer.dart';
import 'package:aarogya_sense/features/authentication/viewmodel/auth_view_model.dart';
import 'package:aarogya_sense/features/health_dashboard/model/health_data_model.dart';
import 'package:aarogya_sense/features/health_dashboard/service/health_data_service.dart';
import 'package:aarogya_sense/features/health_dashboard/viewmodel/health_data_view_model.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class HealthDataScreen extends StatelessWidget {
  const HealthDataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authVM = Provider.of<AuthViewModel>(context, listen: false);
    final userId = authVM.user?.uid ?? '';
    print('HealthDataScreen userId=$userId');

    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   final svc = Provider.of<HealthDataService>(context, listen: false);
    //   svc.debugReadExactSample();
    // });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final db = FirebaseDatabase.instance;

      // 1) Write a trivial value
      final testRef = db.ref('health_data/test_write');
      await testRef.set({'fromFlutter': true});
      print('TEST: write done');

      // 2) Read the same value back
      final snap = await testRef.once();
      print('TEST: read snapshot = ${snap.snapshot.value}');

      // 3) Read your real user node
      final uid = 'p1jWuxjxRqV5h0O9YB8AK0RtRUy2';
      final userRef = db.ref('health_data/$uid');
      final userSnap = await userRef.once();
      print('TEST: user node = ${userSnap.snapshot.value}');
    });

    return ChangeNotifierProvider(
      create: (_) => HealthDataViewModel()..fetchLatestData(userId),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Health Dashboard'),
            actions: [
              IconButton(
                onPressed: () {
                  final vm = context.read<HealthDataViewModel>();
                  vm.fetchLatestData(userId);
                },
                tooltip: 'Refresh',
                icon: const Icon(
                  Icons.refresh,
                  semanticLabel: 'Refresh health data',
                ),
              ),
            ],
          ),
          body: Consumer<HealthDataViewModel>(
            builder: (context, vm, _) {
              if (vm.isLoading) {
                return const HealthDataShimmer();
              }
              if (vm.error != null) {
                return Center(
                  child: Text(
                    vm.error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                );
              }
              if (vm.latestData == null) {
                return const Center(child: Text('No health data yet.'));
              }
              return _HealthDashboard(data: vm.latestData!);
            },
          ),
        ),
      ),
    );
  }
}

class _HealthDashboard extends StatelessWidget {
  final HealthDataModel data;
  const _HealthDashboard({required this.data});

  @override
  Widget build(BuildContext context) {
    final String userName =
        Provider.of<AuthViewModel>(context, listen: false).user?.name ?? 'User';
    final today = DateFormat('EEEE, MMMM d, y').format(DateTime.now());

    String getGreeting() {
      final hour = DateTime.now().hour;
      if (hour < 12) {
        return 'Good Morning';
      } else if (hour < 17) {
        return 'Good Afternoon';
      } else {
        return 'Good Evening';
      }
    }

    final String greeting = getGreeting();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '$greeting, $userName',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text(
            today,
            style: const TextStyle(color: Colors.white54, fontSize: 16),
          ),
          const SizedBox(height: 24),
          _MetricCard(
            label: 'Heart Rate',
            value: data.heartRate != null ? '${data.heartRate}' : '--',
            unit: 'BPM',
            target: '60–100',
            icon: Icons.favorite,
            color: Colors.redAccent,
          ),

          _MetricCard(
            label: 'SpO₂ (Oxygen Saturation)',
            value: data.spo2 != null ? data.spo2!.toStringAsFixed(0) : '--',
            unit: '%',
            target: '95–100',
            icon: Icons.monitor_heart, // or Icons.bloodtype
            color: Colors.blueAccent,
          ),

          _MetricCard(
            label: 'Body Temperature',
            value: data.temperature != null
                ? data.temperature!.toStringAsFixed(1)
                : '--',
            unit: '°C',
            target: '36.1–37.2',
            icon: Icons.thermostat,
            color: Colors.orange,
          ),

          _MetricCard(
            label: 'Glucose Trends',
            value: data.glucoseLevel ?? '--',
            // no unit/target; trend text only
            icon: Icons.show_chart,
            color: Colors.teal,
          ),

          _MetricCard(
            label: 'Fall Detection',
            value: (data.fallDetected ?? false)
                ? 'Recent fall detected'
                : 'No falls',
            icon: Icons.accessibility_new, // or Icons.warning_amber_rounded
            color: (data.fallDetected ?? false)
                ? Colors.redAccent
                : Colors.greenAccent,
          ),

          _MetricCard(
            label: 'Respiratory Rate',
            value: data.respiratoryRate != null
                ? data.respiratoryRate!.toStringAsFixed(1)
                : '--',
            unit: 'breaths/min',
            target: '12–20',
            icon: Icons.air,
            color: Colors.lightBlueAccent,
          ),

          _MetricCard(
            label: 'Stress & HRV Metrics',
            value: [
              if (data.stressScore != null)
                'Stress ${data.stressScore!.toStringAsFixed(0)}',
              if (data.rmssd != null)
                'RMSSD ${data.rmssd!.toStringAsFixed(1)} ms',
              if (data.sdnn != null) 'SDNN ${data.sdnn!.toStringAsFixed(1)} ms',
            ].join('\n'),
            icon: Icons.self_improvement,
            color: Colors.purpleAccent,
          ),

          const SizedBox(height: 32),

          // _SummaryCard(
          //   healthScore: 92, // Replace with real data if available
          //   activeMinutes: 127,
          //   sleepQuality: 8.2,
          // ),
          // const SizedBox(height: 24),
          // _InsightsCard(),
          // Center(
          //   child: ElevatedButton.icon(
          //     icon: const Icon(Icons.warning_amber_rounded),
          //     label: const Text('Trigger Alert (Demo)'),
          //     style: ElevatedButton.styleFrom(
          //       backgroundColor: Colors.redAccent,
          //     ),
          //     onPressed: () async {
          //       final uid = FirebaseAuth.instance.currentUser?.uid;
          //       if (uid == null) {
          //         ScaffoldMessenger.of(context).showSnackBar(
          //           const SnackBar(content: Text('Not logged in')),
          //         );
          //         return;
          //       }

          //       final healthSvc = Provider.of<HealthDataService>(
          //         context,
          //         listen: false,
          //       );

          //       try {
          //         // Push critical sample (for dashboards / AI)
          //         await healthSvc.simulateCriticalSample(uid);

          //         // Call Cloud Function to alert family
          //         final functions = FirebaseFunctions.instance;
          //         final callable = functions.httpsCallable(
          //           'sendEmergencyAlert',
          //         );
          //         final result = await callable.call({'patientUid': uid});

          //         ScaffoldMessenger.of(context).showSnackBar(
          //           SnackBar(
          //             content: Text(
          //               'Critical alert sent (family notified: ${result.data['sent']})',
          //             ),
          //           ),
          //         );
          //       } catch (e) {
          //         ScaffoldMessenger.of(context).showSnackBar(
          //           SnackBar(content: Text('Failed to trigger alert: $e')),
          //         );
          //       }
          //     },
          //   ),
          // ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label, value;
  final String? target, unit;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.label,
    required this.value,
    this.unit,
    this.target,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnit = unit != null && unit!.isNotEmpty;
    final hasTarget = target != null && target!.isNotEmpty;

    return Card(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
        child: Row(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasUnit ? '$value $unit' : value,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: const TextStyle(fontSize: 15, color: Colors.white70),
                  ),
                  if (hasTarget) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Target: $target',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white38,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// class _SummaryCard extends StatelessWidget {
//   final int healthScore;
//   final int activeMinutes;
//   final double sleepQuality;
//   const _SummaryCard({
//     required this.healthScore,
//     required this.activeMinutes,
//     required this.sleepQuality,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       color: Theme.of(context).cardColor,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           children: [
//             Text(
//               'Overall Health Score: $healthScore',
//               style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
//             ),
//             const SizedBox(height: 8),
//             Text(
//               'Active Minutes: $activeMinutes   |   Sleep Quality: $sleepQuality/10',
//               style: const TextStyle(fontSize: 14, color: Colors.white70),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// class _InsightsCard extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       color: Theme.of(context).cardColor,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//       child: const Padding(
//         padding: EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Text(
//               'Health Insights',
//               style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
//             ),
//             SizedBox(height: 8),
//             Text(
//               '• Cardiovascular health is optimal.\n• Hydration is on track.\n• Remember to reach your step goal today!',
//               style: TextStyle(fontSize: 14, color: Colors.white70),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
