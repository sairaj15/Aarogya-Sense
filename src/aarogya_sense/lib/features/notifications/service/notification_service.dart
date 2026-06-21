import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/notifications/model/alert.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> sendAlert(Alert alert, String userId) async {
    try {
      await _firestore
          .collection(userCollection)
          .doc(userId)
          .collection(alertCollection)
          .add(alert.toMap());
    } catch (e) {
      throw Exception('Failed to send alert: $e.');
    }
  }

  Future<List<Alert>> fetchAlertsForUser(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(userCollection)
          .doc(userId)
          .collection(alertCollection)
          .orderBy('timeStamp', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => Alert.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch alerts for user: $e.');
    }
  }
}
