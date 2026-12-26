import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/ean/product_lookup.dart';
import '../data/images/product_images.dart';
import '../features/scanner/scan_camera.dart';

/// Access to the camera, the internet and the browser. Tests replace it.
class AppServices {
  const AppServices({
    required this.lookup,
    required this.images,
    required this.createCamera,
    required this.openLink,
  });

  final ProductLookup lookup;
  final ProductImages images;

  /// Turns the camera on. It stays on until [ScanCamera.dispose].
  final ScanCamera Function(ScanTarget target) createCamera;

  /// Opens the browser. Returns whether that worked.
  final Future<bool> Function(Uri url) openLink;
}

/// Hands the services to all pages.
class AppServicesScope extends InheritedWidget {
  const AppServicesScope({
    super.key,
    required this.services,
    required this.mayLoadImages,
    required super.child,
  });

  final AppServices services;

  /// Setting of this device (B-31).
  final bool mayLoadImages;

  static AppServicesScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppServicesScope>()!;

  /// Does not depend on the scope, so it also works outside of building.
  static AppServices servicesOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppServicesScope>()!.services;

  @override
  bool updateShouldNotify(AppServicesScope oldWidget) =>
      services != oldWidget.services ||
      mayLoadImages != oldWidget.mayLoadImages;
}
