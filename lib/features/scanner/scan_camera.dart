import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

enum ScanCameraStatus {
  starting,
  running,

  /// The user has not allowed the camera.
  denied,

  /// This device has none.
  missing,
  failed,
}

@immutable
class ScanCameraState {
  const ScanCameraState(this.status, {this.isTorchOn});

  final ScanCameraStatus status;

  /// Null without a torch.
  final bool? isTorchOn;

  @override
  bool operator ==(Object other) =>
      other is ScanCameraState &&
      other.status == status &&
      other.isTorchOn == isTorchOn;

  @override
  int get hashCode => Object.hash(status, isTorchOn);
}

/// What the camera looks for.
enum ScanTarget {
  /// EAN-8, EAN-13 and UPC-A.
  product,

  /// QR codes only.
  invitation,
}

/// A camera that looks for barcodes. It is on from the beginning until
/// [dispose], and cannot be turned on again after that.
abstract interface class ScanCamera {
  ValueListenable<ScanCameraState> get state;

  /// Contents of the codes of its [ScanTarget] in the picture, several times a
  /// second as long as they are visible. Not checked.
  Stream<String> get codes;

  Widget buildPreview(BuildContext context);

  Future<void> toggleTorch();

  /// Turns the camera off at once, even while it is starting.
  Future<void> dispose();
}
