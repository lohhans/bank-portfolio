import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/presentation/shared/formatters/date_formatter.dart';
import 'package:lastro/presentation/shared/formatters/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

final _money = <String, MoneyFormatter>{};
final _dates = <String, DateFormatter>{};

/// Atalhos de apresentação: textos, formatadores, fuso e relógio.
extension PresentationContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  String get _locale => Localizations.localeOf(this).toLanguageTag();

  MoneyFormatter get money =>
      _money.putIfAbsent(_locale, () => MoneyFormatter(_locale));

  DateFormatter get dates =>
      _dates.putIfAbsent(_locale, () => DateFormatter(_locale));

  TimeZoneConverter get tz => read<TimeZoneConverter>();

  Clock get clock => read<Clock>();

  String statusLabel(TransactionStatus status) => switch (status) {
    TransactionStatus.completed => l10n.statusCompleted,
    TransactionStatus.pending => l10n.statusPending,
    TransactionStatus.failed => l10n.statusFailed,
    TransactionStatus.reversed => l10n.statusReversed,
  };

  String directionLabel(TransactionDirection direction) =>
      direction == TransactionDirection.inflow ? l10n.inflow : l10n.outflow;
}
