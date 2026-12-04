# Class diagrams of the mobile application

> Polish version: [../pl/diagramy-klas.md](../pl/diagramy-klas.md)

Source: the code in `lib/`. Diagrams use [Mermaid](https://mermaid.js.org/syntax/classDiagram.html) syntax.

## 1. Application architecture

The BLE (GATT) layer, the data store and the local SQLite database. The presentation layer reads only `TemperatureStore` (requirement N9).

```mermaid
classDiagram
  direction TB

  class GattConfig {
    +Guid serviceUuid
    +Guid characteristicUuid
    +Duration pollInterval
  }

  class GattConfigException {
    +String message
  }

  class GattDisconnectedException

  class Item {
    +DateTime timestamp
    +int temperatureC
    +parse(bytes, receivedAt)$ Item
  }

  class GattClient {
    +GattConfig config
    +Stream~Item~ items
    +start(device) Future~void~
    +stop() Future~void~
  }

  class GattConnector {
    +GattClient client
    +GattConfig config
    +Duration scanTimeout$
    +Duration retryDelay$
    +run() void
    +stop() Future~void~
  }

  class TemperatureStoreConfig {
    +Duration flushInterval
    +int maxChartPoints$
  }

  class RecordingStatus {
    +bool enabled
    +String? recordingId
    +off()$ RecordingStatus
    +on(recordingId)$ RecordingStatus
  }

  class RecordingSummary {
    +String uuid
    +DateTime start
    +DateTime end
    +int datapointCount
    +Duration duration
  }

  class SeriesQuery {
    +DateTime? start
    +DateTime? end
    +String? recordingId
    +int maxPoints
    +bool isLatest
    +int clampedMaxPoints
    +latest()$ SeriesQuery
    +range(start, end)$ SeriesQuery
    +recording(id)$ SeriesQuery
  }

  class TemperaturePoint {
    +DateTime timestamp
    +int temperatureC
    +bool gapBefore
    +withGapBefore(value) TemperaturePoint
  }

  class TemperatureSeries {
    +DateTime? start
    +DateTime? end
    +List~TemperaturePoint~ points
    +bool downsampled
  }

  class TemperatureStore {
    +TemperatureStoreConfig config
    +List~Item~ samples
    +List~Item~ pendingBatch
    +Stream~int?~ currentTemperature
    +Stream~RecordingStatus~ recording
    +watch(query) Stream~TemperatureSeries~
    +watchRecordings() Stream~List~RecordingSummary~~
    +startRecording() Future~void~
    +stopRecording() Future~void~
    +flush() Future~void~
    +dispose() Future~void~
  }

  class RecordingsDatabase {
    +int schemaVersion
    +open()$ Future~RecordingsDatabase~
    +memory()$ RecordingsDatabase
    +insertDatapoints(recordingId, samples) Future~void~
    +openRecording(uuid, startDate) Future~int~
    +closeRecording(endDate, uuid) Future~int~
    +closeAbandoned() Future~int~
    +pastRecordings() Selectable~RecordingData~
    +samplesOfRecording(recordingId) Selectable~DatapointData~
    +newestTimestamp(recordingId) Selectable~int?~
    +samplesInRange(start, end) Selectable~DatapointData~
  }

  class RecordingData {
    +String uuid
    +int startDate
    +int? endDate
    +int datapointCount
    +int? duration
  }

  class DatapointData {
    +int id
    +int timestamp
    +int temperature
    +String recordingId
  }

  GattClient --> GattConfig : config
  GattClient ..> Item : emits
  GattClient ..> GattConfigException : errors
  GattClient ..> GattDisconnectedException : errors
  GattConnector --> GattClient : client
  GattConnector --> GattConfig : config

  TemperatureStore --> TemperatureStoreConfig : config
  TemperatureStore ..> Item : consumes Stream
  TemperatureStore --> RecordingsDatabase : write / read
  TemperatureStore ..> RecordingStatus : emits
  TemperatureStore ..> RecordingSummary : session list
  TemperatureStore ..> SeriesQuery : query
  TemperatureStore ..> TemperatureSeries : watch result
  TemperatureSeries *-- TemperaturePoint : points

  RecordingsDatabase ..> RecordingData : recording rows
  RecordingsDatabase ..> DatapointData : datapoint rows
  DatapointData --> RecordingData : recordingId
```

### Dependencies between layers

| Layer | Package | Responsibility |
| --- | --- | --- |
| BLE | `lib/gatt/` | Scan, GATT connection, `Item` stream |
| Store | `lib/store/` | Live buffer, recording, LTTB, API for the UI |
| Database | `lib/db/` | SQLite (Drift): sessions and samples |

The Riverpod providers (`gatt/*providers.dart`, `store/providers.dart`) bind `GattConnector` and `TemperatureStore` to the `ProviderScope` in `main.dart`, outside the lifecycle of any single screen (N2).

---

## 2. Application UI

The presentation widgets and their dependencies on the store providers. Navigation: dashboard → list of recordings → chart of the selected session.

```mermaid
classDiagram
  direction TB

  class MainApp {
    +build(context, ref) Widget
  }

  class TemperatureDashboard {
    +double paneFraction$
    +build(context) Widget
  }

  class TemperatureReadout {
    +build(context, ref) Widget
  }

  class RecordingButton {
    +createState() State
  }

  class TemperatureChart {
    +SeriesQuery query
    +buildChartData(series, colors)* LineChartData
    +spotsFor(series)* List~FlSpot~
    +heldSpotsFor(series, untilX)* List~FlSpot~
    +createState() State
  }

  class RecordingHistoryScreen {
    +build(context, ref) Widget
  }

  class RecordingChartScreen {
    +RecordingSummary summary
    +build(context) Widget
  }

  class SeriesQuery {
    +DateTime? start
    +DateTime? end
    +String? recordingId
    +int maxPoints
  }

  class RecordingSummary {
    +String uuid
    +DateTime start
    +DateTime end
    +int datapointCount
    +Duration duration
  }

  class TemperatureStore {
    +startRecording() Future~void~
    +stopRecording() Future~void~
  }

  MainApp *-- TemperatureDashboard : home
  TemperatureDashboard *-- TemperatureReadout
  TemperatureDashboard *-- TemperatureChart
  TemperatureDashboard *-- RecordingButton
  TemperatureDashboard ..> RecordingHistoryScreen : Navigator.push

  RecordingHistoryScreen ..> RecordingSummary : list
  RecordingHistoryScreen ..> RecordingChartScreen : Navigator.push
  RecordingChartScreen --> RecordingSummary : summary
  RecordingChartScreen *-- TemperatureChart : query.recording

  TemperatureChart --> SeriesQuery : query
  TemperatureReadout ..> TemperatureStore : currentTemperature, recording
  RecordingButton ..> TemperatureStore : start / stop
  RecordingHistoryScreen ..> TemperatureStore : watchRecordings
  TemperatureChart ..> TemperatureStore : watch(query)

  MainApp ..> TemperatureStore : watch (keepalive)
```

### Screens and navigation

| Screen | Class | Data from the store |
| --- | --- | --- |
| Dashboard | `TemperatureDashboard` | temperature, live series, recording state |
| List of recordings | `RecordingHistoryScreen` | `List<RecordingSummary>` |
| Session chart | `RecordingChartScreen` | `TemperatureSeries` for `SeriesQuery.recording` |

`TemperatureChart` is shared: on the dashboard it uses `SeriesQuery.latest()`, in the history it uses `SeriesQuery.recording(uuid)`.
