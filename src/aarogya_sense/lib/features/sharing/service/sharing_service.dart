import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/authentication/service/username_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SharingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> shareWithUser(String myUid, String targetUid) async {
    try {
      final users = _firestore.collection(userCollection); // should be 'users'

      // DEBUG: log UIDs
      print('shareWithUser myUid=$myUid targetUid=$targetUid');

      // 1. Load both docs
      final mySnap = await users.doc(myUid).get();
      final targetSnap = await users.doc(targetUid).get();

      print('mySnap.exists = ${mySnap.exists}');
      print('targetSnap.exists = ${targetSnap.exists}');

      if (!mySnap.exists) {
        throw Exception('Your user profile does not exist in Firestore.');
      }
      if (!targetSnap.exists) {
        throw Exception('The selected user does not have a profile yet.');
      }

      // 2. Transaction that updates both docs
      await _firestore.runTransaction((transaction) async {
        transaction.update(users.doc(myUid), {
          'sharedWith': FieldValue.arrayUnion([targetUid]),
        });
        transaction.update(users.doc(targetUid), {
          'sharedToMe': FieldValue.arrayUnion([myUid]),
        });
      });
    } catch (e) {
      throw Exception('Failed to share with user: $e.');
    }
  }

  Future<void> shareWithUserByUsername(
    String myUid,
    String targetUsername,
  ) async {
    final usernameService = UsernameService();
    final targetUid = await usernameService.getUidByUsername(targetUsername);

    if (targetUid == null) {
      throw Exception('User @$targetUsername not found');
    }

    await shareWithUser(myUid, targetUid); // Call existing UID method
  }

  Future<List<String>> getUsersIShareWith(String myUid) async {
    try {
      final doc = await _firestore.collection(userCollection).doc(myUid).get();

      if (doc.exists) {
        return List<String>.from(doc['sharedWith'] ?? []);
      }
      return [];
    } catch (e) {
      throw Exception('Failed to get users that the user share with: $e.');
    }
  }

  Future<List<String>> getUsersSharedWithMe(String myUid) async {
    try {
      final doc = await _firestore.collection(userCollection).doc(myUid).get();

      if (doc.exists) {
        return List<String>.from(doc['sharedToMe'] ?? []);
      }
      return [];
    } catch (e) {
      throw Exception('Failed to get users shared with the user: $e');
    }
  }
}
