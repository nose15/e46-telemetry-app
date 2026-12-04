# Wymagania funkcjonalne i niefunkcjonalne

> English version: [../en/requirements.md](../en/requirements.md)

Źródła: `docs/` oraz chaty projektowe w tym repozytorium. Pominięto wymagania dotyczące układu ekranów, stylu wykresu, etykiet dostępności i szczegółów interakcji UI.

## Wymagania funkcjonalne

| Id | Wymaganie |
| --- | --- |
| F1 | Automatyczne wyszukanie urządzenia peryferyjnego i nawiązanie z nim połączenia GATT. |
| F2 | Subskrypcja powiadomień zmian temperatury. |
| F3 | Przypisanie każdej próbce znacznika czasu jej odebrania przez aplikację. |
| F4 | Prezentacja bieżącej temperatury oraz przebiegu ostatnich próbek, aktualizowanych na bieżąco. |
| F5 | Włączanie i wyłączanie rejestracji pomiarów. |
| F6 | Zapis zarejestrowanych próbek wraz ze znacznikami czasu w lokalnej bazie danych urządzenia mobilnego. |
| F7 | Prezentacja listy zakończonych sesji pomiarowych oraz przebiegu temperatury w wybranej sesji. |
| F8 | Automatyczne ponawianie wyszukiwania i nawiązywania połączenia po jego utracie lub po nieodnalezieniu urządzenia. |
| F9 | Przekazywanie do warstwy prezentacji poprawnych próbek. |

## Wymagania niefunkcjonalne

| Id | Wymaganie |
| --- | --- |
| N1 | Nawiązywanie połączenia zgodnie z konfiguracją serwera GATT. |
| N2 | Niezależność połączenia BLE i warstwy przechowywania danych od cyklu życia poszczególnych ekranów. |
| N3 | Zapis próbek do bazy danych partiami, w stałych odstępach czasu. |
| N4 | Redukcja liczby punktów wykresu z zachowaniem kształtu przebiegu dla długich sesji pomiarowych. |
| N5 | Zachowanie ostatniej wartości temperatury, zebranych próbek i stanu rejestracji w przypadku błędu. |
| N6 | Błąd interpretacji danych nie powoduje zakończenia sesji GATT. |
| N7 | Utrzymywanie co najwyżej jednego połączenia z urządzeniem peryferyjnym i co najwyżej jednej otwartej sesji pomiarowej. |
| N8 | Zatwierdzone transakcje bazy danych są zachowane po wymuszonym zakończeniu procesu aplikacji. |
| N9 | Warstwa prezentacji nie komunikuje się bezpośrednio z klientem GATT. |

## Poza zakresem

- Ręczny wybór urządzenia z listy
- Zapis charakterystyk GATT / obsługa więcej niż jednego peryferium naraz
- Upload, eksport lub replikacja pliku rejestracji
- Usuwanie, edycja lub zmiana nazwy rejestracji z poziomu aplikacji
- Liczbowy limit opóźnienia po stronie telefonu (przedmiot pomiarów w testach)
