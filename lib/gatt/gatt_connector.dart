import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'gatt_client.dart';
import 'gatt_config.dart';

/// Finds the peripheral that advertises the configured service, starts the
/// [GattClient] on it, and starts again after the link drops.
class GattConnector {
  GattConnector({required this.client, required this.config});

  final GattClient client;
  final GattConfig config;

  static const scanTimeout = Duration(seconds: 15);
  static const retryDelay = Duration(seconds: 3);

  bool _running = false;

  void run() {
    if (_running) return;
    _running = true;
    unawaited(_loop());
  }

  Future<void> stop() async {
    _running = false;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  Future<void> _loop() async {
    while (_running) {
      try {
        await FlutterBluePlus.adapterState.firstWhere(
          (state) => state == BluetoothAdapterState.on,
        );
        final device = await _scan();
        if (device == null || !_running) continue;
        await client.start(device);
        await device.connectionState.firstWhere(
          (state) => state == BluetoothConnectionState.disconnected,
        );
      } catch (error, stackTrace) {
        developer.log(
          'connect attempt failed',
          name: 'GattConnector',
          error: error,
          stackTrace: stackTrace,
        );
        await client.stop();
      }
      if (_running) await Future<void>.delayed(retryDelay);
    }
  }

  Future<BluetoothDevice?> _scan() async {
    final found = FlutterBluePlus.onScanResults
        .expand((results) => results)
        .map((result) => result.device)
        .first
        .timeout(scanTimeout, onTimeout: () => throw TimeoutException('scan'));
    await FlutterBluePlus.startScan(
      withServices: [config.serviceUuid],
      timeout: scanTimeout,
      androidCheckLocationServices: false,
    );
    try {
      return await found;
    } on TimeoutException {
      return null;
    } finally {
      await FlutterBluePlus.stopScan();
    }
  }
}
