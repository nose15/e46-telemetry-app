# Temperature dashboard

> Polish version: [../pl/temperature-dashboard.md](../pl/temperature-dashboard.md)

The dashboard is the body of the home in the main tree. It stays mounted for the life of `MainApp`. It shows the current temperature as a large sign, the recent history as a straight line chart, and a recording button that toggles recording.

The history is a `TemperatureSeries` from `temperatureSeriesProvider`, specified in [temperature-store.md](temperature-store.md). The sign is `currentTemperatureProvider` from that same store. The dashboard does not watch the GATT client. The home chart is the store's fixed-size sample list, and both the sign and the chart move on each sample from that client. Past recordings are a separate route, specified in [recording-history.md](recording-history.md).

```
Portrait                              Landscape
┌──────────────────────────┐          ┌────────────┬─────────────────────┐
│          21°C          H │          │            │                   H │
│                          │          │    21°C    │                     │
│  ┌────────────────────┐  │          │  [● Rec]   │      line chart     │
│  │     line chart     │  │          │            │                     │
│  └────────────────────┘  │          └────────────┴─────────────────────┘
│         [● Rec]          │
└──────────────────────────┘
```

`21°C` is the sign. `[● Rec]` is the recording button. `H` is the history button, which pushes the recordings route. In portrait the sign is centered in the top of the screen, the chart fills the width underneath it, and the recording button is centered under the chart. In landscape the sign and, under it, the recording button are centered in a pane on the left, and the chart fills the remaining width on the right. The history button sits at the top end in both orientations.

## Place in the tree

`MainApp` already watches `temperatureStoreProvider`, as the store specifies. The dashboard is the scaffold body of that home. It does not start or stop the GATT client, and it does not dispose the store.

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

The home has no app bar. The sign sits at the top of the body, under the status bar. The recordings route has an app bar, specified in [recording-history.md](recording-history.md).

`TemperatureDashboard` lays out the sign, the recording button, the history button, and the chart:

| Widget | Watches | Role |
| --- | --- | --- |
| `TemperatureReadout` | `currentTemperatureProvider` and `recordingProvider` | The large sign. Its color shows the recording state |
| `RecordingButton` | `recordingProvider` | Starts and stops recording |
| `TemperatureChart` | `temperatureSeriesProvider(const SeriesQuery.latest())` | The line chart |
| History button | nothing | Pushes `RecordingHistoryScreen` |

None of these widgets watches `itemsProvider`. The number on the sign does not depend on whether recording is on. `recordingProvider` chooses the color, the semantics label, and which method the tap calls. A new sample updates the sign and `SeriesQuery.latest()`, so the chart rebuilds with the list. The chart also rebuilds on each whole second of the clock to extend the held line to that second. Recording toggled does not by itself change the points.

Both orientations build the same sign, recording button, history button, and chart. Only the direction changes, so the sign and the chart cannot show different samples in portrait and landscape.

## Libraries

