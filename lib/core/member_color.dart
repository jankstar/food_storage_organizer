/// Color of a member. The code is stored and must never change.
enum MemberColor {
  blue('blue'),
  green('green'),
  orange('orange'),
  purple('purple'),
  teal('teal'),
  red('red'),
  brown('brown'),
  pink('pink');

  const MemberColor(this.code);

  final String code;

  static MemberColor? fromCode(String code) {
    for (final color in values) {
      if (color.code == code) return color;
    }
    return null;
  }

  /// The next free color. Once all are taken, it starts from the beginning.
  static MemberColor next(Iterable<String> usedCodes) {
    final counts = {for (final color in values) color.code: 0};
    for (final code in usedCodes) {
      if (counts[code] case final count?) counts[code] = count + 1;
    }
    return values.reduce(
      (best, color) => counts[color.code]! < counts[best.code]! ? color : best,
    );
  }
}
