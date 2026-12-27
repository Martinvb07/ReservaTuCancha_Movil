import Flutter
import UIKit
import UserNotifications

/// Notificaciones push del iPhone, directo con Apple (APNs), sin Firebase.
///
/// Canal "reservatucancha/push":
/// - "permiso": "concedido" | "negado" | "sinPreguntar".
/// - "registrar": pide permiso (si falta) y devuelve el token del teléfono.
/// - "inicial": los datos de la notificación que abrió la app, si hubo.
/// - Hacia Dart, "abierta" con los datos cuando tocan una notificación.
///
/// El plugin de Firebase sigue en el proyecto por Android, pero en el iPhone
/// nunca se inicia: por eso estos métodos no llaman a `super` (el plugin
/// intentaría usar Firebase y la app se cerraría).
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var canal: FlutterMethodChannel?
  /// Respuesta pendiente de "registrar" (llega cuando iOS entrega el token).
  private var tokenPendiente: FlutterResult?
  /// Notificación tocada antes de que Dart estuviera listo.
  private var abiertaInicial: [String: Any]?
  /// Dart ya preguntó por la notificación inicial: desde ahí se le avisa directo.
  private var dartListo = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let listo = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    UNUserNotificationCenter.current().delegate = self
    return listo
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Los plugins pueden adueñarse del centro de notificaciones: lo recuperamos.
    UNUserNotificationCenter.current().delegate = self

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RtcPush") else { return }
    let canal = FlutterMethodChannel(name: "reservatucancha/push", binaryMessenger: registrar.messenger())
    self.canal = canal
    canal.setMethodCallHandler { [weak self] llamada, resultado in
      guard let self = self else { return }
      switch llamada.method {
      case "permiso":
        self.estadoDelPermiso(resultado)
      case "registrar":
        self.registrar(resultado)
      case "inicial":
        self.dartListo = true
        resultado(self.abiertaInicial)
        self.abiertaInicial = nil
      default:
        resultado(FlutterMethodNotImplemented)
      }
    }
  }

  private func estadoDelPermiso(_ resultado: @escaping FlutterResult) {
    UNUserNotificationCenter.current().getNotificationSettings { ajustes in
      let estado: String
      switch ajustes.authorizationStatus {
      case .authorized, .provisional, .ephemeral: estado = "concedido"
      case .denied: estado = "negado"
      default: estado = "sinPreguntar"
      }
      DispatchQueue.main.async { resultado(estado) }
    }
  }

  /// Pide permiso de avisos y devuelve el token del teléfono (nil si no hay permiso).
  private func registrar(_ resultado: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) {
      concedido, _ in
      DispatchQueue.main.async {
        guard concedido else {
          resultado(nil)
          return
        }
        self.tokenPendiente?(nil)
        self.tokenPendiente = resultado
        UIApplication.shared.registerForRemoteNotifications()
      }
    }
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    tokenPendiente?(token)
    tokenPendiente = nil
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    tokenPendiente?(nil)
    tokenPendiente = nil
  }

  /// Con la app abierta también se muestra el aviso arriba.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }

  /// Tocaron la notificación: se abre la pantalla que corresponde.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    var datos: [String: Any] = [:]
    for (clave, valor) in response.notification.request.content.userInfo {
      if let clave = clave as? String, clave != "aps" { datos[clave] = valor }
    }
    if dartListo, let canal = canal {
      canal.invokeMethod("abierta", arguments: datos)
    } else {
      abiertaInicial = datos
    }
    completionHandler()
  }
}
