import 'dart:math';

import 'temperature_chart.dart';

const minYSpan = TemperatureChart.minYSpan;
const yPadFraction = TemperatureChart.yPadFraction;

(double, double) chartYRange(Iterable<int> temperaturesC) {
  final dataMin = temperaturesC.reduce(min).toDouble();
  final dataMax = temperaturesC.reduce(max).toDouble();
  final span = dataMax - dataMin;
  final double low;
  final double high;
  if (span < minYSpan) {
    final mid = (dataMin + dataMax) / 2;
    low = mid - minYSpan / 2;
    high = mid + minYSpan / 2;
  } else {
    final pad = span * yPadFraction;
    low = dataMin - pad;
    high = dataMax + pad;
  }
  var clampedLow = low.clamp(0.0, 255.0);
  var clampedHigh = high.clamp(0.0, 255.0);
  if (clampedHigh - clampedLow < minYSpan) {
    if (clampedLow == 0) {
      clampedHigh = minYSpan;
    } else {
      clampedLow = 255 - minYSpan;
    }
  }
  return (clampedLow, clampedHigh);
}

double leftLabelStep(double minY, double maxY) {
  const steps = [100, 50, 20, 10, 5, 2, 1];
  final quarter = (maxY - minY) / 4;
  for (final step in steps) {
    if (step <= quarter) return step.toDouble();
  }
  return 1;
}

Duration bottomLabelStep(Duration window) {
  const steps = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200];
  for (final seconds in steps) {
    if (window.inMilliseconds / (seconds * 1000) <= 4) {
      return Duration(seconds: seconds);
    }
  }
  return Duration(hours: (window.inHours / 4).ceil());
}

String _two(int value) => value.toString().padLeft(2, '0');

String clockLabel(DateTime instant, Duration window) {
  final local = instant.toLocal();
  final hm = '${_two(local.hour)}:${_two(local.minute)}';
  return window < const Duration(hours: 1) ? '$hm:${_two(local.second)}' : hm;
}

String temperatureLabel(int temperatureC) => '$temperatureC°C';
