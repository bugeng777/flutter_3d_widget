import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Pass the local VM service URI via SPATIAL_VM. Never log the auth path.
Future<void> main(List<String> args) async {
  try {
    await run(args).timeout(const Duration(seconds: 20));
  } on SocketException {
    stderr.writeln('Local VM unavailable. Check SPATIAL_VM and flutter run.');
    exitCode = 1;
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 2;
  } catch (e) {
    stderr.writeln(
      'Command failed (${e.runtimeType}). Check the debug connection and output path.',
    );
    exitCode = 1;
  }
  // No persistent VM sessions: finish after the last response and output.
  await stdout.flush();
  await stderr.flush();
  exit(exitCode);
}

Future<void> run(List<String> args) async {
  final uri = Uri.tryParse(Platform.environment['SPATIAL_VM'] ?? '');
  if (uri == null ||
      !['http', 'ws'].contains(uri.scheme) ||
      !['127.0.0.1', 'localhost', '::1'].contains(uri.host)) {
    throw const FormatException(
      'Set SPATIAL_VM to the local Flutter VM service HTTP or WebSocket URI.',
    );
  }
  const counts = {
    'inspect': 1,
    'metrics': 1,
    'patch': 2,
    'replace': 2,
    'capture': 2,
    'pick': 3,
  };
  if (args.isEmpty || counts[args.first] != args.length) {
    throw const FormatException(
      'inspect | metrics | patch JSON | replace JSON | capture FILE.png | pick X Y',
    );
  }
  final ws = await WebSocket.connect(
    uri
        .replace(
          scheme: 'ws',
          path: uri.path.endsWith('/ws')
              ? uri.path
              : '${uri.path.endsWith("/") ? uri.path : "${uri.path}/"}ws',
        )
        .toString(),
  ).timeout(const Duration(seconds: 5));
  final messages = StreamIterator(ws);
  int id = 0;
  Future<dynamic> request(String method, Map<String, dynamic> params) async {
    ws.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': ++id,
        'method': method,
        'params': params,
      }),
    );
    while (await messages.moveNext().timeout(const Duration(seconds: 8))) {
      final reply = jsonDecode(messages.current);
      if (reply['id'] != id) continue;
      if (reply['error'] != null) {
        throw FormatException(
          reply['error']['data']?['details']?.toString() ?? 'VM request failed',
        );
      }
      return reply['result'];
    }
    throw const FormatException('VM connection closed');
  }

  try {
    final vm = await request('getVM', {});
    for (final ref in vm['isolates']) {
      final isolate = await request('getIsolate', {'isolateId': ref['id']});
      if (!(isolate['extensionRPCs'] as List? ?? []).contains(
        'ext.spatial.orbit',
      )) {
        continue;
      }
      final result = await request('ext.spatial.orbit', {
        'isolateId': ref['id'],
        'command': args.first,
        if (['patch', 'replace'].contains(args.first)) 'json': args[1],
        if (args.first == 'pick') ...{'x': args[1], 'y': args[2]},
      });
      if (args.first == 'capture') {
        final file = File(args[1]);
        final bytes = base64Decode(result['png']);
        await file.create(exclusive: true);
        await file.writeAsBytes(bytes);
        stdout.writeln(file.path);
      } else {
        stdout.writeln(const JsonEncoder.withIndent('  ').convert(result));
      }
      return;
    }
    throw const FormatException('Open the Orbit debug example first');
  } finally {
    await ws
        .close(WebSocketStatus.normalClosure)
        .timeout(const Duration(seconds: 1), onTimeout: () => null);
    await messages.cancel();
  }
}
