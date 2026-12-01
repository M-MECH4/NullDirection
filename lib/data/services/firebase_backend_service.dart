import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../config/app_config.dart';
import '../../domain/models/app_user.dart';
import '../../domain/models/hazard_marker.dart';
import '../../domain/models/news_item.dart';

class BackendException implements Exception {
  BackendException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirebaseBackendService {
  FirebaseBackendService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    String? userAgent,
  })  : _authOverride = auth,
        _firestoreOverride = firestore,
        _cachedUserAgent = userAgent;

  final FirebaseAuth? _authOverride;
  final FirebaseFirestore? _firestoreOverride;
  String? _cachedUserAgent;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  FirebaseFirestore get _db =>
      _firestoreOverride ??
      FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: AppConfig.firebaseDatabaseId,
      );

  Future<String> getUserAgent() async {
    if (_cachedUserAgent != null) return _cachedUserAgent!;

    final deviceInfo = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final web = await deviceInfo.webBrowserInfo
            .timeout(const Duration(seconds: 2));
        _cachedUserAgent =
            '${AppConfig.appName}/${AppConfig.appVersion} (Web; ${web.browserName.name}; Flutter)';
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final android = await deviceInfo.androidInfo
            .timeout(const Duration(seconds: 2));
        _cachedUserAgent =
            '${AppConfig.appName}/${AppConfig.appVersion} (Android ${android.version.release}; ${android.manufacturer} ${android.model}; Flutter)';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios =
            await deviceInfo.iosInfo.timeout(const Duration(seconds: 2));
        _cachedUserAgent =
            '${AppConfig.appName}/${AppConfig.appVersion} (iOS ${ios.systemVersion}; ${ios.utsname.machine}; Flutter)';
      } else {
        _cachedUserAgent =
            '${AppConfig.appName}/${AppConfig.appVersion} (${defaultTargetPlatform.name}; Flutter)';
      }
    } catch (_) {
      _cachedUserAgent =
          '${AppConfig.appName}/${AppConfig.appVersion} (Mobile; Flutter)';
    }
    return _cachedUserAgent!;
  }

  Future<AppUser?> restoreCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _buildAppUser(user);
  }

  Future<AppUser> _buildAppUser(User firebaseUser, {String? fallbackName}) async {
    String realName = (firebaseUser.displayName ?? '').trim();
    String role = 'user';

    try {
      final profileSnap =
          await _db.collection('users').doc(firebaseUser.uid).get();
      final data = profileSnap.data();
      if (data != null) {
        final profileName = (data['realName'] ?? '').toString().trim();
        if (profileName.isNotEmpty) {
          realName = profileName;
        }
        role = (data['role'] ?? 'user').toString();
      }
    } catch (_) {
      // Fallback to FirebaseAuth displayName if profile doc is not yet created.
    }

    if (realName.isEmpty) {
      realName = (fallbackName ?? firebaseUser.email ?? 'NullDirection User')
          .trim();
    }

    return AppUser(
      id: firebaseUser.uid,
      realName: realName,
      email: firebaseUser.email ?? '',
      role: role,
    );
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw BackendException('Authentication failed. Please try again.');
      }
      return await _buildAppUser(user);
    } on FirebaseAuthException catch (e) {
      throw BackendException(_friendlyAuthError(e));
    }
  }

  Future<AppUser> register({
    required String email,
    required String password,
    required String realName,
  }) async {
    final cleanName = realName.trim();
    final cleanEmail = email.trim();
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw BackendException('Account creation failed.');
      }

      await user.updateDisplayName(cleanName);

      await _db.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'realName': cleanName,
        'email': cleanEmail,
        'role': 'user',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return AppUser(
        id: user.uid,
        realName: cleanName,
        email: cleanEmail,
        role: 'user',
      );
    } on FirebaseAuthException catch (e) {
      throw BackendException(_friendlyAuthError(e));
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  Future<void> sendUserPosition({
    required AppUser user,
    required double latitude,
    required double longitude,
    required String locationName,
  }) async {
    final ua = await getUserAgent();
    await _db.collection('user_positions').add({
      'userId': user.id,
      'userRealName': user.realName,
      'locationName': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'userAgent': ua,
      'reportedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<List<HazardMarker>> fetchHazards() async {
    final snap = await _db
        .collection('hazards')
        .orderBy('reportedAt', descending: true)
        .get();
    return snap.docs.map(HazardMarker.fromFirestore).toList();
  }

  Future<HazardMarker> reportHazard({
    required String hazardType,
    required String locationName,
    required String description,
    required double latitude,
    required double longitude,
    required String reportedBy,
    required String reportedByUid,
  }) async {
    final now = DateTime.now();
    final ref = await _db.collection('hazards').add({
      'hazardType': hazardType,
      'locationName': locationName,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'reportedBy': reportedBy,
      'reportedByUid': reportedByUid,
      'sourceRole': 'crowd',
      'reportedAt': FieldValue.serverTimestamp(),
    });

    return HazardMarker(
      id: ref.id,
      hazardType: hazardType,
      locationName: locationName,
      description: description,
      latitude: latitude,
      longitude: longitude,
      reportedBy: reportedBy,
      reportedByUid: reportedByUid,
      sourceRole: 'crowd',
      reportedAt: now,
    );
  }

  Future<void> deleteHazard(String hazardId) async {
    await _db.collection('hazards').doc(hazardId).delete();
  }

  Future<List<NewsItem>> fetchNews() async {
    final snap = await _db
        .collection('news')
        .orderBy('publishedAt', descending: true)
        .get();
    return snap.docs.map(NewsItem.fromFirestore).toList();
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      default:
        return e.message ?? 'Authentication error (${e.code}).';
    }
  }
}
