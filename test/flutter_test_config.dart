import 'dart:async';

import 'package:drift/drift.dart';

/// Applies to all tests in this folder.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Tests open several databases, each with its own file or memory.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  await testMain();
}
