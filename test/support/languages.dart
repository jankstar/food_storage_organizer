import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Sets the preferred languages of the system for the current test.
void useLanguages(WidgetTester tester, List<String> languages) {
  tester.platformDispatcher.localesTestValue = [
    for (final language in languages) Locale(language),
  ];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
}
