# GATT client

> Polish version: [../pl/gatt-client.md](../pl/gatt-client.md)

The app keeps one GATT client for the whole process. It connects to a single BLE peripheral, reads a configured characteristic, and pushes each parsed value to a broadcast `Stream<Item>`. The temperature store is the listener. Screens read the store, and they do not own the connection.

## Libraries

| Concern | Library | Role |
| --- | --- | --- |
| BLE GATT | [`flutter_blue_plus`](https://pub.dev/packages/flutter_blue_plus) 2.x (current stable 2.3.15) | Scan, connect, discover services, notify, read |
| Lifetime and access | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (current stable 3.5.0) | One client above the widget tree, one stream for the UI |

`flutter_blue_plus` is the maintained Flutter BLE plugin. The Android Bluetooth stack and iOS CoreBluetooth run the radio I/O on their own threads and deliver results to Dart through a platform channel. The client uses that channel from the main isolate, which is the isolate that runs `main()`.

Call `WidgetsFlutterBinding.ensureInitialized()` before any plugin API.

## Concurrency and lifetime

The client object is created once, on the main isolate, and lives as long as `ProviderScope`:

```dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MainApp()));
}

final gattClientProvider = Provider<GattClient>((ref) {
  final client = GattClient(config: ref.watch(gattConfigProvider));
  ref.onDispose(client.stop);
  return client;
});

final itemsProvider = StreamProvider<Item>((ref) {
  return ref.watch(gattClientProvider).items;
});
```

`gattClientProvider` is not `autoDispose`. Leaving a screen leaves the client, the timer, and the GATT subscription running. The temperature store's subscription lives with the store, not with a route. `ref.onDispose(client.stop)` runs when the scope is disposed.

`itemsProvider` exposes the latest item as an `AsyncValue<Item>`. The temperature store subscribes to `GattClient.items` for its own lifetime, specified in [temperature-store.md](temperature-store.md). Screens do not watch `itemsProvider`, and a screen never calls `start` or `stop`.

`GattConnector` starts the session. `gattConnectorProvider` is not `autoDispose`, and `MainApp` watches it, which calls `connector.run()`. The connector waits for the adapter to be on, scans with `withServices: [serviceUuid]` for up to 15 seconds, and calls `start` on the first device the scan reports. It does not filter by the advertised name. When that device disconnects, or a scan or a `start` fails, it waits 3 seconds and scans again. A scan that finds nothing in 15 seconds is the same path: wait 3 seconds, then scan again. `connector.stop()` sets the loop flag and stops the scan. It does not disconnect the client. `ref.onDispose(client.stop)` does that when the scope is disposed. On Android the scan passes `androidCheckLocationServices: false`, because the manifest declares `BLUETOOTH_SCAN` with `neverForLocation`.

Parsing runs on the main isolate. `_onBytes` records `DateTime.now()` and calls `Item.parse`. The payload is one byte, so the client does not send it to another isolate.

## Configuration

Service and characteristic identifiers are data, not literals inside the client:

```dart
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
```

The app's config is the Environmental Sensing service and the Temperature characteristic. The peripheral advertises as `E46 Temp`, and the characteristic supports read and notify, so a connected session uses notify and does not start the poll timer.

```dart
final gattConfigProvider = Provider<GattConfig>((ref) {
  return GattConfig(
    serviceUuid: Guid('181A'),
    characteristicUuid: Guid('2A6E'),
  );
});
```

`Item.parse` is the only place that interprets the payload. The caller supplies the arrival time; parse reads the temperature byte and stores that instant. A parse failure is an error event on the item stream. It does not disconnect the device.

## Payload

Each characteristic value is one sample: a single `uint8`, the temperature in whole degrees Celsius, 0–255. The peripheral sends that byte alone.

The client exposes each sample as an `Item` with the time the bytes arrived in the app. The value handler on the main isolate records `DateTime.now()` when `onValueReceived` delivers the payload, and passes that instant to `Item.parse` as `receivedAt`. Parse stores it as UTC. The timestamp is the app's arrival time, measured on the phone.

```dart
class Item {
  const Item({required this.timestamp, required this.temperatureC});

  /// When the sample arrived in the app, UTC.
  final DateTime timestamp;

  /// Whole degrees Celsius, as published.
  final int temperatureC;

  static Item parse(List<int> bytes, {required DateTime receivedAt}) {
    if (bytes.length != 1) {
      throw FormatException('expected 1 byte, got ${bytes.length}');
    }
    return Item(
      timestamp: receivedAt.toUtc(),
      temperatureC: bytes[0],
    );
  }
}
```

`temperatureC` is the reading as published. The client leaves the byte unchanged. A length other than 1 throws `FormatException`, which the client adds to the item stream. The session stays up.

## Update strategy

After connect and service discovery, the client picks one mode for the session:

1. **Notify or indicate.** Used when the characteristic property list contains `notify` or `indicate`. The peripheral pushes values. The client subscribes first, then enables the Client Characteristic Configuration Descriptor:
   ```dart
    final subscription = characteristic.onValueReceived.listen(_onBytes);
    device.cancelWhenDisconnected(subscription);
    await characteristic.setNotifyValue(true);
   ```

    `setNotifyValue(true)` writes notify (`0x0001`) or indicate (`0x0002`) from the characteristic properties. The client does not pass `forceIndications`. When both properties are present, `flutter_blue_plus` selects notify, matching CoreBluetooth.
2. **Poll.** Used when the characteristic is readable and has neither notify nor indicate. A `Timer.periodic` at `GattConfig.pollInterval` calls `characteristic.read()`. `onValueReceived` also emits read results, so the same `_onBytes` handler serves both modes. Overlapping reads are dropped: if a read is still in flight when the timer fires, that tick is skipped.

`lastValueStream` is not the session stream. It also emits local writes and replays the last value to each new listener.

## Session lifecycle

`start(BluetoothDevice device)` is serialized. A second `start` while a session is active throws `StateError`. The caller stops the current session first.

1. `device.connect(license: License.nonprofit)`. On Android, `flutter_blue_plus` then requests an MTU of 512, the default of `connect`. The client does not pass `mtu` and does not call `requestMtu`. The published value is one byte.
2. Wait until `device.connectionState` emits `BluetoothConnectionState.connected`.
3. `device.discoverServices()` and select the configured service and characteristic. A missing UUID adds a `GattConfigException` to the item stream and disconnects.
4. Listen to `connectionState`. On `disconnected` for this device, add a `GattDisconnectedException` to the item stream, cancel the timer and the value subscription, and drop the device. The plugin also cancels subscriptions registered with `cancelWhenDisconnected`.
5. Subscribe to `onValueReceived` with `cancelWhenDisconnected`, then pick the mode. Notify or indicate calls `setNotifyValue(true)`. Read-only starts the poll timer. A characteristic that is neither readable nor notifying adds a `GattConfigException` and disconnects.

`stop()`:

1. Cancels the timer and the value subscription.
2. Calls `setNotifyValue(false)` when notifications were enabled.
3. Calls `device.disconnect()`. The device is cleared first, so the connection listener does not also emit `GattDisconnectedException`.
4. Leaves the `StreamController` open so a later `start` can reuse it.

`stop()` is safe to call when no session is active.

The item stream is a broadcast stream. Listeners that subscribe mid-session receive only later events. The latest item is available from `itemsProvider`, which retains the last `AsyncValue`.

## Errors

Transport and protocol failures are added with `StreamController.addError`. The periodic loop continues after a single failed read or a single failed parse. The session ends on disconnect, on a missing characteristic, on a characteristic that is neither readable nor notifying, or on `stop()`.

| Failure | Stream event | Session |
| --- | --- | --- |
| `read()` throws | the thrown error | continues |
| `Item.parse` throws | the thrown error | continues |
| configured UUID missing | `GattConfigException` | stopped |
| characteristic neither readable nor notifying | `GattConfigException` | stopped |
| link drops | `GattDisconnectedException` | stopped |
| `start` called twice | `StateError` to the caller | unchanged |

## Platform requirements

Android, in `AndroidManifest.xml`, without using location (scan by BLE only):

```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
```

iOS, in `Info.plist`:

- `NSBluetoothAlwaysUsageDescription`

The app does not call a separate permission API. `flutter_blue_plus` requests the Android runtime permissions when the connector scans and when `start` connects. iOS shows the system prompt from `NSBluetoothAlwaysUsageDescription`, whose text is `Connects to the temperature sensor over Bluetooth.` There is no `bluetooth-central` background mode. An adapter state of `BluetoothAdapterState.unauthorized` means a permission is missing.

## Out of scope

- A device picker. The connector takes the first device that advertises the configured service.
- Starting or stopping a recording. The temperature store does that when the recording button toggles recording, specified in [temperature-store.md](temperature-store.md) and [temperature-dashboard.md](temperature-dashboard.md).
- Writing characteristics.
- More than one simultaneous peripheral.
- Updates while the app is suspended. An isolate does not keep the radio alive in the background. That requires the iOS `bluetooth-central` background mode and an Android foreground service, specified separately.

## Acceptance criteria

- The client is constructed from `gattClientProvider` under `ProviderScope`, and a route can be pushed and popped without cancelling the timer or the GATT subscription.
- A notifying characteristic produces an `Item` for each notification, with no poll timer running. `start` connects with `License.nonprofit`, and on Android the plugin requests an MTU of 512.
- One byte, a `uint8` temperature, becomes an `Item` whose `temperatureC` is that byte and whose `timestamp` is the UTC time those bytes arrived in the app. Any other length is an error on `itemsProvider`, and the session stays up.
- A read-only characteristic produces an `Item` on each poll interval, skipping a tick while a read is in flight.
- A failed read or parse is visible as an error on `itemsProvider`, and the next tick still runs.
- Disconnect and `stop()` both leave the adapter disconnected and emit no further items.
- `stop()` during an idle client completes without throwing.
