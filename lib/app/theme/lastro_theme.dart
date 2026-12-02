import 'package:lastro/app/theme/lastro_colors.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:material_ui/material_ui.dart';

/// Cores de status com contraste mínimo de 4,5:1 nos dois temas.
class LastroStatusColors extends ThemeExtension<LastroStatusColors> {
  const new({
    required this.backgrounds,
    required this.foregrounds,
    required this.inflow,
    required this.outflow,
  });

  static const light = LastroStatusColors(
    backgrounds: {
      TransactionStatus.completed: Color(0xFFDDF2EA),
      TransactionStatus.pending: Color(0xFFFCEFD6),
      TransactionStatus.failed: Color(0xFFFBE3E3),
      TransactionStatus.reversed: Color(0xFFE9E3F5),
    },
    foregrounds: {
      TransactionStatus.completed: Color(0xFF1B6E57),
      TransactionStatus.pending: Color(0xFF8A5A00),
      TransactionStatus.failed: Color(0xFF9B1C1C),
      TransactionStatus.reversed: Color(0xFF4B2E83),
    },
    inflow: LastroColors.inflow,
    outflow: LastroColors.outflowCoralLight,
  );

  static const dark = LastroStatusColors(
    backgrounds: {
      TransactionStatus.completed: Color(0xFF173B30),
      TransactionStatus.pending: Color(0xFF3B3118),
      TransactionStatus.failed: Color(0xFF4A1F1F),
      TransactionStatus.reversed: Color(0xFF2F2547),
    },
    foregrounds: {
      TransactionStatus.completed: Color(0xFF7CF5C4),
      TransactionStatus.pending: Color(0xFFF5C76B),
      TransactionStatus.failed: Color(0xFFFFB4AB),
      TransactionStatus.reversed: Color(0xFFD7C8FF),
    },
    inflow: Color(0xFF4CC79B),
    outflow: LastroColors.outflowCoralDark,
  );

  final Map<TransactionStatus, Color> backgrounds;
  final Map<TransactionStatus, Color> foregrounds;

  /// Barras do gráfico.
  /// Opacidade do fundo do ícone de entrada/saída sobre a superfície.
  static const iconTintAlpha = 0.16;

  final Color inflow;
  final Color outflow;

  Color background(TransactionStatus s) => backgrounds[s]!;

  Color foreground(TransactionStatus s) => foregrounds[s]!;

  @override
  LastroStatusColors copyWith({
    Map<TransactionStatus, Color>? backgrounds,
    Map<TransactionStatus, Color>? foregrounds,
    Color? inflow,
    Color? outflow,
  }) => LastroStatusColors(
    backgrounds: backgrounds ?? this.backgrounds,
    foregrounds: foregrounds ?? this.foregrounds,
    inflow: inflow ?? this.inflow,
    outflow: outflow ?? this.outflow,
  );

  @override
  LastroStatusColors lerp(LastroStatusColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

ThemeData _theme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: LastroColors.navy,
    brightness: brightness,
  ).copyWith(primary: isLight ? LastroColors.navy : null);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: isLight
        ? LastroColors.surfaceLight
        : scheme.surface,
    extensions: [
      if (isLight) LastroStatusColors.light else LastroStatusColors.dark,
    ],
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
}

ThemeData lastroLightTheme() => _theme(Brightness.light);

ThemeData lastroDarkTheme() => _theme(Brightness.dark);
