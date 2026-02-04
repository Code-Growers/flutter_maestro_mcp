import 'dart:io';

import 'package:args/args.dart';
import 'package:logging/logging.dart' as logging;
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutter_maestro_mcp/src/compat/copilot_stdio_server_transport.dart';
import 'package:flutter_maestro_mcp/src/mcp/flutter_maestro_server.dart';

void main(List<String> arguments) async {
  // 1. Setup logging to stderr
  logging.Logger.root.level = logging.Level.ALL;
  logging.Logger.root.onRecord.listen((record) {
    stderr.writeln(
        '[${record.level.name}] ${record.loggerName}: ${record.message}');
    if (record.error != null) {
      stderr.writeln(record.error);
    }
    if (record.stackTrace != null) {
      stderr.writeln(record.stackTrace);
    }
  });

  final logger = logging.Logger('Main');

  // 2. Parse command line arguments
  final parser = ArgParser()
    ..addOption('sse-port',
        help:
            'Port to run the SSE server on (Not yet implemented, defaults to Stdio)');

  final argResults = parser.parse(arguments);
  final ssePortStr = argResults['sse-port'] as String?;

  Transport transport;

  if (ssePortStr != null) {
    logger.severe('SSE transport is not yet implemented in this version.');
    exit(1);
  } else {
    logger.info('Starting Flutter Maestro MCP Server using Stdio Transport');
    transport = CopilotCompatStdioServerTransport();
  }

  // 3. Initialize Server with Implementation
  final implementation = Implementation(
    name: 'flutter-maestro-mcp',
    version: '0.1.0',
  );

  final server = McpServer(implementation);

  // 4. Register Tools
  FlutterMaestroServer(server);

  // 5. Connect transport and start
  await server.connect(transport);

  logger.info('Server started and listening...');
}
