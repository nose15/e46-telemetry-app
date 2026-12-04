import 'package:flutter_blue_plus/flutter_blue_plus.dart';

const bool kLatencyDiag = bool.fromEnvironment('LATENCY_DIAG');

final Guid diagCharacteristicUuid = Guid(
  'e46d1a90-6c2b-4f8e-9a55-3b7c0f1d2a01',
);

const int diagNotificationLength = 8;
