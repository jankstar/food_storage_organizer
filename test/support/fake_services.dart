import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:food_storage_organizer/data/ean/product_lookup.dart';
import 'package:food_storage_organizer/data/images/product_images.dart';
import 'package:food_storage_organizer/features/scanner/scan_camera.dart';

/// Simulated camera, whose pictures come from the test.
class FakeCamera implements ScanCamera {
  FakeCamera(ScanCameraState state, this.target) : state = ValueNotifier(state);

  final ScanTarget target;

  @override
  final ValueNotifier<ScanCameraState> state;
  final StreamController<String> _codes = StreamController.broadcast();
  bool isOn = true;

  @override
  Stream<String> get codes => _codes.stream;

  void show(String code) => _codes.add(code);

  @override
  Widget buildPreview(BuildContext context) => const Placeholder();

  @override
  Future<void> toggleTorch() async => state.value = ScanCameraState(
    state.value.status,
    isTorchOn: !state.value.isTorchOn!,
  );

  @override
  Future<void> dispose() async {
    isOn = false;
    await _codes.close();
  }
}

class FakeCameras {
  /// State of cameras created from now on.
  ScanCameraState state = const ScanCameraState(ScanCameraStatus.running);
  final List<FakeCamera> all = [];

  FakeCamera create(ScanTarget target) {
    final camera = FakeCamera(state, target);
    all.add(camera);
    return camera;
  }

  int get on => all.where((camera) => camera.isOn).length;
}

/// Answers when the test wants it to.
class FakeLookup implements ProductLookup {
  final List<String> eans = [];
  final List<Completer<LookupResult>> _answers = [];
  int cancelled = 0;

  void answer(LookupResult result) => _answers.last.complete(result);

  @override
  Future<LookupResult> byEan(String ean, {Future<void>? cancelled}) {
    eans.add(ean);
    unawaited(cancelled?.then((_) => this.cancelled++));
    final answer = Completer<LookupResult>();
    _answers.add(answer);
    return answer.future;
  }
}

class FakeImages implements ProductImages {
  final List<(String url, bool mayLoad)> requests = [];

  /// Copies that exist, by address.
  final Map<String, File> files = {};

  @override
  Future<File?> load(String url, {required bool mayLoad}) async {
    requests.add((url, mayLoad));
    return files[url];
  }
}
