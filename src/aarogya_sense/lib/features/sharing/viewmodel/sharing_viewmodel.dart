// features/sharing/viewmodel/sharing_viewmodel.dart
import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/authentication/model/auth_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../service/sharing_service.dart';

class SharingViewModel extends ChangeNotifier {
  final SharingService _service = SharingService();

  List<String> _sharedWith = [];
  List<String> _sharedToMe = [];
  Map<String, UserProfile> _userProfiles = {};

  bool _isLoading = false;
  String? _error;

  List<String> get sharedWith => _sharedWith;
  List<String> get sharedToMe => _sharedToMe;
  Map<String, UserProfile> get userProfiles => _userProfiles;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool useDummyData = true;

  Future<void> shareWithUser(String myUid, String targetInput) async {
    _isLoading = true;
    _error = null;

    final oldSharedWith = List<String>.from(_sharedWith);
    _sharedWith.add(targetInput);
    notifyListeners();

    try {
      if (targetInput.startsWith('@')) {
        final username = targetInput.substring(1).trim();
        await _service.shareWithUserByUsername(myUid, username);
      } else {
        // HERE: targetInput is currently "sairaj" (username), not UID
        // Decide: treat anything without '@' as username too:
        await _service.shareWithUserByUsername(myUid, targetInput.trim());
      }

      await fetchSharingLists(myUid);
    } catch (e) {
      _sharedWith = oldSharedWith;
      _error = 'Failed to share with $targetInput: $e';
      notifyListeners();
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchSharingLists(String myUid) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      if (useDummyData) {
        // Dummy user profiles
        _userProfiles = {
          myUid: UserProfile(
            uid: myUid,
            email: 'sairajsawant2004@gmail.com',
            name: 'Sairaj Sawant',
          ),
          'sarah': UserProfile(
            uid: 'sarah',
            email: 'sarah@example.com',
            name: 'Sarah Thompson',
          ),
          'emma': UserProfile(
            uid: 'emma',
            email: 'emma@example.com',
            name: 'Emma Wilson',
          ),
          'david': UserProfile(
            uid: 'david',
            email: 'david@example.com',
            name: 'David Thompson',
          ),
        };
        _sharedWith = ['david'];
        _sharedToMe = ['sarah', 'emma'];
        _isLoading = false;
        notifyListeners();
      }

      _sharedWith = await _service.getUsersIShareWith(myUid);
      _sharedToMe = await _service.getUsersSharedWithMe(myUid);

      final allUids = {...sharedWith, ...sharedToMe};
      for (final uid in allUids) {
        if (!_userProfiles.containsKey(uid)) {
          final profile = await fetchUserProfile(uid);
          if (profile != null) {
            _userProfiles[uid] = profile;
          }
        }
      }
    } catch (e) {
      _error = 'Failed to fetch sharing lists: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<UserProfile?> fetchUserProfile(String userId) async {
    final doc = await FirebaseFirestore.instance
        .collection(userCollection)
        .doc(userId)
        .get();

    if (doc.exists) {
      return UserProfile.fromMap(doc.data()!, userId);
    }
    return null;
  }
}
