// Firebase project "san-deal-ca-phe", generated from `firebase apps:sdkconfig`
// (same shape as `flutterfire configure` output). These are client config
// values that ship inside the app; they are not secrets.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Firebase is not configured for web.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
            'Firebase is not configured for $defaultTargetPlatform.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBfnta5xKXPkJ9zdm2j0aqm4tpSQ9UgzOg',
    appId: '1:137150612378:android:6f208ac0928328b48bf023',
    messagingSenderId: '137150612378',
    projectId: 'san-deal-ca-phe',
    storageBucket: 'san-deal-ca-phe.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCHMXW5rBz0sSP-EPxcMpI8VkB-i-yr7Eo',
    appId: '1:137150612378:ios:4f7a3b78dcb788218bf023',
    messagingSenderId: '137150612378',
    projectId: 'san-deal-ca-phe',
    storageBucket: 'san-deal-ca-phe.firebasestorage.app',
    iosBundleId: 'vn.sandeal.sandeal',
  );
}
