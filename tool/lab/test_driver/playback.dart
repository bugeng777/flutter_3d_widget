import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    if (data == null || data['frames'] == null) {
      throw StateError('Missing A1 frame data');
    }
    final dir = await Directory('build/a1').create(recursive: true);
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    final file = File('${dir.path}/playback-$stamp.json');
    await file.writeAsString(jsonEncode(data), flush: true);
    stdout.writeln('A1: ${file.path} (${data["frames"]} frames)');
  },
);
