import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

import '../db/recordings_database.dart';
import '../gatt/item.dart';
import 'lttb.dart';
import 'recording_status.dart';
import 'series.dart';
import 'temperature_store_config.dart';

typedef DatabaseOpener = Future<RecordingsDatabase> Function();

class TemperatureStore {
  TemperatureStore({
    required Stream<Item> items,
    this.config = const TemperatureStoreConfig(),
    DatabaseOpener? openDatabase,
    DateTime Function()? clock,
    String Function()? newUuid,
  }) : _clock = clock ?? DateTime.now,
       _newUuid = newUuid ?? uuidV4 {
    _database = (openDatabase ?? RecordingsDatabase.open)();
    _tail = _database.then((db) => db.closeAbandoned()).then((_) {});
    _itemSubscription = items.listen(_onItem, onError: (_) {});
    _flushTimer = Timer.periodic(config.flushInterval, (_) => _onTick());
  }

  final TemperatureStoreConfig config;
  final DateTime Function() _clock;
  final String Function() _newUuid;

  late final Future<RecordingsDatabase> _database;
  late Future<void> _tail;
  late final StreamSubscription<Item> _itemSubscription;
  late final Timer _flushTimer;

  final List<Item> _samples = [];
  int? _currentTemperature;
  final _samplesChanged = StreamController<void>.broadcast(sync: true);

  RecordingStatus _status = const RecordingStatus.off();
  final _statusChanged = StreamController<RecordingStatus>.broadcast();
  String? _openUuid;
  int? _openStartMicros;
  bool _appending = false;
  Future<void>? _transition;

  final List<Item> _pending = [];
  Future<void>? _flushInFlight;

  final _datapointsChanged = StreamController<String>.broadcast();
  final _recordingsChanged = StreamController<void>.broadcast();

  bool _disposed = false;

  /// The newest samples from the GATT client, oldest first, at most
  /// [TemperatureStoreConfig.maxChartPoints].
  List<Item> get samples => List.unmodifiable(_samples);

  /// Items waiting for the next flush.
  List<Item> get pendingBatch => List.unmodifiable(_pending);

  Stream<int?> get currentTemperature =>
      _replaying(() => _currentTemperature, _samplesChanged.stream.map((_) {
        return _currentTemperature;
      }));

  Stream<RecordingStatus> get recording =>
      _replaying(() => _status, _statusChanged.stream);

  Stream<TemperatureSeries> watch(SeriesQuery query) {
    if (query.isLatest) {
      return _replaying(_latestSeries, _samplesChanged.stream.map((_) {
        return _latestSeries();
      }));
    }
    final recordingId = query.recordingId;
    if (recordingId != null) {
      if (recordingId.isEmpty) {
        throw ArgumentError.value(recordingId, 'recordingId', 'is empty');
      }
      return _querying(
        () => _recordingSeries(recordingId, query.clampedMaxPoints),
        _datapointsChanged.stream.where((uuid) => uuid == recordingId),
      );
    }
    final start = query.start!;
    final end = query.end!;
    if (!end.isAfter(start)) {
      throw ArgumentError('range end must be after start');
    }
    return _querying(
      () => _rangeSeries(start, end, query.clampedMaxPoints),
      _datapointsChanged.stream,
    );
  }

  Stream<List<RecordingSummary>> watchRecordings() {
    return _querying(_pastRecordings, _recordingsChanged.stream);
  }

  Future<void> startRecording() {
    if (_status.enabled || _transition != null) {
      throw StateError('recording is already on or changing');
    }
    final future = _start();
    _trackTransition(future);
    return future;
  }

  Future<void> stopRecording() {
    if (_transition != null) {
      throw StateError('recording is changing');
    }
    if (!_status.enabled) return Future.value();
    final future = _stop();
    _trackTransition(future);
    return future;
  }

