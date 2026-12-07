import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Lelibyte-huisstijl, dezelfde kleuren als de website.
class LC {
  static const navy = Color(0xFF0B1530);
  static const navy2 = Color(0xFF13204A);
  static const blue = Color(0xFF1D4ED8);
  static const cyan = Color(0xFF06B6D4);
  static const danger = Color(0xFFDC2626);
  static const fav = Color(0xFFF43F5E);

  static ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      brightness: b,
      primary: dark ? const Color(0xFF2B5CE6) : blue,
      secondary: cyan,
      surface: dark ? const Color(0xFF0E1733) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF070D1F) : const Color(0xFFF4F6FB),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF0E1733) : Colors.white,
        foregroundColor: dark ? Colors.white : navy,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: dark ? Colors.white : navy),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navy,
        indicatorColor: navy2,
        iconTheme: WidgetStateProperty.resolveWith((s) =>
            IconThemeData(color: s.contains(WidgetState.selected) ? cyan : const Color(0xFFC9D3EE))),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            color: s.contains(WidgetState.selected) ? Colors.white : const Color(0xFFC9D3EE))),
      ),
      cardTheme: CardTheme(
        elevation: 0,
        color: dark ? const Color(0xFF0E1733) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: dark ? const Color(0xFF1D2A52) : const Color(0xFFE2E7F2)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        filled: true,
        fillColor: dark ? const Color(0xFF0E1733) : Colors.white,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

String fmtBytes(num? b) {
  var v = (b ?? 0).toDouble();
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  var i = 0;
  while (v >= 1024 && i < u.length - 1) {
    v /= 1024;
    i++;
  }
  final s = (v < 10 && i > 0) ? v.toStringAsFixed(1) : v.toStringAsFixed(0);
  return '${s.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',')} ${u[i]}';
}

String fmtDur(num? s) {
  final t = (s ?? 0).round();
  return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
}

DateTime? parseDate(String? s) => s == null ? null : DateTime.tryParse(s.replaceFirst(' ', 'T'));

final fmtDay = DateFormat('EEE d MMMM y', 'nl');
final fmtMonth = DateFormat('MMMM y', 'nl');
final fmtFull = DateFormat("EEEE d MMMM y 'om' HH:mm", 'nl');
