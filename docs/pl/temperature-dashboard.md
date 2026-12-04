# Pulpit temperatury

> English version: [../en/temperature-dashboard.md](../en/temperature-dashboard.md)

Pulpit jest treścią ekranu głównego w głównym drzewie. Pozostaje zamontowany przez cały czas życia `MainApp`. Pokazuje bieżącą temperaturę jako dużą tablicę, niedawną historię jako wykres liniowy z prostymi odcinkami oraz przycisk rejestracji, który przełącza rejestrację.

Historią jest `TemperatureSeries` z `temperatureSeriesProvider`, opisany w [temperature-store.md](temperature-store.md). Tablica to `currentTemperatureProvider` z tego samego magazynu. Pulpit nie obserwuje klienta GATT. Wykres główny to lista próbek o stałym rozmiarze z magazynu, a zarówno tablica, jak i wykres poruszają się przy każdej próbce z tego klienta. Zakończone rejestracje to osobna trasa, opisana w [recording-history.md](recording-history.md).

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

`21°C` to tablica. `[● Rec]` to przycisk rejestracji. `H` to przycisk historii, który wypycha trasę rejestracji. W orientacji pionowej tablica jest wyśrodkowana w górnej części ekranu, wykres wypełnia szerokość pod nią, a przycisk rejestracji jest wyśrodkowany pod wykresem. W orientacji poziomej tablica i pod nią przycisk rejestracji są wyśrodkowane w panelu po lewej, a wykres wypełnia pozostałą szerokość po prawej. Przycisk historii znajduje się na górnym końcu w obu orientacjach.

## Miejsce w drzewie

`MainApp` już obserwuje `temperatureStoreProvider`, zgodnie z opisem magazynu. Pulpit jest treścią scaffoldu tego ekranu głównego. Nie uruchamia ani nie zatrzymuje klienta GATT i nie zwalnia magazynu.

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

Ekran główny nie ma paska aplikacji. Tablica znajduje się na górze treści, pod paskiem stanu. Trasa rejestracji ma pasek aplikacji, opisany w [recording-history.md](recording-history.md).

`TemperatureDashboard` układa tablicę, przycisk rejestracji, przycisk historii i wykres:

| Widżet | Obserwuje | Rola |
| --- | --- | --- |
| `TemperatureReadout` | `currentTemperatureProvider` i `recordingProvider` | Duża tablica. Jej kolor pokazuje stan rejestracji |
| `RecordingButton` | `recordingProvider` | Rozpoczyna i zatrzymuje rejestrację |
| `TemperatureChart` | `temperatureSeriesProvider(const SeriesQuery.latest())` | Wykres liniowy |
| Przycisk historii | nic | Wypycha `RecordingHistoryScreen` |

Żaden z tych widżetów nie obserwuje `itemsProvider`. Liczba na tablicy nie zależy od tego, czy rejestracja jest włączona. `recordingProvider` wybiera kolor, etykietę semantyki oraz metodę wywoływaną przez dotknięcie. Nowa próbka aktualizuje tablicę i `SeriesQuery.latest()`, więc wykres przebudowuje się razem z listą. Wykres przebudowuje się także z każdą pełną sekundą zegara, aby przedłużyć utrzymywaną linię do tej sekundy. Przełączenie rejestracji samo w sobie nie zmienia punktów.

Obie orientacje budują tę samą tablicę, ten sam przycisk rejestracji, przycisk historii i wykres. Zmienia się tylko kierunek, więc tablica i wykres nie mogą pokazywać różnych próbek w orientacji pionowej i poziomej.

## Biblioteki

