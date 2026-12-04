# Diagramy klas aplikacji mobilnej

> English version: [../en/class-diagrams.md](../en/class-diagrams.md)

Źródło: kod w `lib/`. Diagramy w składni [Mermaid](https://mermaid.js.org/syntax/classDiagram.html).

## 1. Architektura aplikacji

Warstwy BLE (GATT), magazyn danych oraz lokalna baza SQLite. Warstwa prezentacji czyta wyłącznie `TemperatureStore` (wymaganie N9).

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
  GattClient ..> Item : emituje
  GattClient ..> GattConfigException : błędy
  GattClient ..> GattDisconnectedException : błędy
  GattConnector --> GattClient : client
  GattConnector --> GattConfig : config

  TemperatureStore --> TemperatureStoreConfig : config
  TemperatureStore ..> Item : konsumuje Stream
  TemperatureStore --> RecordingsDatabase : zapis / odczyt
  TemperatureStore ..> RecordingStatus : emituje
  TemperatureStore ..> RecordingSummary : lista sesji
  TemperatureStore ..> SeriesQuery : zapytanie
  TemperatureStore ..> TemperatureSeries : wynik watch
  TemperatureSeries *-- TemperaturePoint : points

  RecordingsDatabase ..> RecordingData : wiersze recording
  RecordingsDatabase ..> DatapointData : wiersze datapoint
  DatapointData --> RecordingData : recordingId
```

### Zależności między warstwami

| Warstwa | Pakiet | Odpowiedzialność |
| --- | --- | --- |
| BLE | `lib/gatt/` | Skan, połączenie GATT, strumień `Item` |
| Magazyn | `lib/store/` | Bufor na żywo, rejestracja, LTTB, API dla UI |
| Baza | `lib/db/` | SQLite (Drift): sesje i próbki |

Providerzy Riverpod (`gatt/*providers.dart`, `store/providers.dart`) wiążą `GattConnector` i `TemperatureStore` z zakresem `ProviderScope` w `main.dart`, poza cyklem życia pojedynczego ekranu (N2).

---

## 2. UI aplikacji

Widżety prezentacji oraz ich zależności od providerów magazynu. Nawigacja: pulpit → lista rejestracji → wykres wybranej sesji.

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

  RecordingHistoryScreen ..> RecordingSummary : lista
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

### Ekrany i nawigacja

| Ekran | Klasa | Dane z magazynu |
| --- | --- | --- |
| Pulpit | `TemperatureDashboard` | temperatura, seria na żywo, stan rejestracji |
| Lista rejestracji | `RecordingHistoryScreen` | `List<RecordingSummary>` |
| Wykres sesji | `RecordingChartScreen` | `TemperatureSeries` dla `SeriesQuery.recording` |

`TemperatureChart` jest współdzielony: na pulpicie z `SeriesQuery.latest()`, w historii z `SeriesQuery.recording(uuid)`.
