/// Notificaciones push.
///
/// - iPhone: directo con Apple (APNs), por el canal nativo
///   `reservatucancha/push` de ios/Runner/AppDelegate.swift. No usa Firebase.
/// - Android: Firebase Cloud Messaging, solo como cartero. El proyecto se
///   pasa en la build con --dart-define (no hace falta google-services.json):
///
///   --dart-define=FIREBASE_API_KEY=...
///   --dart-define=FIREBASE_APP_ID=...            (el de la app Android)
///   --dart-define=FIREBASE_SENDER_ID=...
///   --dart-define=FIREBASE_PROJECT_ID=...
///
/// Sin eso el push de Android queda apagado y la app funciona igual: las
/// reservas y los avisos siguen llegando por correo.
library;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../api/rtc_api.dart';
import '../app/routes.dart';
import '../widgets/rtc_toast.dart';
import 'preferencias.dart';

/// Estado del permiso de notificaciones del teléfono.
enum PermisoPush { concedido, negado, sinPreguntar, noDisponible }

class PushNotificaciones {
  PushNotificaciones._();

  static final PushNotificaciones instance = PushNotificaciones._();

  static const _canal = MethodChannel('reservatucancha/push');

  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get _esIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _firebaseConfigurado =>
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _projectId.isNotEmpty;

  /// ¿Este teléfono puede recibir push? En iPhone siempre; en Android solo
  /// con el proyecto de Firebase en la build.
  static bool get configurado => _esIos || (_esAndroid && _firebaseConfigurado);

  bool _listo = false;
  String? _token;

  String get _plataforma => _esIos ? 'ios' : 'android';

  /// El token de este teléfono, o null si el push está apagado o el usuario
  /// no dio permiso. Viaja en las reservas para avisar la confirmación y el
  /// recordatorio.
  String? get token => _token;

