import 'package:flutter/material.dart';

import '../dashboard/temperature_chart.dart';
import '../store/recording_status.dart';
import '../store/series.dart';
import 'history_format.dart';

class RecordingChartScreen extends StatelessWidget {
  const RecordingChartScreen({super.key, required this.summary});

  final RecordingSummary summary;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(recordingStartLabel(summary.start))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: TemperatureChart(query: SeriesQuery.recording(summary.uuid)),
        ),
      ),
    );
  }
}
