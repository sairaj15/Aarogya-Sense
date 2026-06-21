// lib/services/ai_service.dart
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

class AIService {
  // Set to your function region (check Firebase Console). Example: 'us-central1'
  static const String functionsRegion = 'us-central1';

  FirebaseFunctions get _functions =>
      FirebaseFunctions.instanceFor(region: functionsRegion);

  /// Calls the composeAIReport callable function and returns Map response or throws Exception.
  Future<Map<String, dynamic>?> composeAIReport({
    required List<Map<String, dynamic>> vitals,
    String voiceNote = '',
  }) async {
    try {
      debugPrint(
        'AIService: calling composeAIReport with ${vitals.length} vitals',
      );
      final callable = _functions.httpsCallable(
        'composeAIReport',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 25)),
      );
      final resp = await callable.call(<String, dynamic>{
        'vitals': vitals,
        'voiceNote': voiceNote,
      });

      debugPrint('AIService: raw response => ${resp.data}');
      if (resp.data == null) return null;
      if (resp.data is Map) return Map<String, dynamic>.from(resp.data as Map);
      return Map<String, dynamic>.from(resp.data as Map<String, dynamic>);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        'AIService: FirebaseFunctionsException: code=${e.code}, message=${e.message}, details=${e.details}',
      );
      throw Exception('AI function error (${e.code}): ${e.message}');
    } catch (e, st) {
      debugPrint('AIService: unknown error: $e\n$st');
      throw Exception('AI service failed: $e');
    }
  }
}
