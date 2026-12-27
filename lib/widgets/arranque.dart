import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/typography.dart';

/// Animación de entrada al abrir la app (unos 2,6 s, se salta con un toque).
///
/// Un balón de fútbol rueda y lo patean; en el aire se vuelve pelota de tenis,
/// que pica en una línea de cancha y sube convertida en balón de vóley. El
/// trazo verde que dejan las tres se enrolla alrededor del logo, y aparece el
/// nombre. Todo se dibuja con CustomPainter (sin imágenes que se pixelen),
/// salvo el logo.
///
/// Con "Reducir movimiento" del teléfono solo aparece el logo.
class Arranque extends StatefulWidget {
  const Arranque({super.key, this.alTerminar});

  final VoidCallback? alTerminar;

  /// Fondo: verde cancha oscuro. El splash nativo usa el mismo color para que
  /// no haya un salto entre los dos.
  static const fondo = Color(0xFF023926);

  @override
  State<Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<Arranque> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  late final AnimationController _salida = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted) return;
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (quieto) {
      _c.value = 1;
      Future.delayed(const Duration(milliseconds: 900), _cerrar);
    } else {
      _c.forward().whenComplete(
        () => Future.delayed(const Duration(milliseconds: 350), _cerrar),
      );
    }
  }

  Future<void> _cerrar() async {
    if (!mounted || _salida.isAnimating || !_visible) return;
    await _salida.forward();
    if (!mounted) return;
    setState(() => _visible = false);
    widget.alTerminar?.call();
  }

  @override
  void dispose() {
    _c.dispose();
    _salida.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return GestureDetector(
      key: const Key('arranque'),
      behavior: HitTestBehavior.opaque,
      onTap: _cerrar,
      child: FadeTransition(
        opacity: ReverseAnimation(_salida),
        child: ColoredBox(
          color: Arranque.fondo,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => LayoutBuilder(
              builder: (context, caja) =>
                  _Escena(t: _c.value, tam: caja.biggest),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tramo [a, b] de la línea de tiempo normalizado a 0..1, con curva.
double _tramo(double t, double a, double b, [Curve curva = Curves.linear]) =>
    curva.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

class _Escena extends StatelessWidget {
  const _Escena({required this.t, required this.tam});

  final double t;
  final Size tam;

  @override
  Widget build(BuildContext context) {
    final centro = Offset(tam.width / 2, tam.height * 0.42);
    final logo = _tramo(t, 0.66, 0.86, Curves.easeOutBack);
    final logoOpacidad = _tramo(t, 0.66, 0.78);
    final nombre = _tramo(t, 0.80, 0.98, Curves.easeOutCubic);
    final ladoLogo = math.min(tam.width * 0.42, 190.0);

    return Stack(
      children: [
        // Luz suave detrás del centro.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, centro.dy / tam.height * 2 - 1),
                radius: 0.9,
                colors: const [Color(0xFF0A5A3B), Arranque.fondo],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(painter: _Trayectoria(t, centro, ladoLogo)),
        ),
        // El logo aparece donde termina el balón de vóley.
        Positioned(
          left: centro.dx - ladoLogo / 2,
          top: centro.dy - ladoLogo / 2,
          width: ladoLogo,
          height: ladoLogo,
          child: Opacity(
            opacity: logoOpacidad,
            child: Transform.scale(
              scale: 0.55 + 0.45 * logo,
              child: Image.asset(
                'assets/images/logo.png',
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
        // El nombre, debajo.
        Positioned(
          left: 24,
          right: 24,
          top: centro.dy + ladoLogo / 2 + 18,
          child: Opacity(
            opacity: nombre,
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - nombre)),
              child: Column(
                children: [
                  Text.rich(
                    TextSpan(
                      children: const [
                        TextSpan(text: 'Reserva'),
                        TextSpan(
                          text: 'TuCancha',
                          style: TextStyle(color: Color(0xFF84CC16)),
                        ),
                      ],
                      style: RtcType.xl2.copyWith(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tu cancha, a un toque',
                    textAlign: TextAlign.center,
                    style: RtcType.sm.copyWith(
                      color: Colors.white.withValues(alpha: 0.62),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// El recorrido de las pelotas, el trazo que dejan y los anillos del final.
class _Trayectoria extends CustomPainter {
  _Trayectoria(this.t, this.centro, this.ladoLogo);

  final double t;
  final Offset centro;
  final double ladoLogo;

  static const _verde = Color(0xFF22C55E);
  static const _lima = Color(0xFF84CC16);

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.min(s.width * 0.085, 36.0);
    final suelo = s.height * 0.66;

    // Puntos clave del recorrido.
    final inicio = Offset(-r * 2, suelo - r);
    final patada = Offset(s.width * 0.26, suelo - r);
    final cima = Offset(s.width * 0.52, s.height * 0.24);
    final pique = Offset(s.width * 0.76, suelo - r * 0.55);
    final fin = centro;

    final camino = Path()
      ..moveTo(inicio.dx, inicio.dy)
      ..lineTo(patada.dx, patada.dy)
      ..quadraticBezierTo(
        cima.dx,
        cima.dy - s.height * 0.10,
        pique.dx,
        pique.dy,
      )
      ..quadraticBezierTo(s.width * 0.86, s.height * 0.30, fin.dx, fin.dy);
    final medida = camino.computeMetrics().first;
    final largo = medida.length;

    // Marcas de tiempo (fracción del recorrido total en cada fase).
    final fPatada = (patada.dx - inicio.dx) / largo;
    final recorrido = t < 0.20
        ? _tramo(t, 0.0, 0.20, Curves.easeOut) * fPatada
        : fPatada +
              _tramo(t, 0.20, 0.64, Curves.easeInOutCubic) * (1 - fPatada);
    final pos = medida.getTangentForOffset(recorrido * largo)!.position;

    // Línea de cancha donde pica la pelota de tenis.
    final linea = _tramo(t, 0.36, 0.46, Curves.easeOutCubic);
    final lineaSale = _tramo(t, 0.62, 0.74);
    if (linea > 0 && lineaSale < 1) {
      final ancho = s.width * 0.34 * linea;
      canvas.drawLine(
        Offset(pique.dx - ancho / 2, suelo),
        Offset(pique.dx + ancho / 2, suelo),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55 * (1 - lineaSale))
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Destello al patear y al picar: un anillo que se abre y se apaga.
    void destello(Offset en, double a, double b) {
      final k = _tramo(t, a, b, Curves.easeOutCubic);
      if (k <= 0 || k >= 1) return;
      canvas.drawCircle(
        en,
        r * (0.9 + 1.6 * k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - k)
          ..color = _lima.withValues(alpha: 0.8 * (1 - k)),
      );
    }

    destello(patada, 0.19, 0.32);
    destello(Offset(pique.dx, suelo - r * 0.55), 0.40, 0.52);

    // El trazo que va dejando la pelota, con la cola desvaneciéndose.
    final trazoSale = _tramo(t, 0.64, 0.80);
    if (recorrido > 0 && trazoSale < 1) {
      final desde = math.max(0.0, recorrido - 0.55) * largo;
      final tramo = medida.extractPath(desde, recorrido * largo);
      final a = medida.getTangentForOffset(desde)!.position;
      canvas.drawPath(
        tramo,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(a, pos, [
            _lima.withValues(alpha: 0),
            _verde.withValues(alpha: 0.95 * (1 - trazoSale)),
          ]),
      );
    }

    // Los anillos que se enrollan alrededor del logo (el lazo verde del logo).
    final anillo = _tramo(t, 0.58, 0.88, Curves.easeInOutCubic);
    if (anillo > 0) {
      final radio = ladoLogo * 0.62;
      final pinta = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (final (i, color) in [(0, _lima), (1, _verde)]) {
        final rr = radio + i * 10;
        final inicioAng = -math.pi / 2 + i * 0.9 + anillo * math.pi * 0.6;
        final barrido = math.pi * 1.55 * anillo;
        canvas.drawArc(
          Rect.fromCircle(center: centro, radius: rr),
          inicioAng,
          barrido,
          false,
          pinta
            ..strokeWidth = i == 0 ? 5 : 3
            ..color = color.withValues(alpha: 0.9 - i * 0.35),
        );
      }
    }

    // La pelota: fútbol → tenis (en el aire) → vóley (subiendo al centro).
    final achica = 1 - _tramo(t, 0.62, 0.74, Curves.easeInCubic);
    if (achica <= 0) return;
    final aTenis = _tramo(t, 0.28, 0.34);
    final aVoley = _tramo(t, 0.50, 0.56);
    // Al picar se aplasta un instante.
    final golpe = math.max(0.0, 1 - ((t - 0.41).abs() / 0.025));
    final giro = recorrido * 18;
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(achica * (1 + 0.12 * golpe), achica * (1 - 0.18 * golpe));
    // Sombra suave.
    canvas.drawCircle(
      Offset(0, r * 0.15),
      r * 1.02,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.rotate(giro);
    if (aTenis < 1) _futbol(canvas, r, 1 - aTenis);
    if (aTenis > 0 && aVoley < 1) _tenis(canvas, r, aTenis * (1 - aVoley));
    if (aVoley > 0) _voley(canvas, r, aVoley);
    canvas.restore();
  }

  void _futbol(Canvas c, double r, double op) {
    final ball = Rect.fromCircle(center: Offset.zero, radius: r);
    c.saveLayer(
      ball.inflate(2),
      Paint()..color = Colors.white.withValues(alpha: op),
    );
    c.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = ui.Gradient.radial(Offset(-r * 0.35, -r * 0.35), r * 1.6, [
          Colors.white,
          const Color(0xFFD9DEE6),
        ]),
    );
    c.clipPath(Path()..addOval(ball));
    final negro = Paint()..color = const Color(0xFF111827);
    Path pentagono(Offset o, double rad, double rot) {
      final p = Path();
      for (var i = 0; i < 5; i++) {
        final a = rot + i * 2 * math.pi / 5 - math.pi / 2;
        final q = o + Offset(math.cos(a), math.sin(a)) * rad;
        i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      return p..close();
    }

    c.drawPath(pentagono(Offset.zero, r * 0.36, 0), negro);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5 - math.pi / 2;
      final o = Offset(math.cos(a), math.sin(a)) * r * 0.98;
      c.drawPath(pentagono(o, r * 0.34, a + math.pi * 1.5), negro);
      c.drawLine(
        Offset(math.cos(a), math.sin(a)) * r * 0.36,
        Offset(math.cos(a), math.sin(a)) * r * 0.66,
        Paint()
          ..color = const Color(0xFF111827)
          ..strokeWidth = r * 0.05,
      );
    }
    c.restore();
  }

  void _tenis(Canvas c, double r, double op) {
    final ball = Rect.fromCircle(center: Offset.zero, radius: r * 0.82);
    c.saveLayer(
      ball.inflate(2),
      Paint()..color = Colors.white.withValues(alpha: op),
    );
    c.drawCircle(
      Offset.zero,
      r * 0.82,
      Paint()
        ..shader = ui.Gradient.radial(Offset(-r * 0.3, -r * 0.3), r * 1.3, [
          const Color(0xFFE4FF5A),
          const Color(0xFF9BCB16),
        ]),
    );
    c.clipPath(Path()..addOval(ball));
    final costura = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.09
      ..color = Colors.white.withValues(alpha: 0.92);
    c.drawArc(
      Rect.fromCircle(center: Offset(-r * 1.05, 0), radius: r * 0.75),
      -math.pi / 2.6,
      math.pi / 1.3,
      false,
      costura,
    );
    c.drawArc(
      Rect.fromCircle(center: Offset(r * 1.05, 0), radius: r * 0.75),
      math.pi - math.pi / 2.6,
      math.pi / 1.3,
      false,
      costura,
    );
    c.restore();
  }

  void _voley(Canvas c, double r, double op) {
    final ball = Rect.fromCircle(center: Offset.zero, radius: r);
    c.saveLayer(
      ball.inflate(2),
      Paint()..color = Colors.white.withValues(alpha: op),
    );
    c.drawCircle(Offset.zero, r, Paint()..color = Colors.white);
    c.clipPath(Path()..addOval(ball));
    const azul = Color(0xFF1D5FD6);
    const amarillo = Color(0xFFF5B700);
    // Tres paneles curvos que salen del centro, alternando colores.
    for (var i = 0; i < 3; i++) {
      c.save();
      c.rotate(i * 2 * math.pi / 3);
      final panel = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(r * 0.55, -r * 0.15, r * 1.1, -r * 0.65)
        ..lineTo(r * 1.1, -r * 0.2)
        ..quadraticBezierTo(r * 0.55, r * 0.22, 0, 0)
        ..close();
      c.drawPath(panel, Paint()..color = i == 1 ? amarillo : azul);
      c.restore();
    }
    c.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = ui.Gradient.radial(Offset(-r * 0.35, -r * 0.35), r * 1.6, [
          Colors.white.withValues(alpha: 0),
          Colors.black.withValues(alpha: 0.18),
        ]),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_Trayectoria old) => old.t != t;
}
