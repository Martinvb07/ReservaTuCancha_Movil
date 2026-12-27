/// Lo que `lib/data/push.dart` usa de firebase_core, sin nada por dentro. En
/// iPhone nunca se llama: ese código solo corre en Android.
library;

class FirebaseOptions {
  const FirebaseOptions({
    required this.apiKey,
    required this.appId,
    required this.messagingSenderId,
    required this.projectId,
  });

  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
}

class Firebase {
  Firebase._();

  static Future<void> initializeApp({FirebaseOptions? options}) =>
      throw UnsupportedError('Firebase no está en iOS');
}
