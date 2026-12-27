import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/preferencias.dart';
import '../data/push.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../widgets/rtc_bottom_nav.dart' show kBottomNavEspacio;
import '../widgets/motion/rtc_pressable.dart';

/// Alertas del jugador: qué notificaciones quiere recibir en este teléfono.
///
/// Las confirmaciones y los cambios de una reserva llegan siempre (son parte
/// de la reserva). Los recordatorios se pueden apagar, y "hace rato no
/// juegas" es promocional: arranca apagado y solo se envía si la persona lo
/// activa aquí (guía 4.5.4 de Apple).
class AlertasScreen extends StatefulWidget {
  const AlertasScreen({super.key});

  @override
  State<AlertasScreen> createState() => _AlertasScreenState();
}

class _AlertasScreenState extends State<AlertasScreen>
    with WidgetsBindingObserver {
  final _prefs = Preferencias.instance;
  PermisoPush? _permiso;
  late bool _recordatorios = _prefs.recordatorios;
  late bool _promociones = _prefs.promociones;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _leerPermiso();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver de Ajustes del teléfono el permiso pudo cambiar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _leerPermiso();
  }

  Future<void> _leerPermiso() async {
    final p = await PushNotificaciones.instance.permiso();
    if (mounted) setState(() => _permiso = p);
  }

  Future<void> _activar() async {
    if (_permiso == PermisoPush.negado) {
      // Ya dijo que no: solo se puede cambiar en los Ajustes del teléfono.
      await Geolocator.openAppSettings();
      return;
    }
    await PushNotificaciones.instance.pedirPermiso();
    await _leerPermiso();
  }

  Future<void> _cambiar({bool? recordatorios, bool? promociones}) async {
    setState(() {
      _recordatorios = recordatorios ?? _recordatorios;
      _promociones = promociones ?? _promociones;
    });
    await _prefs.guardarAlertas(
      recordatorios: recordatorios,
      promociones: promociones,
    );
    // Activar un aviso sin permiso no serviría de nada: se pide de una.
    if ((recordatorios ?? promociones ?? false) &&
        _permiso == PermisoPush.sinPreguntar) {
      await _activar();
    }
    await PushNotificaciones.instance.sincronizarAlertas();
  }

  @override
  Widget build(BuildContext context) {
    final apagado = _permiso != null && _permiso != PermisoPush.concedido;
    return ListView(
      key: const Key('alertas'),
      padding: const EdgeInsets.fromLTRB(
        RtcSpace.s4,
        RtcSpace.s4,
        RtcSpace.s4,
        kBottomNavEspacio,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RtcSpace.s1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Alertas',
                style: RtcType.sm.copyWith(
                  color: Green.c700,
                  fontWeight: RtcType.semibold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Tus notificaciones',
                style: RtcType.xl2.copyWith(
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: Gray.c900,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: RtcSpace.s2),
              Text(
                'Elige qué te avisamos en este teléfono. No necesitas cuenta.',
                style: RtcType.sm.copyWith(color: Gray.c500),
              ),
            ],
          ),
        ),
        const SizedBox(height: RtcSpace.s6),
        if (_permiso == PermisoPush.noDisponible)
          const _Aviso(
            icono: LucideIcons.bellOff,
            titulo: 'Este teléfono no recibe notificaciones',
            texto:
                'Igual te llegan la confirmación y el recordatorio por correo.',
          )
        else if (apagado)
          _Aviso(
            icono: LucideIcons.bellOff,
            titulo: 'Las notificaciones están apagadas',
            texto: _permiso == PermisoPush.negado
                ? 'Actívalas en los Ajustes del teléfono para recibir tus recordatorios.'
                : 'Actívalas para que te recordemos tu partido.',
            boton: _permiso == PermisoPush.negado
                ? 'Abrir Ajustes'
                : 'Activar notificaciones',
            onTap: _activar,
          ),
        if (apagado || _permiso == PermisoPush.noDisponible)
          const SizedBox(height: RtcSpace.s4),
        _Grupo(
          children: [
            const _Fila(
              icono: LucideIcons.circleCheck,
              titulo: 'Confirmaciones y cambios',
              texto:
                  'Cuando se confirma tu pago o el club cambia o cancela tu turno. Siempre activas.',
            ),
            const Divider(height: 1),
            _Fila(
              key: const Key('alerta-recordatorios'),
              icono: LucideIcons.alarmClock,
              titulo: 'Recordatorios de mis reservas',
              texto: '24 horas y 2 horas antes de tu turno.',
              valor: _recordatorios,
              onChanged: (v) => _cambiar(recordatorios: v),
            ),
          ],
        ),
        const SizedBox(height: RtcSpace.s4),
        _Grupo(
          children: [
            _Fila(
              key: const Key('alerta-promociones'),
              icono: LucideIcons.volleyball,
              titulo: 'Avísame si hace rato no juego',
              texto:
                  'Te escribimos si llevas 3 semanas sin reservar. Máximo una vez cada 3 semanas y nunca de noche.',
              valor: _promociones,
              onChanged: (v) => _cambiar(promociones: v),
            ),
          ],
        ),
        const SizedBox(height: RtcSpace.s4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RtcSpace.s2),
          child: Text(
            'El correo con tu código y el QR te llega siempre, aunque apagues las notificaciones.',
            style: RtcType.xs.copyWith(color: Gray.c500, height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Superficie.tarjeta,
      borderRadius: BorderRadius.circular(RtcRadius.xl),
    ),
    child: Column(children: children),
  );
}

