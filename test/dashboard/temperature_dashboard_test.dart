import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/dashboard/temperature_chart.dart';
import 'package:mobile_app/dashboard/temperature_dashboard.dart';
import 'package:mobile_app/dashboard/temperature_readout.dart';
import 'package:mobile_app/history/recording_history_screen.dart';
import 'package:mobile_app/store/recording_status.dart';
import 'package:mobile_app/store/series.dart';

import '../helpers.dart';

void main() {
  late FakeStoreStreams streams;
  late DateTime now;

  setUp(() {
    streams = FakeStoreStreams();
    now = t0.add(const Duration(seconds: 20));
    TemperatureChart.clock = () => now;
  });
  tearDown(() => TemperatureChart.clock = DateTime.now);

  Future<void> pumpDashboard(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(streams.wrap(const TemperatureDashboard()));
    await tester.pump();
  }

  Future<void> emit(
    WidgetTester tester, {
    int? temperature,
    RecordingStatus? status,
    TemperatureSeries? series,
  }) async {
    if (temperature != null) streams.temperature.add(temperature);
    if (status != null) streams.status.add(status);
    if (series != null) {
      streams.seriesFor(const SeriesQuery.latest()).add(series);
    }
    await tester.pump();
  }

  Text signText(WidgetTester tester) => tester.widget<Text>(
    find.descendant(
      of: find.byType(TemperatureReadout),
      matching: find.byType(Text),
    ),
  );

  testWidgets('portrait puts the sign above a full-width chart', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, temperature: 21, series: seriesOf([(0, 21), (1, 22)]));

    final sign = tester.getRect(find.byType(TemperatureReadout));
    final chart = tester.getRect(find.byType(TemperatureChart));
    final button = tester.getRect(find.byType(RecordingButton));
    expect(sign.bottom, lessThanOrEqualTo(chart.top));
    expect(chart.bottom, lessThanOrEqualTo(button.top));
    expect(sign.center.dx, moreOrLessEquals(200, epsilon: 0.5));
    expect(button.center.dx, moreOrLessEquals(200, epsilon: 0.5));
    expect(chart.width, moreOrLessEquals(400 - 32, epsilon: 0.5));
  });

  testWidgets('landscape puts the sign in a 34% left pane', (tester) async {
    await pumpDashboard(tester, const Size(800, 400));
    await emit(tester, temperature: 21, series: seriesOf([(0, 21), (1, 22)]));

    final sign = tester.getRect(find.byType(TemperatureReadout));
    final chart = tester.getRect(find.byType(TemperatureChart));
    final pane = tester.getRect(
      find
          .ancestor(
            of: find.byType(TemperatureReadout),
            matching: find.byType(SizedBox),
          )
          .first,
    );
    final button = tester.getRect(find.byType(RecordingButton));
    expect(sign.right, lessThanOrEqualTo(chart.left));
    expect(pane.width, moreOrLessEquals(768 * 0.34, epsilon: 0.5));
    expect(sign.center.dx, moreOrLessEquals(pane.center.dx, epsilon: 0.5));
    expect(sign.bottom, lessThanOrEqualTo(button.top));
    expect(button.center.dx, moreOrLessEquals(pane.center.dx, epsilon: 0.5));
    expect(button.right, lessThanOrEqualTo(chart.left));
    expect(chart.height, moreOrLessEquals(400 - 32, epsilon: 0.5));
  });

  testWidgets('rotation keeps the temperature', (tester) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, temperature: 21);
    expect(find.text('21°C'), findsOneWidget);

    tester.view.physicalSize = const Size(800, 400);
    await tester.pump();
    expect(find.text('21°C'), findsOneWidget);
  });

  testWidgets('the sign is an em dash until the store has a temperature', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    expect(signText(tester).data, '—');
    await emit(tester, temperature: 23);
    expect(signText(tester).data, '23°C');
  });

  testWidgets('a new sample updates the sign and the chart', (tester) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, temperature: 21, series: seriesOf([(0, 21)]));
    List<FlSpot> spots() => tester
        .widget<LineChart>(find.byType(LineChart))
        .data
        .lineBarsData
        .single
        .spots;
    expect(spots().last.y, 21);

    await emit(tester, temperature: 22, series: seriesOf([(0, 21), (1, 22)]));
    expect(signText(tester).data, '22°C');
    expect(spots().last.y, 22);
    expect(spots(), hasLength(3));
    expect(streams.store.starts + streams.store.stops, 0);
  });

  testWidgets('the color follows the recording status', (tester) async {
    await pumpDashboard(tester, const Size(400, 800));
    final colors = Theme.of(tester.element(find.byType(TemperatureReadout)))
        .colorScheme;
    await emit(tester, temperature: 21, status: const RecordingStatus.off());
    expect(signText(tester).style!.color, colors.onSurface);
    await emit(tester, status: const RecordingStatus.on('x'));
    expect(signText(tester).style!.color, colors.error);
  });

  testWidgets('a tap starts or stops and is ignored while in flight', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, temperature: 21, status: const RecordingStatus.off());

    await tester.tap(find.text('Start recording'));
    await tester.pump();
    await tester.tap(find.text('Start recording'));
    await tester.pump();
    expect(streams.store.starts, 1);

    streams.store.inFlight!.complete();
    await emit(tester, status: const RecordingStatus.on('x'));
    await tester.tap(find.text('Stop recording'));
    await tester.pump();
    expect(streams.store.stops, 1);
    streams.store.inFlight!.complete();
    await tester.pump();
  });

  testWidgets('semantics name the reading and the action', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, status: const RecordingStatus.off());
    expect(find.bySemanticsLabel('No temperature'), findsOneWidget);
    expect(find.bySemanticsLabel('Start recording'), findsOneWidget);
    await emit(tester, temperature: 21, status: const RecordingStatus.on('x'));
    expect(find.bySemanticsLabel('21 degrees Celsius'), findsOneWidget);
    expect(find.bySemanticsLabel('Stop recording'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the history button pushes the list and keeps the dashboard', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, temperature: 21, series: seriesOf([(0, 21)]));

    await tester.tap(find.byTooltip('Recordings'));
    await tester.pump();
    streams.recordings.add(const []);
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(RecordingHistoryScreen), findsOneWidget);
    expect(find.text('No recordings yet'), findsOneWidget);
    expect(
      find.byType(TemperatureDashboard, skipOffstage: false),
      findsOneWidget,
    );
    expect(streams.store.starts + streams.store.stops, 0);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RecordingHistoryScreen), findsNothing);
    expect(find.text('21°C'), findsOneWidget);
  });

  testWidgets('loading shows a progress indicator, empty shows the label', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await emit(tester, series: seriesOf([]));
    expect(find.text('No samples yet'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  double ms(int second) =>
      t0.add(Duration(seconds: second)).millisecondsSinceEpoch.toDouble();

  testWidgets('the live line holds each value, slopes, and runs to now', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, series: seriesOf([(0, 20), (1, 21), (10, 22)]));

    final bar = tester
        .widget<LineChart>(find.byType(LineChart))
        .data
        .lineBarsData
        .single;
    expect(bar.spots.any((s) => s.isNull()), isFalse);
    expect(bar.isCurved, isFalse);
    expect(
      [for (final s in bar.spots) (s.x, s.y)],
      [
        (ms(0), 20.0),
        (ms(1), 21.0),
        (ms(9), 21.0),
        (ms(10), 22.0),
        (ms(20), 22.0),
      ],
    );
    expect(bar.dotData.show, isFalse);
  });

  testWidgets('the live chart always spans two minutes and slides back', (
    tester,
  ) async {
    now = t0.add(const Duration(seconds: 300));
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, series: seriesOf([(0, 20), (150, 22), (290, 21)]));
    LineChartData data() =>
        tester.widget<LineChart>(find.byType(LineChart)).data;

    expect(data().maxX, ms(300));
    expect(data().maxX - data().minX, 120000);
    expect(data().gridData.drawVerticalLine, isTrue);
    expect(data().gridData.verticalInterval, 15000);

    final plot = tester.getRect(find.byType(LineChart));
    final plotWidth = plot.width - TemperatureChart.leftReserve;
    await tester.dragFrom(plot.center, Offset(plotWidth / 2 + 18, 0));
    await tester.pump();
    expect(data().maxX - data().minX, 120000);
    expect(data().maxX, lessThan(ms(300)));
    expect(data().maxX, greaterThan(ms(230)));

    await tester.dragFrom(plot.center, Offset(plotWidth * 10, 0));
    await tester.pump();
    expect(data().maxX, ms(120));

    now = t0.add(const Duration(seconds: 301));
    await tester.pump(TemperatureChart.liveTick);
    expect(data().maxX, ms(120));

    await tester.dragFrom(plot.center, Offset(-plotWidth * 10, 0));
    await tester.pump();
    expect(data().maxX, ms(301));
  });

  testWidgets('the live line extends every second without a new sample', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, series: seriesOf([(0, 20)]));
    LineChartData data() =>
        tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(data().maxX, ms(20));

    for (var second = 21; second <= 25; second++) {
      now = t0.add(Duration(seconds: second, milliseconds: 400));
      await tester.pump(TemperatureChart.liveTick);
      expect(data().maxX, ms(second));
      expect(data().lineBarsData.single.spots.last, FlSpot(ms(second), 20));
    }
  });

  testWidgets('a touch shows a tooltip and keeps the query', (tester) async {
    await pumpDashboard(tester, const Size(400, 800));
    await emit(tester, series: seriesOf([(0, 20), (1, 21), (2, 22)]));
    final before = List.of(streams.watchedQueries);

    final chart = tester.getRect(find.byType(LineChart));
    final gesture = await tester.startGesture(chart.center);
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(seconds: 1));

    expect(streams.watchedQueries, before);
    expect(before.toSet(), {const SeriesQuery.latest()});

    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    final bar = data.lineBarsData.single;
    final items = data.lineTouchData.touchTooltipData.getTooltipItems([
      LineBarSpot(bar, 0, bar.spots.first),
    ]);
    expect(items.single!.text, endsWith('\n20°C'));
    expect(items.single!.text, contains(':'));
  });
}
