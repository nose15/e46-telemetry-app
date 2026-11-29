import 'dart:async';
import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../store/providers.dart';
import '../store/series.dart';
import 'chart_format.dart';

class TemperatureChart extends ConsumerStatefulWidget {
  const TemperatureChart({super.key, this.query = const SeriesQuery.latest()});

  final SeriesQuery query;

  static const gapThreshold = Duration(seconds: 5);
  static const minYSpan = 4.0;
  static const yPadFraction = 0.1;
  static const flatWindow = Duration(seconds: 30);
  static const liveTick = Duration(seconds: 1);
  static const liveWindow = Duration(minutes: 2);
  static const liveGridStep = Duration(seconds: 15);
  static const leftReserve = 36.0;

  static DateTime Function() clock = DateTime.now;

  @override
  ConsumerState<TemperatureChart> createState() => _TemperatureChartState();

  /// The [LineChartData] for a non-empty [series].
  ///
  /// With [heldUntil], the line holds each value until the next sample, slopes
  /// to it, and holds the last value up to [heldUntil]. The visible domain is
  /// then [liveWindow] wide and ends at [viewEnd], or at [heldUntil].
  static LineChartData buildChartData(
    TemperatureSeries series,
    ColorScheme colors, {
    DateTime? heldUntil,
    DateTime? viewEnd,
  }) {
    final points = series.points;
    final lastX = points.last.timestamp.millisecondsSinceEpoch.toDouble();
    final double minX;
    final double maxX;
    final List<FlSpot> spots;
    if (heldUntil == null) {
      final firstX = points.first.timestamp.millisecondsSinceEpoch.toDouble();
      final half = firstX == lastX ? flatWindow.inMilliseconds / 2 : 0;
      minX = firstX - half;
      maxX = lastX + half;
      spots = spotsFor(series);
    } else {
      final untilX = max(heldUntil.millisecondsSinceEpoch.toDouble(), lastX);
      maxX = (viewEnd ?? heldUntil).millisecondsSinceEpoch.toDouble();
      minX = maxX - liveWindow.inMilliseconds;
      spots = heldSpotsFor(series, untilX);
    }
    final (minY, maxY) = chartYRange(points.map((p) => p.temperatureC));
    final window = Duration(milliseconds: (maxX - minX).round());
    final step = leftLabelStep(minY, maxY);
    final timeStep = bottomLabelStep(window).inMilliseconds.toDouble();
    final isolated = heldUntil == null ? isolatedSpots(spots) : <double>{};

    return LineChartData(
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      baselineX: localMidnight(minX),
      clipData: const FlClipData.all(),
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
        drawVerticalLine: heldUntil != null,
        verticalInterval: liveGridStep.inMilliseconds.toDouble(),
        getDrawingVerticalLine: (_) =>
            FlLine(color: colors.outlineVariant, strokeWidth: 1),
        horizontalInterval: step,
        getDrawingHorizontalLine: (_) =>
            FlLine(color: colors.outlineVariant, strokeWidth: 1),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: leftReserve,
            interval: step,
            getTitlesWidget: (value, meta) {
              if ((value / step - (value / step).round()).abs() > 1e-6) {
                return const SizedBox.shrink();
              }
              return SideTitleWidget(
                meta: meta,
                child: Text(value.round().toString()),
              );
            },
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 32,
            interval: timeStep,
            minIncluded: false,
            maxIncluded: false,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              child: Text(
                clockLabel(
                  DateTime.fromMillisecondsSinceEpoch(value.round()),
                  window,
                ),
              ),
            ),
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => colors.inverseSurface,
          getTooltipItems: (touched) => [
            for (final spot in touched)
              LineTooltipItem(
                '${clockLabel(DateTime.fromMillisecondsSinceEpoch(spot.x.round()), window)}\n'
                '${temperatureLabel(spot.y.round())}',
                TextStyle(color: colors.onInverseSurface),
              ),
          ],
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: false,
          isStepLineChart: false,
          barWidth: 2,
          color: colors.primary,
          belowBarData: BarAreaData(show: false),
          aboveBarData: BarAreaData(show: false),
          dotData: FlDotData(
            show: isolated.isNotEmpty,
            checkToShowDot: (spot, _) => isolated.contains(spot.x),
          ),
        ),
      ],
    );
  }

  /// Spots in time order, with [FlSpot.nullSpot] where the line breaks.
  static List<FlSpot> spotsFor(TemperatureSeries series) {
    final spots = <FlSpot>[];
    for (var i = 0; i < series.points.length; i++) {
      final point = series.points[i];
      if (i > 0) {
        final previous = series.points[i - 1];
        final breaks = series.downsampled
            ? point.gapBefore
            : point.timestamp.difference(previous.timestamp) > gapThreshold;
        if (breaks) spots.add(FlSpot.nullSpot);
      }
      spots.add(
        FlSpot(
          point.timestamp.millisecondsSinceEpoch.toDouble(),
          point.temperatureC.toDouble(),
        ),
      );
    }
    return spots;
  }

  /// The x of every spot that has no neighbor inside its segment.
  static Set<double> isolatedSpots(List<FlSpot> spots) {
    final isolated = <double>{};
    for (var i = 0; i < spots.length; i++) {
      if (spots[i].isNull()) continue;
      final before = i > 0 && !spots[i - 1].isNull();
      final after = i < spots.length - 1 && !spots[i + 1].isNull();
      if (!before && !after) isolated.add(spots[i].x);
    }
    return isolated;
  }

  /// One unbroken line: each value held flat until one [liveTick] before the
  /// next sample, a slope to that sample, and the last value held flat up to
  /// [untilX].
  static List<FlSpot> heldSpotsFor(TemperatureSeries series, double untilX) {
    final spots = <FlSpot>[];
    for (final point in series.points) {
      final x = point.timestamp.millisecondsSinceEpoch.toDouble();
      if (spots.isNotEmpty) {
        final rampStart = x - liveTick.inMilliseconds;
        if (rampStart > spots.last.x) {
          spots.add(FlSpot(rampStart, spots.last.y));
        }
      }
      spots.add(FlSpot(x, point.temperatureC.toDouble()));
    }
    if (untilX > spots.last.x) spots.add(FlSpot(untilX, spots.last.y));
    return spots;
  }

  /// Local midnight before [x], so bottom labels fall on round local times.
  static double localMidnight(double x) {
    final local = DateTime.fromMillisecondsSinceEpoch(x.round());
    return DateTime(local.year, local.month, local.day)
        .millisecondsSinceEpoch
        .toDouble();
  }
}

