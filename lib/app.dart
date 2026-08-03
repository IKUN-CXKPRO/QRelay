import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/home/home_screen.dart';
import 'features/updates/capability_store.dart';
import 'ui/ui.dart';

class QRelayApp extends StatefulWidget {
  const QRelayApp({
    required this.capabilityStore,
    this.themeController,
    super.key,
  });

  final CapabilityStore capabilityStore;
  final QrxThemeController? themeController;

  @override
  State<QRelayApp> createState() => _QRelayAppState();
}

class _QRelayAppState extends State<QRelayApp> {
  late QrxThemeController _themeController;
  late bool _ownsThemeController;

  @override
  void initState() {
    super.initState();
    _attachThemeController(widget.themeController);
  }

  @override
  void didUpdateWidget(covariant QRelayApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.themeController, widget.themeController)) {
      if (_ownsThemeController) {
        _themeController.dispose();
      }
      _attachThemeController(widget.themeController);
    }
  }

  void _attachThemeController(QrxThemeController? controller) {
    _ownsThemeController = controller == null;
    _themeController = controller ?? QrxThemeController();
    unawaited(_themeController.load());
  }

  @override
  void dispose() {
    if (_ownsThemeController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return QrxThemeControllerScope(
      controller: _themeController,
      child: Builder(
        builder: (context) {
          return MaterialApp(
            title: 'QRelay',
            debugShowCheckedModeBanner: false,
            theme: QrxTheme.light(),
            darkTheme: QrxTheme.dark(),
            themeMode: context.qrxThemeController.themeMode,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en')],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: HomeScreen(capabilityStore: widget.capabilityStore),
          );
        },
      ),
    );
  }
}
