# Magazyn temperatury

> English version: [../en/temperature-store.md](../en/temperature-store.md)

Aplikacja utrzymuje jeden magazyn temperatury przez cały czas życia procesu. Nasłuchuje każdego `Item` ze strumienia elementów GATT. Każda próbka aktualizuje bieżącą temperaturę i jest zapisywana do listy o stałym rozmiarze. Ta lista jest serią, którą czyta wykres główny, i aktualizuje się przy każdej próbce. Wykres rysuje dwuminutowe okno tej listy, opisane w [temperature-dashboard.md](temperature-dashboard.md). Gdy rejestracja jest włączona, magazyn przechowuje te próbki także do upłynięcia interwału zapisu (flush) i wstawia je do pliku rejestracji. Widżety czytają magazyn. Nie czytają klienta GATT.

Rejestracja to przełącznik i startuje jako wyłączona. Gdy jest wyłączona, magazyn nadal aktualizuje bieżącą temperaturę i dopisuje do listy, a do SQLite nie wstawia niczego. Włączenie rejestracji wstawia nową rejestrację, opisaną w [local-database.md](local-database.md). Wyłączenie jej zamyka tę rejestrację. Następne włączenie wstawia inną rejestrację. Przełącznikiem jest przycisk rejestracji na pulpicie, opisany w [temperature-dashboard.md](temperature-dashboard.md). Zakończoną rejestrację rysuje ekran opisany w [recording-history.md](recording-history.md).

Magazyn nie jest właścicielem połączenia BLE. Jedynie nasłuchuje `GattClient.items`, opisanego w [gatt-client.md](gatt-client.md). Błąd GATT lub rozłączenie nie włącza ani nie wyłącza rejestracji i nie czyści bieżącej temperatury ani listy.

## Biblioteki

