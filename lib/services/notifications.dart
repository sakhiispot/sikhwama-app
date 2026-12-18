import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Lets us show a SnackBar from anywhere (used for foreground notifications).
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Push notifications with Firebase Cloud Messaging.
/// The backend sends alerts such as "Treasurer recorded a withdrawal".
class NotificationService {
  NotificationService._();
  static bool _started = false;

  static Future<void> init() async {
    final user = FirebaseAuth.instance.currentUser;
    if (_started || user == null) return;
    _started = true;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      if (token != null) await _saveToken(user.uid, token);
      messaging.onTokenRefresh.listen((t) => _saveToken(user.uid, t));

      FirebaseMessaging.onMessage.listen((message) {
        final n = message.notification;
        if (n == null) return;
        messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('${n.title ?? 'Sikhwama'}: ${n.body ?? ''}')),
        );
      });
    } catch (e) {
      // e.g. web without a VAPID key, or an emulator without Google Play services
      debugPrint('Push notifications not available: $e');
    }
  }

  static void reset() => _started = false;

  static Future<void> _saveToken(String uid, String token) {
    return FirebaseFirestore.instance.collection('users').doc(uid).set(
      {'fcmTokens': FieldValue.arrayUnion([token])},
      SetOptions(merge: true),
    );
  }
}
