# Klient GATT

> English version: [../en/gatt-client.md](../en/gatt-client.md)

Aplikacja utrzymuje jednego klienta GATT przez cały czas życia procesu. Łączy się z jednym urządzeniem peryferyjnym BLE, odczytuje skonfigurowaną charakterystykę i przekazuje każdą sparsowaną wartość do rozgłoszeniowego `Stream<Item>`. Odbiorcą jest magazyn temperatury. Ekrany czytają magazyn i nie są właścicielami połączenia.

## Biblioteki

| Zagadnienie | Biblioteka | Rola |
| --- | --- | --- |
| BLE GATT | [`flutter_blue_plus`](https://pub.dev/packages/flutter_blue_plus) 2.x (aktualna stabilna 2.3.15) | Skanowanie, łączenie, wykrywanie usług, powiadomienia, odczyt |
| Czas życia i dostęp | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) 3.x (aktualna stabilna 3.5.0) | Jeden klient ponad drzewem widżetów, jeden strumień dla UI |

`flutter_blue_plus` jest utrzymywaną wtyczką BLE dla Fluttera. Stos Bluetooth systemu Android oraz CoreBluetooth na iOS wykonują operacje radiowe we własnych wątkach i dostarczają wyniki do Darta przez kanał platformy. Klient korzysta z tego kanału z głównego izolatu, czyli izolatu, w którym działa `main()`.

Przed użyciem jakiegokolwiek API wtyczki należy wywołać `WidgetsFlutterBinding.ensureInitialized()`.

## Współbieżność i czas życia

Obiekt klienta jest tworzony raz, w głównym izolacie, i żyje tak długo jak `ProviderScope`:

```dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MainApp()));
}

final gattClientProvider = Provider<GattClient>((ref) {
  final client = GattClient(config: ref.watch(gattConfigProvider));
  ref.onDispose(client.stop);
  return client;
});

final itemsProvider = StreamProvider<Item>((ref) {
  return ref.watch(gattClientProvider).items;
});
```

`gattClientProvider` nie jest `autoDispose`. Opuszczenie ekranu nie zatrzymuje klienta, timera ani subskrypcji GATT. Subskrypcja magazynu temperatury żyje razem z magazynem, a nie z trasą nawigacji. `ref.onDispose(client.stop)` wykonuje się przy zwolnieniu zakresu.

`itemsProvider` udostępnia ostatni element jako `AsyncValue<Item>`. Magazyn temperatury subskrybuje `GattClient.items` przez cały swój czas życia, co opisano w [temperature-store.md](temperature-store.md). Ekrany nie obserwują `itemsProvider` i żaden ekran nigdy nie wywołuje `start` ani `stop`.

`GattConnector` rozpoczyna sesję. `gattConnectorProvider` nie jest `autoDispose`, a `MainApp` go obserwuje, co wywołuje `connector.run()`. Konektor czeka na włączenie adaptera, skanuje z `withServices: [serviceUuid]` przez maksymalnie 15 sekund i wywołuje `start` na pierwszym urządzeniu zgłoszonym przez skan. Nie filtruje po rozgłaszanej nazwie. Gdy to urządzenie się rozłączy albo skan lub `start` zakończy się błędem, konektor czeka 3 sekundy i skanuje ponownie. Skan, który nic nie znalazł w ciągu 15 sekund, to ta sama ścieżka: odczekanie 3 sekund, a następnie ponowny skan. `connector.stop()` ustawia flagę pętli i zatrzymuje skan. Nie rozłącza klienta — robi to `ref.onDispose(client.stop)` przy zwolnieniu zakresu. Na Androidzie skan przekazuje `androidCheckLocationServices: false`, ponieważ manifest deklaruje `BLUETOOTH_SCAN` z `neverForLocation`.

Parsowanie odbywa się w głównym izolacie. `_onBytes` zapisuje `DateTime.now()` i wywołuje `Item.parse`. Ładunek ma jeden bajt, więc klient nie przekazuje go do innego izolatu.

## Konfiguracja

Identyfikatory usługi i charakterystyki są danymi, a nie literałami wewnątrz klienta:

```dart
class GattConfig {
  const GattConfig({
    required this.serviceUuid,
    required this.characteristicUuid,
    this.pollInterval = const Duration(seconds: 1),
  });

  final Guid serviceUuid;
  final Guid characteristicUuid;
  final Duration pollInterval;
}
```

Konfiguracja aplikacji to usługa Environmental Sensing i charakterystyka Temperature. Urządzenie peryferyjne rozgłasza się jako `E46 Temp`, a charakterystyka obsługuje odczyt i powiadomienia (notify), więc połączona sesja używa powiadomień i nie uruchamia timera odpytywania.

