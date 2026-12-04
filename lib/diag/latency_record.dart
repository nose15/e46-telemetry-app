class LatencyRecord {
  LatencyRecord({
    required this.n,
    required this.seq,
    required this.temperatureC,
    required this.intervalUnits,
    required this.receivedUs,
    required this.repliedUs,
    required this.refreshHz,
    required this.temperatureChanged,
  });

  final int n;

  final int seq;

  final int temperatureC;

  final int intervalUnits;

  final int receivedUs;

  final int repliedUs;

  final double refreshHz;

  final bool temperatureChanged;

  int? frame;

  int? postFrameUs;

  int? vsyncStartUs;
  int? buildFinishUs;
  int? rasterFinishUs;

  final List<String> flags = [];

  String get status => flags.isEmpty ? 'OK' : flags.join('|');
}
