import 'package:flutter/material.dart';

import '../history/recording_history_screen.dart';
import 'temperature_chart.dart';
import 'temperature_readout.dart';

class TemperatureDashboard extends StatelessWidget {
  const TemperatureDashboard({super.key});

  static const paneFraction = 0.34;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) => OrientationBuilder(
            builder: (context, orientation) {
              const readout = TemperatureReadout();
              const chart = TemperatureChart();
              const recordButton = RecordingButton();
              final layout = orientation == Orientation.portrait
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: const [
                        Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 48),
                            child: readout,
                          ),
                        ),
                        SizedBox(height: 8),
                        Expanded(child: chart),
                        SizedBox(height: 16),
                        Center(child: recordButton),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: constraints.maxWidth * paneFraction,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              readout,
                              SizedBox(height: 16),
                              recordButton,
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        const Expanded(child: chart),
                      ],
                    );
              return Stack(
                children: [
                  Positioned.fill(child: layout),
                  const Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: _HistoryButton(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HistoryButton extends StatelessWidget {
  const _HistoryButton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        icon: const Icon(Icons.history),
        tooltip: 'Recordings',
        onPressed: () => Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            builder: (_) => const RecordingHistoryScreen(),
          ),
        ),
      ),
    );
  }
}