```dart
final gattConfigProvider = Provider<GattConfig>((ref) {
  return GattConfig(
    serviceUuid: Guid('181A'),
    characteristicUuid: Guid('2A6E'),
  );
});
```

`Item.parse` jest jedynym miejscem, które interpretuje ładunek. Czas odbioru dostarcza wywołujący; parse odczytuje bajt temperatury i zapisuje ten moment. Błąd parsowania jest zdarzeniem błędu w strumieniu elementów. Nie rozłącza urządzenia.

## Ładunek

Każda wartość charakterystyki to jedna próbka: pojedynczy `uint8`, temperatura w pełnych stopniach Celsjusza, 0–255. Urządzenie peryferyjne wysyła ten bajt samodzielnie.

Klient udostępnia każdą próbkę jako `Item` z czasem, w którym bajty dotarły do aplikacji. Obsługa wartości w głównym izolacie zapisuje `DateTime.now()`, gdy `onValueReceived` dostarcza ładunek, i przekazuje ten moment do `Item.parse` jako `receivedAt`. Parse zapisuje go jako UTC. Znacznik czasu to czas odbioru w aplikacji, mierzony na telefonie.

```dart
class Item {
  const Item({required this.timestamp, required this.temperatureC});

  /// When the sample arrived in the app, UTC.
  final DateTime timestamp;

  /// Whole degrees Celsius, as published.
  final int temperatureC;

  static Item parse(List<int> bytes, {required DateTime receivedAt}) {
    if (bytes.length != 1) {
      throw FormatException('expected 1 byte, got ${bytes.length}');
    }
    return Item(
      timestamp: receivedAt.toUtc(),
      temperatureC: bytes[0],
    );
  }
}
```

`temperatureC` to odczyt w postaci, w jakiej został opublikowany. Klient pozostawia bajt bez zmian. Długość różna od 1 powoduje `FormatException`, którą klient dodaje do strumienia elementów. Sesja pozostaje aktywna.

## Strategia aktualizacji

Po połączeniu i wykryciu usług klient wybiera jeden tryb na czas sesji:

1. **Notify lub indicate.** Używany, gdy lista właściwości charakterystyki zawiera `notify` lub `indicate`. Urządzenie peryferyjne wysyła wartości samo. Klient najpierw subskrybuje, a następnie włącza deskryptor Client Characteristic Configuration:
   ```dart
    final subscription = characteristic.onValueReceived.listen(_onBytes);
    device.cancelWhenDisconnected(subscription);
    await characteristic.setNotifyValue(true);
   ```

    `setNotifyValue(true)` zapisuje notify (`0x0001`) lub indicate (`0x0002`) na podstawie właściwości charakterystyki. Klient nie przekazuje `forceIndications`. Gdy obecne są obie właściwości, `flutter_blue_plus` wybiera notify, zgodnie z CoreBluetooth.
2. **Odpytywanie (poll).** Używane, gdy charakterystyka jest odczytywalna i nie ma ani `notify`, ani `indicate`. `Timer.periodic` z okresem `GattConfig.pollInterval` wywołuje `characteristic.read()`. `onValueReceived` emituje także wyniki odczytów, więc ten sam handler `_onBytes` obsługuje oba tryby. Nakładające się odczyty są pomijane: jeśli odczyt jest jeszcze w toku, gdy timer się uruchomi, ten takt jest pomijany.

`lastValueStream` nie jest strumieniem sesji. Emituje także lokalne zapisy i odtwarza ostatnią wartość każdemu nowemu słuchaczowi.

## Cykl życia sesji

`start(BluetoothDevice device)` jest serializowane. Drugie `start` w trakcie aktywnej sesji zgłasza `StateError`. Wywołujący musi najpierw zatrzymać bieżącą sesję.

1. `device.connect(license: License.nonprofit)`. Na Androidzie `flutter_blue_plus` żąda następnie MTU równego 512, czyli wartości domyślnej `connect`. Klient nie przekazuje `mtu` i nie wywołuje `requestMtu`. Publikowana wartość to jeden bajt.
2. Oczekiwanie, aż `device.connectionState` wyemituje `BluetoothConnectionState.connected`.
3. `device.discoverServices()` oraz wybór skonfigurowanej usługi i charakterystyki. Brakujący UUID dodaje `GattConfigException` do strumienia elementów i rozłącza.
4. Nasłuchiwanie `connectionState`. Przy `disconnected` dla tego urządzenia klient dodaje `GattDisconnectedException` do strumienia elementów, anuluje timer i subskrypcję wartości oraz porzuca urządzenie. Wtyczka anuluje też subskrypcje zarejestrowane przez `cancelWhenDisconnected`.
5. Subskrypcja `onValueReceived` z `cancelWhenDisconnected`, a następnie wybór trybu. Notify lub indicate wywołuje `setNotifyValue(true)`. Tryb tylko do odczytu uruchamia timer odpytywania. Charakterystyka, która nie jest ani odczytywalna, ani powiadamiająca, dodaje `GattConfigException` i rozłącza.

