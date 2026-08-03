import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owns the app theme preference and persists it across launches.
class QrxThemeController extends ChangeNotifier {
  QrxThemeController({ThemeMode initialMode = ThemeMode.system})
    : _themeMode = initialMode;

  static const String storageKey = 'qrelay.themeMode.v1';

  ThemeMode _themeMode;
  Future<void>? _loadFuture;
  int _revision = 0;
  bool _isLoaded = false;
  bool _isDisposed = false;

  ThemeMode get themeMode => _themeMode;

  bool get isLoaded => _isLoaded;

  /// Loads the saved preference once. Invalid values fall back to system mode.
  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    final int revisionAtStart = _revision;
    String? storedValue;
    ThemeMode? storedMode;

    try {
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      storedValue = preferences.getString(storageKey);
      storedMode = _modeFromName(storedValue);
    } on Object {
      // Local preference failures should not prevent the app from starting.
    }

    if (_isDisposed) return;

    if (_revision == revisionAtStart && storedValue != null) {
      _themeMode = storedMode ?? ThemeMode.system;
    }
    _isLoaded = true;
    notifyListeners();
  }

  /// Applies [themeMode] immediately and then persists the preference.
  Future<void> setThemeMode(ThemeMode themeMode) async {
    final int revision = ++_revision;
    if (_themeMode != themeMode) {
      _themeMode = themeMode;
      notifyListeners();
    }

    final SharedPreferences preferences = await SharedPreferences.getInstance();
    if (_isDisposed || revision != _revision) return;
    await preferences.setString(storageKey, themeMode.name);
  }

  static ThemeMode? _modeFromName(String? value) {
    if (value == null) return null;
    for (final ThemeMode mode in ThemeMode.values) {
      if (mode.name == value) return mode;
    }
    return null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// Makes the active [QrxThemeController] available to application screens.
class QrxThemeControllerScope extends InheritedNotifier<QrxThemeController> {
  const QrxThemeControllerScope({
    required QrxThemeController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static QrxThemeController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<QrxThemeControllerScope>()
        ?.notifier;
  }

  static QrxThemeController of(BuildContext context) {
    final QrxThemeController? controller = maybeOf(context);
    if (controller == null) {
      throw FlutterError('No QrxThemeControllerScope found in context.');
    }
    return controller;
  }
}

extension QrxThemeControllerBuildContext on BuildContext {
  QrxThemeController get qrxThemeController => QrxThemeControllerScope.of(this);
}
