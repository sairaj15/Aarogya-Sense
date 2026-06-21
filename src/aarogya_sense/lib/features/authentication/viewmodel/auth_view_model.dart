// features/auth/viewmodel/auth_viewmodel.dart
import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/authentication/model/auth_model.dart';
import 'package:aarogya_sense/features/authentication/service/username_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../service/auth_service.dart'; // ADD THIS IMPORT

class AuthViewModel extends ChangeNotifier {
  final AuthService _service = AuthService();

  UserProfile? _user;
  bool _isLoading = false;
  String? _error;

  // ADD USERNAME CHECK PROPERTIES
  String? _usernameError;
  bool _isCheckingUsername = false;

  UserProfile? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get usernameError => _usernameError;
  bool get isCheckingUsername => _isCheckingUsername;

  Future<void> loadCurrentUser() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    _user = await _service.loadCacheUserProfile();
    _isLoading = false;
    notifyListeners();

    try {
      final freshUser = await _service.getCurrentUserProfile();
      if (freshUser != null) {
        _user = freshUser;
        await _service.cacheUserProfile(freshUser);
        notifyListeners();
      }
    } catch (e) {
      _error = 'Failed to refresh user: $e';
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _user = await _service.signIn(email, password);
      if (_user != null) {
        await _service.cacheUserProfile(_user!);
        await saveFcmToken(_user!.uid);
      }
    } catch (e) {
      _error = 'Sign in failed: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> signUp(
    String email,
    String password,
    String name, {
    String? username,
  }) async {
    _isLoading = true;
    _error = null;
    _usernameError = null;
    notifyListeners();
    try {
      await _service.signUp(email, password, name, username: username);
      _user = await _service.getCurrentUserProfile();
      if (_user != null) {
        await _service.cacheUserProfile(_user!);
        saveFcmToken(_user!.uid);
      }
    } catch (e) {
      _error = 'Sign up failed: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> checkUsernameAvailability(String username) async {
    if (username.length < 3) {
      _usernameError = null;
      _isCheckingUsername = false;
      notifyListeners();
      return;
    }

    _isCheckingUsername = true;
    _usernameError = null;
    notifyListeners();

    try {
      final usernameService = UsernameService();
      final available = await usernameService.isUsernameAvailable(username);

      if (available) {
        _usernameError = null; // ✅ Available
      } else {
        _usernameError =
            'Username @${username.toLowerCase()} is taken'; // ❌ Taken
      }
    } catch (e) {
      _usernameError = 'Check failed, try again';
    }

    _isCheckingUsername = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.signOut();
      _user = null;
    } catch (e) {
      _error = 'Sign out failed: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> saveFcmToken(String userId) async {
    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();

      if (token != null) {
        await FirebaseFirestore.instance
            .collection(userCollection)
            .doc(userId)
            .update({'fcmToken': token});
      }
    } catch (e) {
      print('FCM token save failed: $e');
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
