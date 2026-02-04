import 'dart:convert';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:flutter_maestro_mcp/src/services/vm_service_connector.dart';
import 'package:flutter_maestro_mcp/src/services/maestro_service.dart';

class FlutterMaestroServer {
  FlutterMaestroServer(this._server, {VmServiceConnector? connector})
      : _connector = connector ?? VmServiceConnector() {
    _registerTools();
  }

  final McpServer _server;
  final VmServiceConnector _connector;
  final MaestroService _maestro = MaestroService();

  void _registerTools() {
    _server.registerTool('connect',
        description:
            'Connect to a running Flutter app. If no URI is provided, attempts to discover one automatically.',
        inputSchema: ToolInputSchema.fromJson({
          'type': 'object',
          'properties': {
            'uri': {
              'type': 'string',
              'description': 'The VM Service URI (e.g. ws://127.0.0.1:1234/ws)'
            },
          },
        }), callback: (Map<String, Object?> args, dynamic context) async {
      final uri = args['uri'] as String?;
      await _connector.connect(uri: uri);
      return CallToolResult(content: [
        TextContent(
          text: 'Connected successfully.',
        )
      ]);
    });

    _server.registerTool('disconnect',
        description: 'Disconnect from the current Flutter app.',
        inputSchema: ToolInputSchema.fromJson({'type': 'object'}),
        callback: (Map<String, Object?> args, dynamic context) async {
      await _connector.disconnect();
      return CallToolResult(content: [
        TextContent(
          text: 'Disconnected successfully.',
        )
      ]);
    });

    _server.registerTool('inspect_ui',
        description:
            'Get a simplified JSON representation of the current UI hierarchy, including keys, text, and semantics.',
        inputSchema: ToolInputSchema.fromJson({'type': 'object'}),
        callback: (Map<String, Object?> args, dynamic context) async {
      final result = await _connector.getInteractiveElements();
      return CallToolResult(content: [
        TextContent(
          text: jsonEncode(result),
        )
      ]);
    });

    _server.registerTool('tap',
        description: 'Tap on a widget matching the criteria.',
        inputSchema: ToolInputSchema.fromJson({
          'type': 'object',
          'properties': {
            'key': {'type': 'string', 'description': 'Match by Key'},
            'text': {'type': 'string', 'description': 'Match by exact text'},
            'tooltip': {'type': 'string', 'description': 'Match by tooltip'},
            'semantics': {
              'type': 'string',
              'description': 'Match by semantic label'
            },
          },
        }), callback: (Map<String, Object?> args, dynamic context) async {
      final matcher = Map<String, dynamic>.from(args);
      await _connector.tap(matcher);
      return CallToolResult(content: [
        TextContent(
          text: 'Tap action executed.',
        )
      ]);
    });

    _server.registerTool('enter_text',
        description: 'Enter text into a widget matching the criteria.',
        inputSchema: ToolInputSchema.fromJson({
          'type': 'object',
          'required': ['input'],
          'properties': {
            'input': {'type': 'string', 'description': 'Text to enter'},
            'key': {'type': 'string', 'description': 'Match by Key'},
            'text': {'type': 'string', 'description': 'Match by exact text'},
            'tooltip': {'type': 'string', 'description': 'Match by tooltip'},
            'semantics': {
              'type': 'string',
              'description': 'Match by semantic label'
            },
          },
        }), callback: (Map<String, Object?> args, dynamic context) async {
      final input = args['input'] as String;
      // Remove input from args to use the rest as matcher
      final matcher = Map<String, dynamic>.from(args)..remove('input');
      await _connector.enterText(matcher, input);
      return CallToolResult(content: [
        TextContent(
          text: 'Text entered successfully.',
        )
      ]);
    });

    _server.registerTool('scroll_to',
        description:
            'Scroll until a widget matching the criteria is visible. (Vertical scroll only)',
        inputSchema: ToolInputSchema.fromJson({
          'type': 'object',
          'properties': {
            'key': {'type': 'string', 'description': 'Match by Key'},
            'text': {'type': 'string', 'description': 'Match by exact text'},
            'tooltip': {'type': 'string', 'description': 'Match by tooltip'},
            'semantics': {
              'type': 'string',
              'description': 'Match by semantic label'
            },
          },
        }), callback: (Map<String, Object?> args, dynamic context) async {
      final matcher = Map<String, dynamic>.from(args);
      await _connector.scrollToElement(matcher);
      return CallToolResult(content: [
        TextContent(
          text: 'Scrolled to element.',
        )
      ]);
    });

    _server.registerTool('take_screenshot',
        description: 'Take a screenshot of the current screen.',
        inputSchema: ToolInputSchema.fromJson({'type': 'object'}),
        callback: (Map<String, Object?> args, dynamic context) async {
      final result = await _connector.takeScreenshots();
      final base64Data = result['data'] as String?;
      if (base64Data == null) {
        throw Exception('Screenshot failed: No data returned');
      }

      return CallToolResult(content: [
        ImageContent(
          data: base64Data,
          mimeType: 'image/png',
        )
      ]);
    });

    _server.registerTool('get_logs',
        description: 'Retrieve application logs.',
        inputSchema: ToolInputSchema.fromJson({'type': 'object'}),
        callback: (Map<String, Object?> args, dynamic context) async {
      final result = await _connector.getLogs();
      return CallToolResult(content: [
        TextContent(
          text: jsonEncode(result),
        )
      ]);
    });

    _server.registerTool('hot_reload',
        description: 'Trigger a hot reload of the attached application.',
        inputSchema: ToolInputSchema.fromJson({'type': 'object'}),
        callback: (Map<String, Object?> args, dynamic context) async {
      final success = await _connector.hotReload();
      return CallToolResult(content: [
        TextContent(
          text: success ? 'Hot reload successful.' : 'Hot reload failed.',
        )
      ]);
    });

    _server.registerTool('restart_app',
        description:
            'Trigger a hot restart to reset the app state. Useful for testing flows from a clean state.',
        inputSchema: ToolInputSchema.fromJson({'type': 'object'}),
        callback: (Map<String, Object?> args, dynamic context) async {
      await _connector.hotRestart();
      return CallToolResult(content: [
        TextContent(
          text: 'App restarted successfully.',
        )
      ]);
    });

    _server.registerTool('write_maestro_flow',
        description: 'Write a Maestro YAML flow to a file.',
        inputSchema: ToolInputSchema.fromJson({
          'type': 'object',
          'required': ['path', 'content'],
          'properties': {
            'path': {'type': 'string', 'description': 'File path to save'},
            'content': {'type': 'string', 'description': 'YAML content'},
          },
        }), callback: (Map<String, Object?> args, dynamic context) async {
      final path = args['path'] as String;
      final content = args['content'] as String;
      await _maestro.writeFlow(path, content);
      return CallToolResult(content: [
        TextContent(
          text: 'Maestro flow written to $path',
        )
      ]);
    });

    _server.registerTool('run_maestro_flow',
        description: 'Run a Maestro YAML flow.',
        inputSchema: ToolInputSchema.fromJson({
          'type': 'object',
          'required': ['path'],
          'properties': {
            'path': {'type': 'string', 'description': 'File path to run'},
          },
        }), callback: (Map<String, Object?> args, dynamic context) async {
      final path = args['path'] as String;
      final output = await _maestro.runFlow(path);
      return CallToolResult(content: [
        TextContent(
          text: output,
        )
      ]);
    });
  }
}
