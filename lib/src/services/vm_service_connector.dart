import 'dart:async';

import 'package:logging/logging.dart';
import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart';
import 'package:flutter_maestro_mcp/src/services/vm_service_discovery.dart';

class NotConnectedException implements Exception {
  const NotConnectedException();
  @override
  String toString() => 'Not connected to any app.';
}

class VmServiceExtensionException implements Exception {
  VmServiceExtensionException(this.message, this.error, this.stackTrace);
  final String message;
  final String? error;
  final String? stackTrace;
  @override
  String toString() => '$message\nError: $error\nStack trace: $stackTrace';
}

class VmServiceConnector {
  VmServiceConnector() : _logger = Logger('VmServiceConnector');

  final Logger _logger;
  final VmServiceDiscovery _discovery = VmServiceDiscovery();

  String? _isolateId;
  VmService? _service;
  StreamSubscription<Event>? _serviceEventSubscription;

  final Map<String, String?> _registeredServices = {};
  final Map<String, List<Completer<String?>>> _pendingServiceRequests = {};

  bool get isConnected => _service != null && _isolateId != null;

  Future<void> connect({String? uri}) async {
    if (isConnected) await disconnect();

    String? connectUri = uri;
    if (connectUri == null) {
      _logger.info('No URI provided, attempting discovery...');
      connectUri = await _discovery.findServiceUri();
      if (connectUri == null) {
        throw Exception(
            'Could not discover any running Flutter apps. Please specify a URI manually.');
      }
    }

    _logger.info('Connecting to VM service at $connectUri');

    try {
      final service = await vmServiceConnectUri(connectUri);
      _service = service;
      _serviceEventSubscription = service.onServiceEvent.listen((e) {
        final serviceName = e.service;
        if (e.kind == EventKind.kServiceRegistered && serviceName != null) {
          _registeredServices[serviceName] = e.method;
          if (_pendingServiceRequests.containsKey(serviceName)) {
            final completers = _pendingServiceRequests[serviceName];
            if (completers != null) {
              for (final completer in completers) {
                completer.complete(e.method);
              }
            }
            _pendingServiceRequests.remove(serviceName);
          }
        } else if (e.kind == EventKind.kServiceUnregistered &&
            serviceName != null) {
          _registeredServices.remove(serviceName);
        }
      });
      await service.streamListen(EventStreams.kService);
      _isolateId = await _findIsolate();
      _logger.info('Connected to isolate: $_isolateId');
    } catch (err) {
      _service = null;
      _isolateId = null;
      rethrow;
    }
  }

  Future<void> disconnect() async {
    final service = _service;
    if (service != null) {
      await _serviceEventSubscription?.cancel();
      _serviceEventSubscription = null;
      await service.dispose();
      _service = null;
      _isolateId = null;
      _registeredServices.clear();
      _pendingServiceRequests.clear();
    }
  }

  Future<String?> waitForServiceRegistration(String serviceName,
      {Duration timeout = const Duration(seconds: 1)}) async {
    if (_registeredServices.containsKey(serviceName)) {
      return _registeredServices[serviceName];
    }
    final completer = Completer<String?>();
    _pendingServiceRequests.putIfAbsent(serviceName, () => []).add(completer);
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingServiceRequests[serviceName]?.remove(completer);
        if (_pendingServiceRequests[serviceName]?.isEmpty ?? false) {
          _pendingServiceRequests.remove(serviceName);
        }
        return null;
      },
    );
  }

  void _ensureConnected() {
    if (!isConnected) throw const NotConnectedException();
  }

  bool _isResponseSuccessful(Response response) {
    return response.json?['type'] == 'Success';
  }

  Future<Map<String, dynamic>> _callExtension(
      String extensionName, Map<String, dynamic> args) async {
    _ensureConnected();
    final service = _service;
    if (service == null) throw const NotConnectedException();

    try {
      final response = await service.callServiceExtension(
          'ext.flutter.$extensionName',
          isolateId: _isolateId,
          args: args);
      final json = response.json;
      if (json == null) {
        throw VmServiceExtensionException('Null response', null, null);
      }
      if (json['status'] == 'Error') {
        throw VmServiceExtensionException('Extension failed',
            json['error'] as String?, json['stackTrace'] as String?);
      }
      return json;
    } catch (err) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getInteractiveElements() =>
      _callExtension('maestro_mcp.interactiveElements', {});

  Future<Map<String, dynamic>> tap(Map<String, dynamic> matcher) =>
      _callExtension('maestro_mcp.tap', matcher);

  Future<Map<String, dynamic>> enterText(
      Map<String, dynamic> matcher, String input) {
    final args = Map<String, dynamic>.from(matcher)..['input'] = input;
    return _callExtension('maestro_mcp.enterText', args);
  }

  Future<Map<String, dynamic>> scrollToElement(Map<String, dynamic> matcher) =>
      _callExtension('maestro_mcp.scrollTo', matcher);

  Future<Map<String, dynamic>> getLogs() =>
      _callExtension('maestro_mcp.getLogs', {});

  Future<Map<String, dynamic>> takeScreenshots() async {
    _ensureConnected();
    final service = _service;
    final isolateId = _isolateId;
    if (service == null || isolateId == null) {
      throw const NotConnectedException();
    }

    try {
      final result = await service.callServiceExtension(
        'ext.flutter.driver',
        isolateId: isolateId,
        args: {'command': 'screenshot'},
      );
      return result.json ?? {};
    } catch (err) {
      rethrow;
    }
  }

  Future<bool> hotReload() async {
    _ensureConnected();
    final service = _service;
    final isolateId = _isolateId;
    if (service == null || isolateId == null) {
      throw const NotConnectedException();
    }

    try {
      final method = await waitForServiceRegistration('reloadSources');
      if (method == null) {
        final report = await service.reloadSources(isolateId);
        return report.success ?? false;
      } else {
        final result = await service.callMethod(method, isolateId: isolateId);
        return _isResponseSuccessful(result);
      }
    } catch (err) {
      rethrow;
    }
  }

  Future<bool> hotRestart() async {
    _ensureConnected();
    final service = _service;
    final isolateId = _isolateId;
    if (service == null || isolateId == null) {
      throw const NotConnectedException();
    }

    try {
      final method = await waitForServiceRegistration('hotRestart');
      if (method == null) {
        final result = await service.callServiceExtension(
          'ext.flutter.reassemble',
          isolateId: isolateId,
        );
        return _isResponseSuccessful(result);
      } else {
        final result = await service.callMethod(method, isolateId: isolateId);
        return _isResponseSuccessful(result);
      }
    } catch (err) {
      rethrow;
    }
  }

  Future<String> _findIsolate() async {
    final service = _service;
    if (service == null) throw const NotConnectedException();

    final vm = await service.getVM();
    final isolates = vm.isolates;
    if (isolates == null || isolates.isEmpty) {
      throw Exception('No isolates found');
    }
    for (final isolateRef in isolates) {
      final id = isolateRef.id;
      if (id == null) continue;
      try {
        final isolate = await service.getIsolate(id);
        if (isolate.extensionRPCs
                ?.any((ext) => ext == 'ext.flutter.maestro_mcp.getLogs') ??
            false) {
          return id;
        }
      } catch (_) {
        continue;
      }
    }
    for (final isolateRef in isolates) {
      final name = isolateRef.name;
      final id = isolateRef.id;
      if (name != null && name.contains('main') && id != null) {
        return id;
      }
    }

    final firstId = isolates.first.id;
    if (firstId == null) {
      throw Exception('First isolate has no ID');
    }
    return firstId;
  }
}
