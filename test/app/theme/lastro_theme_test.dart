import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/theme/lastro_colors.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  for (final theme in [lastroLightTheme(), lastroDarkTheme()]) {
    test('status colors meet 4.5:1 contrast (${theme.brightness.name})', () {
      final status = theme.extension<LastroStatusColors>()!;
      for (final s in TransactionStatus.values) {
        expect(
          contrast(status.foreground(s), status.background(s)),
          greaterThanOrEqualTo(4.5),
          reason: s.name,
        );
      }
    });

    test('inflow and outflow icons meet 3:1 on their tinted background '
        '(${theme.brightness.name})', () {
      final status = theme.extension<LastroStatusColors>()!;
      for (final c in [status.inflow, status.outflow]) {
        final tint = Color.alphaBlend(
          c.withValues(alpha: LastroStatusColors.iconTintAlpha),
          theme.colorScheme.surface,
        );
        expect(contrast(c, tint), greaterThanOrEqualTo(3), reason: '$c');
      }
    });

    test('outflow is a warm coral, distinct from inflow green '
        '(${theme.brightness.name})', () {
      final status = theme.extension<LastroStatusColors>()!;
      final outflow = HSLColor.fromColor(status.outflow);
      expect(outflow.hue, inInclusiveRange(0, 25));
      expect(outflow.saturation, greaterThan(0.5));
      expect(HSLColor.fromColor(status.inflow).hue, inInclusiveRange(140, 170));
    });

    test('body text meets 4.5:1 on surface (${theme.brightness.name})', () {
      expect(
        contrast(theme.colorScheme.onSurface, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  test('brand seed is the Lastro navy', () {
    expect(LastroColors.navy, const Color(0xFF0B2545));
    expect(LastroColors.inflow, const Color(0xFF1B8A6B));
  });
}
