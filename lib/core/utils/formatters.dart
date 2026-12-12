import 'package:intl/intl.dart';

abstract final class AppFormatters {
  static String formatCurrencyMinor(
    int amountMinor, {
    String currency = 'USD',
  }) {
    final symbol = currency.toUpperCase() == 'USD' ? r'$' : '$currency ';
    final formatter = NumberFormat.currency(
      locale: 'en_US',
      symbol: symbol,
      decimalDigits: 2,
    );
    return formatter.format(amountMinor / 100.0);
  }

  static String formatDateTime(DateTime dateTime) {
    return DateFormat('MMM d, yyyy · HH:mm').format(dateTime.toLocal());
  }

  static String formatShortDate(DateTime dateTime) {
    return DateFormat('MMM d, yyyy').format(dateTime.toLocal());
  }

  static String formatDurationSeconds(int? seconds) {
    if (seconds == null) {
      return '—';
    }
    if (seconds < 60) {
      return '${seconds}s';
    }
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins}m ${secs}s';
  }

  /// Parses a decimal currency string (e.g. "29", "29.00", "23.20") into
  /// integer minor units without floating-point arithmetic.
  static int? parseCurrencyToMinorUnits(String raw) {
    final cleaned = raw.trim().replaceAll(r'$', '').replaceAll(',', '');
    if (cleaned.isEmpty) {
      return null;
    }
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
    if (match == null) {
      return null;
    }
    final whole = int.parse(match.group(1)!);
    final fracRaw = match.group(2) ?? '';
    final fracPadded = fracRaw.padRight(2, '0');
    final cents = int.parse(fracPadded);
    return whole * 100 + cents;
  }

  static String formatMinorUnitsInput(int minorUnits) {
    final whole = minorUnits ~/ 100;
    final cents = (minorUnits % 100).toString().padLeft(2, '0');
    return '$whole.$cents';
  }
}