| Zagadnienie | Biblioteka | Rola |
| --- | --- | --- |
| Lokalna baza danych | [`drift`](https://pub.dev/packages/drift) 2.35.x (aktualna stabilna 2.35.4), wraz z `drift_dev` 2.35.x | Schemat rejestracji, wstawienia i zapytania wykresów. SQL jest wykonywany przez `package:sqlite3`, które drift już dołącza |
| Ścieżka bazy | [`path_provider`](https://pub.dev/packages/path_provider) 2.x (aktualna stabilna 2.1.6) oraz [`path`](https://pub.dev/packages/path) | `recordings.sqlite` w katalogu wsparcia aplikacji, zgodnie z [local-database.md](local-database.md) |
| Czas życia i dostęp | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (aktualna stabilna 3.5.0) | Jeden magazyn ponad drzewem widżetów, bieżąca temperatura i jeden strumień serii na okno wykresu |
| Renderowanie wykresu | [`fl_chart`](https://pub.dev/packages/fl_chart) 1.x (aktualna stabilna 1.3.2) | Rysuje serię. Magazyn go nie importuje |

Magazyn otwiera zwykłą `NativeDatabase` na pliku rejestracji, w tym samym izolacie co subskrypcja GATT. Zapis (flush) obejmuje próbki, które napłynęły w jednym 30-sekundowym interwale, około 30 wierszy przy domyślnym odpytywaniu, a zapytanie wykresu zwraca co najwyżej 500 punktów.

Generowanie kodu używa `drift_dev` i `build_runner` jako zależności deweloperskich. `WidgetsFlutterBinding.ensureInitialized()` wykonuje się przed `path_provider`, tak jak przed klientem GATT.

## Współbieżność i czas życia

Magazyn temperatury działa w głównym izolacie. Jest właścicielem subskrypcji GATT, bieżącej temperatury, listy próbek, przełącznika rejestracji, timera zapisu, oczekującej partii oraz `recordings.sqlite`. Klient GATT już dostarcza `Item` w tym izolacie, a subskrypcja `Stream` musi w nim żyć.

Wywołania bazy danych wykonują się pojedynczo, w kolejności, w jakiej magazyn je rozpoczął. Pierwsze wywołanie magazynu, który nie rejestruje, zamyka porzuconą rejestrację, opisaną niżej. `startRecording()`, `stopRecording()` i zapisy (flush) czekają za nim. Zapytania wykresów czekają za zapisem w toku, aby czytelnik nigdy nie widział połowy partii.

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

Te providery są pisane ręcznie. Aplikacja nie używa `riverpod_generator`.

`temperatureStoreProvider` nie jest `autoDispose`. Widżet główny go obserwuje, aby subskrypcja i timer istniały przed pierwszą próbką i przetrwały zmiany tras:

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

Wykres, który byłby pierwszym obserwatorem, rozpocząłby zbieranie z opóźnieniem i gubiłby próbki już wyemitowane w rozgłoszeniowym strumieniu elementów. Subskrypcja nadal otrzymuje każdy element. Opuszczenie wykresu anuluje subskrypcję serii tego wykresu i pozostawia listę próbek oraz bazę danych otwarte.

`dispose()` anuluje timer zapisu i subskrypcję elementów, czeka na rozpoczęcie lub zatrzymanie będące już w toku, a następnie wykonuje `stopRecording()`, gdy rejestracja jest nadal otwarta. Następnie zamyka bazę rejestracji. `ref.onDispose(store.dispose)` wykonuje się przy zwolnieniu zakresu.

## Konfiguracja

```dart
class TemperatureStoreConfig {
  const TemperatureStoreConfig({
    this.flushInterval = const Duration(seconds: 30),
  });

  static const int maxChartPoints = 500;

  final Duration flushInterval;
}
```

Testy mogą zbudować magazyn z `NativeDatabase.memory()` jako plikiem rejestracji.

## Lista próbek

`samples` to `List<Item>` w magazynie. Jej długość wynosi co najwyżej `maxChartPoints`, czyli 500. Start procesu zaczyna od pustej listy i bieżącej temperatury równej null. Nic nie jest ładowane z dysku. Zakończenie procesu odrzuca listę.

Każdy `Item` z danymi od klienta GATT jest dopisywany. Gdy lista jest już na poziomie `maxChartPoints`, najstarszy element jest najpierw usuwany. Lista nie jest tabelą SQLite. Usunięcie z niej elementu nie usuwa punktu pomiarowego, który zapis (flush) już zatwierdził.

`currentTemperature` to `temperatureC` ostatniego elementu listy. Nie jest wierszem bazy danych. Strumień odtwarza bieżącą wartość każdemu nowemu słuchaczowi. Pozostaje null do pierwszej próbki. Błąd GATT go nie czyści.

`SeriesQuery.latest()` zwraca każdy element obecnie znajdujący się na liście, w kolejności, z `downsampled` równym false i `gapBefore` równym false. Emituje przy subskrypcji i ponownie po każdym elemencie dostarczonym przez klienta, niezależnie od tego, czy rejestracja jest włączona. Wykres główny czyta tę serię i rysuje dwuminutowe okno.

## Plik rejestracji

Jedynym plikiem bazy danych jest `<application support>/recordings.sqlite`, otwierany przez magazyn z ustawieniami i schematem z [local-database.md](local-database.md). Wstawienia to zwykłe dopisywania. Rejestracja zachowuje każdą zapisaną (flush) próbkę od chwili jej otwarcia do chwili zamknięcia. Lista w pamięci jest odrębna. Próbka, która nigdy nie została zapisana, znajduje się tylko na tej liście.

Gdy magazyn otwiera plik, a rejestracja jest wyłączona, jego pierwszym wywołaniem bazy jest polecenie zamknięcia porzuconej rejestracji z tamtego dokumentu. Konstrukcja magazynu zaczyna się w ten sposób. Polecenie zapisuje `end_date` i nie zapisuje żadnej próbki. Nie wykonuje się, gdy ten proces ma otwartą rejestrację.

## Bramka rejestracji

Rejestracja startuje jako wyłączona. `recording` to rozgłoszeniowy strumień `RecordingStatus`. Emituje bieżący stan każdemu nowemu słuchaczowi. `enabled` jest true tylko wtedy, gdy wiersz rejestracji jest otwarty.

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

`watchRecordings()` emituje bieżącą listę przy nasłuchiwaniu, a następnie ponownie po otwarciu rejestracji, po zamknięciu rejestracji oraz po tym, jak zapis (flush) zmieni `datapoint_count`. Lista to odczyt zakończonych rejestracji: `end_date` nie jest null, od najnowszej. Otwarta rejestracja jest pomijana. Chwile to `DateTime` w UTC przeliczone z zapisanych mikrosekund. `duration` to kolumna generowana.

`startRecording()`:

1. Jeśli rejestracja jest już włączona albo rozpoczęcie lub zatrzymanie jest już w toku, zgłasza `StateError`.
2. Wybiera nowy UUID w wersji 4, małymi literami, oraz `start_date` równe czasowi UTC wywołania, w mikrosekundach Unix.
3. Wstawia rejestrację. Po zatwierdzeniu emituje `RecordingStatus.on(uuid)` i zaczyna dopisywać elementy do oczekującej partii.
4. Future kończy się po tej emisji. Jeśli wstawienie zgłosi wyjątek, stan pozostaje wyłączony, nic nie jest dopisywane do oczekującej partii, a błąd propaguje się do wywołującego.

Elementy, które napłyną przed zatwierdzeniem wstawienia, nadal aktualizują bieżącą temperaturę i są dopisywane do `samples`. Nie są dodawane do oczekującej partii i nie są zachowywane dla nowej rejestracji.

`stopRecording()`:

1. Jeśli rozpoczęcie lub zatrzymanie jest już w toku, zgłasza `StateError`.
2. Jeśli rejestracja jest już wyłączona, future kończy się bez zapisu.
3. Natychmiast przestaje dopisywać do oczekującej partii. Elementy, które napłyną od tej chwili, nadal aktualizują bieżącą temperaturę i są dopisywane do `samples`, w tym elementy, które napłyną, gdy zapis (flush) poniżej jest jeszcze w toku, i nie są dodawane do partii.
4. Czeka na każdy zapis już w toku, a następnie zapisuje oczekującą partię pod uuid, który jest nadal otwarty.
5. Wykonuje polecenie zamknięcia. `end_date` to czas UTC wywołania `stopRecording()`, w mikrosekundach Unix. Magazyn podnosi tę wartość do `start_date` lub do najnowszego zapisanego `timestamp` w rejestracji, gdy któraś z nich jest późniejsza, aby ograniczenie CHECK było spełnione.
6. Po zatwierdzeniu zamknięcia emituje `RecordingStatus.off()`. Future kończy się po tej emisji.

Do zatwierdzenia zamknięcia `RecordingStatus.enabled` pozostaje true. Przycisk rejestracji pozostaje na `Stop recording` i ignoruje dotknięcia, jak opisuje pulpit.

Każde zakończone `startRecording()` wstawia nowy uuid. Późniejsze rozpoczęcie nie czyści `end_date` w starszym wierszu.

## Ścieżka zapisu

Magazyn subskrybuje `GattClient.items` przy konstrukcji.

Przy zdarzeniu z danymi magazyn dopisuje `Item` do `samples` i ustawia `currentTemperature` na jego podstawie. Nie zapisuje wtedy do SQLite. Gdy rejestracja jest włączona i nadal dopisuje, dopisuje ten sam `Item` także do oczekującej partii. Gdy rejestracja jest wyłączona albo po tym, jak `stopRecording()` przestało dopisywać, oczekująca partia pozostaje bez zmian. Znacznikiem czasu zapisywanym przez późniejszy zapis (flush) jest `Item.timestamp`. Czas zapisu nie jest czasem próbki.

Przy zdarzeniu błędu magazyn nie robi nic z bieżącą temperaturą, listą, partią ani plikiem i nie zmienia bramki rejestracji. Błędy parsowania i rozłączenia pozostają w strumieniu elementów GATT, jak opisuje klient GATT. Historia już zatwierdzona pozostaje czytelna. Otwarta rejestracja pozostaje otwarta do `stopRecording()` lub `dispose()`.

`Timer.periodic` z okresem `flushInterval` (30 sekund) wstawia oczekującą partię. Jednocześnie działa jeden zapis. Takt w trakcie zapisu pozostawia partię oczekującą.

1. Jeśli partia jest pusta albo żadna rejestracja nie jest otwarta, takt kończy się bez działania. Wyłączona rejestracja pozostawia partię pustą, więc takt niczego nie zapisuje.
2. Magazyn zachowuje partię do zakończenia zatwierdzenia. Kopiuje elementy oczekujące w chwili rozpoczęcia zapisu. Element, który napłynie w trakcie wstawiania, pozostaje w partii, gdy dopisywanie jest nadal dozwolone.
3. Wstawia tę kopię w jednej transakcji. Znacznik czasu i bajt temperatury są zapisywane bez zmian. Wyjątek wycofuje transakcję, więc nieudana próba nie zapisuje żadnych wierszy.
4. Po zatwierdzeniu magazyn usuwa skopiowany prefiks. Zatrzymanie, które już przestało dopisywać, pozostawia późniejszy element poza partią. Element pozostaje w `samples`.
5. Magazyn odświeża każdą aktywną subskrypcję `recording` dla tego uuid oraz każdą aktywną subskrypcję `range`. Odświeża też `watchRecordings()`, ponieważ `datapoint_count` się zmieniło. `latest` przesunęło się już, gdy element został dopisany.

Zapis, który zgłosi wyjątek, pozostawia partię na miejscu. Następny takt ją wstawia. Wiersze są zapisane raz, ponieważ nieudana próba nie została zatwierdzona. Timer loguje ten błąd. `stopRecording()` i `dispose()` przekazują go wywołującemu.

`stopRecording()` używa tego samego zapisu dla reszty, a następnie zamyka rejestrację. `dispose()` anuluje timer i subskrypcję elementów, czeka na przejście już w toku, wykonuje `stopRecording()`, gdy rejestracja jest nadal otwarta, a następnie zamyka bazę. Ostatni częściowy interwał otwartej rejestracji jest zatwierdzany przy zwolnieniu zakresu. Jeśli ten zapis zgłosi wyjątek, `dispose()` nadal zamyka bazę i przekazuje błąd. Zakończenie procesu przed następnym zapisem gubi niezapisaną partię oraz `samples`. Następne uruchomienie wykonuje polecenie zamknięcia porzuconej rejestracji.

Oczekująca partia to niezapisana część otwartej rejestracji. To lista elementów czekających na to wstawienie. Wyczyszczenie jej po zatwierdzeniu nie usuwa tych elementów z `samples`.

## Okna wykresów

`fl_chart` 1.3 rysuje każdy `FlSpot` w jednym przebiegu `CustomPainter` w izolacie UI. Nie dokonuje decymacji. Kilkaset punktów to tania przebudowa. Wykresy liniowe z kilkoma tysiącami punktów nie potrafiły narysować ścieżki na Impeller (zgłoszenia fl_chart [1410](https://github.com/imaNNeo/fl_chart/issues/1410) i [1342](https://github.com/imaNNeo/fl_chart/issues/1342)), a autor biblioteki uważa dziesiątki tysięcy punktów za zbyt wiele dla tego malarza. Wykres na telefonie ma około 300 do 400 pikseli logicznych szerokości, więc wierzchołki powyżej jednego na piksel nie zmieniają linii. Stosy wykresowe, które dokonują decymacji dla urządzeń mobilnych (`dataReducer` w ApexCharts, wskazówki LTTB w Syncfusion), używają celu około 400 do 500 punktów.

Magazyn zwraca zatem co najwyżej **500** punktów z dowolnego zapytania. `maxChartPoints` wynosi 500. `maxPoints` jest ograniczane do zakresu od 1 do 500. `latest` to lista o stałym rozmiarze, która jest już tak krótka, więc seria zawiera każdy jej element. Wykres główny pokazuje następnie dwuminutowe okno tej serii. `range` i `recording` czytają `recordings.sqlite`, a magazyn wykonuje każdą redukcję przed emisją tych serii. Widżety obserwują `temperatureSeriesProvider` i budują `FlSpot` z wyniku. Nie przeglądają stronicowo surowej rejestracji.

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

`SeriesQuery` implementuje równość wartościową na `start`, `end`, `maxPoints` i `recordingId`, więc Riverpod używa ponownie jednego strumienia serii dla tego samego okna.

Trzy zapytania:

| Zapytanie | Odczytywane wiersze | Wynik |
| --- | --- | --- |
| `SeriesQuery.latest()` | `samples`, od najstarszego do najnowszego | Każdy element listy. `downsampled` jest false. `gapBefore` jest false |
| `SeriesQuery.range(start:, end:)` | wiersze `datapoint` z `timestamp >= start` i `timestamp < end`, uporządkowane według `timestamp`, a następnie `id` | Każdy wiersz, gdy liczba wynosi ≤ `maxPoints`, z `downsampled` równym false. W przeciwnym razie ta sama segmentowana redukcja co dla `recording`, z `downsampled` równym true |
| `SeriesQuery.recording(uuid)` | wiersze `datapoint` z tym `recording_id`, uporządkowane według `timestamp`, a następnie `id` | Każdy wiersz, gdy liczba wynosi ≤ `maxPoints`, z `downsampled` równym false. W przeciwnym razie segmentowana redukcja poniżej, z `downsampled` równym true |

`latest` czyta `samples`. To seria stojąca za wykresem głównym, także gdy rejestracja jest wyłączona i przed zapisem. Wykres rysuje dwuminutowe okno tej serii. `range` i `recording` czytają `recordings.sqlite`. Próbki, która nie została zapisana, nie ma w tych dwóch. Uuid bez wiersza daje pustą listę `points`. Pusty `recordingId` zgłasza `ArgumentError` do wywołującego. `range` z `end <= start` zgłasza `ArgumentError`.

Okno czasowe zatwierdzonych próbek używa `range`. Gdy ten zakres zawiera 500 wierszy lub mniej, seria to surowe próbki, więc pojedynczy pik, który redukcja usunęła, jest znów obecny. Jedna rejestracja używa `recording`.

Redukcja liczby punktów to Largest-Triangle-Three-Buckets (Steinarsson, 2013). Zachowuje pierwszy i ostatni punkt okna i wybiera punkty pośrednie, które zachowują kształt linii — czyli redukcję, którą `fl_chart` pozostawia wywołującemu. Uruchamia się tylko wtedy, gdy `maxPoints >= 3`, a okno ma więcej wierszy niż `maxPoints`. Ograniczone `maxPoints` równe 1 zwraca najnowszy wiersz w oknie. Wartość 2 zwraca pierwszy i ostatni.

`SeriesQuery.recording` oraz `SeriesQuery.range`, które ma więcej wierszy niż `maxPoints`, nie uruchamiają tej redukcji przez dziurę. Redukcja przechodzi po wierszach w kolejności i rozpoczyna nowy segment, gdy dwa kolejne znaczniki czasu różnią się o więcej niż pięć sekund. Ten interwał to `gapThreshold` w `lttb.dart`, ta sama wartość co `TemperatureChart.gapThreshold`. Gdy liczba wierszy wynosi co najwyżej `maxPoints`, zwraca każdy wiersz z `gapBefore` równym false i `downsampled` równym false, a wykres rejestracji sam stosuje regułę pięciu sekund. Wykres na żywo tego nie robi: utrzymuje poprzednią wartość przez przerwę. Gdy liczba wierszy jest większa, a `maxPoints` wynosi 1, wynikiem jest ostatni surowy wiersz, `downsampled` jest true, a `gapBefore` jest false. Gdy `maxPoints` wynosi 2, wynikiem są pierwszy i ostatni surowy wiersz, `downsampled` jest true, a `gapBefore` jest true na ostatnim wierszu, gdy te dwa wiersze należą do różnych segmentów. Gdy `maxPoints` wynosi 3 lub więcej:

1. Zachowaj pierwszy segment i ostatni segment. Gdy wiersze tworzą jeden segment, jest to pojedyncze zachowanie. Spośród pozostałych segmentów zachowuj najdłuższy, dopóki liczba zachowanych nie osiągnie `maxPoints`. Remisy zachowują wcześniejszy segment.
2. Przydziel każdemu zachowanemu segmentowi jeden punkt, a następnie rozdziel `maxPoints` pomniejszone o tę liczbę metodą największej reszty, według liczby wierszy każdego zachowanego segmentu. Budżet wyższy niż liczba wierszy segmentu jest obcinany do tej liczby, a zwolnione punkty trafiają do zachowanego segmentu, który nadal ma miejsce i najwięcej wierszy.
3. Segment z budżetem 1 wnosi swój pierwszy wiersz. Budżet 2 wnosi jego pierwszy i ostatni. Budżet 3 lub więcej to LTTB do tego budżetu.
4. Jeśli pierwszy surowy wiersz okna lub ostatni surowy wiersz został odrzucony, zastąp punkt końcowy jego segmentu tym surowym wierszem. Wynik pozostaje na poziomie `maxPoints` lub poniżej.
5. `gapBefore` jest true na pierwszym zwróconym punkcie każdego segmentu poza pierwszym. `downsampled` jest true.

Lista dostarczana widżetowi ma już co najwyżej 500 punktów. Wykres rejestracji przerywa linię na `gapBefore`, gdy `downsampled` jest true, jak opisano w [temperature-dashboard.md](temperature-dashboard.md). Wykres na żywo ignoruje `gapBefore` i utrzymuje poprzednią wartość.

Wykres rejestracji odwzorowuje każdy punkt na punkt wykresu (spot). Wykres na żywo zamiast tej listy wstawia utrzymywane punkty opisane w [temperature-dashboard.md](temperature-dashboard.md):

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

`millisecondsSinceEpoch` to liczba całkowita mieszcząca się w 53-bitowej mantysie, więc double jest dokładną milisekundą. `temperatureC` to mała liczba całkowita i pozostaje dokładna jako double. Wykres wybiera `minX`, `maxX`, `minY` i `maxY`. Na wykresie na żywo okno to dwie minuty, a zakres Y przylega do próbek. Na wykresie rejestracji `minX` i `maxX` to pierwszy i ostatni punkt. Oba pozostają w zakresie 0–255, jak określa [temperature-dashboard.md](temperature-dashboard.md).

`latest` zawiera elementy z `samples`, w tym elementy, które nie zostały zapisane. `range` i `recording` zawierają wyłącznie zatwierdzone punkty pomiarowe. Rozłączenie zostawia przerwę w czasie, a magazyn nie wstawia punktu wypełniającego. Wykres na żywo utrzymuje poprzednią wartość przez tę przerwę. Wykres rejestracji przerywa tam linię.

`watch` dla `latest` emituje bieżącą listę przy subskrypcji, a następnie ponownie po każdym elemencie od klienta. `watch` dla `range` i `recording` emituje bieżącą serię przy subskrypcji, a następnie ponownie po zapisie, który zatwierdził wiersze widoczne dla zapytania. Chwilowym odczytem jest `currentTemperature`. Wykres główny to `latest`, a nie strumień GATT.

## Błędy

| Awaria | Bieżąca temperatura i `samples` | Oczekująca partia | Plik | Strumień serii |
| --- | --- | --- | --- | --- |
| Element, gdy rejestracja jest wyłączona, albo po tym, jak zatrzymanie przestało dopisywać | zaktualizowane | bez zmian | bez zmian | `latest` się aktualizuje. `range` i `recording` nie |
| Zdarzenie błędu GATT | zachowane | zachowana | bez zmian | bez zmian. Bramka rejestracji pozostaje tam, gdzie była |
| Zapis zgłasza wyjątek, w tym `SQLITE_FULL` | zachowane | zachowana, ponawiana przy następnym takcie. Nieudana próba niczego nie zatwierdziła | ostatnie zatwierdzone punkty pomiarowe | ostatnia seria pozostaje. Timer loguje błąd. `stopRecording()` i `dispose()` go przekazują |
| Wstawienie w `startRecording()` zgłasza wyjątek | bez zmian wskutek awarii | bez zmian | brak nowego wiersza rejestracji | stan pozostaje wyłączony, błąd jest zgłaszany wywołującemu |
| `range` z `end <= start`, albo `recording` z pustym id | bez zmian | bez zmian | bez zmian | `ArgumentError` do wywołującego |
| uuid dla `recording`, który nie odpowiada żadnemu wierszowi | bez zmian | bez zmian | bez zmian | pusta lista `points` |
| `dispose()` na bezczynnym magazynie | porzucone razem z magazynem | pusta | zamknięty | zamknięty |

Nieudany zapis nie jest zgłaszany jako pusty wykres. Widżet zachowuje ostatni `TemperatureSeries`.

## Poza zakresem

- Przycisk rejestracji i widżet wykresu na żywo. Kolory, gesty, etykiety osi i przerwy opisano w [temperature-dashboard.md](temperature-dashboard.md). Ekran zakończonej rejestracji opisano w [recording-history.md](recording-history.md).
- Wysyłanie lub replikacja pliku rejestracji.
- Rejestracja, gdy proces jest zawieszony. Klient GATT już nie może utrzymać radia przy życiu w tle. Zakończenie procesu przy włączonej rejestracji pozostawia wiersz otwarty; następne uruchomienie go zamyka. `samples` nie przetrwa takiego zakończenia.
- Więcej niż jedno źródło serii. Aplikacja ma jedno urządzenie peryferyjne.
- Zmiana zapisanej próbki, usuwanie rejestracji lub zapis czegokolwiek innego niż `Item` ze strumienia GATT. Schemat definiuje kaskadę usuwania; ten magazyn nie ma metody usuwania.
- Decymacja tego, co jest zapisane. `samples` i rejestracja przechowują surowe próbki. LTTB jest stosowane przy odczycie `range` i `recording`. `latest` to sama lista.
- Drugi plik SQLite lub limit liczby stron. Plik rejestracji to schemat wyłącznie z dopisywaniem z [local-database.md](local-database.md).

## Kryteria akceptacji

- Magazyn jest tworzony z `temperatureStoreProvider` w `ProviderScope`, widżet główny obserwuje tego providera, a trasę można wypchnąć i zdjąć bez anulowania timera zapisu, subskrypcji elementów, `samples` ani otwartej rejestracji.
- `samples` to `List<Item>` z co najwyżej 500 elementami, a bieżąca temperatura to `temperatureC` ostatniego elementu. Jedynym plikiem SQLite, który magazyn otwiera, jest `recordings.sqlite`. Start procesu ma pustą listę i bieżącą temperaturę równą null. `SeriesQuery.latest()` to ta lista.
- Rejestracja startuje jako wyłączona. Element, który napłynie, gdy jest wyłączona, albo po tym, jak `stopRecording()` przestało dopisywać, aktualizuje bieżącą temperaturę i jest dopisywany do `samples`, a nie ma go w oczekującej partii ani w `datapoint`.
- `startRecording()` wstawia jedną rejestrację z nowym uuid zapisanym małymi literami, `end_date` równym null i `datapoint_count` równym 0, a następnie emituje `RecordingStatus.on`. Drugie `startRecording()`, gdy rejestracja jest włączona albo rozpoczęcie lub zatrzymanie jest w toku, zgłasza `StateError` i nie wstawia wiersza. Po zakończeniu `stopRecording()` kolejne `startRecording()` wstawia inny uuid i pozostawia `end_date` poprzedniej ustawione. Elementy, które napłyną przed zatwierdzeniem wstawienia, są w `samples`, a nie w tej rejestracji.
- `stopRecording()` zapisuje oczekującą partię do tej rejestracji, ustawia `end_date` i emituje `RecordingStatus.off()`. Późniejszy element jest dopisywany do `samples`, a nie ma go w `datapoint`. `stopRecording()`, gdy rejestracja jest już wyłączona, kończy się bez zapisu.
- Przy otwarciu rejestracja pozostawiona z `end_date` równym null jest zamykana poleceniem zamknięcia porzuconej rejestracji i nie jest dla niej wstawiany żaden punkt pomiarowy.
- Gdy rejestracja jest włączona, próbki są dopisywane do `samples` natychmiast i trafiają do `datapoint` co 30 sekund, z `Item.timestamp` i oryginalnym `temperatureC`, a nie z czasem zapisu. Nieudany zapis niczego nie zatwierdza, a następny zapis wstawia tę partię jeden raz. Gdy `samples` zawiera 500 elementów, następny element usuwa najstarszy z listy i pozostawia zapisaną kopię w jego rejestracji.
- Zapytanie zwraca co najwyżej 500 punktów. `latest` zwraca każdy element `samples`, w kolejności, i aktualizuje się, gdy klient dostarcza element. Zakres lub rejestracja z więcej niż 500 wierszami zwraca co najwyżej 500 zatwierdzonych punktów, w tym pierwszy i ostatni surowy znacznik czasu w tym oknie, z `downsampled` równym true. `gapBefore` jest true na pierwszym zwróconym punkcie każdego segmentu po przerwie dłuższej niż pięć sekund. `recording` zwraca wyłącznie zatwierdzone punkty pomiarowe tej rejestracji.
- Lista dostarczana widżetowi to `TemperatureSeries`, której punkty są posortowane według czasu i odwzorowują się na `FlSpot`, jak opisano wyżej.
- Dwa widżety mogą jednocześnie obserwować dwie różne wartości `SeriesQuery`, a zwolnienie jednego widżetu anuluje tylko tę subskrypcję.
- Błąd GATT lub rozłączenie pozostawia bieżącą temperaturę, `samples` i zatwierdzone punkty pomiarowe bez zmian oraz pozostawia bramkę rejestracji bez zmian.
- Nieudany zapis pozostawia oczekującą partię na miejscu, a następny takt wstawia ją jeden raz.
- `dispose()`, gdy rejestracja jest włączona, wykonuje `stopRecording()`, a następnie zamyka bazę rejestracji. `dispose()` przy wyłączonej rejestracji i pustej partii kończy się bez zgłaszania wyjątku.
