import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../store/providers.dart';
import 'chart_format.dart';

/// The current temperature as a large sign, in the error color while
/// recording.
class TemperatureReadout extends ConsumerWidget {
  const TemperatureReadout({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final temperature = ref.watch(currentTemperatureProvider).value;
    final recording = ref.watch(recordingProvider).value?.enabled ?? false;
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      label: temperature == null
          ? 'No temperature'
          : '$temperature degrees Celsius',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          temperature == null ? '—' : temperatureLabel(temperature),
          maxLines: 1,
          style: TextStyle(
            fontSize: 96,
            fontWeight: FontWeight.w400,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: recording ? colors.error : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Starts recording while it is off and stops it while it is on.
class RecordingButton extends ConsumerStatefulWidget {
  const RecordingButton({super.key});

  @override
  ConsumerState<RecordingButton> createState() => _RecordingButtonState();
}

class _RecordingButtonState extends ConsumerState<RecordingButton> {
  bool _busy = false;

  Future<void> _toggle(bool recording) async {
    setState(() => _busy = true);
    final store = ref.read(temperatureStoreProvider);
    try {
      if (recording) {
        await store.stopRecording();
      } else {
        await store.startRecording();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recording = ref.watch(recordingProvider).value?.enabled ?? false;
    final colors = Theme.of(context).colorScheme;
    return FilledButton.icon(
      onPressed: _busy ? null : () => _toggle(recording),
      style: recording
          ? FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            )
          : null,
      icon: Icon(recording ? Icons.stop : Icons.fiber_manual_record),
      label: Text(recording ? 'Stop recording' : 'Start recording'),
    );
  }
}
