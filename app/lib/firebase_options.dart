// Placeholder. Push notifications stay off until you connect Firebase:
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure --project=<your-firebase-project> --platforms=android,ios
//
// That command overwrites this file with your project's real options.
// See README.md, "Thông báo đẩy".
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform =>
      throw UnsupportedError('Firebase is not configured yet.');
}
