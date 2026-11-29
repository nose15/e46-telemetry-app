import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/store/lttb.dart';
import 'package:mobile_app/store/series.dart';

final t0 = DateTime.utc(2026, 11, 29);

List<TemperaturePoint> rowsEverySecond(int count, {int startSecond = 0}) => [
  for (var i = 0; i < count; i++)
    TemperaturePoint(
      timestamp: t0.add(Duration(seconds: startSecond + i)),
      temperatureC: (i * 7) % 40,
    ),
];

void main() {
  test('at or under the cap returns every row, not downsampled', () {
    final rows = rowsEverySecond(500);
    final result = reduceSegmented(rows, 500);
    expect(result.points, same(rows));
    expect(result.downsampled, isFalse);
    expect(result.points.any((p) => p.gapBefore), isFalse);
  });

  test('maxPoints 1 returns the last raw row', () {
    final rows = rowsEverySecond(10);
    final result = reduceSegmented(rows, 1);
    expect(result.points.single.timestamp, rows.last.timestamp);
    expect(result.points.single.gapBefore, isFalse);
    expect(result.downsampled, isTrue);
  });

  test('maxPoints 2 returns first and last, gap only across segments', () {
    final oneSegment = reduceSegmented(rowsEverySecond(10), 2);
    expect(oneSegment.points.last.gapBefore, isFalse);

    final split = [
      ...rowsEverySecond(5),
      ...rowsEverySecond(5, startSecond: 100),
    ];
    final twoSegments = reduceSegmented(split, 2);
    expect(twoSegments.points.first.timestamp, split.first.timestamp);
    expect(twoSegments.points.last.timestamp, split.last.timestamp);
    expect(twoSegments.points.last.gapBefore, isTrue);
  });

  test('a large window keeps the first and last raw timestamps', () {
    final rows = rowsEverySecond(5000);
    final result = reduceSegmented(rows, 500);
    expect(result.points.length, lessThanOrEqualTo(500));
    expect(result.points.first.timestamp, rows.first.timestamp);
    expect(result.points.last.timestamp, rows.last.timestamp);
    expect(result.downsampled, isTrue);
    for (var i = 1; i < result.points.length; i++) {
      expect(
        result.points[i].timestamp.isAfter(result.points[i - 1].timestamp),
        isTrue,
      );
    }
  });

  test('gapBefore marks the first point after a hole over five seconds', () {
    final rows = [
      ...rowsEverySecond(2000),
      ...rowsEverySecond(2000, startSecond: 2000 + 60),
      ...rowsEverySecond(2000, startSecond: 4000 + 120),
    ];
    final result = reduceSegmented(rows, 500);
    expect(result.points.length, lessThanOrEqualTo(500));
    final gaps = [
      for (var i = 0; i < result.points.length; i++)
        if (result.points[i].gapBefore) i,
    ];
    expect(gaps, hasLength(2));
    for (final i in gaps) {
      final delta = result.points[i].timestamp.difference(
        result.points[i - 1].timestamp,
      );
      expect(delta, greaterThan(gapThreshold));
    }
    expect(result.points.first.gapBefore, isFalse);
  });

  test('more segments than points keeps first, last, and the longest', () {
    final rows = <TemperaturePoint>[];
    var second = 0;
    for (var s = 0; s < 10; s++) {
      final length = s == 4 ? 50 : 2;
      rows.addAll(rowsEverySecond(length, startSecond: second));
      second += length + 30;
    }
    final result = reduceSegmented(rows, 3);
    expect(result.points.length, lessThanOrEqualTo(3));
    expect(result.points.first.timestamp, rows.first.timestamp);
    expect(result.points.last.timestamp, rows.last.timestamp);
  });

  test('a sample exactly five seconds later stays in the same segment', () {
    final rows = [
      for (var i = 0; i < 20; i++)
        TemperaturePoint(
          timestamp: t0.add(Duration(seconds: i * 5)),
          temperatureC: i,
        ),
    ];
    final result = reduceSegmented(rows, 5);
    expect(result.points.any((p) => p.gapBefore), isFalse);
  });
}
