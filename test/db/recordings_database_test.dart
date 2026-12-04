import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/db/recordings_database.dart';

const uuidA = '0f8fad5b-d9cb-469f-a165-70867728950e';
const uuidB = '7c9e6679-7425-40de-944b-e07fc1f90ae7';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late RecordingsDatabase db;

  setUp(() => db = RecordingsDatabase.memory());
  tearDown(() => db.close());

  Future<RecordingData> row(String uuid) =>
      db.recordingByUuid(uuid).getSingle();

  test('foreign keys are on and user_version is 1', () async {
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(fk.data.values.single, 1);
    expect(version.data.values.single, 1);
  });

  test(
    'opening stores the uuid, start, count 0, and null end and duration',
    () async {
      await db.openRecording(uuidA, 1000);
      final r = await row(uuidA);
      expect(r.uuid, uuidA);
      expect(r.startDate, 1000);
      expect(r.datapointCount, 0);
      expect(r.endDate, isNull);
      expect(r.duration, isNull);
    },
  );

  test('a second open recording fails the partial unique index', () async {
    await db.openRecording(uuidA, 1000);
    expect(
      () => db.openRecording(uuidB, 2000),
      throwsA(isA<SqliteException>()),
    );
    await db.closeRecording(1500, uuidA);
    await db.openRecording(uuidB, 2000);
    expect((await row(uuidB)).endDate, isNull);
    expect((await row(uuidA)).endDate, 1500);
  });

  test('closing makes duration end minus start', () async {
    await db.openRecording(uuidA, 1000);
    await db.closeRecording(91000, uuidA);
    final r = await row(uuidA);
    expect(r.endDate, 91000);
    expect(r.duration, 90000);
  });

  test('abandoned close uses the newest sample or the start', () async {
    await db.openRecording(uuidA, 1000);
    await db.insertDatapoints(uuidA, [
      (timestampMicros: 1500, temperatureC: 20),
      (timestampMicros: 4000, temperatureC: 21),
    ]);
    await db.closeAbandoned();
    final a = await row(uuidA);
    expect(a.endDate, 4000);
    expect(a.datapointCount, 2);

    await db.openRecording(uuidB, 9000);
    await db.closeAbandoned();
    expect((await row(uuidB)).endDate, 9000);
  });

  test('a batch of N advances the count by N in one transaction', () async {
    await db.openRecording(uuidA, 0);
    await db.insertDatapoints(uuidA, [
      for (var i = 0; i < 30; i++) (timestampMicros: i, temperatureC: i),
    ]);
    expect((await row(uuidA)).datapointCount, 30);
    final samples = await db.samplesOfRecording(uuidA).get();
    expect(samples.map((s) => s.temperature), List.generate(30, (i) => i));
  });

  test('out-of-range temperature, unknown recording, and closed recording '
      'are rejected', () async {
    await db.openRecording(uuidA, 0);
    expect(
      () =>
          db.insertDatapoints(uuidA, [(timestampMicros: 1, temperatureC: 256)]),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () =>
          db.insertDatapoints(uuidB, [(timestampMicros: 1, temperatureC: 20)]),
      throwsA(isA<SqliteException>()),
    );
    await db.closeRecording(10, uuidA);
    expect(
      () =>
          db.insertDatapoints(uuidA, [(timestampMicros: 5, temperatureC: 20)]),
      throwsA(isA<SqliteException>()),
    );
    expect((await row(uuidA)).datapointCount, 0);
  });

  test('deleting a recording cascades to its datapoints', () async {
    await db.openRecording(uuidA, 0);
    await db.insertDatapoints(uuidA, [(timestampMicros: 1, temperatureC: 20)]);
    await db.deleteRecording(uuidA);
    expect(await db.samplesOfRecording(uuidA).get(), isEmpty);
  });

  test('a committed transaction survives reopening the file', () async {
    final dir = await Directory.systemTemp.createTemp('recordings');
    final file = File('${dir.path}/recordings.sqlite');
    var fileDb = RecordingsDatabase(NativeDatabase(file));
    await fileDb.openRecording(uuidA, 0);
    await fileDb.insertDatapoints(uuidA, [
      (timestampMicros: 1, temperatureC: 20),
    ]);
    await fileDb.close();

    fileDb = RecordingsDatabase(NativeDatabase(file));
    expect((await fileDb.recordingByUuid(uuidA).getSingle()).datapointCount, 1);
    await fileDb.close();
    await dir.delete(recursive: true);
  });
}