class _TemperatureChartState extends ConsumerState<TemperatureChart> {
  Timer? _ticker;

  /// The right edge of the visible window while the user has slid back in
  /// time. Null while the window follows the current time.
  DateTime? _viewEnd;

  /// Slides the window by [dx] logical pixels of a plot [plotWidth] wide.
  /// A drag to the right moves back in time.
  void _slide(double dx, double plotWidth, TemperatureSeries series) {
    if (plotWidth <= 0) return;
    final windowMs = TemperatureChart.liveWindow.inMilliseconds;
    final latest = _heldUntil();
    final current = _viewEnd ?? latest;
    final shifted = current.subtract(
      Duration(milliseconds: (dx / plotWidth * windowMs).round()),
    );
    final earliest = series.points.first.timestamp.add(
      TemperatureChart.liveWindow,
    );
    setState(() {
      if (!shifted.isBefore(latest) || !earliest.isBefore(latest)) {
        _viewEnd = null;
      } else if (shifted.isBefore(earliest)) {
        _viewEnd = earliest;
      } else {
        _viewEnd = shifted;
      }
    });
  }

  bool get _live => widget.query.isLatest;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(TemperatureChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    if (_live && _ticker == null) {
      _scheduleTick();
    } else if (!_live) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// Fires on the next whole second of the clock, so each tick moves the line
  /// by exactly one [TemperatureChart.liveTick].
  void _scheduleTick() {
    final tick = TemperatureChart.liveTick.inMilliseconds;
    final now = TemperatureChart.clock().millisecondsSinceEpoch;
    final delay = tick - now % tick;
    _ticker = Timer(Duration(milliseconds: delay), () {
      if (!mounted) return;
      setState(() {});
      _scheduleTick();
    });
  }

  /// The clock rounded down to a whole [TemperatureChart.liveTick].
  DateTime _heldUntil() {
    final tick = TemperatureChart.liveTick.inMilliseconds;
    final now = TemperatureChart.clock().toUtc().millisecondsSinceEpoch;
    return DateTime.fromMillisecondsSinceEpoch(now - now % tick, isUtc: true);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(temperatureSeriesProvider(widget.query));
    final series = async.value;
    if (series == null) {
      return async.hasError
          ? const _NoSamples()
          : const Center(child: CircularProgressIndicator());
    }
    if (series.points.isEmpty) return const _NoSamples();
    final chart = LineChart(
      TemperatureChart.buildChartData(
        series,
        Theme.of(context).colorScheme,
        heldUntil: _live ? _heldUntil() : null,
        viewEnd: _live ? _viewEnd : null,
      ),
      duration: Duration.zero,
    );
    if (!_live) return chart;
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => _slide(
          details.delta.dx,
          constraints.maxWidth - TemperatureChart.leftReserve,
          series,
        ),
        child: chart,
      ),
    );
  }
}

class _NoSamples extends StatelessWidget {
  const _NoSamples();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'No samples yet',
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
