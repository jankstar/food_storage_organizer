import 'package:intl/intl.dart';

// Quantities are whole thousandths (F-02): 1.5 kg is 1500.

enum QuantityError {
  empty,
  invalid,
  negative,

  /// The separator may be meant for thousands.
  ambiguous,
  tooManyDecimals,
  tooLarge,
}

final _number = RegExp(r'^(\d*)(?:([.,])(\d*))?$');
final _negative = RegExp(r'^[-−]\s*\d*(?:[.,]\d*)?$');

/// Digits before the decimal separator. Far more than anyone stores.
const _maxDigits = 9;

/// Largest quantity that can be typed.
const int maxQuantity = 999999999999;

/// Reads a quantity with comma or dot and up to three decimals (F-05). Exactly
/// one of the results is set.
///
/// The thousands separator of [locale] is refused before exactly three digits:
/// "1.000" may mean 1 or 1000 in German. After a single 0 it is clear.
({int? value, QuantityError? error}) parseQuantity(String text, String locale) {
  ({int? value, QuantityError? error}) fail(QuantityError error) =>
      (value: null, error: error);

  final trimmed = text.trim();
  if (trimmed.isEmpty) return fail(QuantityError.empty);
  if (_negative.hasMatch(trimmed) && trimmed.contains(RegExp(r'\d'))) {
    return fail(QuantityError.negative);
  }
  final match = _number.firstMatch(trimmed);
  final whole = match?[1] ?? '';
  final separator = match?[2];
  final decimals = match?[3] ?? '';
  if (match == null || whole.isEmpty && decimals.isEmpty) {
    return fail(QuantityError.invalid);
  }
  if (decimals.length == 3 &&
      whole != '0' &&
      separator == NumberFormat.decimalPattern(locale).symbols.GROUP_SEP) {
    return fail(QuantityError.ambiguous);
  }
  if (decimals.length > 3) return fail(QuantityError.tooManyDecimals);
  final digits = whole.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (digits.length > _maxDigits) return fail(QuantityError.tooLarge);
  return (
    value:
        (digits.isEmpty ? 0 : int.parse(digits)) * 1000 +
        int.parse(decimals.padRight(3, '0')),
    error: null,
  );
}

/// [quantity] in the notation of [locale]. Without thousands separators, so
/// that [parseQuantity] reads the text back unchanged. Has at least
/// [minDecimals] decimals.
String formatQuantity(int quantity, String locale, {int minDecimals = 0}) {
  final sign = quantity < 0 ? '-' : '';
  final amount = quantity.abs();
  final decimals = '${amount % 1000}'
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '')
      .padRight(minDecimals, '0');
  if (decimals.isEmpty) return '$sign${amount ~/ 1000}';
  final separator = NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP;
  return '$sign${amount ~/ 1000}$separator$decimals';
}
