import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'latency_record.dart';
import 'latency_recorder.dart';

const _columns = [
  'n',
  'seq',
  'temp_c',
  'itvl_ms',
  't_odb_us',
  't_odp_us',
  't_pf_us',
  'frame',
  't_vs_us',
  't_bf_us',
  't_rf_us',
  'refresh_hz',
  'temp_changed',
  'status',
];

String _two(int value) => value.toString().padLeft(2, '0');

String _fileStamp(DateTime t) =>
    '${t.year}-${_two(t.month)}-${_two(t.day)}_'
    '${_two(t.hour)}-${_two(t.minute)}-${_two(t.second)}';

String _buildMode() {
  if (kReleaseMode) return 'release';
  if (kProfileMode) return 'profile';
  return 'debug';
}

Future<List<String>> _headerLines(
  DateTime now,
  LatencyRecorder recorder,
) async {
  final lines = <String>[];
  final package = await PackageInfo.fromPlatform();
  lines.add('# app_version=${package.version}+${package.buildNumber}');
  final info = DeviceInfoPlugin();
  if (Platform.isAndroid) {
    final android = await info.androidInfo;
    lines.add('# device=${android.manufacturer} ${android.model}');
    lines.add(
      '# os=Android ${android.version.release} (SDK ${android.version.sdkInt})',
    );
  } else if (Platform.isIOS) {
    final ios = await info.iosInfo;
    lines.add('# device=${ios.utsname.machine}');
    lines.add('# os=${ios.systemName} ${ios.systemVersion}');
  } else {
    lines.add(
      '# os=${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    );
  }
  lines.add('# build_mode=${_buildMode()}');
  lines.add('# date=${now.toIso8601String()}');
  lines.add('# clock=Timeline.now (dart:developer), us');
  lines.add('# records=${recorder.records.length} dropped=${recorder.dropped}');
  return lines;
}

String _row(LatencyRecord r) {
  String opt(int? v) => v?.toString() ?? '';
  return [
    r.n,
    r.seq,
    r.temperatureC,
    (r.intervalUnits * 1.25).toStringAsFixed(2),
    r.receivedUs,
    r.repliedUs,
    opt(r.postFrameUs),
    opt(r.frame),
    opt(r.vsyncStartUs),
    opt(r.buildFinishUs),
    opt(r.rasterFinishUs),
    r.refreshHz.toStringAsFixed(3),
    r.temperatureChanged ? 1 : 0,
    r.status,
  ].join(',');
}

Future<String> exportLatencyLog(LatencyRecorder recorder) async {
  recorder.finalizeTimings();
  final now = DateTime.now();
  final directory = await getApplicationDocumentsDirectory();
  final path = p.join(directory.path, 'latencja_${_fileStamp(now)}.csv');

  final buffer = StringBuffer();
  for (final line in await _headerLines(now, recorder)) {
    buffer.writeln(line);
  }
  buffer.writeln(_columns.join(','));
  for (final record in recorder.records) {
    buffer.writeln(_row(record));
  }
  await File(path).writeAsString(buffer.toString(), flush: true);

  await SharePlus.instance.share(
    ShareParams(files: [XFile(path, mimeType: 'text/csv')]),
  );
  return path;
}
