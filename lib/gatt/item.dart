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
    return Item(timestamp: receivedAt.toUtc(), temperatureC: bytes[0]);
  }
}
