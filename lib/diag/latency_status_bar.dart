import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'latency_export.dart';
import 'latency_recorder.dart';

class LatencyStatusBar extends StatefulWidget {
  const LatencyStatusBar({super.key});

  @override
  State<LatencyStatusBar> createState() => _LatencyStatusBarState();
}

class _LatencyStatusBarState extends State<LatencyStatusBar> {
  final LatencyRecorder _recorder = LatencyRecorder.instance;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _recorder.attach();
  }

  Future<void> _finish() async {
    setState(() => _exporting = true);
    try {
      final path = await exportLatencyLog(_recorder);
      _recorder.reset();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('Zapisano $path')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('Eksport nieudany: $error')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<int?>(
                  valueListenable: _recorder.lastN,
                  builder: (context, n, _) {
                    _recorder.onBuild();
                    return ValueListenableBuilder<LatencyStatus>(
                      valueListenable: _recorder.status,
                      builder: (context, s, _) => Text(
                        '${kDebugMode ? 'DEBUG! ' : ''}'
                        'n=${n ?? '-'}  próbki=${s.samples}  '
                        'flagi=${s.rejected}  '
                        'CI=${s.intervalMs.toStringAsFixed(2)} ms  '
                        '${s.refreshHz.toStringAsFixed(0)} Hz'
                        '${s.dropped > 0 ? '  pełny bufor: ${s.dropped}' : ''}',
                        style: style,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
              ),
              TextButton(
                onPressed: _exporting ? null : _finish,
                child: const Text('Zakończ pomiar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
