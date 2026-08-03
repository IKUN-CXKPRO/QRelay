import 'package:flutter/material.dart';

export 'theme_controller.dart';

/// Backward-compatible light color constants.
///
/// New UI should read semantic colors from `context.qrxPalette` so it follows
/// the active brightness.
abstract final class QrxColors {
  static const canvas = Color(0xFFF6F8F6);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF0F3F0);
  static const ink = Color(0xFF19201B);
  static const inkMuted = Color(0xFF626B64);
  static const border = Color(0xFFD8DED9);
  static const borderStrong = Color(0xFFB8C2BA);

  static const success = Color(0xFF147A4B);
  static const successSoft = Color(0xFFE5F3EA);
  static const signal = Color(0xFFE6604D);
  static const signalSoft = Color(0xFFFFE9E5);
  static const warning = Color(0xFF9A6412);
  static const warningSoft = Color(0xFFFFF1D7);
  static const danger = Color(0xFFB4232F);
  static const dangerSoft = Color(0xFFFFE8EA);
}

/// Semantic application colors that animate with the active Material theme.
@immutable
class QrxPalette extends ThemeExtension<QrxPalette> {
  const QrxPalette({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.qrCanvas,
    required this.qrModule,
    required this.ink,
    required this.inkMuted,
    required this.border,
    required this.borderStrong,
    required this.success,
    required this.successSoft,
    required this.signal,
    required this.signalSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
  });

  static const QrxPalette light = QrxPalette(
    brightness: Brightness.light,
    canvas: QrxColors.canvas,
    surface: QrxColors.surface,
    surfaceMuted: QrxColors.surfaceMuted,
    qrCanvas: Colors.white,
    qrModule: QrxColors.ink,
    ink: QrxColors.ink,
    inkMuted: QrxColors.inkMuted,
    border: QrxColors.border,
    borderStrong: QrxColors.borderStrong,
    success: QrxColors.success,
    successSoft: QrxColors.successSoft,
    signal: QrxColors.signal,
    signalSoft: QrxColors.signalSoft,
    warning: QrxColors.warning,
    warningSoft: QrxColors.warningSoft,
    danger: QrxColors.danger,
    dangerSoft: QrxColors.dangerSoft,
  );

  static const QrxPalette dark = QrxPalette(
    brightness: Brightness.dark,
    canvas: Color(0xFF111512),
    surface: Color(0xFF191F1B),
    surfaceMuted: Color(0xFF242B26),
    qrCanvas: Color(0xFF07110B),
    qrModule: Color(0xFF61D394),
    ink: Color(0xFFE8EEE9),
    inkMuted: Color(0xFFAAB5AC),
    border: Color(0xFF344039),
    borderStrong: Color(0xFF526158),
    success: Color(0xFF61D394),
    successSoft: Color(0xFF183A28),
    signal: Color(0xFFFF8C79),
    signalSoft: Color(0xFF49241F),
    warning: Color(0xFFF2BC66),
    warningSoft: Color(0xFF432F13),
    danger: Color(0xFFFF7C86),
    dangerSoft: Color(0xFF4B2026),
  );

  final Brightness brightness;
  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color qrCanvas;
  final Color qrModule;
  final Color ink;
  final Color inkMuted;
  final Color border;
  final Color borderStrong;
  final Color success;
  final Color successSoft;
  final Color signal;
  final Color signalSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;

  static QrxPalette forBrightness(Brightness brightness) {
    return brightness == Brightness.dark ? dark : light;
  }

  @override
  QrxPalette copyWith({
    Brightness? brightness,
    Color? canvas,
    Color? surface,
    Color? surfaceMuted,
    Color? qrCanvas,
    Color? qrModule,
    Color? ink,
    Color? inkMuted,
    Color? border,
    Color? borderStrong,
    Color? success,
    Color? successSoft,
    Color? signal,
    Color? signalSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
  }) {
    return QrxPalette(
      brightness: brightness ?? this.brightness,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      qrCanvas: qrCanvas ?? this.qrCanvas,
      qrModule: qrModule ?? this.qrModule,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      signal: signal ?? this.signal,
      signalSoft: signalSoft ?? this.signalSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
    );
  }

  @override
  QrxPalette lerp(covariant QrxPalette? other, double t) {
    if (other == null) return this;
    return QrxPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      qrCanvas: t < 0.5 ? qrCanvas : other.qrCanvas,
      qrModule: t < 0.5 ? qrModule : other.qrModule,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      signal: Color.lerp(signal, other.signal, t)!,
      signalSoft: Color.lerp(signalSoft, other.signalSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
    );
  }
}

extension QrxPaletteBuildContext on BuildContext {
  QrxPalette get qrxPalette {
    final ThemeData theme = Theme.of(this);
    return theme.extension<QrxPalette>() ??
        QrxPalette.forBrightness(theme.brightness);
  }
}

abstract final class QrxSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 40;
}