| Concern | Library | Role |
| --- | --- | --- |
| Line chart | [`fl_chart`](https://pub.dev/packages/fl_chart) 1.x (current stable 1.3.2) | Draws the series. This is the dependency the store left to the widget |
| Lifetime and access | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (current stable 3.5.0) | Reads `currentTemperatureProvider`, `recordingProvider`, and `temperatureSeriesProvider` |

No other package. Clock labels and the Y range are formatted in `chart_format.dart`. The dashboard adds no `Theme`; colors come from the ambient `ColorScheme`.

## Data

The chart query is fixed:

```dart
const SeriesQuery.latest()
```

That is every item in the fixed-size sample list, at most 500, oldest to newest. `downsampled` is false for this query. The series is that list at all times, including while recording is off. The painted window is the two-minute live window below, and a horizontal drag slides it back through the list. The dashboard never builds a `SeriesQuery.range` or a `SeriesQuery.recording`. A picked recording is the history route.

Spots use the mapping from the store. `x` is `timestamp.millisecondsSinceEpoch` as a double, and `y` is `temperatureC` as a double. The widget supplies `minX`, `maxX`, `minY`, and `maxY` itself.

The sign is the integer from `currentTemperatureProvider`. Null, which is the state before the first sample of the process, draws an em dash. The store keeps that integer, so the readout holds no temperature of its own and needs no `GlobalKey` across the orientation split. `TemperatureChart` keeps two pieces of state: the right edge of the window while the user has slid back, and the timer that fires on the next whole second. The temperature shown after a rotation comes from the store.

The sign never reads the pending flush batch. A sample is visible on the sign as soon as the store has set the current temperature, which is before the flush.

## Layout

The dashboard reads `Orientation` with `OrientationBuilder`. `Orientation.portrait` is the vertical layout. `Orientation.landscape` is the horizontal layout. Flutter reports landscape whenever the window is wider than it is tall, including both sideways rotations.

The body is wrapped in `SafeArea`, then padded by 16 logical pixels on every side. The sign, the history button, and the chart stay inside the safe area.

The orientation layout is the first child of a `Stack`. The history button is the second child, aligned to the top end, so it receives the tap. It is an `IconButton`, 48 by 48 logical pixels, icon `Icons.history`, tooltip `Recordings`. Its semantics label is `Recordings`. A press pushes `RecordingHistoryScreen` on the root navigator and does not call `startRecording()` or `stopRecording()`. The dashboard stays mounted under that route. Recording and the GATT session keep running.

Portrait is a `Column` with `CrossAxisAlignment.stretch`:

```dart
Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: readout,
      ),
    ),
    const SizedBox(height: 8),
    Expanded(child: chart),
    const SizedBox(height: 16),
    Center(child: recordButton),
  ],
)
```

The sign takes its own height and is centered on the horizontal axis, in the top of the body. The 48-pixel inset on each side keeps it clear of the history button and keeps that center on the body. The recording button takes its own height and is centered under the chart. The chart takes the remaining height and the full width.

Landscape is a `Row` with `CrossAxisAlignment.stretch`:

```dart
Row(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    SizedBox(
      width: paneWidth,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [readout, const SizedBox(height: 16), recordButton],
      ),
    ),
    const SizedBox(width: 16),
    Expanded(child: chart),
  ],
)
```

`paneWidth` is 34% of the width inside the 16-pixel padding (`constraints.maxWidth * 0.34` on that `LayoutBuilder`). The sign and the recording button under it are centered together in that pane. The chart takes the remaining width and the full height. The history button overlays the top end of the chart pane.

## Readout

The sign is one line of text and does not respond to taps. A temperature of 21 is the string `21°C`, using U+00B0. No space, no decimal. The value is the integer from the data section, not a formatted double.

The text style is 96 logical pixels, weight `w400`, height 1, with tabular figures. The color is `colorScheme.error` while `RecordingStatus.enabled` is true, and `colorScheme.onSurface` while it is false. The color is the recording state. A GATT error does not change it. The line is wrapped in `FittedBox` with `BoxFit.scaleDown`, so a narrow landscape pane or a large text scale shrinks the sign instead of overflowing. It does not scale up past 96.

When no temperature has resolved, the same style draws an em dash (`—`, U+2014) and nothing else.

The sign's semantics label is `21 degrees Celsius`, or `No temperature` for the em dash. The displayed string stays `21°C` or `—`.

## Recording button

`RecordingButton` is a `FilledButton.icon`. While recording is off it reads `Start recording` with `Icons.fiber_manual_record` in the default filled colors. While recording is on it reads `Stop recording` with `Icons.stop`, on `colorScheme.error` with `colorScheme.onError`. Its label is its semantics label.

A tap calls `ref.read(temperatureStoreProvider).startRecording()` when recording is off, and `stopRecording()` when it is on. The future is the tap. While that future is running, `onPressed` is null. The status stream, not the in-flight call, picks the label and the colors, for the button and for the sign: during `startRecording()` they stay off until the status emits on, and during `stopRecording()` they stay on until the status emits off. A failed call shows its error in a `SnackBar`.

## Chart

`TemperatureChart` builds one `LineChart` from the current series. The line is straight segments: `isCurved` is false and `isStepLineChart` is false. `barWidth` is 2. The color is `colorScheme.primary`. `belowBarData` and `aboveBarData` are hidden. `clipData` is `FlClipData.all()`.

```dart
class TemperatureChart extends ConsumerStatefulWidget {
  const TemperatureChart({super.key, this.query = const SeriesQuery.latest()});

  final SeriesQuery query;

  static const gapThreshold = Duration(seconds: 5);
  static const minYSpan = 4.0;
  static const yPadFraction = 0.1;
  static const flatWindow = Duration(seconds: 30);
  static const liveTick = Duration(seconds: 1);
  static const liveWindow = Duration(minutes: 2);
  static const liveGridStep = Duration(seconds: 15);
  static const leftReserve = 36.0;

  static DateTime Function() clock = DateTime.now;
}
```

The dashboard passes the default query. The recording screen passes `SeriesQuery.recording`, specified in [recording-history.md](recording-history.md).

### Empty and waiting

| Series provider | Chart region |
| --- | --- |
| Loading, no value yet | A centered `CircularProgressIndicator` |
| Data with an empty `points` list | The centered label `No samples yet`, in `bodyLarge` and `colorScheme.onSurfaceVariant` |
| Error, no retained value | The same `No samples yet` label |
| Data, or a retained value during a later error | The line chart |

The empty label is not a `LineChart`. An empty spot list is not passed to `fl_chart`.

### Domain

On the live chart the domain is always `liveWindow` wide, two minutes, so the chart keeps its scale as samples accumulate. While it follows the current time, `maxX` is the clock rounded down to a whole second and `minX` is two minutes earlier. A horizontal drag slides the window: dragging right moves back in time by the dragged fraction of the plot width times two minutes. The plot width is the chart width minus `leftReserve`, 36 logical pixels. The left axis does not move. While slid back, the window stays at that time and does not follow the clock. The held line is still drawn up to the current second and clipped to the window. The right edge stops at two minutes after the first sample in the list, so the left edge does not pass that sample. Dragging forward to the current time resumes following. With less than two minutes of samples there is nothing to slide to. Press and hold still shows the tooltip. The `LineChart` duration is zero, so a tick replaces the line instead of animating it.

On the recording chart `minX` and `maxX` are the first and last point. `FlSpot.nullSpot` is not part of the domain.

When the first and last timestamps are equal, the domain is padded by `flatWindow / 2` on each side, so a single sample sits in the middle of a 30-second window and `minX < maxX`.

`minY` and `maxY` hug the samples instead of pinning the axis to 0 and 255. A room-temperature line on a 0–255 axis would sit on the bottom of the chart. The domain stays inside the GATT byte, 0–255.

```dart
(double, double) chartYRange(Iterable<int> temperaturesC) {
  final dataMin = temperaturesC.reduce(min).toDouble();
  final dataMax = temperaturesC.reduce(max).toDouble();
  final span = dataMax - dataMin;
  final double low;
  final double high;
  if (span < TemperatureChart.minYSpan) {
    final mid = (dataMin + dataMax) / 2;
    low = mid - TemperatureChart.minYSpan / 2;
    high = mid + TemperatureChart.minYSpan / 2;
  } else {
    final pad = span * TemperatureChart.yPadFraction;
    low = dataMin - pad;
    high = dataMax + pad;
  }
  var clampedLow = low.clamp(0.0, 255.0);
  var clampedHigh = high.clamp(0.0, 255.0);
  if (clampedHigh - clampedLow < TemperatureChart.minYSpan) {
    if (clampedLow == 0) clampedHigh = TemperatureChart.minYSpan;
    else clampedLow = 255 - TemperatureChart.minYSpan;
  }
  return (clampedLow, clampedHigh);
}
```

A series whose span is already at least 4 degrees gets 10% of that span as padding above and below. A flatter series gets a window of exactly 4 degrees centered on the samples, then clamped into 0–255. A series stuck to 0 or to 255 keeps a 4-degree window against that edge.

### Line and gaps

Points stay in timestamp order. The store already sorts them.

The live chart, `SeriesQuery.latest()` on the dashboard, draws a held line. The peripheral notifies only when the temperature changes, so a sample is a value that stays true until the next one. Each value is drawn flat until one `liveTick` before the next sample's timestamp, then the line slopes straight to that sample's value, and the last value is drawn flat up to the current time. The spots are built from the samples: after the first point, each point adds a spot one `liveTick` before its own `x` with the previous `y`, unless that would be at or before the previous spot, then the point itself, and a final spot at the current time with the last `y`. Samples less than a tick apart are joined directly. The line has no null spots and no dots.

`maxX` is the current time rounded down to a whole second while the window follows the clock, and the slid right edge otherwise. The chart rebuilds on each whole second of the clock, not on a free-running one-second timer, so the line's right end moves by exactly one second per tick while it is following. Bottom labels sit on round local times (1, 2, 5, 10, 15, or 30 seconds, then 1, 2, 5, 10, 15, or 30 minutes, then hours), using the smallest step that puts at most four intervals across the window. A window longer than eight hours uses `ceil(hours / 4)` hours. The window's edges get no label of their own. A label is the local time of its grid line, so it stays on that time while the live window slides. The stored samples are unchanged. The held spots exist only in the chart.

The rest of this section applies to the recording chart, which plots stored samples as they are.

A disconnect leaves a hole in time, and the store does not insert a filler. The chart breaks the line there. When `downsampled` is false, consecutive points whose timestamps differ by more than `gapThreshold` are separated with `FlSpot.nullSpot`. When `downsampled` is true, a point with `gapBefore` set is separated from the previous point by `FlSpot.nullSpot`, and a timestamp delta on its own does not insert a null spot. Downsampling spaces points out; that spacing is a hole only when the store set `gapBefore`. `fl_chart` starts a new segment after a null spot, so the line does not ramp across the hole. The hole still consumes horizontal space, because `x` is the real timestamp.

Five seconds is four missed samples at the default one-second poll, and longer than one late notification. The live chart does not use this threshold. It holds the previous value across a gap, including a disconnect, and draws no null spot.

Dots are off for a point that shares a segment with a neighbor. Five hundred dots would paint a solid strip. A point that is alone — the only sample, or a sample whose two neighbors are both beyond `gapThreshold` — is drawn with `FlDotData.checkToShowDot`, so a segment of one point is still visible.

### Axes and touch

Top and right titles are hidden. Left and bottom titles are shown. The left reserve is 36 logical pixels and the bottom reserve is 32. `baselineX` is local midnight before `minX`, so a grid line and a label that fall on an interval land on a round local time. Horizontal grid lines use the left label step, in `colorScheme.outlineVariant`. The live chart also draws vertical grid lines every `liveGridStep`, 15 seconds, on `:00`, `:15`, `:30`, and `:45`, in the same color. The recording chart has no vertical lines. There is no chart border.

Left labels are whole degrees. Their step is the largest of 1, 2, 5, 10, 20, 50, and 100 that is less than or equal to `(maxY - minY) / 4`, and at least 1.

Bottom labels are the device-local clock of the UTC instant. The window duration is `maxX - minX`. A window shorter than one hour uses `HH:mm:ss`. A longer window uses `HH:mm`. Labels sit on round local times at the step described above, at most four across the domain, and the ends get no extra label. The label text is produced without the `intl` package.

Touch uses the built-in `LineTouchData` tooltip. The tooltip shows the same clock string and the temperature as `21°C`, on `colorScheme.inverseSurface` with `onInverseSurface`. Releasing the touch dismisses the tooltip. The tooltip does not zoom and does not replace the chart's `SeriesQuery`. On the live chart, a horizontal drag slides the two-minute window. The recording chart has no drag.

## Errors

| Situation | Sign | Chart |
| --- | --- | --- |
| No sample yet | em dash | `No samples yet`, or a progress indicator while the first series is loading |
| `currentTemperatureProvider` has a value | that integer | the current `latest` series |
| GATT error after the sign has shown a temperature | the temperature the store kept | the sample list the store kept |
| Series stream errors, a value is retained | unchanged | the retained series |
| Series stream errors, nothing retained | the current temperature, or an em dash when it is null | `No samples yet` |
| One sample in the list | that temperature | a flat line from that sample to the current time |
| No new sample for a while | unchanged | the flat line keeps extending to the current time, once a second |
| A new sample with a different value | that temperature | the line slopes over one second to the new value at its timestamp and holds it |
| Recording chart: raw points more than 5 seconds apart | unchanged | the line stops and resumes after the hole |
| Recording chart: downsampled, `gapBefore` set on a point | unchanged | a null spot before that point, and no null spot from spacing alone |
| Recording toggled | the same temperature, in `colorScheme.error` while the status is on and `onSurface` while it is off | the same list. Later samples from the client are drawn whether or not recording is on |
| History route pushed | unchanged, still mounted | unchanged |

A GATT error or a failed flush must not clear the screen. The store keeps the current temperature and `samples`, and it does not emit an empty chart for a failed flush. Turning recording off does not clear either one.

## Out of scope

- Scanning, connect, and disconnect. `GattConnector` owns the GATT session, specified in [gatt-client.md](gatt-client.md).
- Any query other than `SeriesQuery.latest()` on this dashboard. There is no pinch zoom and no range picker. The live chart does slide, by the horizontal drag above. A past recording is [recording-history.md](recording-history.md), and that chart does not slide.
- Reading the GATT client, or drawing the pending flush batch. The sign reads the current temperature. The chart reads `samples`.
- A second chart on the dashboard. The recording chart is another route and uses this `TemperatureChart`.
- Changing a stored sample, exporting the file, or uploading it.
- A separate tablet layout. Width greater than height is the landscape row above.
- A custom palette. The chart, the sign, and the recording button use the ambient `ColorScheme`.

## Acceptance criteria

- `TemperatureDashboard` is the scaffold body of `MainApp`, and it is mounted with the home rather than pushed on a route. `MainApp` watches `temperatureStoreProvider` and `gattConnectorProvider`. The dashboard starts neither.
- In portrait the readout's rectangle is above the chart's rectangle, the readout is centered horizontally in the body, and the chart fills the remaining width and height.
- In landscape the readout's rectangle is left of the chart's rectangle, the readout is centered in the left pane, that pane is 34% of the width inside the 16-pixel padding, and the chart fills the remaining width and the full height.
- Rotating from portrait to landscape and back shows the same temperature the sign showed before the rotation, including a temperature the store kept after a GATT error. The dashboard does not watch `itemsProvider`.
- While `currentTemperatureProvider` holds an integer, the sign is that integer followed by `°C`, with no decimal. Each new sample updates the sign and the chart. The series is the fixed-size list, including while recording is off, and the painted window is two minutes of it.
- In portrait the recording button is centered under the chart. In landscape it is under the sign, centered in the left pane.
- A tap on the recording button while recording is off calls `startRecording()`. A tap while recording is on calls `stopRecording()`. A tap is ignored while that future is running. The button reads `Start recording` or `Stop recording`. The sign's text color is `colorScheme.error` while `RecordingStatus.enabled` is true and `colorScheme.onSurface` while it is false, including the em dash.
- The sign's semantics label is `21 degrees Celsius`, or `No temperature` for the em dash. The displayed string stays `21°C` or `—`.
- The history button pushes `RecordingHistoryScreen` and does not start or stop recording. The dashboard stays mounted, and the sign keeps its temperature.
- Before any sample, the sign is an em dash and the chart has no points.
- The dashboard chart watches `const SeriesQuery.latest()` and draws one unbroken held line: flat at each value, a one-second slope into each new sample, and flat from the last sample to the current time. It has no null spots and no dots. `isCurved` is false.
- With no new sample, the line's right end moves by exactly one second on each whole second of the clock, and the bottom labels keep their times.
- The live chart always spans two minutes. A horizontal drag slides it back in time, no earlier than two minutes after the first sample in the list. Dragging back to the current time makes it follow the clock again. The store's samples are not changed by that.
- On the recording chart, a pair of consecutive points more than 5 seconds apart on a series with `downsampled` false produces a `FlSpot.nullSpot` between them, and no segment crosses that pair. A point with no neighbor inside the threshold is drawn as a dot. On a downsampled series, a null spot is inserted only before a point with `gapBefore` set.
- `minY` and `maxY` stay inside 0–255. A series that is not flat uses a window padded by 10% of its span. A flat series uses a window of 4 degrees.
- An empty series shows `No samples yet` and does not build a `LineChart`. The first load, with no value yet, shows a progress indicator.
- A touch on the chart shows a tooltip with the local clock time and the temperature. The touch does not change the query.
- With recording off, a sample updates the sign, `samples`, and the chart, and leaves `recordings.sqlite` unchanged.
- A failed flush or a GATT error leaves both the last sign and the last series on screen.
