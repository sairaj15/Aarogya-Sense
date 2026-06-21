import 'dart:convert';

import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/authentication/model/auth_model.dart';
import 'package:aarogya_sense/features/authentication/service/username_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<UserProfile?> signUp(
    String email,
    String password,
    String name, {
    String? username,
  }) async {
    try {
      // Create Firebase Auth user
      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);

      final uid = userCredential.user!.uid;

      // Validate & claim username if provided
      if (username != null && username.trim().isNotEmpty) {
        final usernameService = UsernameService();
        if (!await usernameService.isUsernameAvailable(username.trim())) {
          throw Exception('Username "${username.trim()}" is already taken');
        }
        await usernameService.claimUsername(username.trim(), uid);
      }

      // Create user profile document
      final userData = {
        'email': email,
        'name': name,
        'username': username?.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'sharedWith': [],
        'sharedToMe': [],
        'fcmToken': null, // Will be set later
      };

      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'consent': {'voice_to_cloud': true},
      }, SetOptions(merge: true));

      // Return the new user profile
      return UserProfile.fromMap(userData, uid);
    } catch (e) {
      rethrow;
    }
  }

  Future<UserProfile?> signIn(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user;
      if (user != null) {
        final doc = await _firestore
            .collection(userCollection)
            .doc(user.uid)
            .get();
        if (doc.exists) {
          return UserProfile.fromMap(doc.data()!, user.uid);
        }
      }
      return null;
    } catch (e) {
      throw Exception('Sign in failed: $e.');
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw Exception('Sign out failed: $e.');
    }
  }

  Future<UserProfile?> getCurrentUserProfile() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        final doc = await _firestore
            .collection(userCollection)
            .doc(user.uid)
            .get();
        if (doc.exists) {
          return UserProfile.fromMap(doc.data()!, user.uid);
        }
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get current user profile: $e.');
    }
  }

  Future<void> cacheUserProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString(
      userProfileSharedPrefString,
      jsonEncode(profile.toMap()..['uid'] = profile.uid),
    );
  }

  Future<UserProfile?> loadCacheUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(userProfileSharedPrefString);
    if (jsonString != null) {
      final map = jsonDecode(jsonString) as Map<String, dynamic>;
      return UserProfile.fromMap(map, map['uid']);
    }
    return null;
  }

  Future<void> clearCachedUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(userProfileSharedPrefString);
  }
}
