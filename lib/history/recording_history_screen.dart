import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../store/providers.dart';
import '../store/recording_status.dart';
import 'history_format.dart';
import 'recording_chart_screen.dart';

class RecordingHistoryScreen extends ConsumerWidget {
  const RecordingHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recordingsProvider);
    final recordings = async.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Recordings')),
      body: switch (recordings) {
        null when !async.hasError => const Center(
          child: CircularProgressIndicator(),
        ),
        null || [] => const _NoRecordings(),
        final list => ListView.builder(
          itemCount: list.length,
          itemBuilder: (context, index) => _RecordingTile(list[index]),
        ),
      },
    );
  }
}

class _RecordingTile extends StatelessWidget {
  const _RecordingTile(this.summary);

  final RecordingSummary summary;

  @override
  Widget build(BuildContext context) {
    final title = recordingStartLabel(summary.start);
    final subtitle = recordingSubtitle(
      summary.duration,
      summary.datapointCount,
    );
    return Semantics(
      label: '$title, $subtitle',
      button: true,
      excludeSemantics: true,
      child: ListTile(
        key: ValueKey(summary.uuid),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: () => Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            builder: (_) => RecordingChartScreen(summary: summary),
          ),
        ),
      ),
    );
  }
}

class _NoRecordings extends StatelessWidget {
  const _NoRecordings();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'No recordings yet',
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
