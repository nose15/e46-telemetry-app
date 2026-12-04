# Wymagania funkcjonalne i niefunkcjonalne

Źródła: `docs/` oraz chaty projektowe w tym repozytorium. Pominięto wymagania dotyczące układu ekranów, stylu wykresu, etykiet dostępności i szczegółów interakcji UI.

## Wymagania funkcjonalne

| Id | Wymaganie |
| --- | --- |
| F1 | Automatyczne wyszukanie urządzenia peryferyjnego rozgłaszającego usługę Environmental Sensing (UUID `0x181A`) i nawiązanie z nim połączenia GATT jako urządzenie centralne. |
| F2 | Subskrypcja charakterystyki Temperature (UUID `0x2A6E`) w trybie powiadomień; przy charakterystyce wyłącznie do odczytu — okresowy odczyt z okresem 1 s. |
| F3 | Interpretacja ładunku jako jednego bajtu temperatury w pełnych stopniach Celsjusza (0–255), bez przeliczania; znacznik czasu próbki to chwila nadejścia bajtów w aplikacji (UTC). |
| F4 | Prezentacja bieżącej temperatury oraz historii ostatnich próbek na żywo. |
| F5 | Możliwość włączenia i wyłączenia rejestracji; przy włączeniu utworzenie nowej sesji, przy wyłączeniu — jej zamknięcie. Przy wyłączonej rejestracji brak zapisu próbek do bazy. |
| F6 | Zapis zarejestrowanych próbek w lokalnej bazie SQLite na urządzeniu mobilnym, z zachowaniem znacznika czasu nadejścia próbki w aplikacji. |
| F7 | Prezentacja listy zakończonych rejestracji oraz historii wybranej rejestracji. |
| F8 | Ponowienie skanowania i połączenia po rozłączeniu, po nieudanej próbie połączenia oraz po skanie, który nie znalazł urządzenia. |
| F9 | Emisja poprawnych próbek oraz błędów odczytu/parsowania na strumieniu pozycji; błąd parsowania nie kończy sesji GATT. |
| F10 | Przy starcie magazynu zamknięcie porzuconej otwartej rejestracji pozostałej po poprzednim procesie. |

## Wymagania niefunkcjonalne

| Id | Wymaganie |
| --- | --- |
| N1 | Połączenie bez parowania i bez szyfrowania, zgodnie z konfiguracją serwera GATT. |
| N2 | Utrzymanie klienta GATT i magazynu danych poza czasem życia pojedynczego ekranu; zmiana trasy nawigacji nie przerywa sesji ani otwartej rejestracji. |
| N3 | Zapis do bazy danych w partiach co 30 s, a nie przy każdej próbce. |
| N4 | Ograniczenie liczby punktów serii wykresu do co najwyżej 500; dla dłuższych rejestracji redukcja z zachowaniem kształtu linii. |
| N5 | Błąd odczytu, błąd parsowania albo utrata łącza nie czyszczą ostatniej temperatury ani listy próbek w pamięci i nie zmieniają stanu rejestracji. |
| N6 | Co najwyżej jedno otwarte połączenie z urządzeniem peryferyjnym i co najwyżej jedna otwarta rejestracja w bazie danych. |
| N7 | Zatwierdzona transakcja bazy danych przeżywa zabicie procesu; transakcja niezatwierdzona — nie. |
| N8 | Brak pracy radiowej BLE po zawieszeniu procesu aplikacji (bez trybu Bluetooth w tle). |
| N9 | Magazyn jest jedynym źródłem danych dla warstwy prezentacji; warstwa prezentacji nie czyta klienta GATT bezpośrednio. |

## Poza zakresem

- Ręczny wybór urządzenia z listy
- Zapis charakterystyk GATT / obsługa więcej niż jednego peryferium naraz
- Upload, eksport lub replikacja pliku rejestracji
- Usuwanie, edycja lub zmiana nazwy rejestracji z poziomu aplikacji
- Liczbowy limit opóźnienia po stronie telefonu (przedmiot pomiarów w testach)
