# Historia rejestracji

> English version: [../en/recording-history.md](../en/recording-history.md)

Historia rejestracji to trasa wypychana przyciskiem historii na pulpicie. Wyświetla listę zakończonych rejestracji, a gdy użytkownik wybierze jedną z nich, rysuje ją na wykresie temperatury.

Zakończona rejestracja to wiersz, którego `end_date` jest ustawione. Otwarta rejestracja pozostaje na wykresie pulpitu. Lista i wykres czytają magazyn temperatury, opisany w [temperature-store.md](temperature-store.md). Widżetem wykresu jest `TemperatureChart`, opisany w [temperature-dashboard.md](temperature-dashboard.md). Wiersze to schemat z [local-database.md](local-database.md).

Wypchnięcie którejkolwiek z tras pozostawia pulpit zamontowany. Rejestracja, timer zapisu i sesja GATT działają dalej. Zdjęcie trasy wraca do ekranu poniżej.

## Biblioteki

| Zagadnienie | Biblioteka | Rola |
| --- | --- | --- |
| Trasy | Flutter | `Navigator.push` z `MaterialPageRoute` na głównym nawigatorze |
| Czas życia i dostęp | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (aktualna stabilna 3.5.0) | Odczytuje `recordingsProvider` i `temperatureSeriesProvider` |

Żadnego innego pakietu. Czas rozpoczęcia i czas trwania są formatowane przez `recordingStartLabel` i `recordingSubtitle` w `history_format.dart`. Kolory pochodzą z otaczającego `ColorScheme`.

## Lista

`RecordingHistoryScreen` to scaffold z paskiem aplikacji. Tytuł to `Recordings`. Przycisk wstecz zdejmuje trasę.

Treść obserwuje `recordingsProvider`. Ten strumień to odczyt zakończonych rejestracji: zamknięte rejestracje, od najnowszej. Otwartej rejestracji w nim nie ma.

| Stan providera | Treść |
| --- | --- |
| Ładowanie, brak jeszcze wartości | Wyśrodkowany `CircularProgressIndicator` |
| Dane z pustą listą | Wyśrodkowana etykieta `No recordings yet`, w stylu `bodyLarge` i kolorze `colorScheme.onSurfaceVariant` |
| Błąd, brak zachowanej wartości | Ta sama etykieta `No recordings yet` |
| Dane, albo zachowana wartość podczas późniejszego błędu | `ListView` z podsumowaniami |

Każdy wiersz to `ListTile`, którego kluczem jest uuid rejestracji.

| Miejsce | Tekst |
| --- | --- |
| Tytuł | Lokalny czas rozpoczęcia, `YYYY-MM-DD HH:mm`, format 24-godzinny, z zerami wiodącymi |
| Podtytuł | Czas trwania, następnie ` · ` (U+00B7), następnie `datapoint_count` i słowo ` samples` |

Czas trwania ma postać `H:MM:SS`. Godziny są bez zer wiodących i mogą przekraczać 23. Minuty i sekundy mają po dwie cyfry. Czas trwania poniżej jednej sekundy to `0:00:00`. Liczba to całkowite `datapoint_count`, bez separatora grupowania. Wiersz dla rejestracji, która rozpoczęła się o 00:03 czasu lokalnego, trwała 90 sekund i zapisała 90 próbek, ma tytuł `2026-11-29 00:03` oraz podtytuł `0:01:30 · 90 samples`. Rok, miesiąc i dzień pochodzą z tego samego lokalnego czasu rozpoczęcia.

Etykieta semantyki kafelka to tytuł, przecinek i podtytuł. Dotknięcie wypycha `RecordingChartScreen` z tym `RecordingSummary`. Dotknięcie nie rozpoczyna ani nie zatrzymuje rejestracji i nie zapisuje próbki.

## Wykres

`RecordingChartScreen` to scaffold z paskiem aplikacji. Tytuł to ten sam lokalny łańcuch czasu rozpoczęcia co w wierszu listy. Przycisk wstecz wraca do listy.

Treścią jest `SafeArea` z odstępem 16 pikseli logicznych, z jednym dzieckiem:

```dart
TemperatureChart(query: SeriesQuery.recording(summary.uuid))
```

Wykres wypełnia treść pod paskiem aplikacji w obu orientacjach. Nie ma przycisku rejestracji ani drugiego wykresu. To jest tryb rejestracji widżetu `TemperatureChart`: rysuje zapisane próbki, z `minX` i `maxX` na pierwszym i ostatnim punkcie. Nie rysuje utrzymywanej linii na żywo, nie utrzymuje dwuminutowego okna, nie przesuwa się i nie rysuje pionowej siatki. Zachowanie przy braku danych, błędzie, osiach, przerwach i podpowiedzi (tooltip) to zachowanie trybu rejestracji tego wykresu. Zapytanie czyta punkty pomiarowe tej rejestracji, co najwyżej 500 punktów, jak określa magazyn. Zredukowana seria przerywa linię tam, gdzie ustawione jest `gapBefore`. Surowa seria przerywa ją tam, gdzie dwie próbki dzieli więcej niż pięć sekund.

Ekran pokazuje podsumowanie, które otrzymał. Nie obserwuje strumienia `Item` na żywo ani listy próbek w pamięci. Próbki, które napływają, gdy ta trasa jest widoczna, trafiają do tej listy, którą wykres ekranu głównego pokazuje natychmiast, a także są wstawiane do otwartej rejestracji, jeśli taka jest dopisywana. Do tego wykresu trafiają dopiero po zatwierdzeniu tego wstawienia.

## Poza zakresem

- Przełącznik rejestracji. Pozostaje na przycisku rejestracji na pulpicie.
- Usuwanie rejestracji, zmiana jej nazwy lub edycja punktu pomiarowego.
- Pokazywanie otwartej rejestracji na liście. Wykres pulpitu to dwuminutowe okno listy próbek o stałym rozmiarze. Ten wykres to jedna zamknięta rejestracja.
- Powiększanie gestem szczypania, przesuwanie oraz jakiekolwiek zapytanie inne niż `SeriesQuery.recording` wybranego uuid.
- Wysyłanie lub eksport pliku.

## Kryteria akceptacji

- Przycisk historii na pulpicie wypycha `RecordingHistoryScreen`. Pulpit pozostaje zamontowany. Rejestracja i sesja GATT pozostają bez zmian.
- Lista pokazuje zamknięte rejestracje, od najnowszej, i pomija rejestrację, której `end_date` jest null.
- Wiersz pokazuje lokalny czas rozpoczęcia jako `YYYY-MM-DD HH:mm`, czas trwania jako `H:MM:SS` oraz zapisane `datapoint_count`. Pusta lista pokazuje `No recordings yet` i nie zawiera `ListView`.
- Dotknięcie wiersza wypycha `RecordingChartScreen` dla tego uuid. Wykres obserwuje `SeriesQuery.recording` tego uuid i żadne inne zapytanie. Tytuł paska aplikacji to łańcuch czasu rozpoczęcia tego wiersza.
- Powrót z wykresu wraca do listy. Powrót z listy wraca do pulpitu, z niezmienioną temperaturą na tablicy i kolorem rejestracji.
- Otwarcie listy lub wykresu nie wywołuje `startRecording()`, `stopRecording()` ani `dispose()` i nie zapisuje żadnej próbki.
