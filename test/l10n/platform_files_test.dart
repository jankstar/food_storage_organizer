import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final platform in ['ios', 'macos']) {
    test('name and languages in Info.plist of $platform', () {
      final plist = File('$platform/Runner/Info.plist')
          .readAsStringSync()
          .replaceAll(RegExp(r'\s+'), '');
      expect(
        plist,
        contains('<key>CFBundleDisplayName</key><string>FoodStorage</string>'),
      );
      expect(
        plist,
        contains(
          '<key>CFBundleLocalizations</key>'
          '<array><string>de</string><string>en</string></array>',
        ),
      );
      // Decides about unsupported languages (B-05).
      expect(
        plist,
        contains('<key>CFBundleDevelopmentRegion</key><string>de</string>'),
      );
    });
  }

  test('product name and app id stay, they hold permissions and data', () {
    final config = File('macos/Runner/Configs/AppInfo.xcconfig')
        .readAsStringSync();
    expect(config, contains('PRODUCT_NAME = food_storage_organizer\n'));
    expect(
      config,
      contains(
        'PRODUCT_BUNDLE_IDENTIFIER = de.jankstar.foodStorageOrganizer\n',
      ),
    );
  });

  test('all titles of the Mac menu are translated', () {
    final ids = {
      for (final element
          in RegExp(r'<(?:menu|menuItem|window) [^>]*>').allMatches(
            File('macos/Runner/Base.lproj/MainMenu.xib').readAsStringSync(),
          ))
        if (element[0]!.contains(' title="'))
          RegExp(r' id="([^"]+)"').firstMatch(element[0]!)![1]!,
    };
    expect(ids, isNotEmpty);
    for (final language in ['de', 'en']) {
      final strings = File('macos/Runner/$language.lproj/MainMenu.strings')
          .readAsStringSync();
      expect(
        {
          for (final entry in RegExp(
            r'^"([^"]+)\.title" = ".+";$',
            multiLine: true,
          ).allMatches(strings))
            entry[1]!,
        },
        ids,
        reason: language,
      );
    }
  });
}
