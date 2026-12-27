import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reservatucancha/data/preferencias.dart';
import 'package:reservatucancha/screens/alertas_screen.dart';
import 'package:reservatucancha/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simula el canal nativo del iPhone (ios/Runner/AppDelegate.swift).
void canalIphone(WidgetTester tester, {required String permiso}) {
  var estado = permiso;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('reservatucancha/push'),
    (llamada) async => switch (llamada.method) {
      'permiso' => estado,
      'registrar' => (estado = 'concedido') == 'concedido' ? 'ab' * 32 : null,
      _ => null,
    },
  );
}

Future<void> abrir(WidgetTester tester, Widget hijo) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: RtcTheme.light,
      home: Scaffold(body: SafeArea(child: hijo)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Preferencias.instance.cargar();
  });

  testWidgets(
    'sin permiso ofrece activarlo y los recordatorios arrancan encendidos',
    (tester) async {
      canalIphone(tester, permiso: 'sinPreguntar');
      await abrir(tester, const AlertasScreen());

      expect(find.text('Las notificaciones están apagadas'), findsOneWidget);
      expect(Preferencias.instance.recordatorios, isTrue);
      expect(Preferencias.instance.promociones, isFalse);

      await tester.tap(find.byKey(const Key('alertas-activar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('alertas-permiso')), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('"hace rato no juego" solo se activa si la persona lo enciende', (
    tester,
  ) async {
    canalIphone(tester, permiso: 'concedido');
    await abrir(tester, const AlertasScreen());

    await tester.tap(find.byKey(const Key('alerta-promociones')));
    await tester.pumpAndSettle();
    expect(Preferencias.instance.promociones, isTrue);

    await tester.tap(find.byKey(const Key('alerta-recordatorios')));
    await tester.pumpAndSettle();
    expect(Preferencias.instance.recordatorios, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('la pregunta después de reservar sale una sola vez', (
    tester,
  ) async {
    canalIphone(tester, permiso: 'concedido');
    await abrir(
      tester,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () => preguntarAvisoVolver(ctx),
          child: const Text('preguntar'),
        ),
      ),
    );
    await tester.tap(find.text('preguntar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('volver-si')));
    await tester.pumpAndSettle();
    expect(Preferencias.instance.promociones, isTrue);

    await tester.tap(find.text('preguntar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pregunta-volver')), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  test('el identificador del teléfono no cambia', () {
    final id = Preferencias.instance.deviceId;
    expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(Preferencias.instance.deviceId, id);
  });
}
