import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return android;
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA-6sRicMyDZ1lqBXUMyGVTqtq0XVTLIgg',
    authDomain: 'sikhwama-1f2b2.firebaseapp.com',
    projectId: 'sikhwama-1f2b2',
    storageBucket: 'sikhwama-1f2b2.firebasestorage.app',
    messagingSenderId: '1003007765366',
    appId: '1:1003007765366:web:c052e868afe18c8c072857',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCnhJnGkHrgg4aPJvG3HBOAG_oaEShb_1U',
    appId: '1:1003007765366:android:f530dbb4d1930c8e072857',
    messagingSenderId: '1003007765366',
    projectId: 'sikhwama-1f2b2',
    storageBucket: 'sikhwama-1f2b2.firebasestorage.app',
  );
}
