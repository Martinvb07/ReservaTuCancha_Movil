/// Lo que la app recuerda en el telefono, sin cuenta: los datos con los que
/// el jugador reservo la ultima vez y sus canchas favoritas.
///
/// Vive en `shared_preferences` y no en el almacenamiento cifrado: no hay
/// nada secreto aca, y se lee al abrir el formulario, que tiene que ser
/// instantaneo.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DatosJugador {
  const DatosJugador({
    required this.nombre,
    required this.email,
    required this.telefono,
  });

  final String nombre;
  final String email;
  final String telefono;

  bool get vacio => nombre.isEmpty && email.isEmpty && telefono.isEmpty;
}

class Preferencias {
  Preferencias._();

  static final instance = Preferencias._();

  static const _kNombre = 'rtc.jugador.nombre';
  static const _kEmail = 'rtc.jugador.email';
  static const _kTelefono = 'rtc.jugador.telefono';
  static const _kFavoritos = 'rtc.favoritos';
  static const _kBienvenida = 'rtc.bienvenidaVista';
  static const _kDeviceId = 'rtc.deviceId';
  static const _kRecordatorios = 'rtc.alertas.recordatorios';
  static const _kPromociones = 'rtc.alertas.promociones';
  static const _kPromoPreguntada = 'rtc.alertas.promoPreguntada';

  SharedPreferences? _prefs;

  /// Ids de las canchas favoritas. Las pantallas escuchan este notifier para
  /// pintar el corazon y la seccion del inicio.
  final favoritos = ValueNotifier<Set<String>>(<String>{});

  /// Se llama una vez desde `main()`. Si el almacenamiento falla la app
  /// sigue funcionando, solo que sin recordar nada.
  Future<void> cargar() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      favoritos.value = (_prefs!.getStringList(_kFavoritos) ?? const [])
          .toSet();
    } catch (_) {
      _prefs = null;
    }
  }

  DatosJugador get jugador => DatosJugador(
    nombre: _prefs?.getString(_kNombre) ?? '',
    email: _prefs?.getString(_kEmail) ?? '',
    telefono: _prefs?.getString(_kTelefono) ?? '',
  );

  Future<void> guardarJugador(DatosJugador d) async {
    final p = _prefs;
    if (p == null) return;
    await p.setString(_kNombre, d.nombre);
    await p.setString(_kEmail, d.email);
    await p.setString(_kTelefono, d.telefono);
  }

  /// La bienvenida se muestra una sola vez. Si el almacenamiento no esta
  /// disponible no se muestra: mejor eso que verla en cada apertura.
  bool get bienvenidaVista {
    final p = _prefs;
    if (p == null) return true;
    return p.getBool(_kBienvenida) ?? false;
  }

  Future<void> marcarBienvenidaVista() async =>
      _prefs?.setBool(_kBienvenida, true);

  bool esFavorita(String courtId) => favoritos.value.contains(courtId);

  Future<void> alternarFavorita(String courtId) async {
    final nuevo = {...favoritos.value};
    if (!nuevo.remove(courtId)) nuevo.add(courtId);
    favoritos.value = nuevo;
    await _prefs?.setStringList(_kFavoritos, nuevo.toList());
  }

  // ─── Alertas ───────────────────────────────────────────────────────────

  /// Identificador de este teléfono para el servidor (el jugador no tiene
  /// cuenta). Se crea una vez y no cambia mientras la app esté instalada.
  String get deviceId {
    final p = _prefs;
    final guardado = p?.getString(_kDeviceId);
    if (guardado != null) return guardado;
    final r = Random.secure();
    final nuevo = List.generate(
      32,
      (_) => r.nextInt(16).toRadixString(16),
    ).join();
    p?.setString(_kDeviceId, nuevo);
    return nuevo;
  }

  /// Recordatorios 24 y 2 horas antes del turno (encendidos por defecto).
  bool get recordatorios => _prefs?.getBool(_kRecordatorios) ?? true;

  /// "Hace rato no juegas": apagado hasta que la persona lo active.
  bool get promociones => _prefs?.getBool(_kPromociones) ?? false;

  Future<void> guardarAlertas({bool? recordatorios, bool? promociones}) async {
    final p = _prefs;
    if (p == null) return;
    if (recordatorios != null) await p.setBool(_kRecordatorios, recordatorios);
    if (promociones != null) await p.setBool(_kPromociones, promociones);
  }

  /// La pregunta de "¿te avisamos si hace rato no juegas?" sale una sola vez.
  bool get promoPreguntada {
    final p = _prefs;
    if (p == null) return true;
    return p.getBool(_kPromoPreguntada) ?? false;
  }

  Future<void> marcarPromoPreguntada() async =>
      _prefs?.setBool(_kPromoPreguntada, true);
}
