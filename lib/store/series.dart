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

  final DateTime? start;

  final DateTime? end;

  final String? recordingId;

  final int maxPoints;

  bool get isLatest => start == null && recordingId == null;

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

  final DateTime timestamp;

  final int temperatureC;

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

  final List<TemperaturePoint> points;

  final bool downsampled;
}
