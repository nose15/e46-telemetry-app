import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../gatt/providers.dart';
import 'recording_status.dart';
import 'series.dart';
import 'temperature_store.dart';
import 'temperature_store_config.dart';

final temperatureStoreProvider = Provider<TemperatureStore>((ref) {
  final store = TemperatureStore(
    items: ref.watch(gattClientProvider).items,
    config: const TemperatureStoreConfig(),
  );
  ref.onDispose(store.dispose);
  return store;
});

final currentTemperatureProvider = StreamProvider<int?>((ref) {
  return ref.watch(temperatureStoreProvider).currentTemperature;
});

final temperatureSeriesProvider =
    StreamProvider.family<TemperatureSeries, SeriesQuery>((ref, query) {
      return ref.watch(temperatureStoreProvider).watch(query);
    });

final recordingProvider = StreamProvider<RecordingStatus>((ref) {
  return ref.watch(temperatureStoreProvider).recording;
});

final recordingsProvider = StreamProvider<List<RecordingSummary>>((ref) {
  return ref.watch(temperatureStoreProvider).watchRecordings();
});
