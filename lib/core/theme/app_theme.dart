import 'package:flutter/material.dart';

/// Design system LaundryPro (Material 3) — satu sumber warna/typography.
class AppTheme {
  static const seed = Color(0xFF0D7C66);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: seed);
    return _base(scheme, Brightness.light);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);
    return _base(scheme, Brightness.dark);
  }

  static ThemeData _base(ColorScheme scheme, Brightness brightness) {
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      brightness: brightness,
      cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}

/// Token desain LaundryPro — spacing & radius konsisten di semua screen.
abstract final class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
}

/// Judul seksi konsisten: "JUDUL" kecil + garis aksi opsional.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, AppSpace.lg, 4, AppSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    letterSpacing: 1.2,
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Badge status order/pickup dengan warna konsisten.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final String status;

  static Color colorFor(String s) => switch (s) {
        'received' || 'scheduled' || 'requested' => Colors.blue,
        'washing' || 'assigned' || 'processing' => Colors.indigo,
        'drying' || 'enroute' || 'on_the_way' => Colors.deepPurple,
        'ironing' || 'packing' || 'arrived' => Colors.orange,
        'ready' => Colors.teal,
        'delivered' || 'completed' || 'paid' || 'success' || 'synced' => Colors.green,
        'cancelled' || 'failed' || 'void' || 'expired' => Colors.red,
        'pending' || 'partial' || 'unpaid' => Colors.amber,
        _ => Colors.grey,
      };

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(status, style: const TextStyle(fontSize: 12)),
      backgroundColor: colorFor(status).withValues(alpha: 0.15),
      side: BorderSide(color: colorFor(status).withValues(alpha: 0.4)),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Format Rupiah integer: 15000 → "Rp15.000".
String idr(num? v) {
  final n = (v ?? 0).round();
  final s = n.abs().toString();
  final grouped = s.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  return '${n < 0 ? '-' : ''}Rp$grouped';
}
