import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class C {
  // Palet mengikuti logo: biru royal + aksen kuning, dibuat lembut agar nyaman di mata.
  static const navy = Color(0xFF0B3C9E); // biru tua: app bar, tombol utama
  static const steel = Color(0xFF1565D8); // biru medium: ikon & aksen
  static const soft = Color(0xFFE6EFFC); // biru sangat muda: chip, latar ikon
  static const bg = Color(0xFFF4F7FC); // latar halaman
  static const text = Color(0xFF16213A);
  static const text2 = Color(0xFF5B6B86);
  static const border = Color(0xFFDCE4F1);
  static const danger = Color(0xFFB3261E);
  static const accent = Color(0xFFFDB927); // kuning logo
  static const onAccent = Color(0xFF0A2A6B);
}

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: C.navy,
    onPrimary: Colors.white,
    primaryContainer: C.soft,
    onPrimaryContainer: C.navy,
    secondary: C.steel,
    onSecondary: Colors.white,
    secondaryContainer: C.soft,
    onSecondaryContainer: C.navy,
    error: C.danger,
    onError: Colors.white,
    surface: Colors.white,
    onSurface: C.text,
    onSurfaceVariant: C.text2,
    outline: C.border,
    outlineVariant: C.border,
    surfaceTint: Colors.transparent,
  );

  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    fontFamily: 'PlusJakartaSans',
    appBarTheme: const AppBarTheme(
      backgroundColor: C.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle:
          TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: C.soft,
      surfaceTintColor: Colors.transparent,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? C.navy : C.text2)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 12,
          fontWeight:
              s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? C.navy : C.text2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.navy,
        minimumSize: const Size(64, 48),
        side: const BorderSide(color: C.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: C.navy),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: C.accent,
      foregroundColor: C.onAccent,
      elevation: 2,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: ob(C.border),
      enabledBorder: ob(C.border),
      focusedBorder: ob(C.navy, 1.5),
      errorBorder: ob(C.danger),
      focusedErrorBorder: ob(C.danger, 1.5),
      labelStyle: const TextStyle(color: C.text2),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.navy,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: const DividerThemeData(color: C.border, space: 1),
    iconTheme: const IconThemeData(color: C.steel),
  );
}