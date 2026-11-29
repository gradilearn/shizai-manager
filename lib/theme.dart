import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Satu set warna (terang atau gelap).
class Pal {
  const Pal({
    required this.bg,
    required this.card,
    required this.soft,
    required this.border,
    required this.text,
    required this.text2,
    required this.header,
    required this.navy,
    required this.fg,
    required this.steel,
    required this.danger,
  });
  final Color bg; // latar halaman
  final Color card; // kartu, dialog, menu
  final Color soft; // chip, latar ikon
  final Color border;
  final Color text;
  final Color text2;
  final Color header; // app bar & header Home
  final Color navy; // tombol utama, item terpilih
  final Color fg; // teks/ikon berwarna biru di atas kartu
  final Color steel; // ikon aksen
  final Color danger;
}

const _light = Pal(
  bg: Color(0xFFF4F7FC),
  card: Colors.white,
  soft: Color(0xFFE6EFFC),
  border: Color(0xFFDCE4F1),
  text: Color(0xFF16213A),
  text2: Color(0xFF5B6B86),
  header: Color(0xFF0B3C9E),
  navy: Color(0xFF0B3C9E),
  fg: Color(0xFF0B3C9E),
  steel: Color(0xFF1565D8),
  danger: Color(0xFFB3261E),
);

const _dark = Pal(
  bg: Color(0xFF0E1525),
  card: Color(0xFF172036),
  soft: Color(0xFF1F2D4A),
  border: Color(0xFF2A3858),
  text: Color(0xFFE8EEF9),
  text2: Color(0xFF9AA8C4),
  header: Color(0xFF132447),
  navy: Color(0xFF2F6BD6),
  fg: Color(0xFF9CC0FF),
  steel: Color(0xFF7FAEFF),
  danger: Color(0xFFF28B82),
);

/// Warna aplikasi. Nilainya mengikuti tema aktif (terang/gelap).
class C {
  static bool dark = false;
  static Pal get _p => dark ? _dark : _light;

  static Color get bg => _p.bg;
  static Color get card => _p.card;
  static Color get soft => _p.soft;
  static Color get border => _p.border;
  static Color get text => _p.text;
  static Color get text2 => _p.text2;
  static Color get header => _p.header;
  static Color get navy => _p.navy;
  static Color get fg => _p.fg;
  static Color get steel => _p.steel;
  static Color get danger => _p.danger;

  static const accent = Color(0xFFFDB927); // kuning logo
  static const onAccent = Color(0xFF0A2A6B);
}

ThemeData buildTheme(bool dark) {
  final p = dark ? _dark : _light;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: p.navy,
    onPrimary: Colors.white,
    primaryContainer: p.soft,
    onPrimaryContainer: p.fg,
    secondary: p.steel,
    onSecondary: Colors.white,
    secondaryContainer: p.soft,
    onSecondaryContainer: p.fg,
    error: p.danger,
    onError: Colors.white,
    surface: p.card,
    onSurface: p.text,
    onSurfaceVariant: p.text2,
    outline: p.border,
    outlineVariant: p.border,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: p.bg,
    surfaceContainerLow: p.card,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.soft,
  );

  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.card,
    fontFamily: 'PlusJakartaSans',
    appBarTheme: AppBarTheme(
      backgroundColor: p.header,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: const TextStyle(
          fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      indicatorColor: p.soft,
      surfaceTintColor: Colors.transparent,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.fg : p.text2)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 12,
          fontWeight:
              s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? p.fg : p.text2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.fg,
        minimumSize: const Size(64, 48),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.fg),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: C.accent,
      foregroundColor: C.onAccent,
      elevation: 2,
    ),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide(color: p.text2, width: 1.5),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: ob(p.border),
      enabledBorder: ob(p.border),
      focusedBorder: ob(p.steel, 1.5),
      errorBorder: ob(p.danger),
      focusedErrorBorder: ob(p.danger, 1.5),
      labelStyle: TextStyle(color: p.text2),
      hintStyle: TextStyle(color: p.text2),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? p.soft : p.navy,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: DividerThemeData(color: p.border, space: 1),
    iconTheme: IconThemeData(color: p.steel),
  );
}
