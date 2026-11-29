import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class GattConfig {
  const GattConfig({
    required this.serviceUuid,
    required this.characteristicUuid,
    this.pollInterval = const Duration(seconds: 1),
  });

  final Guid serviceUuid;
  final Guid characteristicUuid;
  final Duration pollInterval;
}

class GattConfigException implements Exception {
  const GattConfigException(this.message);

  final String message;

  @override
  String toString() => 'GattConfigException: $message';
}

class GattDisconnectedException implements Exception {
  const GattDisconnectedException();

  @override
  String toString() => 'GattDisconnectedException: link dropped';
}
