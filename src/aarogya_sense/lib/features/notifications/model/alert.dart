import 'package:cloud_firestore/cloud_firestore.dart';

class Alert {
  Alert({
    required this.id,
    required this.type,
    required this.message,
    required this.timeStamp,
    required this.notifiedUsers,
  });

  factory Alert.fromMap(Map<String, dynamic> map, String id) {
    DateTime ts;
    if (map['timeStamp'] is Timestamp) {
      ts = (map['timeStamp'] as Timestamp).toDate();
    } else if (map['timeStamp'] is int) {
      ts = DateTime.fromMillisecondsSinceEpoch(map['timeStamp']);
    } else {
      ts = DateTime.now();
    }

    return Alert(
      id: id,
      type: map['type'] as String,
      message: map['message'] as String,
      timeStamp: ts,
      notifiedUsers: List<String>.from((map['notifiedUsers'] as List<String>)),
    );
  }
  Map<String, dynamic> toMap() => {
    'type': type,
    'message': message,
    'timeStamp': timeStamp,
    'notifiedUsers': notifiedUsers,
  };

  final String id;
  final String type;
  final String message;
  final DateTime timeStamp;
  final List<String> notifiedUsers;
}
