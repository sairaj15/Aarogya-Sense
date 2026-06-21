import 'package:aarogya_sense/features/ai_report/model/coach_result.dart';

CoachResult mergeLocalAndLLM(CoachResult local, Map<String, dynamic>? llm) {
  if (llm == null) return local;
  final llmConfidence = (llm['confidence'] ?? 0.0).toDouble();
  final llmSeverity = (llm['severity'] as String?) ?? local.severity;
  final llmSummary = (llm['summary'] as String?) ?? local.summary;
  final llmActions =
      (llm['actions'] as List?)?.map((e) => e.toString()).toList() ?? [];

  // prefer LLM only if clearly more confident
  if (llmConfidence > local.confidence + 0.10) {
    final mergedActions = <String>[...llmActions, ...local.reasons];
    return CoachResult(
      summary: llmSummary,
      severity: llmSeverity,
      confidence: llmConfidence,
      actions: mergedActions,
      reasons: local.reasons,
      source: 'hybrid',
    );
  } else {
    // keep local; optionally append LLM suggestions into actions if moderate confidence
    if (llmConfidence > local.confidence) {
      final mergedActions = <String>[...local.actions, ...llmActions];
      return CoachResult(
        summary: local.summary,
        severity: local.severity,
        confidence: local.confidence,
        actions: mergedActions,
        reasons: local.reasons,
        source: 'rules',
      );
    }
    return local;
  }
}
