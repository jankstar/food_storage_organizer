import 'dart:math';

import '../../core/uuid.dart';

/// Whether [text] has the form [generateDeviceId] creates.
bool isDeviceId(String text) => isUuid(text);

/// Creates a random device id.
String generateDeviceId([Random? random]) => generateUuid(random);
