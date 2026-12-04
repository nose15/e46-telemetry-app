import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase, FrameTiming, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'latency_record.dart';

class LatencyRecorder {
  LatencyRecorder._();

  static final LatencyRecorder instance = LatencyRecorder._();

  static const int capacity = 20000;

  static const int clockSlackUs = 5000;

  final List<LatencyRecord> _records = [];
  final Map<int, List<LatencyRecord>> _awaitingTiming = {};
  int _firstUnbuilt = 0;
  int? _previousN;
  int? _previousTemperature;
  int _dropped = 0;
  int _flagged = 0;
  bool _timingsAttached = false;

  final ValueNotifier<int?> lastN = ValueNotifier(null);

  final ValueNotifier<LatencyStatus> status = ValueNotifier(
    const LatencyStatus(),
  );

  List<LatencyRecord> get records => List.unmodifiable(_records);

  void attach() {
    if (_timingsAttached) return;
    _timingsAttached = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void add({
    required int n,
    required int seq,
    required int temperatureC,
    required int intervalUnits,
    required int receivedUs,
    required int repliedUs,
  }) {
    if (_records.length >= capacity) {
      _dropped++;
      _publishStatus(intervalUnits);
      return;
    }
    final record = LatencyRecord(
      n: n,
      seq: seq,
      temperatureC: temperatureC,
      intervalUnits: intervalUnits,
      receivedUs: receivedUs,
      repliedUs: repliedUs,
      refreshHz: _refreshHz(),
      temperatureChanged: temperatureC != _previousTemperature,
    );
    final previous = _previousN;
    if (previous != null) {
      final step = (n - previous) & 0xFFFF;
      if (step == 0) {
        _flag(record, 'DUP');
      } else if (step != 1 && n != 1) {
        _flag(record, 'GAP');
      }
    }
    _previousN = n;
    _previousTemperature = temperatureC;
    _records.add(record);
    lastN.value = n;
    _publishStatus(intervalUnits);
  }

  void onBuild() {
    if (_firstUnbuilt >= _records.length) return;
    final frame = PlatformDispatcher.instance.frameData.frameNumber;
    final shown = _records.sublist(_firstUnbuilt);
    _firstUnbuilt = _records.length;
    for (final record in shown) {
      record.frame = frame;
    }
    _awaitingTiming.putIfAbsent(frame, () => []).addAll(shown);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final now = Timeline.now;
      for (final record in shown) {
        record.postFrameUs = now;
      }
    });
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final matched = _awaitingTiming.remove(timing.frameNumber);
      if (matched == null) continue;
      final vsync = timing.timestampInMicroseconds(FramePhase.vsyncStart);
      final buildFinish = timing.timestampInMicroseconds(
        FramePhase.buildFinish,
      );
      final rasterFinish = timing.timestampInMicroseconds(
        FramePhase.rasterFinish,
      );
      for (final record in matched) {
        record.vsyncStartUs = vsync;
        record.buildFinishUs = buildFinish;
        record.rasterFinishUs = rasterFinish;
        _checkClock(record);
      }
    }
  }

  void _checkClock(LatencyRecord record) {
    final postFrame = record.postFrameUs;
    final buildFinish = record.buildFinishUs;
    final rasterFinish = record.rasterFinishUs;
    if (postFrame == null || buildFinish == null || rasterFinish == null) {
      return;
    }
    if (postFrame < buildFinish || postFrame > rasterFinish + clockSlackUs) {
      _flag(record, 'CLOCK');
      _publishStatus(record.intervalUnits);
    }
  }

  void finalizeTimings() {
    for (final record in _records) {
      if (record.rasterFinishUs == null &&
          !record.flags.contains('NO_TIMING')) {
        _flag(record, 'NO_TIMING');
      }
    }
  }

  void reset() {
    _records.clear();
    _awaitingTiming.clear();
    _firstUnbuilt = 0;
    _previousN = null;
    _previousTemperature = null;
    _dropped = 0;
    _flagged = 0;
    lastN.value = null;
    _publishStatus(status.value.intervalUnits);
  }

  int get dropped => _dropped;

  void _flag(LatencyRecord record, String code) {
    if (record.flags.isEmpty) _flagged++;
    record.flags.add(code);
  }

  double _refreshHz() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return 0;
    return views.first.display.refreshRate;
  }

  void _publishStatus(int intervalUnits) {
    status.value = LatencyStatus(
      samples: _records.length,
      rejected: _flagged,
      intervalUnits: intervalUnits,
      refreshHz: _refreshHz(),
      dropped: _dropped,
    );
  }
}

@immutable
class LatencyStatus {
  const LatencyStatus({
    this.samples = 0,
    this.rejected = 0,
    this.intervalUnits = 0,
    this.refreshHz = 0,
    this.dropped = 0,
  });

  final int samples;
  final int rejected;
  final int intervalUnits;
  final double refreshHz;
  final int dropped;

  double get intervalMs => intervalUnits * 1.25;
}
