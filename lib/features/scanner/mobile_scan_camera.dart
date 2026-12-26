import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_camera.dart';

const _formats = [BarcodeFormat.ean8, BarcodeFormat.ean13, BarcodeFormat.upcA];

/// Contents of the codes in [capture] that can be on a product. Apple reports
/// a UPC-A as EAN-13 with a leading zero.
@visibleForTesting
Iterable<String> productCodesOf(BarcodeCapture capture) => [
  for (final barcode in capture.barcodes)
    if (_formats.contains(barcode.format)) ?barcode.rawValue,
];

/// The camera of the device. Every instance has a controller of its own:
/// `stop` does nothing while the camera is starting, but `dispose` does.
class MobileScanCamera implements ScanCamera {
  MobileScanCamera() {
    _controller.addListener(_onState);
    unawaited(_start());
  }

  final MobileScannerController _controller = MobileScannerController(
    autoStart: false,
    formats: _formats,
  );
  final ValueNotifier<ScanCameraState> _state = ValueNotifier(
    const ScanCameraState(ScanCameraStatus.starting),
  );
  bool _isDisposed = false;

  @override
  ValueListenable<ScanCameraState> get state => _state;

  @override
  Stream<String> get codes => _controller.barcodes
      .handleError((Object _) {}) // The next picture may work.
      .expand(productCodesOf);

  /// Waits for the preview, then asks for permission if necessary.
  Future<void> _start() async {
    try {
      await _controller.start();
    } catch (_) {
      if (!_isDisposed) {
        _state.value = const ScanCameraState(ScanCameraStatus.failed);
      }
    }
  }

  void _onState() {
    final value = _controller.value;
    final status = switch (value.error?.errorCode) {
      MobileScannerErrorCode.permissionDenied => ScanCameraStatus.denied,
      MobileScannerErrorCode.unsupported => ScanCameraStatus.missing,
      null =>
        value.isRunning ? ScanCameraStatus.running : ScanCameraStatus.starting,
      _ => ScanCameraStatus.failed,
    };
    _state.value = ScanCameraState(
      status,
      isTorchOn: value.isRunning
          ? switch (value.torchState) {
              TorchState.unavailable => null,
              TorchState.on => true,
              TorchState.off || TorchState.auto => false,
            }
          : null,
    );
  }

  @override
  Widget buildPreview(BuildContext context) => MobileScanner(
    // Another camera needs another preview.
    key: ObjectKey(this),
    controller: _controller,
    // The page shows the errors.
    errorBuilder: (_, _) => const SizedBox(),
  );

  @override
  Future<void> toggleTorch() => _controller.toggleTorch();

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _controller.removeListener(_onState);
    _state.dispose();
    await _controller.dispose();
  }
}
