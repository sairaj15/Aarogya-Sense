import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class UsernameService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<bool> isUsernameAvailable(String username) async {
    try {
      final doc = await _firestore
          .collection(usernamesCollection)
          .doc(username.toLowerCase())
          .get();
      return !doc.exists;
    } catch (e) {
      return false;
    }
  }

  Future<void> claimUsername(String username, String uid) async {
    await _firestore
        .collection(usernamesCollection)
        .doc(username.toLowerCase())
        .set({'uid': uid, 'claimedAt': FieldValue.serverTimestamp()});
  }

  Future<String?> getUidByUsername(String username) async {
    try {
      final doc = await _firestore
          .collection(usernamesCollection)
          .doc(username.toLowerCase())
          .get();

      // FIXED: Proper null-safe syntax
      if (doc.exists && doc.data() != null) {
        return doc.data()!['uid'] as String?;
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
