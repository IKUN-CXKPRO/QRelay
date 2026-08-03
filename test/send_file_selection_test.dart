import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrelay/features/send/send_screen.dart';
import 'package:qrelay/features/updates/capability_store.dart';
import 'package:qrelay/ui/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeFileSelector fileSelector;

  setUp(() {
    fileSelector = _FakeFileSelector();
  });

  testWidgets('shows selection and read progress before bytes are ready', (
    WidgetTester tester,
  ) async {
    final Completer<XFile?> selection = Completer<XFile?>();
    final Completer<Uint8List> bytes = Completer<Uint8List>();
    fileSelector.enqueue(selection.future);

    await _pumpSendScreen(tester, fileSelector);
    await _selectSource(tester, '文件');
    await tester.tap(find.text('选择文件'));
    await tester.pump();

    expect(find.text('等待系统文件选择器'), findsOneWidget);

    selection.complete(
      _ControlledXFile(
        name: 'payload.bin',
        lengthResult: Future<int>.value(4),
        bytesResult: bytes.future,
      ),
    );
    await tester.pump();

    expect(find.text('payload.bin'), findsOneWidget);
    expect(find.text('正在读取文件'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '重新选择'))
          .onPressed,
      isNull,
    );

    bytes.complete(Uint8List.fromList(<int>[1, 2, 3, 4]));
    await tester.pump();

    expect(find.text('4 B'), findsOneWidget);
    expect(find.text('正在读取文件'), findsNothing);
    expect(fileSelector.lastAcceptedTypeGroups, isEmpty);
  });

  testWidgets('canceling a new selection keeps the previous file', (
    WidgetTester tester,
  ) async {
    final Completer<XFile?> replacement = Completer<XFile?>();
    fileSelector
      ..enqueue(
        Future<XFile?>.value(
          XFile.fromData(
            Uint8List.fromList(<int>[7, 8]),
            path: 'first.bin',
            name: 'first.bin',
          ),
        ),
      )
      ..enqueue(replacement.future);

    await _pumpSendScreen(tester, fileSelector);
    await _selectSource(tester, '文件');
    await tester.tap(find.text('选择文件'));
    await tester.pumpAndSettle();
    expect(find.text('first.bin'), findsOneWidget);

    await tester.tap(find.text('重新选择'));
    await tester.pump();

    expect(find.text('first.bin'), findsOneWidget);
    expect(find.text('2 B'), findsOneWidget);
    expect(find.text('等待系统文件选择器'), findsOneWidget);

    replacement.complete(null);
    await tester.pumpAndSettle();

    expect(find.text('first.bin'), findsOneWidget);
    expect(find.text('2 B'), findsOneWidget);
    expect(find.text('等待系统文件选择器'), findsNothing);
  });

  testWidgets('read failures remain visible beside the selected file', (
    WidgetTester tester,
  ) async {
    final Completer<Uint8List> bytes = Completer<Uint8List>();
    fileSelector.enqueue(
      Future<XFile?>.value(
        _ControlledXFile(
          name: 'blocked.bin',
          lengthResult: Future<int>.value(3),
          bytesResult: bytes.future,
        ),
      ),
    );

    await _pumpSendScreen(tester, fileSelector);
    await _selectSource(tester, '文件');
    await tester.tap(find.text('选择文件'));
    await tester.pump();
    bytes.completeError(StateError('permission denied'));
    await tester.pump();

    expect(find.text('blocked.bin'), findsOneWidget);
    expect(find.textContaining('无法读取“blocked.bin”'), findsOneWidget);
    expect(find.textContaining('permission denied'), findsOneWidget);
  });

  testWidgets('file selector failures are shown instead of escaping async', (
    WidgetTester tester,
  ) async {
    final Completer<XFile?> selection = Completer<XFile?>();
    fileSelector.enqueue(selection.future);

    await _pumpSendScreen(tester, fileSelector);
    await _selectSource(tester, '文件');
    await tester.tap(find.text('选择文件'));
    await tester.pump();
    selection.completeError(StateError('dialog unavailable'));
    await tester.pump();

    expect(find.textContaining('无法打开文件选择器'), findsOneWidget);
    expect(find.textContaining('dialog unavailable'), findsOneWidget);
    expect(find.text('等待系统文件选择器'), findsNothing);
  });

  testWidgets('capability selection applies portable JSON filters', (
    WidgetTester tester,
  ) async {
    fileSelector.enqueue(
      Future<XFile?>.value(
        XFile.fromData(
          Uint8List.fromList(<int>[123, 125]),
          path: 'tools.qrelay',
          name: 'tools.qrelay',
          mimeType: 'application/vnd.qrelay.capability+json',
        ),
      ),
    );

    await _pumpSendScreen(tester, fileSelector);
    await _selectSource(tester, '能力包');
    await tester.tap(find.text('选择文件'));
    await tester.pumpAndSettle();

    expect(find.text('tools.qrelay'), findsOneWidget);
    final XTypeGroup group = fileSelector.lastAcceptedTypeGroups.single;
    expect(group.extensions, containsAll(<String>['json', 'qrelay']));
    expect(group.mimeTypes, contains('application/vnd.qrelay.capability+json'));
    expect(group.uniformTypeIdentifiers, contains('public.json'));
  });
}

Future<void> _pumpSendScreen(
  WidgetTester tester,
  _FakeFileSelector fileSelector,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: QrxTheme.light(),
      home: Scaffold(
        body: SendScreen(
          capabilityStore: CapabilityStore(),
          openLocalFile: fileSelector.openFile,
        ),
      ),
    ),
  );
}

Future<void> _selectSource(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
}

class _FakeFileSelector {
  final Queue<Future<XFile?>> _responses = Queue<Future<XFile?>>();
  List<XTypeGroup> lastAcceptedTypeGroups = const <XTypeGroup>[];

  void enqueue(Future<XFile?> response) => _responses.add(response);

  Future<XFile?> openFile({
    List<XTypeGroup> acceptedTypeGroups = const <XTypeGroup>[],
  }) {
    lastAcceptedTypeGroups = acceptedTypeGroups;
    return _responses.removeFirst();
  }
}

class _ControlledXFile extends XFile {
  _ControlledXFile({
    required String name,
    required this.lengthResult,
    required this.bytesResult,
  }) : super.fromData(Uint8List(0), path: name, name: name);

  final Future<int> lengthResult;
  final Future<Uint8List> bytesResult;

  @override
  Future<int> length() => lengthResult;

  @override
  Future<Uint8List> readAsBytes() => bytesResult;
}
