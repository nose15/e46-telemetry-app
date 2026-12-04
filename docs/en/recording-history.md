# Recording history

> Polish version: [../pl/recording-history.md](../pl/recording-history.md)

The recording history is a route pushed from the dashboard's history button. It lists past recordings and, when the user picks one, draws that recording on the temperature chart.

A past recording is a row whose `end_date` is set. The open recording stays on the dashboard chart. The list and the chart read the temperature store, specified in [temperature-store.md](temperature-store.md). The chart widget is `TemperatureChart`, specified in [temperature-dashboard.md](temperature-dashboard.md). The rows are the schema in [local-database.md](local-database.md).

Pushing either route leaves the dashboard mounted. Recording, the flush timer, and the GATT session keep running. Popping returns to the screen underneath.

## Libraries

| Concern | Library | Role |
| --- | --- | --- |
| Routes | Flutter | `Navigator.push` of a `MaterialPageRoute` on the root navigator |
| Lifetime and access | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (current stable 3.5.0) | Reads `recordingsProvider` and `temperatureSeriesProvider` |

No other package. The start time and the duration are formatted by `recordingStartLabel` and `recordingSubtitle` in `history_format.dart`. Colors come from the ambient `ColorScheme`.

## List

`RecordingHistoryScreen` is a scaffold with an app bar. The title is `Recordings`. The back button pops the route.

The body watches `recordingsProvider`. That stream is the past-recordings read: closed recordings, newest first. The open recording is absent.

| Provider state | Body |
| --- | --- |
| Loading, no value yet | A centered `CircularProgressIndicator` |
| Data with an empty list | The centered label `No recordings yet`, in `bodyLarge` and `colorScheme.onSurfaceVariant` |
| Error, no retained value | The same `No recordings yet` label |
| Data, or a retained value during a later error | A `ListView` of the summaries |

Each row is a `ListTile` whose key is the recording uuid.

| Slot | Text |
| --- | --- |
| Title | The local start time, `YYYY-MM-DD HH:mm`, 24-hour, zero-padded |
| Subtitle | The duration, then ` · ` (U+00B7), then the `datapoint_count` and the word ` samples` |

The duration is `H:MM:SS`. Hours are unpadded and may exceed 23. Minutes and seconds are two digits. A duration below one second is `0:00:00`. The count is the integer `datapoint_count`, with no grouping separator. A row for a recording that started at 00:03 local time, lasted 90 seconds, and stored 90 samples has the title `2026-11-29 00:03` and the subtitle `0:01:30 · 90 samples`. The year, month, and day come from that same local start.

The semantics label of the tile is the title, a comma, and the subtitle. A tap pushes `RecordingChartScreen` with that `RecordingSummary`. The tap does not start or stop recording and does not write a sample.

## Chart

`RecordingChartScreen` is a scaffold with an app bar. The title is the same local start string as the list row. The back button pops to the list.

The body is `SafeArea`, padded by 16 logical pixels, with one child:

```dart
TemperatureChart(query: SeriesQuery.recording(summary.uuid))
```

The chart fills the body under the app bar in both orientations. There is no recording button and no second chart. This is the recording mode of `TemperatureChart`: it plots the stored samples, with `minX` and `maxX` at the first and last point. It does not draw the live held line, it does not keep a two-minute window, it does not slide, and it draws no vertical grid. Empty, error, axis, gap, and tooltip behavior are that chart's recording behavior. The query reads that recording's datapoints, at most 500 points, as the store specifies. A downsampled series breaks the line where `gapBefore` is set. A raw series breaks it where two samples are more than five seconds apart.

The screen shows the summary it was given. It does not watch the live `Item` stream or the in-memory sample list. Samples that arrive while this route is visible are written into that list, which the home chart shows immediately, and they are inserted into the open recording when one is appending. They stay out of this chart until that insert has committed.

## Out of scope

- The recording toggle. It stays on the dashboard's recording button.
- Deleting a recording, renaming it, or editing a datapoint.
- Showing the open recording in the list. The dashboard chart is a two-minute window of the fixed-size sample list. This chart is one closed recording.
- Pinch zoom, panning, and any query other than `SeriesQuery.recording` of the picked uuid.
- Uploading or exporting the file.

## Acceptance criteria

- The dashboard history button pushes `RecordingHistoryScreen`. The dashboard stays mounted. Recording and the GATT session are unchanged.
- The list shows closed recordings, newest first, and omits a recording whose `end_date` is null.
- A row shows the local start as `YYYY-MM-DD HH:mm`, the duration as `H:MM:SS`, and the stored `datapoint_count`. An empty list shows `No recordings yet` and no `ListView`.
- Tapping a row pushes `RecordingChartScreen` for that uuid. The chart watches `SeriesQuery.recording` of that uuid and no other query. The app bar title is that row's start string.
- Back from the chart returns to the list. Back from the list returns to the dashboard, with the sign's temperature and recording color unchanged.
- Opening the list or the chart does not call `startRecording()`, `stopRecording()`, or `dispose()`, and it writes no sample.
