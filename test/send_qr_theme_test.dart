import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:qrelay/features/send/send_screen.dart';
import 'package:qrelay/features/updates/capability_store.dart';
import 'package:qrelay/ui/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<_QrThemeCase> themeCases = <_QrThemeCase>[
    _QrThemeCase(
      name: 'light',
      dark: false,
      canvas: Colors.white,
      module: Color(0xFF19201B),
    ),
    _QrThemeCase(
      name: 'dark',
      dark: true,
      canvas: Color(0xFF07110B),
      module: Color(0xFF61D394),
    ),
  ];

  for (final _QrThemeCase themeCase in themeCases) {
    for (final _PayloadCase payloadCase in _PayloadCase.values) {
      testWidgets(
        '${payloadCase.label} QR uses the ${themeCase.name} theme palette',
        (WidgetTester tester) async {
          await _pumpSendScreen(tester, themeCase, payloadCase);
          await _generatePayload(tester, payloadCase);

          final QrImageView qr = tester.widget<QrImageView>(
            find.byType(QrImageView),
          );
          expect(qr.backgroundColor, themeCase.canvas);
          expect(qr.eyeStyle.color, themeCase.module);
          expect(qr.dataModuleStyle.color, themeCase.module);
        },
      );
    }
  }
}

Future<void> _pumpSendScreen(
  WidgetTester tester,
  _QrThemeCase themeCase,
  _PayloadCase payloadCase,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 900);
  addTearDown(tester.view.reset);

  final XFile selectedFile = switch (payloadCase) {
    _PayloadCase.text => XFile.fromData(
      Uint8List(0),
      path: 'unused.txt',
      name: 'unused.txt',
    ),
    _PayloadCase.file => XFile.fromData(
      Uint8List.fromList(<int>[1, 2, 3, 4]),
      path: 'payload.bin',
      name: 'payload.bin',
      mimeType: 'application/octet-stream',
    ),
    _PayloadCase.capability => XFile.fromData(
      Uint8List.fromList(
        utf8.encode(
          '{"schema":"$capabilitySchema","id":"local.theme-test",'
          '"version":"1.0.0"}',
        ),
      ),
      path: 'theme-test.qrelay',
      name: 'theme-test.qrelay',
      mimeType: 'application/vnd.qrelay.capability+json',
    ),
  };

  await tester.pumpWidget(
    MaterialApp(
      theme: themeCase.dark ? QrxTheme.dark() : QrxTheme.light(),
      home: Scaffold(
        body: SendScreen(
          capabilityStore: CapabilityStore(),
          openLocalFile:
              ({
                List<XTypeGroup> acceptedTypeGroups = const <XTypeGroup>[],
              }) async => selectedFile,
        ),
      ),
    ),
  );
}

Future<void> _generatePayload(
  WidgetTester tester,
  _PayloadCase payloadCase,
) async {
  switch (payloadCase) {
    case _PayloadCase.text:
      await tester.enterText(find.byType(TextField), 'QRelay theme test');
      break;
    case _PayloadCase.file:
      await _selectFile(tester, '文件');
      break;
    case _PayloadCase.capability:
      await _selectFile(tester, '能力包');
      break;
  }

  await tester.tap(find.text('生成二维码'));
  await tester.pump();
  expect(find.byType(QrImageView), findsOneWidget);
}

Future<void> _selectFile(WidgetTester tester, String sourceLabel) async {
  await tester.tap(find.text(sourceLabel));
  await tester.pump();
  await tester.tap(find.text('选择文件'));
  await tester.pumpAndSettle();
}

enum _PayloadCase {
  text('text'),
  file('file'),
  capability('capability/update');

  const _PayloadCase(this.label);

  final String label;
}

class _QrThemeCase {
  const _QrThemeCase({
    required this.name,
    required this.dark,
    required this.canvas,
    required this.module,
  });

  final String name;
  final bool dark;
  final Color canvas;
  final Color module;
}
