import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'gatt_config.dart';
import 'item.dart';

class GattClient {
  GattClient({required this.config});

  final GattConfig config;

  final StreamController<Item> _controller = StreamController<Item>.broadcast();

  BluetoothDevice? _device;
  BluetoothCharacteristic? _characteristic;
  StreamSubscription<List<int>>? _valueSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  Timer? _pollTimer;
  bool _notifying = false;
  bool _readInFlight = false;
  bool _starting = false;

  Stream<Item> get items => _controller.stream;

  Future<void> start(BluetoothDevice device) async {
    if (_starting || _device != null) {
      throw StateError('a GATT session is already active');
    }
    _starting = true;
    try {
      _device = device;
      await device.connect(license: License.nonprofit);
      await device.connectionState.firstWhere(
        (state) => state == BluetoothConnectionState.connected,
      );

      final characteristic = await _findCharacteristic(device);
      if (characteristic == null) {
        _controller.addError(
          GattConfigException(
            'service ${config.serviceUuid} / characteristic '
            '${config.characteristicUuid} not found',
          ),
        );
        await _teardown(disconnect: true);
        return;
      }
      _characteristic = characteristic;

      _connectionSubscription = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected &&
            _device == device) {
          _controller.addError(const GattDisconnectedException());
          _cancelSession();
          _device = null;
          _characteristic = null;
        }
      });

      final subscription = characteristic.onValueReceived.listen(_onBytes);
      device.cancelWhenDisconnected(subscription);
      _valueSubscription = subscription;

      final properties = characteristic.properties;
      if (properties.notify || properties.indicate) {
        await characteristic.setNotifyValue(true);
        _notifying = true;
      } else if (properties.read) {
        _pollTimer = Timer.periodic(config.pollInterval, (_) => _poll());
      } else {
        _controller.addError(
          GattConfigException(
            'characteristic ${config.characteristicUuid} '
            'is neither readable nor notifying',
          ),
        );
        await _teardown(disconnect: true);
      }
    } catch (_) {
      await _teardown(disconnect: true);
      rethrow;
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() => _teardown(disconnect: true);

  Future<BluetoothCharacteristic?> _findCharacteristic(
    BluetoothDevice device,
  ) async {
    final services = await device.discoverServices();
    for (final service in services) {
      if (service.uuid != config.serviceUuid) continue;
      for (final characteristic in service.characteristics) {
        if (characteristic.uuid == config.characteristicUuid) {
          return characteristic;
        }
      }
    }
    return null;
  }

  void _onBytes(List<int> bytes) {
    final receivedAt = DateTime.now();
    try {
      _controller.add(Item.parse(bytes, receivedAt: receivedAt));
    } catch (error, stackTrace) {
      _controller.addError(error, stackTrace);
    }
  }

  Future<void> _poll() async {
    final characteristic = _characteristic;
    if (characteristic == null || _readInFlight) return;
    _readInFlight = true;
    try {
      await characteristic.read();
    } catch (error, stackTrace) {
      _controller.addError(error, stackTrace);
    } finally {
      _readInFlight = false;
    }
  }

  void _cancelSession() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _valueSubscription?.cancel();
    _valueSubscription = null;
    _connectionSubscription?.cancel();
    _connectionSubscription = null;
    _readInFlight = false;
  }

  Future<void> _teardown({required bool disconnect}) async {
    final device = _device;
    final characteristic = _characteristic;
    final notifying = _notifying;
    _device = null;
    _characteristic = null;
    _notifying = false;
    _cancelSession();
    if (device == null) return;
    if (notifying && characteristic != null) {
      try {
        await characteristic.setNotifyValue(false);
      } catch (_) {}
    }
    if (disconnect) {
      try {
        await device.disconnect();
      } catch (_) {}
    }
  }
}
