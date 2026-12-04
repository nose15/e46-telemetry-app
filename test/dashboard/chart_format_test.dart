import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/dashboard/chart_format.dart';
import 'package:mobile_app/dashboard/temperature_chart.dart';
import 'package:mobile_app/store/series.dart';

import '../helpers.dart';

void main() {
  test('a series with a span of at least 4 is padded by 10%', () {
    expect(chartYRange([20, 30]), (19.0, 31.0));
  });

  test('a flat series gets a 4-degree window around it', () {
    expect(chartYRange([21, 21]), (19.0, 23.0));
  });

  test('a series at an edge keeps a 4-degree window inside 0..255', () {
    expect(chartYRange([0]), (0.0, 4.0));
    expect(chartYRange([255]), (251.0, 255.0));
  });

  test('left label step is the largest allowed step under a quarter span', () {
    expect(leftLabelStep(19, 23), 1);
    expect(leftLabelStep(0, 40), 10);
    expect(leftLabelStep(0, 255), 50);
  });

  test('bottom labels use a round step with at most four per window', () {
    expect(
      bottomLabelStep(const Duration(seconds: 3)),
      const Duration(seconds: 1),
    );
    expect(
      bottomLabelStep(const Duration(seconds: 30)),
      const Duration(seconds: 10),
    );
    expect(
      bottomLabelStep(const Duration(minutes: 8)),
      const Duration(minutes: 2),
    );
    expect(bottomLabelStep(const Duration(hours: 6)), const Duration(hours: 2));
  });

  test('clock labels switch format at one hour', () {
    final instant = DateTime(2026, 11, 29, 7, 5, 9);
    expect(clockLabel(instant, const Duration(minutes: 59)), '07:05:09');
    expect(clockLabel(instant, const Duration(hours: 1)), '07:05');
  });

  test('a single point is padded into a 30-second domain', () {
    final data = TemperatureChart.buildChartData(
      seriesOf([(0, 21)]),
      ColorScheme.fromSeed(seedColor: Colors.blue),
    );
    expect(data.maxX - data.minX, 30000);
  });

  test('a downsampled series breaks only on gapBefore', () {
    final spots = TemperatureChart.spotsFor(
      seriesOf(
        [(0, 20), (60, 21), (120, 22)],
        downsampled: true,
        gapsBefore: {120},
      ),
    );
    expect(spots.where((s) => s.isNull()), hasLength(1));
    expect(spots[2].isNull(), isTrue);
  });

  test('a raw series breaks on a delta over five seconds only', () {
    final spots = TemperatureChart.spotsFor(
      TemperatureSeries(
        start: null,
        end: null,
        downsampled: false,
        points: [
          TemperaturePoint(timestamp: t0, temperatureC: 20),
          TemperaturePoint(
            timestamp: t0.add(const Duration(seconds: 5)),
            temperatureC: 20,
          ),
        ],
      ),
    );
    expect(spots.any((s) => s.isNull()), isFalse);
  });
}
