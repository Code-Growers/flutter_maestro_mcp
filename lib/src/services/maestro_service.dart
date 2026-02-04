import 'dart:io';

import 'package:logging/logging.dart';

class MaestroService {
  MaestroService({this.maestroExecutablePath = 'maestro'})
      : _logger = Logger('MaestroService');

  final String maestroExecutablePath;
  final Logger _logger;

  Future<void> writeFlow(String path, String content) async {
    _logger.info('Writing Maestro flow to $path');
    final file = File(path);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    await file.writeAsString(content);
  }

  Future<String> runFlow(String path) async {
    _logger.info('Running Maestro flow: $path');
    try {
      final result = await Process.run(
        maestroExecutablePath,
        ['test', path],
        runInShell: true,
      );

      if (result.exitCode != 0) {
        final error =
            'Maestro failed with exit code ${result.exitCode}:\n${result.stderr}';
        _logger.severe(error);
        throw Exception(error);
      }

      _logger.info('Maestro flow completed successfully.');
      return result.stdout.toString();
    } on ProcessException catch (e) {
      final error =
          'Failed to run Maestro executable at "$maestroExecutablePath". Ensure it is installed and in your PATH, or provide the correct path.\nDetails: $e';
      _logger.severe(error);
      throw Exception(error);
    }
  }
}
