import 'series.dart';

/// Two consecutive points further apart than this start a new segment.
const gapThreshold = Duration(seconds: 5);

/// Reduces time-ordered [rows] to at most [maxPoints], without drawing a line
/// across a gap longer than [gapThreshold].
///
/// [rows] must be ascending by timestamp and carry `gapBefore == false`.
({List<TemperaturePoint> points, bool downsampled}) reduceSegmented(
  List<TemperaturePoint> rows,
  int maxPoints,
) {
  if (rows.length <= maxPoints) {
    return (points: rows, downsampled: false);
  }
  if (maxPoints <= 1) {
    return (points: [rows.last], downsampled: true);
  }

  final segments = _segments(rows);

  if (maxPoints == 2) {
    final apart = segments.length > 1;
    return (
      points: [rows.first, rows.last.withGapBefore(apart)],
      downsampled: true,
    );
  }

  final kept = _keptSegments(segments, maxPoints);
  final budgets = _budgets(kept, maxPoints);

  final result = <TemperaturePoint>[];
  for (var k = 0; k < kept.length; k++) {
    final segment = kept[k];
    final budget = budgets[k];
    var reduced = switch (budget) {
      1 => [segment.first],
      2 => [segment.first, segment.last],
      _ => lttb(segment, budget),
    };
    if (identical(segment, segments.last) &&
        !identical(reduced.last, rows.last)) {
      reduced = [...reduced.sublist(0, reduced.length - 1), rows.last];
    }
    if (identical(segment, segments.first) &&
        !identical(reduced.first, rows.first)) {
      reduced = [rows.first, ...reduced.sublist(1)];
    }
    for (var i = 0; i < reduced.length; i++) {
      result.add(reduced[i].withGapBefore(i == 0 && k > 0));
    }
  }
  return (points: result, downsampled: true);
}

List<List<TemperaturePoint>> _segments(List<TemperaturePoint> rows) {
  final segments = <List<TemperaturePoint>>[];
  var current = <TemperaturePoint>[rows.first];
  for (var i = 1; i < rows.length; i++) {
    if (rows[i].timestamp.difference(rows[i - 1].timestamp) > gapThreshold) {
      segments.add(current);
      current = [];
    }
    current.add(rows[i]);
  }
  segments.add(current);
  return segments;
}

/// The first and the last segment, then the longest of the others until
/// [maxPoints] segments are kept. Ties keep the earlier segment.
List<List<TemperaturePoint>> _keptSegments(
  List<List<TemperaturePoint>> segments,
  int maxPoints,
) {
  if (segments.length <= maxPoints) return segments;
  final middle = [for (var i = 1; i < segments.length - 1; i++) i]
    ..sort((a, b) {
      final byLength = segments[b].length.compareTo(segments[a].length);
      return byLength != 0 ? byLength : a.compareTo(b);
    });
  final chosen = {0, segments.length - 1, ...middle.take(maxPoints - 2)};
  return [
    for (var i = 0; i < segments.length; i++)
      if (chosen.contains(i)) segments[i],
  ];
}

/// One point per kept segment, then the rest by largest remainder on each
/// segment's row count, capped at that row count.
List<int> _budgets(List<List<TemperaturePoint>> kept, int maxPoints) {
  final rows = kept.fold<int>(0, (sum, s) => sum + s.length);
  final spare = maxPoints - kept.length;
  final budgets = List<int>.filled(kept.length, 1);
  final remainders = List<double>.filled(kept.length, 0);
  var assigned = 0;
  for (var k = 0; k < kept.length; k++) {
    final quota = spare * kept[k].length / rows;
    final whole = quota.floor();
    budgets[k] += whole;
    remainders[k] = quota - whole;
    assigned += whole;
  }
  final byRemainder = [for (var k = 0; k < kept.length; k++) k]
    ..sort((a, b) {
      final cmp = remainders[b].compareTo(remainders[a]);
      return cmp != 0 ? cmp : a.compareTo(b);
    });
  for (var i = 0; i < spare - assigned; i++) {
    budgets[byRemainder[i % byRemainder.length]]++;
  }

  var freed = 0;
  for (var k = 0; k < kept.length; k++) {
    if (budgets[k] > kept[k].length) {
      freed += budgets[k] - kept[k].length;
      budgets[k] = kept[k].length;
    }
  }
  while (freed > 0) {
    var target = -1;
    for (var k = 0; k < kept.length; k++) {
      if (budgets[k] < kept[k].length &&
          (target < 0 || kept[k].length > kept[target].length)) {
        target = k;
      }
    }
    if (target < 0) break;
    budgets[target]++;
    freed--;
  }
  return budgets;
}

/// Largest-Triangle-Three-Buckets (Steinarsson, 2013) down to [threshold]
/// points. Keeps the first and the last point.
List<TemperaturePoint> lttb(List<TemperaturePoint> data, int threshold) {
  if (threshold >= data.length || threshold < 3) {
    return threshold >= data.length ? data : [data.first, data.last];
  }
  double x(int i) => data[i].timestamp.microsecondsSinceEpoch.toDouble();
  double y(int i) => data[i].temperatureC.toDouble();

  final sampled = <TemperaturePoint>[data.first];
  final every = (data.length - 2) / (threshold - 2);
  var a = 0;
  for (var i = 0; i < threshold - 2; i++) {
    final nextStart = ((i + 1) * every).floor() + 1;
    final nextEnd = ((i + 2) * every).floor() + 1;
    final end = nextEnd < data.length ? nextEnd : data.length;
    var avgX = 0.0;
    var avgY = 0.0;
    final count = end - nextStart;
    for (var j = nextStart; j < end; j++) {
      avgX += x(j);
      avgY += y(j);
    }
    if (count > 0) {
      avgX /= count;
      avgY /= count;
    } else {
      avgX = x(data.length - 1);
      avgY = y(data.length - 1);
    }

    final rangeStart = (i * every).floor() + 1;
    final rangeEnd = nextStart;
    var maxArea = -1.0;
    var chosen = rangeStart;
    for (var j = rangeStart; j < rangeEnd; j++) {
      final area =
          ((x(a) - avgX) * (y(j) - y(a)) - (x(a) - x(j)) * (avgY - y(a)))
              .abs();
      if (area > maxArea) {
        maxArea = area;
        chosen = j;
      }
    }
    sampled.add(data[chosen]);
    a = chosen;
  }
  sampled.add(data.last);
  return sampled;
}
