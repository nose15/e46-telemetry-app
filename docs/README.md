# Documentation / Dokumentacja

**English** · [Polski](#polski)

## English

This documentation describes the mobile application (Flutter) that was developed as a part of my engineering thesis:

- **Polish (original title):** *Projekt i implementacja wbudowanego wskaźnika temperatury płynu chłodzącego z interfejsem CAN i telemetrią BLE dla sterownika Siemens MS42*
- **English:** *Design and implementation of an embedded coolant temperature indicator with CAN interface and BLE telemetry for Siemens MS42 ECU*

The original language of the thesis was Polish. The documents are available in both languages; the Polish and English versions of each document are meant to have the same content.

The app is the BLE central side of the project: it connects to the peripheral over GATT, receives the coolant temperature, shows it live, and optionally records measurement sessions in a local SQLite database.

### Documents

| Topic | English | Polski |
| --- | --- | --- |
| Functional and non-functional requirements | [requirements.md](en/requirements.md) | [wymagania.md](pl/wymagania.md) |
| Class diagrams | [class-diagrams.md](en/class-diagrams.md) | [diagramy-klas.md](pl/diagramy-klas.md) |
| GATT client and connector (BLE) | [gatt-client.md](en/gatt-client.md) | [gatt-client.md](pl/gatt-client.md) |
| Temperature store (live samples, recording, chart series) | [temperature-store.md](en/temperature-store.md) | [temperature-store.md](pl/temperature-store.md) |
| Local database (SQLite schema) | [local-database.md](en/local-database.md) | [local-database.md](pl/local-database.md) |
| Temperature dashboard (UI) | [temperature-dashboard.md](en/temperature-dashboard.md) | [temperature-dashboard.md](pl/temperature-dashboard.md) |
| Recording history (UI) | [recording-history.md](en/recording-history.md) | [recording-history.md](pl/recording-history.md) |

### Notes

- Links between documents stay inside one language folder: `en/` or `pl/`.
- Code identifiers, file names and the literal texts shown by the app (for example `Start recording` or `No samples yet`) are the same in both languages and are not translated.

---

## Polski

Niniejsza dokumentacja opisuje aplikację mobilną (Flutter) powstałą jako część mojej pracy inżynierskiej:

- **Polski (oryginalny tytuł):** *Projekt i implementacja wbudowanego wskaźnika temperatury płynu chłodzącego z interfejsem CAN i telemetrią BLE dla sterownika Siemens MS42*
- **Angielski:** *Design and implementation of an embedded coolant temperature indicator with CAN interface and BLE telemetry for Siemens MS42 ECU*

Oryginalnym językiem pracy był język polski. Dokumenty są dostępne w obu językach; polska i angielska wersja każdego dokumentu mają mieć tę samą treść.

Aplikacja jest stroną centralną BLE w projekcie: łączy się z urządzeniem peryferyjnym przez GATT, odbiera temperaturę płynu chłodzącego, pokazuje ją na żywo i opcjonalnie zapisuje sesje pomiarowe w lokalnej bazie SQLite.

### Dokumenty

| Temat | English | Polski |
| --- | --- | --- |
| Wymagania funkcjonalne i niefunkcjonalne | [requirements.md](en/requirements.md) | [wymagania.md](pl/wymagania.md) |
| Diagramy klas | [class-diagrams.md](en/class-diagrams.md) | [diagramy-klas.md](pl/diagramy-klas.md) |
| Klient GATT i konektor (BLE) | [gatt-client.md](en/gatt-client.md) | [gatt-client.md](pl/gatt-client.md) |
| Magazyn temperatury (próbki na żywo, rejestracja, serie wykresów) | [temperature-store.md](en/temperature-store.md) | [temperature-store.md](pl/temperature-store.md) |
| Lokalna baza danych (schemat SQLite) | [local-database.md](en/local-database.md) | [local-database.md](pl/local-database.md) |
| Pulpit temperatury (UI) | [temperature-dashboard.md](en/temperature-dashboard.md) | [temperature-dashboard.md](pl/temperature-dashboard.md) |
| Historia rejestracji (UI) | [recording-history.md](en/recording-history.md) | [recording-history.md](pl/recording-history.md) |

### Uwagi

- Odnośniki między dokumentami pozostają w obrębie jednego folderu językowego: `en/` lub `pl/`.
- Identyfikatory w kodzie, nazwy plików oraz dosłowne teksty wyświetlane przez aplikację (na przykład `Start recording` czy `No samples yet`) są takie same w obu językach i nie są tłumaczone.
