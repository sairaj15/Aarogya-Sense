// features/health_dashboard/service/health_data_service.dart
import 'dart:convert';

import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/health_dashboard/model/health_data_model.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthDataService {
  final FirebaseDatabase _db = FirebaseDatabase.instance;

  // Future<void> debugReadExactSample() async {
  //   const uid = 'p1jWuxjxRqV5h0O9YB8AK0RtRUy2';
  //   const sampleId = '-OfrMOUqLTQczQjJqMx-'; // copy from console

  //   final ref = FirebaseDatabase.instance.ref('health_data/$uid/$sampleId');
  //   final event = await ref.once();
  //   print('DEBUG exact sample: ${event.snapshot.value}');
  // }

  Future<void> cacheLatestHealthData(HealthDataModel data) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString(latestHealthDataSharedPrefString, jsonEncode(data.toMap()));
  }

  Future<HealthDataModel?> loadCachedLatestHealthData() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(latestHealthDataSharedPrefString);
    if (jsonString != null) {
      final map = jsonDecode(jsonString) as Map<String, dynamic>;
      return HealthDataModel.fromMap(map);
    }
    return null;
  }

  Future<void> clearCachedLatestHealthData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(latestHealthDataSharedPrefString);
  }

  /// If the app itself ever writes data (e.g. manual input), write to RTDB.
  Future<void> addHealthData(String userId, HealthDataModel data) async {
    try {
      final ref = _db.ref('health_data/$userId').push();

      final map = {
        'temperature': data.temperature,
        'humidity': data.humidity,
        'heartRate': data.heartRate,
        'spo2': data.spo2,
        'respiratoryRate': data.respiratoryRate,
        'rmssd': data.rmssd,
        'rmssdStatus': data.rmssdStatus,
        'sdnn': data.sdnn,
        'sdnnStatus': data.sdnnStatus,
        'glucoseLevel': data.glucoseLevel,
        'stressScore': data.stressScore,
        'stressStage': data.stressStage,
        'stressStageText': data.stressStageText,
        'fallDetected': data.fallDetected,
        'steps': data.steps,
        'glucose': data.glucose,
        'timestamp':
            data.timestamp?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch,
      };

      await ref.set(map);
    } catch (e) {
      throw Exception('Failed to add health data: $e.');
    }
  }

  /// Latest sample for a user.
  Future<HealthDataModel?> fetchLatestHealthData(String userId) async {
    try {
      final path = 'health_data/$userId';
      print('fetchLatestHealthData path=$path');
      final ref = _db.ref(path);
      final event = await ref.once();
      print('RTDB raw snapshot for $userId: ${event.snapshot.value}');
      final data = event.snapshot.value;
      if (data == null) return null;

      final map = Map<String, dynamic>.from(data as Map);
      print('RTDB keys: ${map.keys.toList()}');

      final list = map.values
          .map(
            (e) => HealthDataModel.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList();

      if (list.isEmpty) return null;

      list.sort((a, b) {
        final at = a.timestamp?.millisecondsSinceEpoch ?? 0;
        final bt = b.timestamp?.millisecondsSinceEpoch ?? 0;
        return bt.compareTo(at); // newest first
      });

      print('RTDB samples count=${list.length}');
      print('Latest sample: ${list.first.toJson()}');

      return list.first;
    } catch (e) {
      throw Exception('Failed to fetch latest health data: $e.');
    }
  }

  /// History, newest → oldest.
  Future<List<HealthDataModel>> fetchHealthDataHistory(String userId) async {
    try {
      final ref = _db.ref('health_data/$userId');

      final event = await ref.once();
      final data = event.snapshot.value;
      if (data == null) return [];

      final map = Map<String, dynamic>.from(data as Map);
      final entries = map.entries.toList()
        ..sort((a, b) {
          final am = Map<String, dynamic>.from(a.value as Map);
          final bm = Map<String, dynamic>.from(b.value as Map);
          final at = (am['timestamp'] as num?)?.toInt() ?? 0;
          final bt = (bm['timestamp'] as num?)?.toInt() ?? 0;
          return bt.compareTo(at); // descending
        });

      return entries
          .map(
            (e) => HealthDataModel.fromMap(
              Map<String, dynamic>.from(e.value as Map),
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch health data history: $e.');
    }
  }

  Future<void> simulateCriticalSample(String userId) async {
    final ref = _db.ref('health_data/$userId').push();
    await ref.set({
      'heartRate': 150, // high HR
      'spo2': 88, // low SpO2
      'stressScore': 90,
      'fallDetected': false,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }
}

// Window helpers for AI
extension HealthDataServiceWindow on HealthDataService {
  Future<List<HealthDataModel>> getRecentWindow(
    String userId,
    int count,
  ) async {
    try {
      final ref = FirebaseDatabase.instance.ref('health_data/$userId');
      final event = await ref.once();
      final data = event.snapshot.value;
      if (data == null) return [];

      final map = Map<String, dynamic>.from(data as Map);
      final list = map.values
          .map(
            (v) => HealthDataModel.fromMap(Map<String, dynamic>.from(v as Map)),
          )
          .toList();

      list.sort((a, b) {
        final at = a.timestamp?.millisecondsSinceEpoch ?? 0;
        final bt = b.timestamp?.millisecondsSinceEpoch ?? 0;
        return at.compareTo(bt); // oldest → newest
      });

      if (list.length > count) {
        return list.sublist(list.length - count);
      }
      return list;
    } catch (e) {
      throw Exception('Failed to get recent window: $e');
    }
  }

  Future<HealthDataModel?> getLatestSample(String userId) {
    return fetchLatestHealthData(userId);
  }
}