| Zagadnienie | Biblioteka | Rola |
| --- | --- | --- |
| Wykres liniowy | [`fl_chart`](https://pub.dev/packages/fl_chart) 1.x (aktualna stabilna 1.3.2) | Rysuje serię. To zależność, którą magazyn pozostawił widżetowi |
| Czas życia i dostęp | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (aktualna stabilna 3.5.0) | Odczytuje `currentTemperatureProvider`, `recordingProvider` i `temperatureSeriesProvider` |

Żadnego innego pakietu. Etykiety zegara i zakres osi Y są formatowane w `chart_format.dart`. Pulpit nie dodaje `Theme`; kolory pochodzą z otaczającego `ColorScheme`.

## Dane

Zapytanie wykresu jest stałe:

```dart
const SeriesQuery.latest()
```

Oznacza to każdy element listy próbek o stałym rozmiarze, co najwyżej 500, od najstarszego do najnowszego. `downsampled` jest false dla tego zapytania. Serią jest ta lista przez cały czas, także gdy rejestracja jest wyłączona. Rysowanym oknem jest opisane niżej dwuminutowe okno na żywo, a poziomy gest przeciągnięcia przesuwa je wstecz po liście. Pulpit nigdy nie buduje `SeriesQuery.range` ani `SeriesQuery.recording`. Wybrana rejestracja to trasa historii.

Punkty korzystają z mapowania z magazynu. `x` to `timestamp.millisecondsSinceEpoch` jako double, a `y` to `temperatureC` jako double. Widżet sam dostarcza `minX`, `maxX`, `minY` i `maxY`.

Tablica to liczba całkowita z `currentTemperatureProvider`. Null, czyli stan przed pierwszą próbką procesu, rysuje pauzę (em dash). Magazyn przechowuje tę liczbę, więc odczyt nie przechowuje własnej temperatury i nie potrzebuje `GlobalKey` przez podział orientacji. `TemperatureChart` przechowuje dwa elementy stanu: prawą krawędź okna, gdy użytkownik przesunął je wstecz, oraz timer, który uruchamia się o następnej pełnej sekundzie. Temperatura pokazywana po obrocie pochodzi z magazynu.

Tablica nigdy nie czyta oczekującej partii do zapisu. Próbka jest widoczna na tablicy, gdy tylko magazyn ustawi bieżącą temperaturę, czyli przed zapisem (flush).

## Układ

Pulpit odczytuje `Orientation` za pomocą `OrientationBuilder`. `Orientation.portrait` to układ pionowy. `Orientation.landscape` to układ poziomy. Flutter zgłasza orientację poziomą zawsze, gdy okno jest szersze niż wyższe, w tym przy obu obrotach na bok.

Treść jest opakowana w `SafeArea`, a następnie wypełniona odstępem 16 pikseli logicznych z każdej strony. Tablica, przycisk historii i wykres pozostają w obrębie bezpiecznego obszaru.

Układ orientacji jest pierwszym dzieckiem `Stack`. Przycisk historii jest drugim dzieckiem, wyrównanym do górnego końca, więc odbiera dotknięcie. To `IconButton`, 48 na 48 pikseli logicznych, ikona `Icons.history`, podpowiedź `Recordings`. Jego etykieta semantyki to `Recordings`. Naciśnięcie wypycha `RecordingHistoryScreen` na głównym nawigatorze i nie wywołuje `startRecording()` ani `stopRecording()`. Pulpit pozostaje zamontowany pod tą trasą. Rejestracja i sesja GATT działają dalej.

Orientacja pionowa to `Column` z `CrossAxisAlignment.stretch`:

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

Tablica zajmuje własną wysokość i jest wyśrodkowana w osi poziomej, w górnej części treści. Odstęp 48 pikseli z każdej strony utrzymuje ją z dala od przycisku historii i zachowuje ten środek na treści. Przycisk rejestracji zajmuje własną wysokość i jest wyśrodkowany pod wykresem. Wykres zajmuje pozostałą wysokość i pełną szerokość.

Orientacja pozioma to `Row` z `CrossAxisAlignment.stretch`:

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

`paneWidth` to 34% szerokości wewnątrz 16-pikselowego odstępu (`constraints.maxWidth * 0.34` na tym `LayoutBuilder`). Tablica i przycisk rejestracji pod nią są wyśrodkowane razem w tym panelu. Wykres zajmuje pozostałą szerokość i pełną wysokość. Przycisk historii nakłada się na górny koniec panelu wykresu.

## Odczyt (tablica)

Tablica to jedna linia tekstu i nie reaguje na dotknięcia. Temperatura 21 to łańcuch `21°C`, z użyciem U+00B0. Bez spacji, bez części dziesiętnej. Wartością jest liczba całkowita z sekcji danych, a nie sformatowany double.

Styl tekstu to 96 pikseli logicznych, grubość `w400`, wysokość 1, z cyframi tabelarycznymi. Kolor to `colorScheme.error`, gdy `RecordingStatus.enabled` jest true, oraz `colorScheme.onSurface`, gdy jest false. Kolor oznacza stan rejestracji. Błąd GATT go nie zmienia. Linia jest opakowana w `FittedBox` z `BoxFit.scaleDown`, więc wąski panel w orientacji poziomej lub duża skala tekstu zmniejszają tablicę zamiast powodować przepełnienie. Nie powiększa się ponad 96.

Gdy żadna temperatura nie została jeszcze ustalona, ten sam styl rysuje pauzę (`—`, U+2014) i nic więcej.

Etykieta semantyki tablicy to `21 degrees Celsius`, albo `No temperature` dla pauzy. Wyświetlany łańcuch pozostaje `21°C` lub `—`.

## Przycisk rejestracji

`RecordingButton` to `FilledButton.icon`. Gdy rejestracja jest wyłączona, ma etykietę `Start recording` z `Icons.fiber_manual_record` w domyślnych kolorach wypełnienia. Gdy rejestracja jest włączona, ma etykietę `Stop recording` z `Icons.stop`, na `colorScheme.error` z `colorScheme.onError`. Jego etykieta jest jego etykietą semantyki.

Dotknięcie wywołuje `ref.read(temperatureStoreProvider).startRecording()`, gdy rejestracja jest wyłączona, oraz `stopRecording()`, gdy jest włączona. Dotknięciem jest ten future. Gdy future jest wykonywany, `onPressed` ma wartość null. To strumień stanu, a nie wywołanie w toku, wybiera etykietę i kolory, dla przycisku i dla tablicy: podczas `startRecording()` pozostają one w stanie wyłączonym, dopóki stan nie wyemituje „włączone”, a podczas `stopRecording()` pozostają w stanie włączonym, dopóki stan nie wyemituje „wyłączone”. Nieudane wywołanie pokazuje swój błąd w `SnackBar`.

## Wykres

`TemperatureChart` buduje jeden `LineChart` z bieżącej serii. Linia składa się z prostych odcinków: `isCurved` jest false, a `isStepLineChart` jest false. `barWidth` wynosi 2. Kolor to `colorScheme.primary`. `belowBarData` i `aboveBarData` są ukryte. `clipData` to `FlClipData.all()`.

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

Pulpit przekazuje zapytanie domyślne. Ekran rejestracji przekazuje `SeriesQuery.recording`, opisane w [recording-history.md](recording-history.md).

### Brak danych i oczekiwanie

| Provider serii | Obszar wykresu |
| --- | --- |
| Ładowanie, brak jeszcze wartości | Wyśrodkowany `CircularProgressIndicator` |
| Dane z pustą listą `points` | Wyśrodkowana etykieta `No samples yet`, w stylu `bodyLarge` i kolorze `colorScheme.onSurfaceVariant` |
| Błąd, brak zachowanej wartości | Ta sama etykieta `No samples yet` |
| Dane, albo zachowana wartość podczas późniejszego błędu | Wykres liniowy |

Pusta etykieta nie jest `LineChart`. Pusta lista punktów nie jest przekazywana do `fl_chart`.

### Dziedzina

Na wykresie na żywo dziedzina ma zawsze szerokość `liveWindow`, czyli dwie minuty, więc wykres zachowuje skalę w miarę gromadzenia próbek. Gdy podąża za bieżącym czasem, `maxX` to zegar zaokrąglony w dół do pełnej sekundy, a `minX` to dwie minuty wcześniej. Poziome przeciągnięcie przesuwa okno: przeciągnięcie w prawo cofa w czasie o przeciągniętą część szerokości obszaru wykresu razy dwie minuty. Szerokość obszaru wykresu to szerokość wykresu minus `leftReserve`, 36 pikseli logicznych. Lewa oś się nie porusza. Po cofnięciu okno pozostaje przy tym czasie i nie podąża za zegarem. Utrzymywana linia jest nadal rysowana do bieżącej sekundy i przycinana do okna. Prawa krawędź zatrzymuje się dwie minuty po pierwszej próbce na liście, więc lewa krawędź nie przekracza tej próbki. Przeciągnięcie do przodu do bieżącego czasu wznawia podążanie. Przy mniej niż dwóch minutach próbek nie ma dokąd przesuwać. Naciśnięcie i przytrzymanie nadal pokazuje podpowiedź. Czas trwania animacji `LineChart` wynosi zero, więc takt zastępuje linię zamiast ją animować.

Na wykresie rejestracji `minX` i `maxX` to pierwszy i ostatni punkt. `FlSpot.nullSpot` nie jest częścią dziedziny.

Gdy pierwszy i ostatni znacznik czasu są równe, dziedzina jest rozszerzana o `flatWindow / 2` z każdej strony, więc pojedyncza próbka leży w środku 30-sekundowego okna i `minX < maxX`.

`minY` i `maxY` przylegają do próbek zamiast przypinać oś do 0 i 255. Linia temperatury pokojowej na osi 0–255 leżałaby na dnie wykresu. Dziedzina pozostaje w obrębie bajtu GATT, 0–255.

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

Seria, której rozpiętość wynosi już co najmniej 4 stopnie, otrzymuje 10% tej rozpiętości jako margines powyżej i poniżej. Płaskniejsza seria otrzymuje okno dokładnie 4 stopni wyśrodkowane na próbkach, następnie ograniczone do 0–255. Seria przylegająca do 0 lub do 255 zachowuje 4-stopniowe okno przy tej krawędzi.

### Linia i przerwy

Punkty pozostają w kolejności znaczników czasu. Magazyn już je sortuje.

Wykres na żywo, `SeriesQuery.latest()` na pulpicie, rysuje utrzymywaną linię (held line). Urządzenie peryferyjne powiadamia tylko wtedy, gdy temperatura się zmienia, więc próbka to wartość, która pozostaje prawdziwa do następnej. Każda wartość jest rysowana płasko aż do jednego `liveTick` przed znacznikiem czasu następnej próbki, następnie linia opada prosto do wartości tej próbki, a ostatnia wartość jest rysowana płasko do bieżącego czasu. Punkty są budowane z próbek: po pierwszym punkcie każdy punkt dodaje punkt na jeden `liveTick` przed własnym `x` z poprzednim `y`, chyba że byłby on w chwili poprzedniego punktu lub wcześniej — wtedy dodawany jest sam punkt — oraz końcowy punkt w bieżącym czasie z ostatnim `y`. Próbki oddalone o mniej niż takt są łączone bezpośrednio. Linia nie ma punktów null ani kropek.

`maxX` to bieżący czas zaokrąglony w dół do pełnej sekundy, gdy okno podąża za zegarem, a w przeciwnym razie przesunięta prawa krawędź. Wykres przebudowuje się z każdą pełną sekundą zegara, a nie na swobodnie działającym timerze jednosekundowym, więc prawy koniec linii przesuwa się dokładnie o jedną sekundę na takt, gdy podąża. Etykiety dolne leżą na okrągłych czasach lokalnych (1, 2, 5, 10, 15 lub 30 sekund, następnie 1, 2, 5, 10, 15 lub 30 minut, następnie godziny), z użyciem najmniejszego kroku, który daje co najwyżej cztery przedziały w oknie. Okno dłuższe niż osiem godzin używa `ceil(hours / 4)` godzin. Krawędzie okna nie otrzymują własnej etykiety. Etykieta to czas lokalny jej linii siatki, więc pozostaje przy tym czasie, gdy okno na żywo się przesuwa. Zapisane próbki pozostają bez zmian. Utrzymywane punkty istnieją tylko w wykresie.

Pozostała część tej sekcji dotyczy wykresu rejestracji, który rysuje zapisane próbki takimi, jakie są.

Rozłączenie zostawia dziurę w czasie, a magazyn nie wstawia wypełniacza. Wykres przerywa tam linię. Gdy `downsampled` jest false, kolejne punkty, których znaczniki czasu różnią się o więcej niż `gapThreshold`, są rozdzielane `FlSpot.nullSpot`. Gdy `downsampled` jest true, punkt z ustawionym `gapBefore` jest oddzielany od poprzedniego punktu przez `FlSpot.nullSpot`, a sama różnica znaczników czasu nie wstawia punktu null. Redukcja rozmieszcza punkty; to rozmieszczenie jest dziurą tylko wtedy, gdy magazyn ustawił `gapBefore`. `fl_chart` rozpoczyna nowy segment po punkcie null, więc linia nie opada skosem przez dziurę. Dziura nadal zajmuje miejsce w poziomie, ponieważ `x` to rzeczywisty znacznik czasu.

Pięć sekund to cztery pominięte próbki przy domyślnym jednosekundowym odpytywaniu i więcej niż jedno spóźnione powiadomienie. Wykres na żywo nie używa tego progu. Utrzymuje poprzednią wartość przez przerwę, w tym rozłączenie, i nie rysuje punktu null.

Kropki są wyłączone dla punktu, który dzieli segment z sąsiadem. Pięćset kropek zamalowałoby pełny pas. Punkt, który jest sam — jedyna próbka lub próbka, której oba sąsiednie punkty są poza `gapThreshold` — jest rysowany za pomocą `FlDotData.checkToShowDot`, więc segment z jednego punktu jest nadal widoczny.

### Osie i dotyk

Tytuły górne i prawe są ukryte. Tytuły lewe i dolne są pokazane. Lewy margines to 36 pikseli logicznych, a dolny to 32. `baselineX` to lokalna północ przed `minX`, więc linia siatki i etykieta, które przypadają na interwał, lądują na okrągłym czasie lokalnym. Poziome linie siatki używają kroku lewych etykiet, w kolorze `colorScheme.outlineVariant`. Wykres na żywo rysuje także pionowe linie siatki co `liveGridStep`, 15 sekund, na `:00`, `:15`, `:30` i `:45`, w tym samym kolorze. Wykres rejestracji nie ma linii pionowych. Nie ma obramowania wykresu.

Lewe etykiety to pełne stopnie. Ich krok to największa z wartości 1, 2, 5, 10, 20, 50 i 100, która jest mniejsza lub równa `(maxY - minY) / 4`, i co najmniej 1.

Dolne etykiety to zegar lokalny urządzenia dla chwili UTC. Czas trwania okna to `maxX - minX`. Okno krótsze niż godzina używa `HH:mm:ss`. Dłuższe okno używa `HH:mm`. Etykiety leżą na okrągłych czasach lokalnych w opisanym wyżej kroku, co najwyżej cztery w obrębie dziedziny, a końce nie otrzymują dodatkowej etykiety. Tekst etykiety jest tworzony bez pakietu `intl`.

Dotyk używa wbudowanej podpowiedzi `LineTouchData`. Podpowiedź pokazuje ten sam łańcuch zegara i temperaturę jako `21°C`, na `colorScheme.inverseSurface` z `onInverseSurface`. Puszczenie dotyku zamyka podpowiedź. Podpowiedź nie powiększa i nie zastępuje `SeriesQuery` wykresu. Na wykresie na żywo poziome przeciągnięcie przesuwa dwuminutowe okno. Wykres rejestracji nie ma przeciągania.

## Błędy

| Sytuacja | Tablica | Wykres |
| --- | --- | --- |
| Brak jeszcze próbki | pauza (em dash) | `No samples yet`, albo wskaźnik postępu podczas ładowania pierwszej serii |
| `currentTemperatureProvider` ma wartość | ta liczba całkowita | bieżąca seria `latest` |
| Błąd GATT po tym, jak tablica pokazała temperaturę | temperatura zachowana przez magazyn | lista próbek zachowana przez magazyn |
| Strumień serii zgłasza błąd, wartość jest zachowana | bez zmian | zachowana seria |
| Strumień serii zgłasza błąd, nic nie zachowano | bieżąca temperatura, albo pauza gdy jest null | `No samples yet` |
| Jedna próbka na liście | ta temperatura | płaska linia od tej próbki do bieżącego czasu |
| Przez pewien czas brak nowej próbki | bez zmian | płaska linia nadal wydłuża się do bieżącego czasu, raz na sekundę |
| Nowa próbka o innej wartości | ta temperatura | linia opada w ciągu jednej sekundy do nowej wartości w jej znaczniku czasu i ją utrzymuje |
| Wykres rejestracji: surowe punkty oddalone o więcej niż 5 sekund | bez zmian | linia urywa się i wznawia po dziurze |
| Wykres rejestracji: zredukowany, `gapBefore` ustawione na punkcie | bez zmian | punkt null przed tym punktem, bez punktu null z samego rozmieszczenia |
| Rejestracja przełączona | ta sama temperatura, w `colorScheme.error`, gdy stan jest włączony, i `onSurface`, gdy jest wyłączony | ta sama lista. Późniejsze próbki od klienta są rysowane niezależnie od tego, czy rejestracja jest włączona |
| Wypchnięto trasę historii | bez zmian, nadal zamontowana | bez zmian |

Błąd GATT lub nieudany zapis (flush) nie może czyścić ekranu. Magazyn zachowuje bieżącą temperaturę i `samples` i nie emituje pustego wykresu dla nieudanego zapisu. Wyłączenie rejestracji nie czyści żadnego z nich.

## Poza zakresem

- Skanowanie, łączenie i rozłączanie. `GattConnector` jest właścicielem sesji GATT, opisanej w [gatt-client.md](gatt-client.md).
- Jakiekolwiek zapytanie inne niż `SeriesQuery.latest()` na tym pulpicie. Nie ma powiększania szczypaniem ani selektora zakresu. Wykres na żywo się przesuwa, za pomocą opisanego wyżej poziomego przeciągnięcia. Zakończona rejestracja to [recording-history.md](recording-history.md), a ten wykres się nie przesuwa.
- Odczyt klienta GATT lub rysowanie oczekującej partii do zapisu. Tablica czyta bieżącą temperaturę. Wykres czyta `samples`.
- Drugi wykres na pulpicie. Wykres rejestracji to inna trasa i używa tego `TemperatureChart`.
- Zmiana zapisanej próbki, eksport pliku lub jego wysyłanie.
- Osobny układ dla tabletu. Szerokość większa niż wysokość to opisany wyżej wiersz układu poziomego.
- Własna paleta. Wykres, tablica i przycisk rejestracji używają otaczającego `ColorScheme`.

## Kryteria akceptacji

- `TemperatureDashboard` jest treścią scaffoldu `MainApp` i jest zamontowany razem z ekranem głównym, a nie wypchnięty jako trasa. `MainApp` obserwuje `temperatureStoreProvider` i `gattConnectorProvider`. Pulpit nie uruchamia żadnego z nich.
- W orientacji pionowej prostokąt tablicy znajduje się nad prostokątem wykresu, tablica jest wyśrodkowana poziomo w treści, a wykres wypełnia pozostałą szerokość i wysokość.
- W orientacji poziomej prostokąt tablicy znajduje się na lewo od prostokąta wykresu, tablica jest wyśrodkowana w lewym panelu, ten panel ma 34% szerokości wewnątrz 16-pikselowego odstępu, a wykres wypełnia pozostałą szerokość i pełną wysokość.
- Obrót z pionu do poziomu i z powrotem pokazuje tę samą temperaturę, którą tablica pokazywała przed obrotem, w tym temperaturę zachowaną przez magazyn po błędzie GATT. Pulpit nie obserwuje `itemsProvider`.
- Gdy `currentTemperatureProvider` zawiera liczbę całkowitą, tablica to ta liczba z dopiskiem `°C`, bez części dziesiętnej. Każda nowa próbka aktualizuje tablicę i wykres. Serią jest lista o stałym rozmiarze, także gdy rejestracja jest wyłączona, a rysowane okno to dwie minuty tej listy.
- W orientacji pionowej przycisk rejestracji jest wyśrodkowany pod wykresem. W orientacji poziomej jest pod tablicą, wyśrodkowany w lewym panelu.
- Dotknięcie przycisku rejestracji przy wyłączonej rejestracji wywołuje `startRecording()`. Dotknięcie przy włączonej wywołuje `stopRecording()`. Dotknięcie jest ignorowane, gdy ten future jest wykonywany. Przycisk ma etykietę `Start recording` lub `Stop recording`. Kolor tekstu tablicy to `colorScheme.error`, gdy `RecordingStatus.enabled` jest true, i `colorScheme.onSurface`, gdy jest false, w tym dla pauzy.
- Etykieta semantyki tablicy to `21 degrees Celsius`, albo `No temperature` dla pauzy. Wyświetlany łańcuch pozostaje `21°C` lub `—`.
- Przycisk historii wypycha `RecordingHistoryScreen` i nie rozpoczyna ani nie zatrzymuje rejestracji. Pulpit pozostaje zamontowany, a tablica zachowuje temperaturę.
- Przed jakąkolwiek próbką tablica to pauza, a wykres nie ma punktów.
- Wykres pulpitu obserwuje `const SeriesQuery.latest()` i rysuje jedną nieprzerwaną utrzymywaną linię: płaską przy każdej wartości, jednosekundowe zbocze do każdej nowej próbki i płaską od ostatniej próbki do bieżącego czasu. Nie ma punktów null ani kropek. `isCurved` jest false.
- Bez nowej próbki prawy koniec linii przesuwa się dokładnie o jedną sekundę z każdą pełną sekundą zegara, a dolne etykiety zachowują swoje czasy.
- Wykres na żywo zawsze obejmuje dwie minuty. Poziome przeciągnięcie cofa go w czasie, nie wcześniej niż dwie minuty po pierwszej próbce na liście. Przeciągnięcie z powrotem do bieżącego czasu sprawia, że znów podąża za zegarem. Próbki magazynu nie są przez to zmieniane.
- Na wykresie rejestracji para kolejnych punktów oddalonych o więcej niż 5 sekund w serii z `downsampled` równym false wytwarza `FlSpot.nullSpot` między nimi i żaden segment nie przecina tej pary. Punkt bez sąsiada w obrębie progu jest rysowany jako kropka. W zredukowanej serii punkt null jest wstawiany tylko przed punktem z ustawionym `gapBefore`.
- `minY` i `maxY` pozostają w zakresie 0–255. Seria, która nie jest płaska, używa okna z marginesem 10% jej rozpiętości. Seria płaska używa okna 4 stopni.
- Pusta seria pokazuje `No samples yet` i nie buduje `LineChart`. Pierwsze ładowanie, bez jeszcze żadnej wartości, pokazuje wskaźnik postępu.
- Dotyk na wykresie pokazuje podpowiedź z lokalnym czasem zegara i temperaturą. Dotyk nie zmienia zapytania.
- Przy wyłączonej rejestracji próbka aktualizuje tablicę, `samples` i wykres, a `recordings.sqlite` pozostawia bez zmian.
- Nieudany zapis (flush) lub błąd GATT pozostawia na ekranie zarówno ostatnią tablicę, jak i ostatnią serię.
