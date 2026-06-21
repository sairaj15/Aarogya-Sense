class CoachResult {
  final String summary;
  final String severity; // 'low'|'moderate'|'high'|'urgent'|'unknown'
  final double confidence; // 0.0 – 1.0
  final List<String> actions;
  final List<String> reasons; // evidence lines for explainability
  final String source; // 'rules' | 'llm' | 'hybrid'

  const CoachResult({
    required this.summary,
    required this.severity,
    required this.confidence,
    required this.actions,
    required this.reasons,
    required this.source,
  });

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'severity': severity,
    'confidence': confidence,
    'actions': actions,
    'reasons': reasons,
    'source': source,
  };

  static CoachResult fromJson(Map<String, dynamic> j) => CoachResult(
    summary: j['summary'] ?? '',
    severity: j['severity'] ?? 'unknown',
    confidence: (j['confidence'] ?? 0.0).toDouble(),
    actions: List<String>.from(j['actions'] ?? []),
    reasons: List<String>.from(j['reasons'] ?? []),
    source: j['source'] ?? 'llm',
  );
}
