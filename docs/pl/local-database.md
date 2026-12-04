# Lokalna baza danych

> English version: [../en/local-database.md](../en/local-database.md)

Aplikacja przechowuje na urządzeniu jeden plik SQLite. **Rejestracja** (ang. *recording*) to jedna zarejestrowana sesja. **Punkt pomiarowy** (ang. *datapoint*) to jedna próbka temperatury należąca do tej rejestracji. Plik jest zapisem tych sesji. Magazyn temperatury, opisany w [temperature-store.md](temperature-store.md), jest jedynym czytelnikiem i jedynym piszącym. Widżety komunikują się z magazynem. Klient GATT nie otwiera tego pliku. Niniejszy dokument opisuje schemat.

To jest jedyna baza danych. Magazyn przechowuje też w pamięci listę o stałym rozmiarze z najnowszymi próbkami, a wykres na ekranie głównym rysuje właśnie tę listę. Lista nie jest tabelą w tym pliku. Na dysku SQLite otrzymuje kształt, do którego został zaprojektowany: wstawianie wyłącznie przez dopisywanie, całkowitoliczbowy rowid, zwykły indeks dla kolejności odczytu oraz klucze obce. Wiersze nie są nadpisywane w miejscu w celu odzyskiwania przestrzeni.

Rejestracja ma przełącznik. Włączenie go wstawia nową rejestrację. Wyłączenie ustawia `end_date` tej rejestracji. Przy kolejnym włączeniu magazyn wstawia następny wiersz z nowym `uuid`. Wiersz, który ma już `end_date`, pozostaje zamknięty. Gdy przełącznik jest wyłączony, magazyn nie wstawia punktów pomiarowych. Przełącznikiem jest przycisk rejestracji na pulpicie, opisany w [temperature-dashboard.md](temperature-dashboard.md). Zakończone rejestracje są wylistowane w [recording-history.md](recording-history.md).

Wartość i czas próbki to `Item` z GATT: `temperature` to `Item.temperatureC`, a `timestamp` to `Item.timestamp`. Oba opisano w [gatt-client.md](gatt-client.md).

## Biblioteki

