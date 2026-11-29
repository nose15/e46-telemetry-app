import 'temperature_store_config.dart';

class SeriesQuery {
  const SeriesQuery.latest({
    this.maxPoints = TemperatureStoreConfig.maxChartPoints,
  }) : start = null,
       end = null,
       recordingId = null;

  const SeriesQuery.range({
    required DateTime this.start,
    required DateTime this.end,
    this.maxPoints = TemperatureStoreConfig.maxChartPoints,
  }) : recordingId = null;

  const SeriesQuery.recording(
    String this.recordingId, {
    this.maxPoints = TemperatureStoreConfig.maxChartPoints,
  }) : start = null,
       end = null;

  /// Inclusive, UTC. Null for [SeriesQuery.latest] and [SeriesQuery.recording].
  final DateTime? start;

  /// Exclusive, UTC. Null for [SeriesQuery.latest] and [SeriesQuery.recording].
  final DateTime? end;

  /// The recording to read. Null for [SeriesQuery.latest] and [SeriesQuery.range].
  final String? recordingId;

  final int maxPoints;

  bool get isLatest => start == null && recordingId == null;

  /// [maxPoints] clamped to 1..[TemperatureStoreConfig.maxChartPoints].
  int get clampedMaxPoints =>
      maxPoints.clamp(1, TemperatureStoreConfig.maxChartPoints);

  @override
  bool operator ==(Object other) =>
      other is SeriesQuery &&
      other.start == start &&
      other.end == end &&
      other.maxPoints == maxPoints &&
      other.recordingId == recordingId;

  @override
  int get hashCode => Object.hash(start, end, maxPoints, recordingId);
}

class TemperaturePoint {
  const TemperaturePoint({
    required this.timestamp,
    required this.temperatureC,
    this.gapBefore = false,
  });

  /// UTC instant copied from [Item.timestamp].
  final DateTime timestamp;

  /// Whole degrees Celsius, 0–255.
  final int temperatureC;

  /// True when this point starts a segment after a hole and the series was downsampled.
  final bool gapBefore;

  TemperaturePoint withGapBefore(bool value) => TemperaturePoint(
    timestamp: timestamp,
    temperatureC: temperatureC,
    gapBefore: value,
  );
}

class TemperatureSeries {
  const TemperatureSeries({
    required this.start,
    required this.end,
    required this.points,
    required this.downsampled,
  });

  final DateTime? start;
  final DateTime? end;

  /// Ascending by [TemperaturePoint.timestamp], length ≤ 500.
  final List<TemperaturePoint> points;

  /// True when LTTB reduced the rows in the window.
  final bool downsampled;
}
