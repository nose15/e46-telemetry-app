# Temperature store

> Polish version: [../pl/temperature-store.md](../pl/temperature-store.md)

The app keeps one temperature store for the whole process. It listens to every `Item` on the GATT item stream. Each sample updates the current temperature and is written into a fixed-size list. That list is the series the home chart reads, and it updates on every sample. The chart paints a two-minute window of it, specified in [temperature-dashboard.md](temperature-dashboard.md). While recording is on, the store also holds those samples until the flush interval and inserts them into the recordings file. Widgets read the store. They do not read the GATT client.

Recording is a toggle, and it starts off. While it is off, the store still updates the current temperature and appends to the list, and it inserts nothing into SQLite. Turning recording on inserts a new recording, specified in [local-database.md](local-database.md). Turning it off closes that recording. The next on inserts a different recording. The toggle is the dashboard's recording button, specified in [temperature-dashboard.md](temperature-dashboard.md). A past recording is drawn by the screen in [recording-history.md](recording-history.md).

The store does not own the BLE connection. It only listens to `GattClient.items`, specified in [gatt-client.md](gatt-client.md). A GATT error or a disconnect does not turn recording on or off, and it does not clear the current temperature or the list.

## Libraries

| Concern | Library | Role |
| --- | --- | --- |
| Local database | [`drift`](https://pub.dev/packages/drift) 2.35.x (current stable 2.35.4), with `drift_dev` 2.35.x | The recordings schema, inserts, and chart queries. SQL runs through `package:sqlite3`, which drift already brings in |
| Database path | [`path_provider`](https://pub.dev/packages/path_provider) 2.x (current stable 2.1.6) and [`path`](https://pub.dev/packages/path) | `recordings.sqlite` under the application support directory, as [local-database.md](local-database.md) specifies |
| Lifetime and access | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (current stable 3.5.0) | One store above the widget tree, the current temperature, and one series stream per chart window |
| Chart rendering | [`fl_chart`](https://pub.dev/packages/fl_chart) 1.x (current stable 1.3.2) | Draws the series. The store does not import it |

The store opens a plain `NativeDatabase` on the recordings file, on the same isolate as the GATT subscription. A flush writes the samples that arrived in one 30-second interval, about 30 rows at the default poll, and a chart query returns at most 500 points.

Codegen uses `drift_dev` and `build_runner` as dev dependencies. `WidgetsFlutterBinding.ensureInitialized()` runs before `path_provider`, as it does before the GATT client.

## Concurrency and lifetime

The temperature store runs on the main isolate. It owns the GATT subscription, the current temperature, the sample list, the recording toggle, the flush timer, the pending batch, and `recordings.sqlite`. The GATT client already delivers `Item`s on that isolate, and a `Stream` subscription has to live there.

Database calls run one at a time, in the order the store started them. The first call of a store that is not recording closes an abandoned recording, specified below. `startRecording()`, `stopRecording()`, and flushes wait behind it. Chart queries wait behind an in-flight write so a reader never sees half a batch.

```dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MainApp()));
}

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
```

These providers are written by hand. The app does not use `riverpod_generator`.

`temperatureStoreProvider` is not `autoDispose`. The root widget watches it so the subscription and the timer exist before the first sample and survive route changes:

```dart
class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(temperatureStoreProvider);
    ref.watch(gattConnectorProvider);
    return const MaterialApp(
      home: Scaffold(body: TemperatureDashboard()),
    );
  }
}
```

A chart that is the first watcher would start collection late and drop samples already emitted on the broadcast item stream. The subscription still receives every item. Leaving a chart cancels that chart's series subscription and leaves the sample list and the database open.

`dispose()` cancels the flush timer and the item subscription, waits for a start or a stop already in progress, and then runs `stopRecording()` when a recording is still open. It then closes the recordings database. `ref.onDispose(store.dispose)` runs when the scope is disposed.

## Configuration

```dart
class TemperatureStoreConfig {
  const TemperatureStoreConfig({
    this.flushInterval = const Duration(seconds: 30),
  });

  static const int maxChartPoints = 500;

  final Duration flushInterval;
}
```

Tests may build a store with `NativeDatabase.memory()` for the recordings file.

## Sample list

`samples` is a `List<Item>` in the store. Its length is at most `maxChartPoints`, which is 500. A process start begins with an empty list and a null current temperature. Nothing is loaded from disk. A process kill drops the list.

Each data `Item` from the GATT client is appended. When the list is already at `maxChartPoints`, the oldest item is removed first. The list is not a SQLite table. Removing an item from it does not remove a datapoint that a flush already committed.

`currentTemperature` is the `temperatureC` of the last item in the list. It is not a database row. The stream replays the current value to each new listener. It stays null until the first sample. A GATT error does not clear it.

`SeriesQuery.latest()` returns every item currently in the list, in order, with `downsampled` false and `gapBefore` false. It emits on subscribe and again after each item the client delivers, whether or not recording is on. The home chart reads that series and paints a two-minute window of it.

## Recordings file

The only database file is `<application support>/recordings.sqlite`, opened by the store with the setup and the schema in [local-database.md](local-database.md). Inserts are ordinary appends. A recording keeps every flushed sample from the time it was opened until the time it was closed. The in-memory list is separate. A sample that was never flushed is only in that list.

When the store opens the file and recording is off, its first database call is the abandoned-close statement from that document. Store construction starts that way. The statement writes an `end_date` and writes no sample. It does not run while this process has a recording open.

## Recording gate

Recording starts off. `recording` is a broadcast stream of `RecordingStatus`. It emits the current status to each new listener. `enabled` is true only while a recording row is open.

```dart
class RecordingStatus {
  const RecordingStatus.off() : enabled = false, recordingId = null;

  const RecordingStatus.on(this.recordingId) : enabled = true;

  final bool enabled;

  /// The open recording's uuid. Null while [enabled] is false.
  final String? recordingId;
}

class RecordingSummary {
  const RecordingSummary({
    required this.uuid,
    required this.start,
    required this.end,
    required this.datapointCount,
    required this.duration,
  });

  final String uuid;
  final DateTime start;
  final DateTime end;
  final int datapointCount;
  final Duration duration;
}
```

`watchRecordings()` emits the current list on listen, then again after a recording is opened, after a recording is closed, and after a flush changes a `datapoint_count`. The list is the past-recordings read: `end_date` is not null, newest first. The open recording is omitted. Instants are UTC `DateTime`s converted from the stored microseconds. `duration` is the generated column.

`startRecording()`:

1. If recording is already on, or a start or a stop is already in progress, throw `StateError`.
2. Choose a new UUID version 4, lowercase, and a `start_date` of the UTC time of the call, in Unix microseconds.
3. Insert the recording. When it commits, emit `RecordingStatus.on(uuid)` and start appending items to the pending batch.
4. The future completes after that emit. If the insert throws, the status stays off, nothing is appended to the pending batch, and the error propagates to the caller.

Items that arrive before the insert commits still update the current temperature and are appended to `samples`. They are not added to the pending batch, and they are not kept for the new recording.

`stopRecording()`:

1. If a start or a stop is already in progress, throw `StateError`.
2. If recording is already off, the future completes without writing.
3. Stop appending to the pending batch immediately. Items that arrive from this moment still update the current temperature and are appended to `samples`, including items that arrive while the flush below is still running, and they are not added to the batch.
4. Wait for any flush already in flight, then flush the pending batch under the uuid that is still open.
5. Run the close statement. `end_date` is the UTC time `stopRecording()` was called, in Unix microseconds. The store raises that value to `start_date` or to the newest stored `timestamp` in the recording when either is later, so the check constraint holds.
6. After the close commits, emit `RecordingStatus.off()`. The future completes after that emit.

Until the close commits, `RecordingStatus.enabled` stays true. The recording button stays on `Stop recording` and ignores taps, as the dashboard specifies.

Each completed `startRecording()` inserts a new uuid. A later start does not clear `end_date` on an older row.

## Write path

The store subscribes to `GattClient.items` when it is constructed.

On a data event the store appends the `Item` to `samples` and sets `currentTemperature` from it. It does not write to SQLite on that event. While recording is on and still appending, it also appends the same `Item` to the pending batch. While recording is off, or after `stopRecording()` has stopped appending, the pending batch is left unchanged. The timestamp a later flush stores is `Item.timestamp`. The flush time is not a sample time.

On an error event it does nothing to the current temperature, the list, the batch, or the file, and it does not change the recording gate. Parse failures and disconnects stay on the GATT item stream, as the GATT client specifies. History already committed remains readable. The open recording stays open until `stopRecording()` or `dispose()`.

A `Timer.periodic` at `flushInterval` (30 seconds) inserts the pending batch. One flush runs at a time. A tick during a flush leaves the batch pending.

1. If the batch is empty, or no recording is open, the tick returns. Recording off leaves the batch empty, so the tick writes nothing.
2. The store keeps the batch until the commit finishes. It copies the items that are pending when the flush starts. An item that arrives during the insert stays in the batch when appending is still allowed.
3. It inserts that copy in one transaction. The timestamp and the temperature byte are stored unchanged. A throw rolls the transaction back, so a failed attempt writes no rows.
4. After the commit the store drops the copied prefix. A stop that has already stopped appending leaves a later item out of the batch. The item stays in `samples`.
5. The store refreshes every active `recording` subscription for that uuid, and every active `range` subscription. It also refreshes `watchRecordings()`, because `datapoint_count` changed. `latest` already moved when the item was appended.

A flush that throws leaves the batch in place. The next tick inserts it. The rows are written once, because the failed attempt did not commit. The timer logs that error. `stopRecording()` and `dispose()` surface it to the caller.

`stopRecording()` uses this same flush for the remainder, then closes the recording. `dispose()` cancels the timer and the item subscription, waits for a transition already in progress, runs `stopRecording()` when a recording is still open, and then closes the database. The last partial interval of an open recording is committed when the scope is disposed. If that flush throws, `dispose()` still closes the database and surfaces the error. A process kill before the next flush loses the unflushed batch and `samples`. The next launch runs the abandoned-close statement.

The pending batch is the unflushed part of the open recording. It is a list of the items that are waiting for that insert. Clearing it after a commit does not remove those items from `samples`.

## Chart windows

`fl_chart` 1.3 draws every `FlSpot` in one `CustomPainter` pass on the UI isolate. It does not decimate. A few hundred spots is a cheap rebuild. Line charts of several thousand spots have failed to paint the path on Impeller (fl_chart issues [1410](https://github.com/imaNNeo/fl_chart/issues/1410) and [1342](https://github.com/imaNNeo/fl_chart/issues/1342)), and the library author treats tens of thousands of spots as too many for that painter. A phone plot is about 300 to 400 logical pixels wide, so vertices past one per pixel do not change the line. Chart stacks that decimate for mobile (ApexCharts' `dataReducer`, Syncfusion's LTTB guidance) use a target around 400 to 500 points.

The store therefore returns at most **500** points from any query. `maxChartPoints` is 500. `maxPoints` is clamped to the range 1 through 500. `latest` is the fixed list, which is already that short, so the series contains every item in it. The home chart then shows a two-minute window of that series. `range` and `recording` read `recordings.sqlite`, and the store runs any reduction before it emits those series. Widgets watch `temperatureSeriesProvider` and build `FlSpot`s from the result. They do not page through the raw recording.

```dart
class SeriesQuery {
  const SeriesQuery.latest({this.maxPoints = TemperatureStoreConfig.maxChartPoints})
      : start = null,
        end = null,
        recordingId = null;

  const SeriesQuery.range({
    required DateTime this.start,
    required DateTime this.end,
    this.maxPoints = TemperatureStoreConfig.maxChartPoints,
  }) : recordingId = null;

  const SeriesQuery.recording(
    String this.recordingId, {
    this.maxPoints = TemperatureStoreConfig.maxChartPoints,
  }) : start = null,
       end = null;

  /// Inclusive, UTC. Null for [SeriesQuery.latest] and [SeriesQuery.recording].
  final DateTime? start;

  /// Exclusive, UTC. Null for [SeriesQuery.latest] and [SeriesQuery.recording].
  final DateTime? end;

  /// The recording to read. Null for [SeriesQuery.latest] and [SeriesQuery.range].
  final String? recordingId;

  final int maxPoints;
}

class TemperaturePoint {
  const TemperaturePoint({
    required this.timestamp,
    required this.temperatureC,
    this.gapBefore = false,
  });

  /// UTC instant copied from [Item.timestamp].
  final DateTime timestamp;

  /// Whole degrees Celsius, 0–255.
  final int temperatureC;

  /// True when this point starts a segment after a hole and the series was downsampled.
  final bool gapBefore;
}

class TemperatureSeries {
  const TemperatureSeries({
    required this.start,
    required this.end,
    required this.points,
    required this.downsampled,
  });

  final DateTime? start;
  final DateTime? end;

  /// Ascending by [TemperaturePoint.timestamp], length ≤ 500.
  final List<TemperaturePoint> points;

  /// True when LTTB reduced the rows in the window.
  final bool downsampled;
}
```

`SeriesQuery` implements value equality on `start`, `end`, `maxPoints`, and `recordingId`, so Riverpod reuses one series stream for the same window.

Three queries:

| Query | Rows read | Result |
| --- | --- | --- |
| `SeriesQuery.latest()` | `samples`, oldest to newest | Every item in the list. `downsampled` is false. `gapBefore` is false |
| `SeriesQuery.range(start:, end:)` | `datapoint` rows with `timestamp >= start` and `timestamp < end`, ordered by `timestamp`, then `id` | Every row when the count is ≤ `maxPoints`, with `downsampled` false. Otherwise the same segmented reduction as `recording`, with `downsampled` true |
| `SeriesQuery.recording(uuid)` | `datapoint` rows with that `recording_id`, ordered by `timestamp`, then `id` | Every row when the count is ≤ `maxPoints`, with `downsampled` false. Otherwise the segmented reduction below, with `downsampled` true |

`latest` reads `samples`. It is the series behind the home chart, including while recording is off and before a flush. The chart paints a two-minute window of it. `range` and `recording` read `recordings.sqlite`. A sample that has not been flushed is absent from those two. A uuid with no row yields an empty `points` list. An empty `recordingId` throws `ArgumentError` to that caller. `range` with `end <= start` throws `ArgumentError`.

A time window of committed samples uses `range`. Once that range holds 500 rows or fewer, the series is the raw samples, so a one-sample spike that downsampling removed is present again. One recording uses `recording`.

Downsampling is Largest-Triangle-Three-Buckets (Steinarsson, 2013). It keeps the first and last point of the window and picks the intermediate points that preserve the shape of the line, which is the reduction `fl_chart` leaves to the caller. It runs only when `maxPoints >= 3` and the window has more rows than `maxPoints`. A clamped `maxPoints` of 1 returns the newest row in the window. A value of 2 returns the first and the last.

`SeriesQuery.recording` and a `SeriesQuery.range` that has more rows than `maxPoints` do not run that reduction across a hole. The reduction walks the rows in order and starts a new segment when two consecutive timestamps differ by more than five seconds. That interval is `gapThreshold` in `lttb.dart`, the same duration as `TemperatureChart.gapThreshold`. When the row count is at most `maxPoints`, it returns every row with `gapBefore` false and `downsampled` false, and the recording chart applies the five-second rule itself. The live chart does not: it holds the previous value across the gap. When the row count is greater and `maxPoints` is 1, the result is the last raw row, `downsampled` is true, and `gapBefore` is false. When `maxPoints` is 2, the result is the first and the last raw row, `downsampled` is true, and `gapBefore` is true on the last row when those two rows are in different segments. When `maxPoints` is 3 or more:

1. Keep the first segment and the last segment. When the rows are one segment, that is a single keep. From the other segments, keep the longest until the kept count is `maxPoints`. Ties keep the earlier segment.
2. Give each kept segment one point, then distribute `maxPoints` minus that count by largest remainder on each kept segment's row count. A budget above the segment's row count is cut back to that count, and the freed points go to the kept segment that still has room and the most rows.
3. A segment whose budget is 1 contributes its first row. A budget of 2 contributes its first and its last. A budget of 3 or more is LTTB down to that budget.
4. If the window's first raw row or last raw row was dropped, replace the endpoint of its segment with that raw row. The result stays at or under `maxPoints`.
5. `gapBefore` is true on the first returned point of every segment except the first. `downsampled` is true.

The list delivered to a widget is already at most 500 points. The recording chart breaks the line on `gapBefore` when `downsampled` is true, specified in [temperature-dashboard.md](temperature-dashboard.md). The live chart ignores `gapBefore` and holds the previous value.

The recording chart maps each point onto a spot. The live chart inserts the held spots described in [temperature-dashboard.md](temperature-dashboard.md) instead of this list:

```dart
LineChartBarData(
  spots: [
    for (final point in series.points)
      FlSpot(
        point.timestamp.millisecondsSinceEpoch.toDouble(),
        point.temperatureC.toDouble(),
      ),
  ],
  dotData: const FlDotData(show: false),
)
```

`millisecondsSinceEpoch` is an integer well inside the 53-bit mantissa, so the double is the exact millisecond. `temperatureC` is a small integer and stays exact as a double. The chart chooses `minX`, `maxX`, `minY`, and `maxY`. On the live chart the window is two minutes and the Y range hugs the samples. On the recording chart `minX` and `maxX` are the first and last point. Both stay inside 0–255, as [temperature-dashboard.md](temperature-dashboard.md) specifies.

`latest` contains the items in `samples`, including items that have not been flushed. `range` and `recording` contain only committed datapoints. A disconnect leaves a gap in time, and the store does not insert a filler point. The live chart holds the previous value across that gap. The recording chart breaks the line there.

`watch` for `latest` emits the current list on subscribe, then again after each item from the client. `watch` for `range` and `recording` emits the current series on subscribe, then again after a flush that committed rows the query can see. The instantaneous reading is `currentTemperature`. The home chart is `latest`, not the GATT stream.

## Errors

| Failure | Current temperature and `samples` | Pending batch | File | Series stream |
| --- | --- | --- | --- | --- |
| Item while recording is off, or after stop has stopped appending | updated | unchanged | unchanged | `latest` updates. `range` and `recording` do not |
| GATT error event | kept | kept | unchanged | unchanged. The recording gate stays where it was |
| Flush throws, including `SQLITE_FULL` | kept | kept, retried on the next tick. The failed attempt committed nothing | last committed datapoints | last series stays. The timer logs the error. `stopRecording()` and `dispose()` surface it |
| `startRecording()` insert throws | unchanged by the failure | unchanged | no new recording row | status stays off, the error is thrown to the caller |
| `range` with `end <= start`, or `recording` with an empty id | unchanged | unchanged | unchanged | `ArgumentError` to that caller |
| `recording` uuid that matches no row | unchanged | unchanged | unchanged | empty `points` list |
| `dispose()` during an idle store | dropped with the store | empty | closed | closed |

A failed flush is not reported as an empty chart. The widget keeps the last `TemperatureSeries`.

## Out of scope

- The recording button and the live chart widget. Colors, gestures, axis labels, and gaps are specified in [temperature-dashboard.md](temperature-dashboard.md). The past-recording screen is specified in [recording-history.md](recording-history.md).
- Uploading or replicating the recordings file.
- Recording while the process is suspended. The GATT client already cannot keep the radio alive in the background. A kill while recording is on leaves the row open; the next launch closes it. `samples` does not survive that kill.
- More than one series source. The app has one peripheral.
- Changing a stored sample, deleting a recording, or writing anything other than an `Item` from the GATT stream. The schema defines the delete cascade; this store has no delete method.
- Decimating what is stored. `samples` and the recording hold raw samples. LTTB is applied on read of `range` and `recording`. `latest` is the list itself.
- A second SQLite file or a page-count ceiling. The recordings file is the append-only schema in [local-database.md](local-database.md).

## Acceptance criteria

- The store is constructed from `temperatureStoreProvider` under `ProviderScope`, the root widget watches that provider, and a route can be pushed and popped without cancelling the flush timer, the item subscription, `samples`, or an open recording.
- `samples` is a `List<Item>` of at most 500 items, and the current temperature is the last item's `temperatureC`. The only SQLite file the store opens is `recordings.sqlite`. A process start has an empty list and a null current temperature. `SeriesQuery.latest()` is that list.
- Recording starts off. An item that arrives while it is off, or after `stopRecording()` has stopped appending, updates the current temperature and is appended to `samples`, and is absent from the pending batch and from `datapoint`.
- `startRecording()` inserts one recording with a new lowercase uuid, a null `end_date`, and `datapoint_count` 0, then emits `RecordingStatus.on`. A second `startRecording()` while recording is on, or while a start or a stop is in progress, throws `StateError` and inserts no row. After `stopRecording()` completes, another `startRecording()` inserts a different uuid and leaves the previous `end_date` set. Items that arrive before the insert commits are in `samples` and not in that recording.
- `stopRecording()` flushes the pending batch into that recording, sets `end_date`, and emits `RecordingStatus.off()`. A later item is appended to `samples` and is absent from `datapoint`. `stopRecording()` while recording is already off completes without writing.
- On open, a recording left with a null `end_date` is closed by the abandoned-close statement and no datapoint is inserted for it.
- While recording is on, samples are appended to `samples` immediately and reach `datapoint` every 30 seconds, stamped with `Item.timestamp` and the original `temperatureC`, not with the time of the flush. A failed flush commits nothing and the next flush inserts that batch once. Once `samples` holds 500 items, the next item removes the oldest item from the list and leaves a flushed copy in its recording.
- A query returns at most 500 points. `latest` returns every item in `samples`, in order, and it updates when the client delivers an item. A range or a recording with more than 500 rows returns at most 500 committed points, including the first and the last raw timestamp in that window, with `downsampled` true. `gapBefore` is true on the first returned point of each segment after a gap of more than five seconds. `recording` returns only that recording's committed datapoints.
- The list delivered to a widget is a `TemperatureSeries` whose points are sorted by time and map onto `FlSpot` as specified above.
- Two widgets can watch two different `SeriesQuery` values at the same time, and disposing one widget cancels only that subscription.
- A GATT error or a disconnect leaves the current temperature, `samples`, and committed datapoints unchanged, and leaves the recording gate unchanged.
- A failed flush leaves the pending batch in place, and the next tick inserts it once.
- `dispose()` while recording is on runs `stopRecording()` and then closes the recordings database. `dispose()` with recording off and an empty batch completes without throwing.
