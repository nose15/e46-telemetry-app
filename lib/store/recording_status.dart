class RecordingStatus {
  const RecordingStatus.off() : enabled = false, recordingId = null;

  const RecordingStatus.on(String this.recordingId) : enabled = true;

  final bool enabled;

  /// The open recording's uuid. Null while [enabled] is false.
  final String? recordingId;
}

class RecordingSummary {
  const RecordingSummary({
    required this.uuid,
    required this.start,
    required this.end,
    required this.datapointCount,
    required this.duration,
  });

  final String uuid;
  final DateTime start;
  final DateTime end;
  final int datapointCount;
  final Duration duration;
}
