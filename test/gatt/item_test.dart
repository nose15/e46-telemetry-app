import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/gatt/item.dart';

void main() {
  test('one byte becomes an Item with the UTC arrival time', () {
    final receivedAt = DateTime(2026, 11, 29, 0, 3, 7);
    final item = Item.parse([21], receivedAt: receivedAt);

    expect(item.temperatureC, 21);
    expect(item.timestamp.isUtc, isTrue);
    expect(item.timestamp, receivedAt.toUtc());
  });

  test('the byte is stored unchanged across 0..255', () {
    final now = DateTime.now();
    expect(Item.parse([0], receivedAt: now).temperatureC, 0);
    expect(Item.parse([255], receivedAt: now).temperatureC, 255);
  });

  test('any other length throws FormatException', () {
    final now = DateTime.now();
    expect(() => Item.parse([], receivedAt: now), throwsFormatException);
    expect(() => Item.parse([1, 2], receivedAt: now), throwsFormatException);
  });
}