class _Fila extends StatelessWidget {
  const _Fila({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
    this.valor,
    this.onChanged,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  /// null = siempre activa (sin interruptor).
  final bool? valor;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final fila = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: RtcSpace.s4,
        vertical: RtcSpace.s4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Green.c50,
              borderRadius: BorderRadius.circular(RtcRadius.lg),
            ),
            child: Icon(icono, size: 20, color: Green.c600),
          ),
          const SizedBox(width: RtcSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: RtcType.base.copyWith(
                    fontWeight: RtcType.semibold,
                    color: Gray.c900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  texto,
                  style: RtcType.sm.copyWith(color: Gray.c500, height: 1.4),
                ),
              ],
            ),
          ),
          if (valor != null) ...[
            const SizedBox(width: RtcSpace.s2),
            Switch.adaptive(
              value: valor!,
              activeTrackColor: Green.c600,
              onChanged: onChanged,
            ),
          ],
        ],
      ),
    );
    if (valor == null) return fila;
    return RtcPressable(onTap: () => onChanged?.call(!valor!), child: fila);
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.icono,
    required this.titulo,
    required this.texto,
    this.boton,
    this.onTap,
  });

  final IconData icono;
  final String titulo;
  final String texto;
  final String? boton;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('alertas-permiso'),
    padding: const EdgeInsets.all(RtcSpace.s4),
    decoration: BoxDecoration(
      color: Orange.c50,
      borderRadius: BorderRadius.circular(RtcRadius.xl),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icono, size: 20, color: Orange.c700),
            const SizedBox(width: RtcSpace.s2),
            Expanded(
              child: Text(
                titulo,
                style: RtcType.base.copyWith(
                  fontWeight: RtcType.semibold,
                  color: Orange.c700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: RtcSpace.s2),
        Text(texto, style: RtcType.sm.copyWith(color: Gray.c700)),
        if (boton != null) ...[
          const SizedBox(height: RtcSpace.s3),
          FilledButton(
            key: const Key('alertas-activar'),
            onPressed: onTap,
            style: FilledButton.styleFrom(backgroundColor: Green.c600),
            child: Text(boton!),
          ),
        ],
      ],
    ),
  );
}

/// Después de la primera reserva pagada, una sola vez: ¿le avisamos si hace
/// rato no juega? Es promocional, así que solo se activa si dice que sí.
Future<void> preguntarAvisoVolver(BuildContext context) async {
  final prefs = Preferencias.instance;
  if (!PushNotificaciones.configurado || prefs.promoPreguntada) return;
  // Se marca antes de mostrarla: aunque cierren la app, no vuelve a salir.
  unawaited(prefs.marcarPromoPreguntada());
  final si = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      top: false,
      child: Container(
        key: const Key('pregunta-volver'),
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        decoration: BoxDecoration(
          color: Superficie.tarjeta,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Gray.c200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: RtcSpace.s5),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Green.c50,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(LucideIcons.volleyball, color: Green.c600, size: 28),
            ),
            const SizedBox(height: RtcSpace.s4),
            Text(
              '¿Te avisamos si hace rato no juegas?',
              textAlign: TextAlign.center,
              style: RtcType.lg.copyWith(
                fontWeight: FontWeight.w700,
                color: Gray.c900,
              ),
            ),
            const SizedBox(height: RtcSpace.s2),
            Text(
              'Si pasan 3 semanas sin reservar te mandamos una notificación. '
              'Máximo una vez cada 3 semanas. Lo cambias cuando quieras en Alertas.',
              textAlign: TextAlign.center,
              style: RtcType.sm.copyWith(color: Gray.c500, height: 1.45),
            ),
            const SizedBox(height: RtcSpace.s5),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('volver-si'),
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(backgroundColor: Green.c600),
                child: const Text('Sí, avísame'),
              ),
            ),
            TextButton(
              key: const Key('volver-no'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Ahora no',
                style: RtcType.sm.copyWith(color: Gray.c500),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (si != true) return;
  await prefs.guardarAlertas(promociones: true);
  await PushNotificaciones.instance.sincronizarAlertas();
}
