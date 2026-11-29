import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mobile_app/store/providers.dart';
import 'package:mobile_app/store/recording_status.dart';
import 'package:mobile_app/store/series.dart';
import 'package:mobile_app/store/temperature_store.dart';

/// Records start and stop calls; each call completes when the test says so.
class FakeStore implements TemperatureStore {
  int starts = 0;
  int stops = 0;
  Completer<void>? inFlight;

  @override
  Future<void> startRecording() {
    starts++;
    return (inFlight = Completer<void>()).future;
  }

  @override
  Future<void> stopRecording() {
    stops++;
    return (inFlight = Completer<void>()).future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Stream controllers behind every store provider a screen can watch.
class FakeStoreStreams {
  final store = FakeStore();
  final temperature = StreamController<int?>.broadcast();
  final status = StreamController<RecordingStatus>.broadcast();
  final recordings = StreamController<List<RecordingSummary>>.broadcast();
  final series = <SeriesQuery, StreamController<TemperatureSeries>>{};
  final watchedQueries = <SeriesQuery>[];

  StreamController<TemperatureSeries> seriesFor(SeriesQuery query) =>
      series.putIfAbsent(query, StreamController<TemperatureSeries>.broadcast);

  List<Override> get overrides => [
    temperatureStoreProvider.overrideWithValue(store),
    currentTemperatureProvider.overrideWith((ref) => temperature.stream),
    recordingProvider.overrideWith((ref) => status.stream),
    recordingsProvider.overrideWith((ref) => recordings.stream),
    temperatureSeriesProvider.overrideWith((ref, query) {
      watchedQueries.add(query);
      return seriesFor(query).stream;
    }),
  ];

  Widget wrap(Widget child) => ProviderScope(
    overrides: overrides,
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

final t0 = DateTime.utc(2026, 11, 29, 0, 3);

TemperatureSeries seriesOf(
  List<(int second, int temperature)> points, {
  bool downsampled = false,
  Set<int> gapsBefore = const {},
}) => TemperatureSeries(
  start: null,
  end: null,
  downsampled: downsampled,
  points: [
    for (final (second, temperature) in points)
      TemperaturePoint(
        timestamp: t0.add(Duration(seconds: second)),
        temperatureC: temperature,
        gapBefore: gapsBefore.contains(second),
      ),
  ],
);
