class TemperatureStoreConfig {
  const TemperatureStoreConfig({
    this.flushInterval = const Duration(seconds: 30),
  });

  static const int maxChartPoints = 500;

  final Duration flushInterval;
}
