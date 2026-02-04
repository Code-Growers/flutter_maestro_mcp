import 'package:logging/logging.dart';

/// NOTE: Auto-discovery is not currently supported because VM Service URIs
/// include authentication tokens that are only available at app startup.
/// Users must provide the complete VM Service URI from the Flutter app output.
class VmServiceDiscovery {
  final Logger _logger = Logger('VmServiceDiscovery');

  Future<String?> findServiceUri(
      {Duration timeout = const Duration(seconds: 10)}) async {
    _logger.warning(
        'Auto-discovery is not supported. Please provide the VM Service URI from your Flutter app output.');
    return null;
  }
}