  /// Se llama desde `main()`. Nunca lanza: si algo falla, la app sigue sin
  /// push.
  Future<void> iniciar() async {
    if (!configurado || _listo) return;
    if (_esIos) return _iniciarIos();
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          messagingSenderId: _senderId,
          projectId: _projectId,
        ),
      );
      _listo = true;
      final fcm = FirebaseMessaging.instance;
      // El token llega (y se renueva) por onRegistered.
      fcm.onRegistered.listen(_nuevoToken);
      await fcm.register();

      // Con la app abierta Android no muestra la notificación: va como aviso.
      FirebaseMessaging.onMessage.listen(_mostrarEnPrimerPlano);
      // Tocar la notificación abre la pantalla que corresponde.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _abrir(m.data));
      final inicial = await fcm.getInitialMessage();
      if (inicial != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _abrir(inicial.data),
        );
      }
    } catch (e) {
      debugPrint('Push apagado: $e');
    }
  }

  Future<void> _iniciarIos() async {
    _listo = true;
    // El AppDelegate avisa cuando tocan una notificación.
    _canal.setMethodCallHandler((llamada) async {
      if (llamada.method == 'abierta') {
        _abrir(Map<String, dynamic>.from(llamada.arguments as Map? ?? {}));
      }
    });
    try {
      // La que abrió la app desde cerrada.
      final inicial = await _canal.invokeMethod<Map>('inicial');
      if (inicial != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _abrir(Map<String, dynamic>.from(inicial)),
        );
      }
      // Si ya dio permiso antes, el token se pide sin preguntar nada.
      if (await permiso() == PermisoPush.concedido) {
        final t = await _canal.invokeMethod<String>('registrar');
        if (t != null && t.isNotEmpty) _nuevoToken(t);
      }
    } catch (e) {
      debugPrint('Push del iPhone apagado: $e');
    }
  }

  void _nuevoToken(String t) {
    final cambio = t != _token;
    _token = t;
    if (!cambio) return;
    _alCambiarToken?.call(t);
    sincronizarAlertas();
  }

  /// ¿Qué dijo la persona sobre las notificaciones?
  Future<PermisoPush> permiso() async {
    if (!configurado) return PermisoPush.noDisponible;
    try {
      if (_esIos) {
        final estado = await _canal.invokeMethod<String>('permiso');
        return switch (estado) {
          'concedido' => PermisoPush.concedido,
          'negado' => PermisoPush.negado,
          _ => PermisoPush.sinPreguntar,
        };
      }
      if (!_listo) return PermisoPush.noDisponible;
      final ajustes = await FirebaseMessaging.instance
          .getNotificationSettings();
      return switch (ajustes.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => PermisoPush.concedido,
        AuthorizationStatus.denied => PermisoPush.negado,
        _ => PermisoPush.sinPreguntar,
      };
    } catch (_) {
      return PermisoPush.noDisponible;
    }
  }

  /// Pide permiso de notificaciones (Android 13+ e iOS). Se llama en un
  /// momento con sentido (al reservar, en Alertas o al entrar al panel), no
  /// al abrir la app.
  Future<String?> pedirPermiso() async {
    if (!configurado) return null;
    try {
      if (_esIos) {
        final t = await _canal.invokeMethod<String>('registrar');
        if (t != null && t.isNotEmpty) _nuevoToken(t);
        return _token;
      }
      if (!_listo) return null;
      final ajustes = await FirebaseMessaging.instance.requestPermission();
      if (ajustes.authorizationStatus == AuthorizationStatus.denied) {
        return null;
      }
      if (_token == null) {
        await FirebaseMessaging.instance.register();
        _token ??= await FirebaseMessaging.instance.onRegistered.first.timeout(
          const Duration(seconds: 10),
          onTimeout: () => '',
        );
        if (_token!.isEmpty) _token = null;
        if (_token != null) sincronizarAlertas();
      }
      return _token;
    } catch (_) {
      return null;
    }
  }

  /// Le cuenta al servidor el token de este teléfono y qué alertas quiere.
  /// Sin cuenta: el teléfono se identifica con [Preferencias.deviceId].
  Future<void> sincronizarAlertas() async {
    final prefs = Preferencias.instance;
    try {
      await RtcApi.instance.put(
        '/push/jugador',
        body: {
          'deviceId': prefs.deviceId,
          'token': ?_token,
          'plataforma': _plataforma,
          'recordatorios': prefs.recordatorios,
          'promociones': prefs.promociones,
        },
      );
    } catch (_) {
      // Se vuelve a intentar con el próximo cambio o la próxima reserva.
    }
  }

  void Function(String token)? _alCambiarToken;

  /// Registra este teléfono para recibir los avisos del club (nueva reserva
  /// pagada). Lo llama la sesión al entrar al panel.
  Future<void> registrarEnElClub() async {
    final t = await pedirPermiso();
    if (t == null) return;
    _alCambiarToken = (nuevo) => _registrar(nuevo);
    await _registrar(t);
  }

  Future<void> _registrar(String t) async {
    try {
      await RtcApi.instance.post(
        '/push/dispositivos',
        body: {'token': t, 'plataforma': _plataforma},
        auth: true,
      );
    } catch (_) {
      // Sin push del club no se pierde nada: el correo y el socket siguen.
    }
  }

  /// Al cerrar sesión el teléfono deja de recibir los avisos del club.
  Future<void> olvidarDelClub() async {
    _alCambiarToken = null;
    final t = _token;
    if (t == null) return;
    try {
      await RtcApi.instance.delete(
        '/push/dispositivos',
        body: {'token': t},
        auth: true,
      );
    } catch (_) {}
  }

  void _mostrarEnPrimerPlano(RemoteMessage m) {
    final ctx = rtcNavigatorKey.currentContext;
    final n = m.notification;
    if (ctx == null || n == null) return;
    rtcToast(ctx, n.title ?? 'ReservaTuCancha', descripcion: n.body);
  }

  void _abrir(Map<String, dynamic> datos) {
    switch (datos['tipo']) {
      case 'nueva-reserva':
        rtcNavigatorKey.currentState?.pushNamed(
          '/dashboard/propetario/reservas',
        );
      case 'turno-liberado':
        final id = datos['courtId'] as String?;
        if (id != null) {
          rtcOpenCourt(
            id,
            date: datos['fecha'] as String?,
            start: datos['startTime'] as String?,
          );
        }
      case 'reserva-confirmada' || 'recordatorio':
        rtcNavigatorKey.currentState?.pushNamed('/mis-reservas');
      case 'volver':
        rtcNavigatorKey.currentState?.pushNamed('/empresas');
    }
  }
}
