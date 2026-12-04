# Local database

> Polish version: [../pl/local-database.md](../pl/local-database.md)

The app keeps one SQLite file on the device. A **recording** is one captured session. A **datapoint** is one temperature sample that belongs to that recording. The file is the record of those sessions. The temperature store, specified in [temperature-store.md](temperature-store.md), is the only reader and the only writer. Widgets talk to the store. The GATT client does not open the file. This document is the schema.

This is the only database. The store also keeps a fixed-size list of the latest samples in memory, and the home chart draws that list. The list is not a table in this file. On disk, SQLite gets the shape it is built for: append-only inserts, an integer rowid, a normal index for the read order, and foreign keys. Rows are not overwritten in place to recycle space.

Recording has a toggle. Turning it on inserts a new recording. Turning it off sets that recording's `end_date`. The next time the toggle is turned on, the store inserts another row with a new `uuid`. A row that already has an `end_date` stays closed. While the toggle is off, the store inserts no datapoints. The toggle is the dashboard's recording button, specified in [temperature-dashboard.md](temperature-dashboard.md). Past recordings are listed in [recording-history.md](recording-history.md).

The sample value and the sample time are the GATT `Item`: `temperature` is `Item.temperatureC`, and `timestamp` is `Item.timestamp`. Both are specified in [gatt-client.md](gatt-client.md).

## Libraries