| Zagadnienie | Biblioteka | Rola |
| --- | --- | --- |
| Lokalna baza danych | [`drift`](https://pub.dev/packages/drift) 2.35.x (aktualna stabilna 2.35.4), wraz z `drift_dev` 2.35.x | Tabele, generowana kolumna `duration`, zapytania |
| Ścieżka bazy | [`path_provider`](https://pub.dev/packages/path_provider) 2.x (aktualna stabilna 2.1.6) oraz [`path`](https://pub.dev/packages/path) | `recordings.sqlite` w katalogu wsparcia aplikacji |
| SQLite na urządzeniu | [`sqlite3`](https://pub.dev/packages/sqlite3) 3.x (aktualna stabilna 3.9.2) | Dołącza natywną bibliotekę, którą `NativeDatabase` otwiera na Androidzie i iOS, przez haki budowania Darta |

SQL jest wykonywany przez `package:sqlite3`. Wersja 3.x dostarcza SQLite razem z aplikacją, więc aplikacja nie zależy od `sqlite3_flutter_libs`, które jest przestarzałe w wersji 3.x. Generowanie kodu używa `drift_dev` i `build_runner` jako zależności deweloperskich.

## Plik

Plikiem jest `<application support>/recordings.sqlite`. Drift otwiera go z wymuszonymi kluczami obcymi. Drift już wykonuje `PRAGMA foreign_keys = ON` przy otwieraniu bazy. Schemat ustawia dodatkowo:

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

`synchronous = NORMAL` z WAL to ustawienie, które SQLite dokumentuje dla baz danych aplikacji: transakcja, która została zatwierdzona, przetrwa zakończenie procesu. `user_version` schematu wynosi 1. Nie ma `max_page_count`. Rejestracja zachowuje każdą próbkę, więc plik rośnie przez zwykłe wstawienia.

## Schemat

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

`recording_one_open` indeksuje stałą `1` dla każdego wiersza, którego `end_date` jest null. Druga otwarta rejestracja powoduje `SQLITE_CONSTRAINT`. Unikalny indeks wyłącznie na `end_date` by tego nie zapewnił: SQLite traktuje każdy null jako odrębną wartość.

Tabele Drifta opisują kolumny, w tym wirtualną kolumnę `duration`. Indeks częściowy i dwa wyzwalacze są tworzone w `onCreate` za pomocą powyższego SQL.

## Rejestracja (tabela `recording`)

| Kolumna | Typ | Znaczenie |
| --- | --- | --- |
| `uuid` | tekst, klucz główny | UUID w wersji 4, kanoniczny zapis 8-4-4-4-12, małe litery szesnastkowe. Aplikacja nadaje go przy otwarciu rejestracji |
| `start_date` | liczba całkowita | Mikrosekundy Unix, UTC, chwila otwarcia rejestracji |
| `end_date` | liczba całkowita, null | Mikrosekundy Unix, UTC, chwila zamknięcia rejestracji. Null, dopóki rejestracja jest otwarta |
| `datapoint_count` | liczba całkowita | Liczba wierszy `datapoint` tej rejestracji. Zaczyna od 0. Zwiększa ją wyzwalacz wstawiania |
| `duration` | liczba całkowita, null, generowana | `end_date - start_date`, w mikrosekundach. Null, gdy `end_date` jest null |

`start_date` i `end_date` to chwile w czasie, zapisane jako liczby całkowite. Nie są datami kalendarzowymi ani łańcuchami ISO.

`duration` jest opcjonalne, ponieważ rejestracja, która jest nadal otwarta, nie ma końca. Kolumna jest wirtualna: zamknięcie rejestracji zapisuje `end_date`, a odczyt `duration` zwraca różnicę. Wstawienie lub aktualizacja wymienia `uuid`, `start_date`, `end_date` i `datapoint_count`. Nie wymienia `duration`.

`datapoint_count` jest zdenormalizowane, aby lista rejestracji mogła pokazać liczbę bez skanowania `datapoint`. Wyzwalacz jest jedynym piszącym po wstawieniu wiersza rejestracji. Liczba i wiersze pozostają zgodne, ponieważ obie zmieniają się w transakcji, która wstawia próbki.

Rejestracja jest otwarta, gdy `end_date` jest null. Indeks częściowy dopuszcza jedną otwartą rejestrację.

## Punkt pomiarowy (tabela `datapoint`)

| Kolumna | Typ | Znaczenie |
| --- | --- | --- |
| `id` | liczba całkowita, klucz główny | Klucz wiersza SQLite. Kolejność wstawiania w całym pliku. Tożsamością domenową próbki jest `(recording_id, timestamp, id)` |
| `timestamp` | liczba całkowita | Mikrosekundy Unix, UTC. `Item.timestamp` |
| `temperature` | liczba całkowita | Pełne stopnie Celsjusza, `uint8` z GATT, 0–255. `Item.temperatureC`, zapisane bez zmian |
| `recording_id` | tekst, klucz obcy | `recording.uuid`. `ON DELETE CASCADE` usuwa próbki razem z rejestracją |

`temperature` spoza zakresu 0–255 nie spełnia ograniczenia CHECK. `recording_id`, który nie odpowiada żadnej rejestracji, narusza klucz obcy. Próbka wstawiona do rejestracji, która ma już `end_date`, nie przechodzi `datapoint_recording_open`.

SQLite nie porównuje `timestamp` próbki z `start_date` ani `end_date` jej rejestracji. Magazyn wstawia czas próbki bez zmian, także czas wcześniejszy niż `start_date`. Przy zamknięciu ustawia `end_date` na najpóźniejszą z wartości: czas zatrzymania, `start_date` oraz najnowszy znacznik czasu próbki, dzięki czemu ograniczenie CHECK rejestracji jest spełnione, a `end_date` nie jest wcześniejsze niż ostatnia próbka.

## Zapisy

Otwarcie:

```sql
INSERT INTO recording (uuid, start_date, datapoint_count)
VALUES (?, ?, 0);
```

`start_date` to chwila UTC otwarcia sesji, w mikrosekundach Unix. `end_date` pozostaje null, więc `duration` odczytuje się jako null, a `datapoint_count` wynosi 0. Magazyn wykonuje to polecenie z `startRecording()`, raz przy każdym włączeniu rejestracji, z nowym `uuid`.

Dopisywanie, w jednej transakcji, jedno polecenie na próbkę albo jedno wstawienie zbiorcze:

```sql
INSERT INTO datapoint (timestamp, temperature, recording_id)
VALUES (?, ?, ?);
```

Wyzwalacz dodaje jeden do `datapoint_count` dla każdego wstawionego wiersza. Zapis wielu próbek (flush) to nadal jedna transakcja, więc czytelnik nigdy nie widzi liczby niezgodnej z wierszami.

Zamknięcie:

```sql
UPDATE recording
SET end_date = ?
WHERE uuid = ? AND end_date IS NULL;
```

`end_date` to chwila UTC zamknięcia sesji, w mikrosekundach Unix, i jest większe lub równe `start_date` oraz każdemu `timestamp` w tej rejestracji. Po aktualizacji `duration` odczytuje się jako `end_date - start_date`. Magazyn wykonuje to polecenie z `stopRecording()`, po zatwierdzeniu ostatnich punktów pomiarowych tej rejestracji.

Zamknięcie porzuconej rejestracji, gdy magazyn otwiera plik przy wyłączonej rejestracji. To jest konstrukcja magazynu. Nie wykonuje się, gdy ten proces ma otwartą rejestrację:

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

Zakończenie procesu może pozostawić `end_date` jako null. Przełącznik startuje wyłączony, a częściowy indeks unikalny dopuszcza tylko jeden taki wiersz, więc magazyn zamyka ten wiersz, zanim użytkownik będzie mógł włączyć rejestrację. Polecenie nie zapisuje żadnego punktu pomiarowego. `end_date` wynosi `start_date`, gdy rejestracja nie ma próbek, a w przeciwnym razie jest późniejszym z `start_date` i najnowszej próbki.

Usuwanie:

```sql
DELETE FROM recording WHERE uuid = ?;
```

Kaskada klucza obcego usuwa punkty pomiarowe. Usunięcie otwartej rejestracji jest dozwolone. Następne otwarcie może wtedy wstawić nowy wiersz. Żaden ekran nie wydaje tego polecenia usunięcia. Polecenie to jest kaskadą schematu.

Zakończenie procesu odrzuca transakcję będącą w toku i zachowuje każdą transakcję, która została zatwierdzona.

## Odczyty

Rejestracje, od najnowszej:

```sql
SELECT uuid, start_date, end_date, datapoint_count, duration
FROM recording
ORDER BY start_date DESC, uuid;
```

Zakończone rejestracje, czyli lista pokazywana na ekranie historii. Otwarta rejestracja jest pomijana:

```sql
SELECT uuid, start_date, end_date, datapoint_count, duration
FROM recording
WHERE end_date IS NOT NULL
ORDER BY start_date DESC, uuid;
```

Próbki jednej rejestracji, w kolejności czasu:

```sql
SELECT id, timestamp, temperature, recording_id
FROM datapoint
WHERE recording_id = ?
ORDER BY timestamp, id;
```

`duration` jest w mikrosekundach. Długość w sekundach to `duration / 1000000.0`. Otwarta rejestracja zwraca null dla `end_date` i dla `duration`.

## Poza zakresem

- Interwał zapisu (flush), lista próbek w pamięci, okno wykresu i redukcja liczby punktów. Pozostają w [temperature-store.md](temperature-store.md). Magazyn wstawia punkt pomiarowy tylko wtedy, gdy rejestracja jest włączona.
- Przycisk rejestracji i wykres liniowy na żywo. Opisano je w [temperature-dashboard.md](temperature-dashboard.md). Ekran zakończonej rejestracji opisano w [recording-history.md](recording-history.md).
- Wysyłanie lub replikacja pliku.
- Edycja zapisanej temperatury albo usunięcie jednego punktu pomiarowego z pozostawieniem jego rejestracji.
- Więcej niż jedna otwarta rejestracja.

## Kryteria akceptacji

- Plikiem bazy jest `<application support>/recordings.sqlite`, otwarty z `foreign_keys = ON`, a `user_version` wynosi 1.
- Wstawienie rejestracji zapisuje UUID małymi literami, `start_date` w mikrosekundach Unix, `datapoint_count` równe 0, `end_date` równe null i `duration` równe null.
- Druga rejestracja wstawiona, gdy jedna rejestracja ma `end_date` równe null, kończy się błędem ograniczenia unikalności. Po zamknięciu pierwszej rejestracji można otworzyć kolejną, a to wstawienie używa nowego `uuid`.
- Polecenie zamknięcia porzuconych rejestracji ustawia `end_date` w każdym wierszu, którego `end_date` było null, nie wstawia żadnego punktu pomiarowego i pozostawia `end_date >= start_date`. Rejestracja bez punktów pomiarowych otrzymuje `end_date = start_date`.
- Wstawienie punktu pomiarowego zapisuje `timestamp` i oryginalny bajt `temperature`, a `datapoint_count` rejestracji rośnie o jeden w tej samej transakcji. Partia N próbek zwiększa licznik o N.
- `temperature` spoza zakresu 0–255 jest odrzucana. `recording_id` bez rejestracji jest odrzucany. Wstawienie do rejestracji, która ma ustawione `end_date`, jest odrzucane, a licznik pozostaje bez zmian.
- Ustawienie `end_date` sprawia, że `duration` jest równe `end_date - start_date`. Otwarta rejestracja nadal zwraca null dla obu.
- Usunięcie rejestracji usuwa jej punkty pomiarowe. Kolejny odczyt tego `recording_id` nie zwraca żadnych wierszy.
- Zatwierdzona transakcja jest nadal obecna po zakończeniu procesu. Transakcja, która nie została zatwierdzona, jest nieobecna.
