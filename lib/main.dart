import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dashboard/temperature_dashboard.dart';
import 'diag/latency_diag.dart';
import 'diag/latency_status_bar.dart';
import 'gatt/providers.dart';
import 'store/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MainApp()));
}

class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(temperatureStoreProvider);
    ref.watch(gattConnectorProvider);
    if (kLatencyDiag) {
      return const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LatencyStatusBar(),
              Expanded(child: TemperatureDashboard()),
            ],
          ),
        ),
      );
    }
    return const MaterialApp(home: Scaffold(body: TemperatureDashboard()));
  }
}
