import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/presentation/shared/formatters/date_formatter.dart';
import 'package:lastro/presentation/shared/formatters/money_formatter.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));

/// No texto esperado, `_` é o espaço inseparável e `~` é o sinal de menos
/// tipográfico (U+2212).
String brl(String s) => s.replaceAll('_', '\u00a0').replaceAll('~', '\u2212');

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await initializeDateFormatting('en');
  });

  test('pt-BR money', () {
    final f = MoneyFormatter('pt_BR');
    expect(f.format(const Money.cents(1248035)), brl(r'R$_12.480,35'));
    expect(
      f.format(const Money.cents(-12000), signed: true),
      brl(r'~R$_120,00'),
    );
    expect(
      f.format(const Money.cents(650000), signed: true),
      brl(r'+R$_6.500,00'),
    );
    expect(f.format(const Money.cents(-5)), brl(r'~R$_0,05'));
    expect(f.format(Money.zero), brl(r'R$_0,00'));
    expect(
      f.format(const Money.cents(123456789012)),
      brl(r'R$_1.234.567.890,12'),
    );
    expect(f.masked, brl(r'R$_••••••'));
  });

  test('en money', () {
    expect(
      MoneyFormatter('en').format(const Money.cents(1248035)),
      brl(r'R$_12,480.35'),
    );
  });

  test('day header', () {
    final f = DateFormatter('pt_BR');
    const today = LocalDate(2026, 11, 30);
    String header(LocalDate d) => f.dayHeader(
      d,
      today: today,
      todayLabel: 'Hoje',
      yesterdayLabel: 'Ontem',
    );
    expect(header(today), startsWith('Hoje'));
    expect(header(today), contains('30'));
    expect(header(const LocalDate(2026, 11, 29)), startsWith('Ontem'));
    expect(header(const LocalDate(2026, 11, 28)), contains('28'));
  });

  test('time and date-time in local zone', () {
    final f = DateFormatter('pt_BR');
    expect(f.time(DateTime.utc(2026, 11, 28, 13, 5), brt), '10:05');
    expect(
      f.dateTime(DateTime.utc(2026, 11, 28, 13, 5), brt),
      '28/11/2026 · 10:05',
    );
    expect(f.shortDate(const LocalDate(2026, 11, 1)), '01/11');
  });
}
