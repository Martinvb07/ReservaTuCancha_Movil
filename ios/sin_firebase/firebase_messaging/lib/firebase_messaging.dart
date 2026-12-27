/// Lo que `lib/data/push.dart` usa de firebase_messaging, sin nada por dentro.
/// En iPhone nunca se llama: ese código solo corre en Android.
library;

enum AuthorizationStatus { authorized, denied, notDetermined, provisional }

class NotificationSettings {
  const NotificationSettings(this.authorizationStatus);

  final AuthorizationStatus authorizationStatus;
}

class RemoteNotification {
  const RemoteNotification({this.title, this.body});

  final String? title;
  final String? body;
}

class RemoteMessage {
  const RemoteMessage({this.data = const {}, this.notification});

  final Map<String, dynamic> data;
  final RemoteNotification? notification;
}

class FirebaseMessaging {
  FirebaseMessaging._();

  static final FirebaseMessaging instance = FirebaseMessaging._();

  static Stream<RemoteMessage> get onMessage => const Stream.empty();
  static Stream<RemoteMessage> get onMessageOpenedApp => const Stream.empty();

  Stream<String> get onRegistered => const Stream.empty();

  Future<void> register() async {}

  Future<RemoteMessage?> getInitialMessage() async => null;

  Future<NotificationSettings> getNotificationSettings() async =>
      const NotificationSettings(AuthorizationStatus.denied);

  Future<NotificationSettings> requestPermission() async =>
      const NotificationSettings(AuthorizationStatus.denied);
}
