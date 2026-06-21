import 'dart:math';
import 'package:aarogya_sense/features/ai_report/model/coach_result.dart';
import 'package:aarogya_sense/features/health_dashboard/model/health_data_model.dart';

class CoachService {
  const CoachService();

  CoachResult evaluateWindow(
    List<HealthDataModel> window, {
    String? voiceNote,
  }) {
    if (window.isEmpty) {
      return const CoachResult(
        summary: 'Not enough data to generate a report.',
        severity: 'unknown',
        confidence: 0.0,
        actions: [
          'Wear the device consistently.',
          'Ensure the app can sync in background.',
        ],
        reasons: [],
        source: 'rules',
      );
    }

    final hrValues = window.map((e) => e.heartRate).whereType<int>().toList();
    final spo2Values = window.map((e) => e.spo2).whereType<double>().toList();
    final stressScores = window
        .map((e) => e.stressScore)
        .whereType<num>()
        .toList();
    final steps = window
        .map((e) => e.steps ?? 0)
        .fold<int>(0, (a, b) => max(a, b));

    final double? avgHr = hrValues.isEmpty
        ? null
        : hrValues.reduce((a, b) => a + b) / hrValues.length;
    final double? minSpo2 = spo2Values.isEmpty
        ? null
        : spo2Values.reduce(min).toDouble();
    final double? avgStress = stressScores.isEmpty
        ? null
        : stressScores.reduce((a, b) => a + b) / stressScores.length;

    String severity = 'low';
    final actions = <String>[];
    final reasons = <String>[];
    double confidence = 0.6;

    if (avgHr != null) {
      if (avgHr >= 140) {
        severity = 'high';
        reasons.add('Avg HR very high: ${avgHr.toStringAsFixed(0)} bpm');
        actions.add(
          'Immediate rest recommended; seek urgent care if symptomatic.',
        );
        confidence += 0.15;
      } else if (avgHr > 100) {
        severity = 'high';
        reasons.add('Avg HR high: ${avgHr.toStringAsFixed(0)} bpm');
        actions.add('Average heart rate elevated — rest & monitor.');
        confidence += 0.12;
      } else if (avgHr > 85) {
        if (severity != 'high') severity = 'moderate';
        reasons.add('Avg HR mildly elevated: ${avgHr.toStringAsFixed(0)} bpm');
        actions.add('Slightly elevated HR — avoid overexertion.');
        confidence += 0.06;
      } else {
        reasons.add('Avg HR normal: ${avgHr.toStringAsFixed(0)}');
      }
    }

    if (minSpo2 != null) {
      if (minSpo2 < 88) {
        severity = 'high';
        reasons.add('SpO₂ critically low: ${minSpo2.toStringAsFixed(0)}%');
        actions.add('SpO₂ critically low — seek emergency care now.');
        confidence += 0.2;
      } else if (minSpo2 < 92) {
        severity = 'high';
        reasons.add('SpO₂ low: ${minSpo2.toStringAsFixed(0)}%');
        actions.add('Low oxygen — seek medical advice.');
        confidence += 0.12;
      } else if (minSpo2 < 95 && severity != 'high') {
        severity = 'moderate';
        reasons.add('SpO₂ dips to ${minSpo2.toStringAsFixed(0)}%');
        actions.add('Occasional oxygen dip — monitor.');
        confidence += 0.06;
      } else {
        reasons.add('SpO₂ normal: ${minSpo2.toStringAsFixed(0)}%');
      }
    }

    if (avgStress != null) {
      if (avgStress > 70) {
        severity = 'high';
        reasons.add('High stress score: ${avgStress.toStringAsFixed(0)}');
        actions.add('High stress—practice breathing/short rest.');
        confidence += 0.08;
      } else if (avgStress > 50 && severity != 'high') {
        severity = 'moderate';
        reasons.add('Moderate stress: ${avgStress.toStringAsFixed(0)}');
        actions.add('Moderate stress — short walks and hydration.');
        confidence += 0.04;
      } else {
        reasons.add('Stress normal');
      }
    }

    if (steps < 4000) {
      actions.add('Low steps — aim for more movement.');
      reasons.add('Low activity: $steps steps');
      confidence += 0.02;
    } else {
      reasons.add('Activity adequate: $steps steps');
    }

    if (voiceNote != null && voiceNote.isNotEmpty) {
      final text = voiceNote.toLowerCase();
      final urgentKeywords = RegExp(
        r'\b(chest pain|chest|pressure|faint|breathless|shortness of breath|collapse|dizzy)\b',
      );
      if (urgentKeywords.hasMatch(text)) {
        severity = 'high';
        reasons.add('User reported: "$voiceNote"');
        actions.insert(
          0,
          'User-reported urgent symptom — consider calling emergency services.',
        );
        confidence += 0.15;
      } else {
        reasons.add(
          'Voice note: "${voiceNote.length > 80 ? voiceNote.substring(0, 80) + '…' : voiceNote}"',
        );
        confidence += 0.02;
      }
    }

    confidence = confidence.clamp(0.0, 0.99);

    final summaryParts = <String>[];
    if (avgHr != null)
      summaryParts.add('Avg HR: ${avgHr.toStringAsFixed(0)} BPM');
    if (minSpo2 != null)
      summaryParts.add('Min SpO₂: ${minSpo2.toStringAsFixed(0)}%');
    if (avgStress != null)
      summaryParts.add('Avg stress: ${avgStress.toStringAsFixed(0)}');
    summaryParts.add('Steps today: $steps');

    final summary = summaryParts.join(' • ');

    return CoachResult(
      summary: summary,
      severity: severity,
      confidence: double.parse(confidence.toStringAsFixed(2)),
      actions: actions,
      reasons: reasons,
      source: 'rules',
    );
  }
}
