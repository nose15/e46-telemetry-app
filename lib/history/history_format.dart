String _two(int value) => value.toString().padLeft(2, '0');

String recordingStartLabel(DateTime start) {
  final local = start.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-${_two(local.month)}-'
      '${_two(local.day)} ${_two(local.hour)}:${_two(local.minute)}';
}

String durationLabel(Duration duration) {
  final seconds = duration.inSeconds;
  return '${seconds ~/ 3600}:${_two(seconds % 3600 ~/ 60)}:${_two(seconds % 60)}';
}

String recordingSubtitle(Duration duration, int datapointCount) =>
    '${durationLabel(duration)} · $datapointCount samples';
