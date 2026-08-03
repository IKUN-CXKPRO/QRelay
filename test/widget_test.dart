import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrelay/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('theme choice is stored locally', () async {
    final QrxThemeController controller = QrxThemeController();
    addTearDown(controller.dispose);

    await controller.load();
    expect(controller.themeMode, ThemeMode.system);

    await controller.setThemeMode(ThemeMode.dark);
    final SharedPreferences preferences = await SharedPreferences.getInstance();

    expect(controller.themeMode, ThemeMode.dark);
    expect(
      preferences.getString(QrxThemeController.storageKey),
      ThemeMode.dark.name,
    );
  });

  testWidgets('dark theme uses a high-contrast green QR palette', (
    WidgetTester tester,
  ) async {
    late QrxPalette activePalette;
    await tester.pumpWidget(
      MaterialApp(
        theme: QrxTheme.dark(),
        home: Builder(
          builder: (BuildContext context) {
            activePalette = context.qrxPalette;
            return const Scaffold(
              body: QrxCapabilityRiskNotice(trust: QrxCapabilityTrust.unsigned),
            );
          },
        ),
      ),
    );

    expect(activePalette.brightness, Brightness.dark);
    expect(activePalette.qrCanvas, isNot(Colors.white));
    expect(activePalette.qrModule, activePalette.success);
    expect(
      activePalette.qrModule.computeLuminance(),
      greaterThan(activePalette.qrCanvas.computeLuminance()),
    );
    final Text title = tester.widget<Text>(find.text('来源未经官方验证'));
    expect(title.style?.color, activePalette.danger);
  });

  testWidgets('offline warning remains visible for an unsigned pack', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QrxTheme.light(),
        home: const Scaffold(
          body: QrxCapabilityRiskNotice(trust: QrxCapabilityTrust.unsigned),
        ),
      ),
    );

    expect(find.text('来源未经官方验证'), findsOneWidget);
    expect(find.textContaining('可能包含恶意代码'), findsOneWidget);
  });

  testWidgets('install requires explicit acknowledgement for unsigned packs', (
    WidgetTester tester,
  ) async {
    var installed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: QrxTheme.light(),
        home: QrxCapabilityInstallDialog(
          packName: 'Local tools',
          version: '1.0.0',
          trust: QrxCapabilityTrust.unsigned,
          onInstall: () => installed = true,
          onCancel: () {},
        ),
      ),
    );

    FilledButton installButton() =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, '安装'));

    expect(installButton().onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(installButton().onPressed, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, '安装'));
    expect(installed, isTrue);
  });
}
