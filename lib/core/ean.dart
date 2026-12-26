enum EanError { empty, invalid, checkDigit }

/// Reads an EAN-8, EAN-13 or UPC-A and checks its check digit (F-90). Exactly
/// one of the results is set. A UPC-A gets a leading zero and becomes an
/// EAN-13, so every product has one spelling only.
({String? value, EanError? error}) parseEan(String text) {
  var digits = text.replaceAll(RegExp(r'\s'), '');
  if (digits.isEmpty) return (value: null, error: EanError.empty);
  if (!RegExp(r'^(?:\d{8}|\d{12}|\d{13})$').hasMatch(digits)) {
    return (value: null, error: EanError.invalid);
  }
  if (digits.length == 12) digits = '0$digits';
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    // Weights 1 and 3 in turns, starting with 1 at the check digit.
    final weight = (digits.length - 1 - i).isEven ? 1 : 3;
    sum += int.parse(digits[i]) * weight;
  }
  return sum % 10 == 0
      ? (value: digits, error: null)
      : (value: null, error: EanError.checkDigit);
}