`stop()`:

1. Anuluje timer i subskrypcję wartości.
2. Wywołuje `setNotifyValue(false)`, gdy powiadomienia były włączone.
3. Wywołuje `device.disconnect()`. Urządzenie jest czyszczone wcześniej, więc nasłuch połączenia nie emituje dodatkowo `GattDisconnectedException`.
4. Pozostawia `StreamController` otwarty, aby późniejsze `start` mogło go ponownie użyć.

`stop()` można bezpiecznie wywołać, gdy nie ma aktywnej sesji.

Strumień elementów jest strumieniem rozgłoszeniowym. Słuchacze, którzy subskrybują w trakcie sesji, otrzymują tylko późniejsze zdarzenia. Ostatni element jest dostępny z `itemsProvider`, który zachowuje ostatnią wartość `AsyncValue`.

## Błędy

Awarie transportu i protokołu są dodawane przez `StreamController.addError`. Pętla okresowa kontynuuje po pojedynczym nieudanym odczycie lub pojedynczym nieudanym parsowaniu. Sesja kończy się przy rozłączeniu, przy braku charakterystyki, przy charakterystyce ani odczytywalnej, ani powiadamiającej, oraz przy `stop()`.

| Awaria | Zdarzenie strumienia | Sesja |
| --- | --- | --- |
| `read()` zgłasza wyjątek | zgłoszony błąd | trwa |
| `Item.parse` zgłasza wyjątek | zgłoszony błąd | trwa |
| brak skonfigurowanego UUID | `GattConfigException` | zatrzymana |
| charakterystyka ani odczytywalna, ani powiadamiająca | `GattConfigException` | zatrzymana |
| utrata łącza | `GattDisconnectedException` | zatrzymana |
| dwukrotne wywołanie `start` | `StateError` do wywołującego | bez zmian |

## Wymagania platformowe

Android, w `AndroidManifest.xml`, bez używania lokalizacji (skanowanie wyłącznie przez BLE):

```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
```

iOS, w `Info.plist`:

- `NSBluetoothAlwaysUsageDescription`

Aplikacja nie wywołuje osobnego API uprawnień. `flutter_blue_plus` żąda uprawnień uruchomieniowych Androida, gdy konektor skanuje oraz gdy `start` się łączy. iOS wyświetla systemowy monit na podstawie `NSBluetoothAlwaysUsageDescription`, którego tekst to `Connects to the temperature sensor over Bluetooth.` Nie ma trybu tła `bluetooth-central`. Stan adaptera `BluetoothAdapterState.unauthorized` oznacza brak uprawnienia.

## Poza zakresem

- Wybór urządzenia z listy. Konektor bierze pierwsze urządzenie, które rozgłasza skonfigurowaną usługę.
- Rozpoczynanie i zatrzymywanie rejestracji. Robi to magazyn temperatury, gdy przycisk rejestracji ją przełącza; opisano to w [temperature-store.md](temperature-store.md) i [temperature-dashboard.md](temperature-dashboard.md).
- Zapis charakterystyk.
- Więcej niż jedno urządzenie peryferyjne jednocześnie.
- Aktualizacje, gdy aplikacja jest zawieszona. Izolat nie utrzymuje radia przy życiu w tle. Wymaga to trybu tła `bluetooth-central` na iOS i usługi pierwszoplanowej na Androidzie, opisanych osobno.

## Kryteria akceptacji

- Klient jest tworzony z `gattClientProvider` w `ProviderScope`, a trasę można wypchnąć i zdjąć bez anulowania timera ani subskrypcji GATT.
- Powiadamiająca charakterystyka wytwarza `Item` dla każdego powiadomienia, bez działającego timera odpytywania. `start` łączy z `License.nonprofit`, a na Androidzie wtyczka żąda MTU równego 512.
- Jeden bajt, temperatura `uint8`, staje się `Item`, którego `temperatureC` jest tym bajtem, a `timestamp` jest czasem UTC, w którym te bajty dotarły do aplikacji. Każda inna długość jest błędem na `itemsProvider`, a sesja pozostaje aktywna.
- Charakterystyka tylko do odczytu wytwarza `Item` w każdym interwale odpytywania, pomijając takt, gdy odczyt jest w toku.
- Nieudany odczyt lub parsowanie jest widoczny jako błąd na `itemsProvider`, a następny takt nadal się wykonuje.
- Rozłączenie i `stop()` pozostawiają adapter rozłączony i nie emitują kolejnych elementów.
- `stop()` na bezczynnym kliencie kończy się bez zgłaszania wyjątku.