| Concern | Library | Role |
| --- | --- | --- |
| Local database | [`drift`](https://pub.dev/packages/drift) 2.35.x (current stable 2.35.4), with `drift_dev` 2.35.x | Tables, the generated `duration` column, queries |
| Database path | [`path_provider`](https://pub.dev/packages/path_provider) 2.x (current stable 2.1.6) and [`path`](https://pub.dev/packages/path) | `recordings.sqlite` under the application support directory |
| SQLite on device | [`sqlite3`](https://pub.dev/packages/sqlite3) 3.x (current stable 3.9.2) | Bundles the native library that `NativeDatabase` opens on Android and iOS, through Dart build hooks |

SQL runs through `package:sqlite3`. Version 3.x ships SQLite with the app on its own, so the app does not depend on `sqlite3_flutter_libs`, which is obsolete with 3.x. Codegen uses `drift_dev` and `build_runner` as dev dependencies.

## File

The file is `<application support>/recordings.sqlite`. Drift opens it with foreign keys enforced. Drift already runs `PRAGMA foreign_keys = ON` when the database opens. The schema also sets:

```dart
NativeDatabase(
  file,
  setup: (db) {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA synchronous = NORMAL');
    db.execute('PRAGMA foreign_keys = ON');
  },
);
```

`synchronous = NORMAL` with WAL is the setting SQLite documents for application databases: a transaction that has committed survives process death. Schema `user_version` is 1. There is no `max_page_count`. A recording keeps every sample, so the file grows by ordinary inserts.

## Schema

```sql
CREATE TABLE recording (
  uuid TEXT NOT NULL PRIMARY KEY CHECK (length(uuid) = 36),
  start_date INTEGER NOT NULL,
  end_date INTEGER CHECK (end_date IS NULL OR end_date >= start_date),
  datapoint_count INTEGER NOT NULL DEFAULT 0 CHECK (datapoint_count >= 0),
  duration INTEGER GENERATED ALWAYS AS (
    CASE
      WHEN end_date IS NULL THEN NULL
      ELSE end_date - start_date
    END
  ) VIRTUAL
);

CREATE UNIQUE INDEX recording_one_open
  ON recording((1)) WHERE end_date IS NULL;

CREATE TABLE datapoint (
  id INTEGER PRIMARY KEY,
  timestamp INTEGER NOT NULL,
  temperature INTEGER NOT NULL CHECK (temperature BETWEEN 0 AND 255),
  recording_id TEXT NOT NULL REFERENCES recording(uuid) ON DELETE CASCADE
);

CREATE INDEX datapoint_by_recording_time
  ON datapoint(recording_id, timestamp, id);

CREATE TRIGGER datapoint_count_insert
AFTER INSERT ON datapoint
BEGIN
  UPDATE recording
  SET datapoint_count = datapoint_count + 1
  WHERE uuid = NEW.recording_id;
END;

CREATE TRIGGER datapoint_recording_open
BEFORE INSERT ON datapoint
WHEN (
  SELECT end_date FROM recording WHERE uuid = NEW.recording_id
) IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'recording is closed');
END;
```

`recording_one_open` indexes the constant `1` for every row whose `end_date` is null. A second open recording hits `SQLITE_CONSTRAINT`. A unique index on `end_date` alone would not do this: SQLite treats each null as distinct.

Drift tables describe the columns, including the virtual `duration` column. The partial index and the two triggers are created in `onCreate` with the SQL above.

## Recording

| Column | Type | Meaning |
| --- | --- | --- |
| `uuid` | text, primary key | UUID version 4, canonical 8-4-4-4-12, lowercase hex. The app assigns it when the recording is opened |
| `start_date` | integer | Unix microseconds, UTC, the instant the recording was opened |
| `end_date` | integer, null | Unix microseconds, UTC, the instant the recording was closed. Null while the recording is open |
| `datapoint_count` | integer | Number of `datapoint` rows for this recording. Starts at 0. The insert trigger advances it |
| `duration` | integer, null, generated | `end_date - start_date`, in microseconds. Null while `end_date` is null |

`start_date` and `end_date` are instants, stored as integers. They are not calendar dates and they are not ISO strings.

`duration` is optional because a recording that is still open has no end. The column is virtual: closing a recording writes `end_date`, and a read of `duration` returns the difference. An insert or update names `uuid`, `start_date`, `end_date`, and `datapoint_count`. It does not name `duration`.

`datapoint_count` is denormalized so a list of recordings can show the count without scanning `datapoint`. The trigger is the only writer after the insert of the recording row. The count and the rows stay in agreement because both change in the transaction that inserts the samples.

A recording is open when `end_date` is null. The partial index allows one open recording.

## Datapoint

| Column | Type | Meaning |
| --- | --- | --- |
| `id` | integer, primary key | SQLite row key. Insertion order across the file. The domain identity of a sample is `(recording_id, timestamp, id)` |
| `timestamp` | integer | Unix microseconds, UTC. `Item.timestamp` |
| `temperature` | integer | Whole degrees Celsius, the GATT `uint8`, 0–255. `Item.temperatureC`, stored unchanged |
| `recording_id` | text, foreign key | `recording.uuid`. `ON DELETE CASCADE` removes the samples with the recording |

`temperature` outside 0–255 fails the check constraint. `recording_id` that matches no recording fails the foreign key. A sample inserted into a recording that already has `end_date` fails `datapoint_recording_open`.

SQLite does not compare a sample's `timestamp` with its recording's `start_date` or `end_date`. The store inserts the sample time unchanged, including a time before `start_date`. On close it sets `end_date` to the later of the stop time, `start_date`, and the newest sample timestamp, so the recording's check constraint holds and `end_date` is not before the last sample.

## Writes

Open:

```sql
INSERT INTO recording (uuid, start_date, datapoint_count)
VALUES (?, ?, 0);
```

`start_date` is the UTC instant the session opens, in Unix microseconds. `end_date` stays null, so `duration` reads back as null and `datapoint_count` is 0. The store runs this statement from `startRecording()`, once each time recording is turned on, with a new `uuid`.

Append, in one transaction, one statement per sample or one batched insert:

```sql
INSERT INTO datapoint (timestamp, temperature, recording_id)
VALUES (?, ?, ?);
```

The trigger adds one to `datapoint_count` for each inserted row. A flush of many samples is still one transaction, so a reader never sees a count that disagrees with the rows.

Close:

```sql
UPDATE recording
SET end_date = ?
WHERE uuid = ? AND end_date IS NULL;
```

`end_date` is the UTC instant the session closes, in Unix microseconds, and it is greater than or equal to `start_date` and to every `timestamp` in that recording. After the update, `duration` reads back as `end_date - start_date`. The store runs this statement from `stopRecording()`, after the last datapoints of that recording have committed.

Close abandoned, when the store opens the file while recording is off. That is store construction. It does not run while this process has a recording open:

```sql
UPDATE recording
SET end_date = MAX(
  start_date,
  COALESCE(
    (SELECT MAX(timestamp) FROM datapoint WHERE recording_id = recording.uuid),
    start_date
  )
)
WHERE end_date IS NULL;
```

A process kill can leave `end_date` null. The toggle starts off, and the partial unique index allows only one such row, so the store closes that row before the user can turn recording on. The statement writes no datapoint. `end_date` is `start_date` when the recording has no samples, and the later of `start_date` and the newest sample otherwise.

Delete:

```sql
DELETE FROM recording WHERE uuid = ?;
```

The foreign key cascade deletes the datapoints. Deleting the open recording is allowed. The next open can then insert. No screen issues this delete. The statement is the schema's cascade.

A process kill drops the transaction that was in flight and keeps every transaction that committed.

## Reads

Recordings, newest first:

```sql
SELECT uuid, start_date, end_date, datapoint_count, duration
FROM recording
ORDER BY start_date DESC, uuid;
```

Past recordings, the list the history screen shows. The open recording is omitted:

```sql
SELECT uuid, start_date, end_date, datapoint_count, duration
FROM recording
WHERE end_date IS NOT NULL
ORDER BY start_date DESC, uuid;
```

Samples of one recording, in time order:

```sql
SELECT id, timestamp, temperature, recording_id
FROM datapoint
WHERE recording_id = ?
ORDER BY timestamp, id;
```

`duration` is microseconds. A length in seconds is `duration / 1000000.0`. An open recording yields null for `end_date` and for `duration`.

## Out of scope

- The flush interval, the in-memory sample list, the chart window, and downsampling. Those stay in [temperature-store.md](temperature-store.md). The store inserts a datapoint only while recording is on.
- The recording button and the live line chart. They are specified in [temperature-dashboard.md](temperature-dashboard.md). The past-recording screen is specified in [recording-history.md](recording-history.md).
- Uploading or replicating the file.
- Editing a stored temperature, or deleting one datapoint while leaving its recording in place.
- More than one open recording.

## Acceptance criteria

- The database file is `<application support>/recordings.sqlite`, opened with `foreign_keys = ON`, and `user_version` is 1.
- Inserting a recording stores the lowercase UUID, `start_date` in Unix microseconds, `datapoint_count` 0, a null `end_date`, and a null `duration`.
- A second recording inserted while one recording has a null `end_date` fails with a unique-constraint error. After the first recording is closed, another recording can be opened, and that insert uses a new `uuid`.
- The abandoned-close statement sets `end_date` on every row whose `end_date` was null, inserts no datapoint, and leaves `end_date >= start_date`. A recording with no datapoints gets `end_date = start_date`.
- Inserting a datapoint stores `timestamp` and the original `temperature` byte, and the recording's `datapoint_count` increases by one in that same transaction. A batch of N samples leaves the count larger by N.
- A `temperature` outside 0–255 is rejected. A `recording_id` with no recording is rejected. An insert into a recording that has `end_date` set is rejected, and the count stays unchanged.
- Setting `end_date` makes `duration` equal `end_date - start_date`. An open recording still returns null for both.
- Deleting a recording deletes its datapoints. A following read of that `recording_id` returns no rows.
- A committed transaction is still present after the process is killed. A transaction that had not committed is absent.
