// features/health_data/model/health_data_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class HealthDataModel {
  HealthDataModel({
    this.temperature,
    this.humidity,
    this.heartRate,
    this.spo2,
    this.respiratoryRate,
    this.rmssd,
    this.rmssdStatus,
    this.sdnn,
    this.sdnnStatus,
    this.glucoseLevel,
    this.stressScore,
    this.stressStage,
    this.stressStageText,
    this.fallDetected,
    this.steps,
    this.glucose, // optional numeric glucose if you still want it
    this.timestamp,
  });

  factory HealthDataModel.fromMap(Map<String, dynamic> map) {
    DateTime? ts;
    final rawTs = map['timestamp'];

    if (rawTs is Timestamp) {
      ts = (rawTs as Timestamp).toDate();
    } else if (rawTs is num) {
      ts = DateTime.fromMillisecondsSinceEpoch(rawTs.toInt());
    } else if (rawTs is String) {
      final parsed = int.tryParse(rawTs);
      if (parsed != null) {
        ts = DateTime.fromMillisecondsSinceEpoch(parsed);
      }
    }

    double? _toDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    int? _toInt(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    return HealthDataModel(
      temperature: _toDouble(map['temperature']),
      humidity: _toDouble(map['humidity']),
      heartRate: _toInt(map['heartRate']),
      spo2: _toDouble(map['spo2']),
      respiratoryRate: _toDouble(map['respiratoryRate']),
      rmssd: _toDouble(map['rmssd']),
      rmssdStatus: map['rmssdStatus'] as String?,
      sdnn: _toDouble(map['sdnn']),
      sdnnStatus: map['sdnnStatus'] as String?,
      glucoseLevel: map['glucoseLevel'] as String?,
      stressScore: _toDouble(map['stressScore']),
      stressStage: _toInt(map['stressStage']),
      stressStageText: map['stressStageText'] as String?,
      fallDetected: map['fallDetected'] as bool? ?? false,
      steps: _toInt(map['steps']),
      glucose: _toDouble(map['glucose']),
      timestamp: ts,
    );
  }

  Map<String, dynamic> toMap() => {
    'timestamp': timestamp == null ? null : Timestamp.fromDate(timestamp!),
    'temperature': temperature,
    'humidity': humidity,
    'heartRate': heartRate,
    'spo2': spo2,
    'respiratoryRate': respiratoryRate,
    'rmssd': rmssd,
    'rmssdStatus': rmssdStatus,
    'sdnn': sdnn,
    'sdnnStatus': sdnnStatus,
    'glucoseLevel': glucoseLevel,
    'stressScore': stressScore,
    'stressStage': stressStage,
    'stressStageText': stressStageText,
    'fallDetected': fallDetected,
    'steps': steps,
    'glucose': glucose,
  };

  /// Ensures timestamp is an ISO string (or null).
  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp?.toIso8601String(),
      'temperature': temperature,
      'humidity': humidity,
      'heartRate': heartRate,
      'spo2': spo2,
      'respiratoryRate': respiratoryRate,
      'rmssd': rmssd,
      'rmssdStatus': rmssdStatus,
      'sdnn': sdnn,
      'sdnnStatus': sdnnStatus,
      'glucoseLevel': glucoseLevel,
      'stressScore': stressScore,
      'stressStage': stressStage,
      'stressStageText': stressStageText,
      'fallDetected': fallDetected,
      'steps': steps,
      'glucose': glucose,
    };
  }

  final double? temperature;
  final double? humidity;
  final int? heartRate;
  final double? spo2;
  final double? respiratoryRate;

  final double? rmssd;
  final String? rmssdStatus;
  final double? sdnn;
  final String? sdnnStatus;

  final String? glucoseLevel;

  final double? stressScore;
  final int? stressStage;
  final String? stressStageText;

  final bool? fallDetected;

  final int? steps;
  final double? glucose; // optional numeric glucose
  final DateTime? timestamp;
}
