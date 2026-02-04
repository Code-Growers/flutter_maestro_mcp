import 'package:logging/logging.dart';
import 'package:multicast_dns/multicast_dns.dart';

/// Discovers running Flutter/Dart VM services via mDNS.
///
/// NOTE: This discovery mechanism is currently not working reliably due to
/// limitations in the Dart multicast_dns package. The package doesn't seem
/// to receive PTR query responses for _dartVmService._tcp.local services.
/// Users should provide VM Service URIs explicitly when connecting.
///
/// Known working alternatives:
/// - dns-sd command line tool works correctly
/// - Flutter DevTools can discover services
/// - Manual URI entry from Flutter CLI output
class VmServiceDiscovery {
  final Logger _logger = Logger('VmServiceDiscovery');

  Future<String?> findServiceUri(
      {Duration timeout = const Duration(seconds: 5)}) async {
    const factory = MDnsClient.new;
    final client = factory();
    await client.start();

    try {
      // Try both old and new service names
      final serviceNames = [
        '_dartVmService._tcp.local', // New service name (current Flutter)
        '_dartobservatory._tcp.local', // Old service name (legacy)
      ];

      for (final serviceName in serviceNames) {
        _logger.info('Looking for $serviceName...');

        try {
          final uri = await _lookupService(client, serviceName)
              .timeout(timeout, onTimeout: () => null);
          if (uri != null) {
            client.stop();
            return uri;
          }
        } catch (e) {
          _logger.warning('Error looking up $serviceName: $e');
        }
      }
    } catch (e) {
      _logger.warning('Failed to discover VM service via mDNS: $e');
    } finally {
      client.stop();
    }
    return null;
  }

  Future<String?> _lookupService(MDnsClient client, String serviceName) async {
    final ptrQuery = ResourceRecordQuery.serverPointer(serviceName);
    _logger.info('Querying PTR for $serviceName');

    await for (final PtrResourceRecord ptr
        in client.lookup<PtrResourceRecord>(ptrQuery).timeout(
              const Duration(seconds: 3),
              onTimeout: (sink) => sink.close(),
            )) {
      _logger.info('Found PTR record: ${ptr.domainName}');

      final srvQuery = ResourceRecordQuery.service(ptr.domainName);
      _logger.info('Querying SRV for ${ptr.domainName}');

      await for (final SrvResourceRecord srv
          in client.lookup<SrvResourceRecord>(srvQuery).timeout(
                const Duration(seconds: 2),
                onTimeout: (sink) => sink.close(),
              )) {
        final port = srv.port;
        final target = srv.target;
        _logger.info('Found SRV record: $target:$port');

        // Try IPv4
        _logger.info('Querying A record for $target');
        bool foundIp = false;
        await for (final IPAddressResourceRecord ip in client
            .lookup<IPAddressResourceRecord>(
              ResourceRecordQuery.addressIPv4(target),
            )
            .timeout(
              const Duration(seconds: 1),
              onTimeout: (sink) => sink.close(),
            )) {
          final uri = 'ws://${ip.address.address}:$port/ws';
          _logger.info('Found VM Service at $uri');
          foundIp = true;
          return uri;
        }

        if (foundIp) continue;

        // Try IPv6 if IPv4 didn't work
        _logger.info('Querying AAAA record for $target');
        await for (final IPAddressResourceRecord ip in client
            .lookup<IPAddressResourceRecord>(
              ResourceRecordQuery.addressIPv6(target),
            )
            .timeout(
              const Duration(seconds: 1),
              onTimeout: (sink) => sink.close(),
            )) {
          final uri = 'ws://[${ip.address.address}]:$port/ws';
          _logger.info('Found VM Service at $uri (IPv6)');
          foundIp = true;
          return uri;
        }

        // If we got a SRV record but no IP, try localhost with the port
        _logger.info('No IP found, using localhost fallback');
        final uri = 'ws://127.0.0.1:$port/ws';
        _logger.info('Attempting connection to $uri (localhost fallback)');
        return uri;
      }
    }
    return null;
  }
}
