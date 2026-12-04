class Item {
  const Item({required this.timestamp, required this.temperatureC});

  final DateTime timestamp;

  final int temperatureC;

  static Item parse(List<int> bytes, {required DateTime receivedAt}) {
    if (bytes.length != 1) {
      throw FormatException('expected 1 byte, got ${bytes.length}');
    }
    return Item(timestamp: receivedAt.toUtc(), temperatureC: bytes[0]);
  }

  static Item parseDiagnostic(List<int> bytes, {required DateTime receivedAt}) {
    if (bytes.length != 8) {
      throw FormatException('expected 8 bytes, got ${bytes.length}');
    }
    return Item(timestamp: receivedAt.toUtc(), temperatureC: bytes[4]);
  }
}
