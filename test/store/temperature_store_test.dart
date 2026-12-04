import 'dart:async';

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/db/recordings_database.dart';
import 'package:mobile_app/gatt/item.dart';
import 'package:mobile_app/store/recording_status.dart';
import 'package:mobile_app/store/series.dart';
import 'package:mobile_app/store/temperature_store.dart';
import 'package:mobile_app/store/temperature_store_config.dart';

class FailingBatches extends QueryInterceptor {
  bool fail = false;

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) {
    if (fail) throw StateError('disk full');
    return executor.runBatched(statements);
  }
}

final t0 = DateTime.utc(2026, 11, 29, 0, 3);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late StreamController<Item> gatt;
  late RecordingsDatabase db;
  late FailingBatches interceptor;
  late DateTime now;
  late TemperatureStore store;
  var nextUuid = 0;

  Item item(int second, int temperature) => Item(
    timestamp: t0.add(Duration(seconds: second)),
    temperatureC: temperature,
  );

  Future<void> deliver(Item value) async {
    gatt.add(value);
    await pumpEventQueue();
  }

  setUp(() {
    gatt = StreamController<Item>.broadcast();
    interceptor = FailingBatches();
    db = RecordingsDatabase(NativeDatabase.memory().interceptWith(interceptor));
    now = t0;
    nextUuid = 0;
    store = TemperatureStore(
      items: gatt.stream,
      config: const TemperatureStoreConfig(flushInterval: Duration(hours: 1)),
      openDatabase: () async => db,
      clock: () => now,
      newUuid: () =>
          '00000000-0000-4000-8000-${(nextUuid++).toString().padLeft(12, '0')}',
    );
  });

  tearDown(() async {
    await store.dispose();
    await gatt.close();
  });

  Future<List<DatapointData>> datapoints() => db.select(db.datapoint).get();

  test('an item while recording is off updates the current temperature and '
      'latest, and writes nothing', () async {
    final temperatures = <int?>[];
    final series = <TemperatureSeries>[];
    final subs = [
      store.currentTemperature.listen(temperatures.add),
      store.watch(const SeriesQuery.latest()).listen(series.add),
    ];
    await pumpEventQueue();

    await deliver(item(0, 21));

    expect(temperatures, [null, 21]);
    expect(series.last.points.single.temperatureC, 21);
    expect(series.last.downsampled, isFalse);
    expect(store.samples, hasLength(1));
    expect(store.pendingBatch, isEmpty);
    await store.flush();
    expect(await datapoints(), isEmpty);
    for (final s in subs) {
      await s.cancel();
    }
  });

  test('samples hold at most 500 items and drop the oldest', () async {
    for (var i = 0; i < 501; i++) {
      gatt.add(item(i, i % 256));
    }
    await pumpEventQueue();
    expect(store.samples, hasLength(500));
    expect(store.samples.first.timestamp, t0.add(const Duration(seconds: 1)));
    expect(store.samples.last.timestamp, t0.add(const Duration(seconds: 500)));
  });

  test(
    'recording appends to the batch and flushes with Item.timestamp',
    () async {
      await store.startRecording();
      final status = await store.recording.first;
      expect(status.enabled, isTrue);
      final uuid = status.recordingId!;

      await deliver(item(1, 20));
      await deliver(item(2, 22));
      expect(store.pendingBatch, hasLength(2));
      expect(await datapoints(), isEmpty);

      now = t0.add(const Duration(minutes: 10));
      await store.flush();

      final rows = await datapoints();
      expect(rows.map((r) => r.temperature), [20, 22]);
      expect(
        rows.first.timestamp,
        t0.add(const Duration(seconds: 1)).microsecondsSinceEpoch,
      );
      expect(rows.every((r) => r.recordingId == uuid), isTrue);
      expect(store.pendingBatch, isEmpty);
    },
  );

  test(
    'a full sample list still keeps a flushed copy in the recording',
    () async {
      await store.startRecording();
      for (var i = 0; i < 600; i++) {
        gatt.add(item(i, i % 256));
      }
      await pumpEventQueue();
      await store.flush();
      expect(store.samples, hasLength(500));
      expect(await datapoints(), hasLength(600));
    },
  );

  test(
    'start and stop use a new uuid each time and close the previous row',
    () async {
      await store.startRecording();
      final first = (await store.recording.first).recordingId!;
      expect(() => store.startRecording(), throwsStateError);

      await deliver(item(1, 20));
      now = t0.add(const Duration(seconds: 2));
      await store.stopRecording();
      expect((await store.recording.first).enabled, isFalse);

      await store.startRecording();
      final second = (await store.recording.first).recordingId!;
      expect(second, isNot(first));

      final closed = await db.recordingByUuid(first).getSingle();
      expect(closed.endDate, isNotNull);
      expect(closed.datapointCount, 1);
      expect((await db.recordingByUuid(second).getSingle()).endDate, isNull);
    },
  );

  test('a second start while starting throws and inserts no row', () async {
    final starting = store.startRecording();
    expect(() => store.startRecording(), throwsStateError);
    await starting;
    expect(await db.allRecordings().get(), hasLength(1));
  });

  test(
    'items before the insert commits are not in the new recording',
    () async {
      final starting = store.startRecording();
      gatt.add(item(0, 30));
      await starting;
      await deliver(item(1, 31));
      await store.stopRecording();
      final rows = await datapoints();
      expect(rows.map((r) => r.temperature), [31]);
      expect(store.samples.map((s) => s.temperatureC), [30, 31]);
    },
  );

  test('items after stop stay in samples only', () async {
    await store.startRecording();
    await deliver(item(1, 20));
    await store.stopRecording();
    await deliver(item(2, 25));
    expect(store.samples.last.temperatureC, 25);
    expect(store.pendingBatch, isEmpty);
    expect((await datapoints()).map((r) => r.temperature), [20]);
  });

  test('stop while off completes without writing', () async {
    await store.stopRecording();
    expect(await db.allRecordings().get(), isEmpty);
  });

  test(
    'a failed flush keeps the batch and the retry inserts it once',
    () async {
      await store.startRecording();
      await deliver(item(1, 20));
      interceptor.fail = true;
      await expectLater(store.flush(), throwsStateError);
      expect(store.pendingBatch, hasLength(1));
      expect(store.samples, hasLength(1));

      interceptor.fail = false;
      await deliver(item(2, 21));
      await store.flush();
      await store.flush();
      expect((await datapoints()).map((r) => r.temperature), [20, 21]);
    },
  );

  test('recording reads only that recording and keeps its last series on a '
      'failed flush', () async {
    await store.startRecording();
    final uuid = (await store.recording.first).recordingId!;
    await deliver(item(1, 20));
    await store.stopRecording();

    await store.startRecording();
    await deliver(item(10, 40));

    final series = <TemperatureSeries>[];
    final sub = store.watch(SeriesQuery.recording(uuid)).listen(series.add);
    await pumpEventQueue();
    expect(series.single.points.map((p) => p.temperatureC), [20]);

    interceptor.fail = true;
    await expectLater(store.flush(), throwsStateError);
    await pumpEventQueue();
    expect(series, hasLength(1));
    await sub.cancel();
    interceptor.fail = false;
  });

  test('dispose surfaces a flush error and still closes', () async {
    await store.startRecording();
    await deliver(item(1, 20));
    interceptor.fail = true;
    await expectLater(store.dispose(), throwsStateError);
    interceptor.fail = false;
  });

  test('two queries dispose independently', () async {
    final a = <TemperatureSeries>[];
    final b = <TemperatureSeries>[];
    final subA = store.watch(const SeriesQuery.latest()).listen(a.add);
    final subB = store
        .watch(const SeriesQuery.latest(maxPoints: 10))
        .listen(b.add);
    await pumpEventQueue();
    await subA.cancel();
    await deliver(item(0, 20));
    expect(a, hasLength(1));
    expect(b, hasLength(2));
    await subB.cancel();
  });

  test('invalid queries throw ArgumentError', () {
    expect(
      () => store.watch(const SeriesQuery.recording('')),
      throwsArgumentError,
    );
    expect(
      () => store.watch(SeriesQuery.range(start: t0, end: t0)),
      throwsArgumentError,
    );
  });

  test('an unknown recording yields an empty series', () async {
    final series = await store
        .watch(
          const SeriesQuery.recording('ffffffff-ffff-4fff-8fff-ffffffffffff'),
        )
        .first;
    expect(series.points, isEmpty);
  });

  test('watchRecordings lists closed recordings newest first', () async {
    await store.startRecording();
    await store.stopRecording();
    now = t0.add(const Duration(minutes: 1));
    await store.startRecording();
    await store.stopRecording();
    await store.startRecording();

    final list = await store.watchRecordings().first;
    expect(list, hasLength(2));
    expect(list.first.start.isAfter(list.last.start), isTrue);
  });

  test('a GATT error leaves state and the recording gate unchanged', () async {
    await store.startRecording();
    await deliver(item(1, 20));
    gatt.addError(Exception('link dropped'));
    await pumpEventQueue();
    expect(store.samples, hasLength(1));
    expect(store.pendingBatch, hasLength(1));
    expect((await store.recording.first).enabled, isTrue);
  });

  test('dispose while recording flushes and closes the recording', () async {
    final dir = await Directory.systemTemp.createTemp('store');
    final file = File('${dir.path}/recordings.sqlite');
    final fileGatt = StreamController<Item>.broadcast();
    final fileStore = TemperatureStore(
      items: fileGatt.stream,
      config: const TemperatureStoreConfig(flushInterval: Duration(hours: 1)),
      openDatabase: () async => RecordingsDatabase(NativeDatabase(file)),
    );
    await fileStore.startRecording();
    final uuid = (await fileStore.recording.first).recordingId!;
    fileGatt.add(item(1, 20));
    await pumpEventQueue();
    await fileStore.dispose();

    final reopened = RecordingsDatabase(NativeDatabase(file));
    final row = await reopened.recordingByUuid(uuid).getSingle();
    expect(row.endDate, isNotNull);
    expect(row.datapointCount, 1);
    await reopened.close();
    await fileGatt.close();
    await dir.delete(recursive: true);
  });

  test('construction closes an abandoned recording', () async {
    final abandonedDb = RecordingsDatabase.memory();
    await abandonedDb.openRecording('11111111-1111-4111-8111-111111111111', 5);
    final other = TemperatureStore(
      items: const Stream.empty(),
      openDatabase: () async => abandonedDb,
    );
    final list = await other.watchRecordings().first;
    expect(
      list.single.end,
      DateTime.fromMicrosecondsSinceEpoch(5, isUtc: true),
    );
    expect(list.single.datapointCount, 0);
    await other.dispose();
  });

  test('recording status starts off', () async {
    expect(await store.recording.first, isA<RecordingStatus>());
    expect((await store.recording.first).enabled, isFalse);
  });
}