abstract final class QrxRadii {
  static const BorderRadius small = BorderRadius.all(Radius.circular(6));
  static const BorderRadius medium = BorderRadius.all(Radius.circular(8));
  static const BorderRadius large = BorderRadius.all(Radius.circular(8));
  static const BorderRadius control = BorderRadius.all(Radius.circular(10));
  static const BorderRadius dialog = BorderRadius.all(Radius.circular(12));
}

abstract final class QrxTheme {
  static ThemeData light({String fontFamily = 'QRelaySans'}) {
    return _build(palette: QrxPalette.light, fontFamily: fontFamily);
  }

  static ThemeData dark({String fontFamily = 'QRelaySans'}) {
    return _build(palette: QrxPalette.dark, fontFamily: fontFamily);
  }

  static ThemeData _build({
    required QrxPalette palette,
    required String fontFamily,
  }) {
    final bool isDark = palette.brightness == Brightness.dark;
    final ColorScheme colorScheme =
        ColorScheme.fromSeed(
          seedColor: palette.success,
          brightness: palette.brightness,
        ).copyWith(
          primary: palette.success,
          onPrimary: isDark ? const Color(0xFF052E1A) : Colors.white,
          primaryContainer: palette.successSoft,
          onPrimaryContainer: isDark
              ? const Color(0xFFB8F2D0)
              : const Color(0xFF0B4A2C),
          secondary: palette.signal,
          onSecondary: isDark ? const Color(0xFF3B0C05) : Colors.white,
          secondaryContainer: palette.signalSoft,
          onSecondaryContainer: isDark
              ? const Color(0xFFFFDAD3)
              : const Color(0xFF78291E),
          error: palette.danger,
          onError: isDark ? const Color(0xFF460008) : Colors.white,
          errorContainer: palette.dangerSoft,
          onErrorContainer: isDark
              ? const Color(0xFFFFDADD)
              : const Color(0xFF74121B),
          surface: palette.surface,
          onSurface: palette.ink,
          onSurfaceVariant: palette.inkMuted,
          outline: palette.borderStrong,
          outlineVariant: palette.border,
          shadow: isDark ? const Color(0x73000000) : const Color(0x1A19201B),
          scrim: const Color(0x99000000),
          surfaceTint: Colors.transparent,
        );

    final TextTheme baseTextTheme = ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
    ).textTheme;
    final TextTheme textTheme = baseTextTheme
        .copyWith(
          displaySmall: baseTextTheme.displaySmall?.copyWith(
            fontSize: 28,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
          headlineSmall: baseTextTheme.headlineSmall?.copyWith(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            fontSize: 18,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            fontSize: 15,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: baseTextTheme.bodyLarge?.copyWith(
            fontSize: 15,
            height: 1.45,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            fontSize: 14,
            height: 1.45,
          ),
          bodySmall: baseTextTheme.bodySmall?.copyWith(
            fontSize: 12,
            height: 1.4,
          ),
          labelLarge: baseTextTheme.labelLarge?.copyWith(
            fontSize: 14,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
          labelMedium: baseTextTheme.labelMedium?.copyWith(
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(
          fontFamily: fontFamily,
          bodyColor: palette.ink,
          displayColor: palette.ink,
        );

    const RoundedRectangleBorder controlShape = RoundedRectangleBorder(
      borderRadius: QrxRadii.control,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      canvasColor: palette.canvas,
      fontFamily: fontFamily,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: QrxRadii.large,
          side: BorderSide(color: palette.border),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      iconTheme: IconThemeData(color: palette.inkMuted, size: 20),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        constraints: const BoxConstraints(minHeight: 44),
        border: OutlineInputBorder(
          borderRadius: QrxRadii.control,
          borderSide: BorderSide(color: palette.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: QrxRadii.control,
          borderSide: BorderSide(color: palette.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: QrxRadii.control,
          borderSide: BorderSide(color: palette.success, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: QrxRadii.control,
          borderSide: BorderSide(color: palette.danger),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          foregroundColor: WidgetStatePropertyAll(palette.ink),
          side: WidgetStatePropertyAll(BorderSide(color: palette.borderStrong)),
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size.square(44)),
          maximumSize: WidgetStatePropertyAll(Size.square(44)),
          padding: WidgetStatePropertyAll(EdgeInsets.all(10)),
          shape: WidgetStatePropertyAll(controlShape),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? palette.ink
                : palette.inkMuted;
          }),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? palette.surface
                : palette.surfaceMuted;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.selected)
                  ? palette.success
                  : palette.border,
            );
          }),
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.success,
        linearTrackColor: palette.surfaceMuted,
        linearMinHeight: 6,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: palette.borderStrong),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? colorScheme.onPrimary
              : palette.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? palette.success
              : palette.border;
        }),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        decoration: BoxDecoration(
          color: palette.ink,
          borderRadius: QrxRadii.small,
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: palette.canvas),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ink,
        contentTextStyle: TextStyle(color: palette.canvas),
        shape: const RoundedRectangleBorder(borderRadius: QrxRadii.control),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: QrxRadii.dialog),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.successSoft,
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: QrxRadii.control,
        ),
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      ),
    );
  }
}
