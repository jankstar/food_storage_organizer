import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/features/scanner/mobile_scan_camera.dart';
import 'package:food_storage_organizer/features/scanner/scan_camera.dart';
import 'package:food_storage_organizer/features/scanner/scan_filter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const _a = '4006381333931';
const _b = '3017620422003';

void main() {
  late DateTime now;
  late ScanFilter filter;
  setUp(() {
    now = DateTime.utc(2026, 12, 26);
    filter = ScanFilter(now: () => now);
  });
  void pass(int milliseconds) =>
      now = now.add(Duration(milliseconds: milliseconds));

  test('counts again after two seconds out of the picture', () {
    expect(filter.accept(_a), _a);
    // Stays in the picture for a long time.
    for (var i = 0; i < 20; i++) {
      pass(250);
      expect(filter.accept(_a), isNull);
    }
    pass(1999);
    expect(filter.accept(_a), isNull);
    pass(2000);
    expect(filter.accept(_a), _a);
    // Another one counts at once, and does not make the first one new.
    expect(filter.accept(_b), _b);
    expect(filter.accept(_a), isNull);
  });

  test('ignores wrong check digits and other contents', () {
    for (final code in ['4006381333932', '123', 'https://example.com', '']) {
      expect(filter.accept(code), isNull);
    }
    expect(filter.accept('036000291452'), '0036000291452');
    // The same product as Apple reports it.
    expect(filter.accept('0036000291452'), isNull);
    expect(filter.accept('96385074'), '96385074');
  });

  test('while busy, a new code counts later', () {
    filter.accept(_a);
    pass(1500);
    expect(filter.accept(_a, isBusy: true), isNull);
    expect(filter.accept(_b, isBusy: true), isNull);
    pass(1500);
    expect(filter.accept(_a), isNull);
    expect(filter.accept(_b), _b);
  });

  test('the product in front of the camera does not count after a break', () {
    filter.accept(_a);
    pass(2500);
    filter.accept(_b);
    pass(100);
    filter.pause();
    pass(60000);
    filter.resume();
    pass(500);
    expect(filter.accept(_b), isNull);
    // Was gone before the break.
    expect(filter.accept(_a), _a);
  });

  test('products and invitations have codes of their own', () {
    const capture = BarcodeCapture(
      size: Size(1, 1),
      barcodes: [
        Barcode(format: BarcodeFormat.qrCode, rawValue: _a),
        Barcode(format: BarcodeFormat.code128, rawValue: _a),
        Barcode(format: BarcodeFormat.upcE, rawValue: '01234565'),
        Barcode(format: BarcodeFormat.ean13, rawValue: '1'),
        Barcode(format: BarcodeFormat.ean8, rawValue: '2'),
        Barcode(format: BarcodeFormat.upcA, rawValue: '3'),
        Barcode(format: BarcodeFormat.ean13),
      ],
    );
    expect(codesOf(capture, ScanTarget.product), ['1', '2', '3']);
    expect(codesOf(capture, ScanTarget.invitation), [_a]);
  });
}