  void _trackTransition(Future<void> future) {
    late final Future<void> tracked;
    tracked = future.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_transition, tracked)) _transition = null;
    });
    _transition = tracked;
  }

  /// Inserts the pending batch into the open recording.
  Future<void> flush() async {
    final inFlight = _flushInFlight;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
    }
    final run = _flushOnce();
    _flushInFlight = run;
    try {
      await run;
    } finally {
      if (identical(_flushInFlight, run)) _flushInFlight = null;
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _flushTimer.cancel();
    await _itemSubscription.cancel();
    Object? failure;
    StackTrace? failureStack;
    try {
      final transition = _transition;
      if (transition != null) {
        try {
          await transition;
        } catch (_) {}
      }
      if (_status.enabled) await stopRecording();
    } catch (error, stackTrace) {
      failure = error;
      failureStack = stackTrace;
    }
    try {
      await _tail;
    } catch (_) {}
    await (await _database).close();
    await _samplesChanged.close();
    await _statusChanged.close();
    await _datapointsChanged.close();
    await _recordingsChanged.close();
    if (failure != null) Error.throwWithStackTrace(failure, failureStack!);
  }

  void _onItem(Item item) {
    if (_samples.length >= TemperatureStoreConfig.maxChartPoints) {
      _samples.removeAt(0);
    }
    _samples.add(item);
    _currentTemperature = item.temperatureC;
    if (_appending) _pending.add(item);
    _samplesChanged.add(null);
  }

  void _onTick() {
    if (_flushInFlight != null || _pending.isEmpty) return;
    flush().catchError((Object error, StackTrace stackTrace) {
      developer.log(
        'flush failed, batch kept for the next tick',
        name: 'TemperatureStore',
        error: error,
        stackTrace: stackTrace,
      );
    });
  }

  Future<void> _start() async {
    final uuid = _newUuid();
    final startMicros = _clock().toUtc().microsecondsSinceEpoch;
    await _run((db) => db.openRecording(uuid, startMicros));
    _openUuid = uuid;
    _openStartMicros = startMicros;
    _appending = true;
    _setStatus(RecordingStatus.on(uuid));
    _recordingsChanged.add(null);
  }

  Future<void> _stop() async {
    _appending = false;
    final endMicros = _clock().toUtc().microsecondsSinceEpoch;
    await flush();
    final uuid = _openUuid!;
    final startMicros = _openStartMicros!;
    await _run((db) async {
      final newest = await db.newestTimestamp(uuid).getSingleOrNull();
      final endDate = [endMicros, startMicros, ?newest].reduce(max);
      await db.closeRecording(endDate, uuid);
    });
    _openUuid = null;
    _openStartMicros = null;
    _pending.clear();
    _setStatus(const RecordingStatus.off());
    _recordingsChanged.add(null);
  }

  Future<void> _flushOnce() async {
    final uuid = _openUuid;
    if (uuid == null || _pending.isEmpty) return;
    final count = _pending.length;
    final batch = [
      for (final item in _pending.take(count))
        (
          timestampMicros: item.timestamp.microsecondsSinceEpoch,
          temperatureC: item.temperatureC,
        ),
    ];
    await _run((db) => db.insertDatapoints(uuid, batch));
    _pending.removeRange(0, count);
    _datapointsChanged.add(uuid);
    _recordingsChanged.add(null);
  }

  void _setStatus(RecordingStatus status) {
    _status = status;
    _statusChanged.add(status);
  }

  /// Runs database calls one at a time, in the order they were started.
  Future<T> _run<T>(Future<T> Function(RecordingsDatabase db) action) {
    final result = _tail.then((_) async => action(await _database));
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  TemperatureSeries _latestSeries() => TemperatureSeries(
    start: null,
    end: null,
    points: [
      for (final item in _samples)
        TemperaturePoint(
          timestamp: item.timestamp,
          temperatureC: item.temperatureC,
        ),
    ],
    downsampled: false,
  );

  Future<TemperatureSeries> _recordingSeries(String uuid, int maxPoints) async {
    final rows = await _run((db) => db.samplesOfRecording(uuid).get());
    final reduced = reduceSegmented(_points(rows), maxPoints);
    return TemperatureSeries(
      start: null,
      end: null,
      points: reduced.points,
      downsampled: reduced.downsampled,
    );
  }

  Future<TemperatureSeries> _rangeSeries(
    DateTime start,
    DateTime end,
    int maxPoints,
  ) async {
    final rows = await _run(
      (db) => db
          .samplesInRange(
            start.toUtc().microsecondsSinceEpoch,
            end.toUtc().microsecondsSinceEpoch,
          )
          .get(),
    );
    final reduced = reduceSegmented(_points(rows), maxPoints);
    return TemperatureSeries(
      start: start.toUtc(),
      end: end.toUtc(),
      points: reduced.points,
      downsampled: reduced.downsampled,
    );
  }

  Future<List<RecordingSummary>> _pastRecordings() async {
    final rows = await _run((db) => db.pastRecordings().get());
    return [
      for (final row in rows)
        RecordingSummary(
          uuid: row.uuid,
          start: _utc(row.startDate),
          end: _utc(row.endDate!),
          datapointCount: row.datapointCount,
          duration: Duration(microseconds: row.duration!),
        ),
    ];
  }

  static List<TemperaturePoint> _points(List<DatapointData> rows) => [
    for (final row in rows)
      TemperaturePoint(
        timestamp: _utc(row.timestamp),
        temperatureC: row.temperature,
      ),
  ];

  static DateTime _utc(int micros) =>
      DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);

  /// Emits [current] on listen, then every value of [changes].
  static Stream<T> _replaying<T>(T Function() current, Stream<T> changes) {
    return Stream.multi((controller) {
      controller.add(current());
      final subscription = changes.listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  /// Runs [query] on listen and again on each event of [refresh].
  static Stream<T> _querying<T>(
    Future<T> Function() query,
    Stream<Object?> refresh,
  ) {
    return Stream.multi((controller) {
      Future<void> emit() async {
        try {
          final value = await query();
          if (!controller.isClosed) controller.add(value);
        } catch (error, stackTrace) {
          if (!controller.isClosed) controller.addError(error, stackTrace);
        }
      }

      emit();
      final subscription = refresh.listen(
        (_) => emit(),
        onDone: controller.close,
      );
      controller.onCancel = subscription.cancel;
    });
  }
}

/// A random UUID version 4, lowercase, canonical 8-4-4-4-12.
String uuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
