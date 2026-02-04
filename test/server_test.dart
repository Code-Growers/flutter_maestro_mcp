import 'dart:async';
import 'dart:convert';
import 'package:test/test.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutter_maestro_mcp/src/mcp/flutter_maestro_server.dart';
import 'package:flutter_maestro_mcp/src/services/vm_service_connector.dart';

// Mock VmServiceConnector
class MockVmServiceConnector extends VmServiceConnector {
  bool connectCalled = false;
  Map<String, dynamic>? tapMatcher;
  Map<String, dynamic>? enterTextMatcher;
  String? enteredText;

  @override
  Future<void> connect({String? uri}) async {
    connectCalled = true;
  }

  @override
  Future<void> disconnect() async {
    connectCalled = false;
  }

  @override
  Future<Map<String, dynamic>> getInteractiveElements() async {
    return {
      'status': 'success',
      'elements': [
        {'key': 'my-button', 'text': 'Click Me', 'type': 'ElevatedButton'}
      ]
    };
  }

  @override
  Future<Map<String, dynamic>> tap(Map<String, dynamic> matcher) async {
    tapMatcher = matcher;
    return {'status': 'success'};
  }

  @override
  Future<Map<String, dynamic>> enterText(
      Map<String, dynamic> matcher, String input) async {
    enterTextMatcher = matcher;
    enteredText = input;
    return {'status': 'success'};
  }

  @override
  Future<bool> hotReload() async {
    return true;
  }

  @override
  Future<bool> hotRestart() async {
    return true;
  }

  @override
  Future<Map<String, dynamic>> takeScreenshots() async {
    return {'data': 'base64encodedimage'};
  }

  @override
  Future<Map<String, dynamic>> scrollToElement(
      Map<String, dynamic> matcher) async {
    return {'status': 'success'};
  }

  @override
  Future<Map<String, dynamic>> getLogs() async {
    return {'logs': []};
  }
}

// Mock RegisteredTool
class MockRegisteredTool implements RegisteredTool {
  @override
  final String name;
  @override
  final String? description;
  @override
  final JsonObject? inputSchema;

  MockRegisteredTool(this.name, {this.description, this.inputSchema});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Mock McpServer using implements + noSuchMethod
class MockMcpServer implements McpServer {
  final Map<String, dynamic> registeredTools = {};

  @override
  RegisteredTool registerTool(String name,
      {ToolAnnotations? annotations,
      required FutureOr<CallToolResult> Function(
              Map<String, dynamic>, RequestHandlerExtra)
          callback,
      String? description,
      JsonObject? inputSchema,
      Map<String, dynamic>? meta,
      JsonObject? outputSchema,
      String? title}) {
    registeredTools[name] = callback;

    return MockRegisteredTool(name,
        description: description, inputSchema: inputSchema);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// RequestHandlerExtra mock
class MockRequestHandlerExtra implements RequestHandlerExtra {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('FlutterMaestroServer Unit Tests', () {
    late MockMcpServer mockServer;
    late MockVmServiceConnector mockConnector;
    // ignore: unused_local_variable
    late FlutterMaestroServer server;

    setUp(() {
      mockServer = MockMcpServer();
      mockConnector = MockVmServiceConnector();
      server = FlutterMaestroServer(mockServer, connector: mockConnector);
    });

    test('registers all expected tools', () {
      final expectedTools = [
        'connect',
        'disconnect',
        'inspect_ui',
        'tap',
        'enter_text',
        'scroll_to',
        'take_screenshot',
        'get_logs',
        'hot_reload',
        'restart_app',
        'write_maestro_flow',
        'run_maestro_flow'
      ];

      for (final tool in expectedTools) {
        expect(mockServer.registeredTools.containsKey(tool), isTrue,
            reason: 'Tool $tool should be registered');
      }
    });

    test('tool "connect" calls connector.connect', () async {
      final callback = mockServer.registeredTools['connect'];
      expect(callback, isNotNull);

      await callback(
          <String, Object?>{'uri': 'ws://test'}, MockRequestHandlerExtra());
      expect(mockConnector.connectCalled, isTrue);
    });

    test('tool "inspect_ui" returns elements from connector', () async {
      final callback = mockServer.registeredTools['inspect_ui'];
      expect(callback, isNotNull);

      final result =
          await callback(<String, Object?>{}, MockRequestHandlerExtra())
              as CallToolResult;
      final content = result.content.first as TextContent;
      final json = jsonDecode(content.text);

      expect(json['status'], equals('success'));
      expect(json['elements'], hasLength(1));
      expect(json['elements'][0]['text'], equals('Click Me'));
    });

    test('tool "tap" calls connector.tap with matcher', () async {
      final callback = mockServer.registeredTools['tap'];
      expect(callback, isNotNull);

      await callback(
          <String, Object?>{'key': 'my-button'}, MockRequestHandlerExtra());

      expect(mockConnector.tapMatcher, isNotNull);
      expect(mockConnector.tapMatcher!['key'], equals('my-button'));
    });
  });
}
