import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dashboard/temperature_dashboard.dart';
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
    return const MaterialApp(
      home: Scaffold(body: TemperatureDashboard()),
    );
  }
}
