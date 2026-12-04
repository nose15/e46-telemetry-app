import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/history/history_format.dart';
import 'package:mobile_app/history/recording_chart_screen.dart';
import 'package:mobile_app/history/recording_history_screen.dart';
import 'package:mobile_app/store/recording_status.dart';
import 'package:mobile_app/store/series.dart';

import '../helpers.dart';

RecordingSummary summary(String uuid, DateTime start, int seconds, int count) =>
    RecordingSummary(
      uuid: uuid,
      start: start.toUtc(),
      end: start.toUtc().add(Duration(seconds: seconds)),
      datapointCount: count,
      duration: Duration(seconds: seconds),
    );

void main() {
  group('formatting', () {
    test('start is local YYYY-MM-DD HH:mm', () {
      expect(
        recordingStartLabel(DateTime(2026, 11, 29, 0, 3)),
        '2026-11-29 00:03',
      );
    });

    test('duration is H:MM:SS with unpadded, unbounded hours', () {
      expect(
        recordingSubtitle(const Duration(seconds: 90), 90),
        '0:01:30 · 90 samples',
      );
      expect(durationLabel(const Duration(milliseconds: 999)), '0:00:00');
      expect(durationLabel(const Duration(hours: 25, seconds: 7)), '25:00:07');
      expect(
        recordingSubtitle(Duration.zero, 12345),
        '0:00:00 · 12345 samples',
      );
    });
  });

  group('screens', () {
    late FakeStoreStreams streams;
    setUp(() => streams = FakeStoreStreams());

    Future<void> pumpList(WidgetTester tester) async {
      await tester.pumpWidget(streams.wrap(const RecordingHistoryScreen()));
      await tester.pump();
    }

    testWidgets('loading, then empty', (tester) async {
      await pumpList(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      streams.recordings.add(const []);
      await tester.pump();
      expect(find.text('No recordings yet'), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
    });

    testWidgets('an error with nothing retained shows the empty label', (
      tester,
    ) async {
      await pumpList(tester);
      streams.recordings.addError(Exception('db'));
      await tester.pump();
      expect(find.text('No recordings yet'), findsOneWidget);
    });

    testWidgets('rows show start, duration, and count in the given order', (
      tester,
    ) async {
      await pumpList(tester);
      streams.recordings.add([
        summary('b', DateTime(2026, 11, 29, 1, 0), 3600, 3600),
        summary('a', DateTime(2026, 11, 29, 0, 3), 90, 90),
      ]);
      await tester.pump();

      expect(find.byType(ListTile), findsNWidgets(2));
      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      expect(tiles.map((t) => t.key), [
        const ValueKey('b'),
        const ValueKey('a'),
      ]);
      expect(find.text('2026-11-29 00:03'), findsOneWidget);
      expect(find.text('0:01:30 · 90 samples'), findsOneWidget);
      expect(find.text('1:00:00 · 3600 samples'), findsOneWidget);
    });

    testWidgets('a tap pushes the chart for that uuid only', (tester) async {
      await pumpList(tester);
      streams.recordings.add([
        summary('a', DateTime(2026, 11, 29, 0, 3), 90, 90),
      ]);
      await tester.pump();

      await tester.tap(find.byType(ListTile));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(RecordingChartScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('2026-11-29 00:03'),
        ),
        findsOneWidget,
      );
      expect(streams.watchedQueries.toSet(), {
        const SeriesQuery.recording('a'),
      });
      expect(streams.store.starts + streams.store.stops, 0);

      streams
          .seriesFor(const SeriesQuery.recording('a'))
          .add(seriesOf([(0, 20), (1, 21)]));
      await tester.pump();
      expect(find.text('No samples yet'), findsNothing);

      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RecordingChartScreen), findsNothing);
      expect(find.byType(RecordingHistoryScreen), findsOneWidget);
    });

    testWidgets('tile semantics are the title and the subtitle', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpList(tester);
      streams.recordings.add([
        summary('a', DateTime(2026, 11, 29, 0, 3), 90, 90),
      ]);
      await tester.pump();
      expect(
        find.bySemanticsLabel('2026-11-29 00:03, 0:01:30 · 90 samples'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
