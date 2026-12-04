import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../diag/latency_diag.dart';

import 'gatt_client.dart';
import 'gatt_config.dart';
import 'gatt_connector.dart';
import 'item.dart';

final gattConfigProvider = Provider<GattConfig>((ref) {
  return GattConfig(
    serviceUuid: Guid('181A'),

    characteristicUuid: kLatencyDiag ? diagCharacteristicUuid : Guid('2A6E'),
  );
});

final gattClientProvider = Provider<GattClient>((ref) {
  final client = GattClient(config: ref.watch(gattConfigProvider));
  ref.onDispose(client.stop);
  return client;
});

final gattConnectorProvider = Provider<GattConnector>((ref) {
  final connector = GattConnector(
    client: ref.watch(gattClientProvider),
    config: ref.watch(gattConfigProvider),
  );
  ref.onDispose(connector.stop);
  connector.run();
  return connector;
});

final itemsProvider = StreamProvider<Item>((ref) {
  return ref.watch(gattClientProvider).items;
});
