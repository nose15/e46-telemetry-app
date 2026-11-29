import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

part 'recordings_database.g.dart';

@DriftDatabase(include: {'recordings.drift'})
class RecordingsDatabase extends _$RecordingsDatabase {
  RecordingsDatabase(super.executor);

  /// Opens `<application support>/recordings.sqlite` with the documented pragmas.
  static Future<RecordingsDatabase> open() async {
    final directory = await getApplicationSupportDirectory();
    final file = File(p.join(directory.path, 'recordings.sqlite'));
    return RecordingsDatabase(
      NativeDatabase(file, setup: _setup),
    );
  }

  /// An in-memory database with the same schema, for tests.
  factory RecordingsDatabase.memory() {
    return RecordingsDatabase(NativeDatabase.memory(setup: _setup));
  }

  static void _setup(Database db) {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA synchronous = NORMAL');
    db.execute('PRAGMA foreign_keys = ON');
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Inserts one batch of samples in one transaction.
  Future<void> insertDatapoints(
    String recordingId,
    List<({int timestampMicros, int temperatureC})> samples,
  ) {
    return transaction(() async {
      await batch((b) {
        b.insertAll(
          datapoint,
          [
            for (final sample in samples)
              DatapointCompanion.insert(
                timestamp: sample.timestampMicros,
                temperature: sample.temperatureC,
                recordingId: recordingId,
              ),
          ],
        );
      });
    });
  }
}
