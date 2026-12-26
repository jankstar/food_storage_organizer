import '../../core/ean.dart';

/// Lets every code pass once, and again only after it was out of the picture
/// for a while (B-45).
class ScanFilter {
  ScanFilter({this._now = DateTime.now});

  static const _gap = Duration(seconds: 2);

  final DateTime Function() _now;
  final Map<String, DateTime> _seen = {};

  /// The EAN if [code] is one and counts. While [isBusy], new codes do not
  /// count yet, but the known ones are still in the picture.
  String? accept(String code, {bool isBusy = false}) {
    // Misread codes have a wrong check digit.
    final ean = parseEan(code).value;
    if (ean == null) return null;
    final now = _now();
    final last = _seen[ean];
    final isRepeated = last != null && now.difference(last) < _gap;
    if (isBusy && !isRepeated) return null;
    _seen[ean] = now;
    return isRepeated ? null : ean;
  }

  /// The camera goes off. Nobody knows whether a code stays in front of it.
  void pause() {
    final now = _now();
    _seen.removeWhere((_, time) => now.difference(time) >= _gap);
  }

  /// The camera is on again. What was there before does not count twice.
  void resume() {
    final now = _now();
    _seen.updateAll((_, _) => now);
  }
}
