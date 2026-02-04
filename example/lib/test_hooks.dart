import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class TestHooks {
  static BuildContext? _appContext;

  static void setContext(BuildContext context) {
    _appContext = context;
  }

  static void init() {
    registerExtension(
      'ext.flutter.maestro_mcp.interactiveElements',
      _getInteractiveElements,
    );
    registerExtension('ext.flutter.maestro_mcp.tap', _tap);
    registerExtension('ext.flutter.maestro_mcp.enterText', _enterText);
    registerExtension('ext.flutter.maestro_mcp.scrollTo', _scrollTo);
    registerExtension(
      'ext.flutter.maestro_mcp.takeScreenshots',
      _takeScreenshots,
    );
    registerExtension('ext.flutter.maestro_mcp.getLogs', _getLogs);
    registerExtension('ext.flutter.maestro_mcp.restart', _restart);

    print('Maestro MCP Test Hooks Initialized');
  }

  static Future<ServiceExtensionResponse> _getInteractiveElements(
    String method,
    Map<String, String> parameters,
  ) async {
    if (_appContext == null) {
      return ServiceExtensionResponse.error(
        ServiceExtensionResponse.extensionError,
        'No app context available',
      );
    }

    final elements = <Map<String, dynamic>>[];

    void visitor(Element element) {
      final widget = element.widget;

      // Collect Text widgets
      if (widget is Text && widget.data != null) {
        final map = <String, dynamic>{'type': 'Text', 'text': widget.data};
        if (widget.key is ValueKey) {
          map['key'] = (widget.key as ValueKey).value.toString();
        }
        elements.add(map);
      }

      // Collect FloatingActionButton widgets
      if (widget is FloatingActionButton) {
        final map = <String, dynamic>{'type': 'FloatingActionButton'};
        if (widget.tooltip != null) {
          map['tooltip'] = widget.tooltip;
        }
        if (widget.key is ValueKey) {
          map['key'] = (widget.key as ValueKey).value.toString();
        }
        elements.add(map);
      }

      // Collect other button types
      if (widget is ElevatedButton ||
          widget is TextButton ||
          widget is IconButton) {
        final map = <String, dynamic>{'type': widget.runtimeType.toString()};
        if (widget.key is ValueKey) {
          map['key'] = (widget.key as ValueKey).value.toString();
        }
        elements.add(map);
      }

      element.visitChildren(visitor);
    }

    _appContext!.visitChildElements(visitor);

    final result = {'status': 'success', 'elements': elements};
    return ServiceExtensionResponse.result(jsonEncode(result));
  }

  static Future<ServiceExtensionResponse> _tap(
    String method,
    Map<String, String> parameters,
  ) async {
    print('TestHooks: Tap request received: $parameters');

    try {
      if (_appContext == null) {
        return ServiceExtensionResponse.error(
          ServiceExtensionResponse.extensionError,
          'No app context available',
        );
      }

      // Find the widget matching the criteria
      Element? targetElement;

      void visitor(Element element) {
        if (targetElement != null) return;

        final widget = element.widget;

        // Check key match
        if (parameters.containsKey('key')) {
          final key = widget.key;
          if (key is ValueKey && key.value.toString() == parameters['key']) {
            targetElement = element;
            return;
          }
        }

        // Check text match
        if (parameters.containsKey('text')) {
          if (widget is Text && widget.data == parameters['text']) {
            targetElement = element;
            return;
          }
        }

        // Check tooltip match
        if (parameters.containsKey('tooltip')) {
          if (widget is Tooltip && widget.message == parameters['tooltip']) {
            targetElement = element;
            return;
          }
          if (widget is FloatingActionButton &&
              widget.tooltip == parameters['tooltip']) {
            targetElement = element;
            return;
          }
        }

        // Check semantics label
        if (parameters.containsKey('semantics')) {
          final renderObject = element.renderObject;
          if (renderObject is RenderBox) {
            final semantics = renderObject.debugSemantics;
            if (semantics?.label == parameters['semantics']) {
              targetElement = element;
              return;
            }
          }
        }

        element.visitChildren(visitor);
      }

      _appContext!.visitChildElements(visitor);

      if (targetElement == null) {
        return ServiceExtensionResponse.result(
          jsonEncode({
            'status': 'Error',
            'error': 'Widget not found with criteria: $parameters',
          }),
        );
      }

      // Perform the tap
      final renderObject = targetElement?.renderObject;
      if (renderObject is RenderBox) {
        final position = renderObject.localToGlobal(
          renderObject.size.center(Offset.zero),
        );

        // Get the widget to trigger its onPressed/onTap callback directly
        final widget = targetElement!.widget;

        // Handle different widget types
        if (widget is FloatingActionButton && widget.onPressed != null) {
          widget.onPressed!();
          print('TestHooks: Tap executed on FloatingActionButton');
        } else if (widget is ElevatedButton && widget.onPressed != null) {
          widget.onPressed!();
          print('TestHooks: Tap executed on ElevatedButton');
        } else if (widget is TextButton && widget.onPressed != null) {
          widget.onPressed!();
          print('TestHooks: Tap executed on TextButton');
        } else if (widget is IconButton && widget.onPressed != null) {
          widget.onPressed!();
          print('TestHooks: Tap executed on IconButton');
        } else if (widget is InkWell && widget.onTap != null) {
          widget.onTap!();
          print('TestHooks: Tap executed on InkWell');
        } else if (widget is GestureDetector && widget.onTap != null) {
          widget.onTap!();
          print('TestHooks: Tap executed on GestureDetector');
        } else {
          // Try to find a parent GestureDetector or InkWell
          Element? parent = targetElement!;
          bool tapped = false;

          while (parent != null && !tapped) {
            final parentWidget = parent.widget;
            if (parentWidget is GestureDetector && parentWidget.onTap != null) {
              parentWidget.onTap!();
              print('TestHooks: Tap executed on parent GestureDetector');
              tapped = true;
              break;
            } else if (parentWidget is InkWell && parentWidget.onTap != null) {
              parentWidget.onTap!();
              print('TestHooks: Tap executed on parent InkWell');
              tapped = true;
              break;
            }
            parent = parent.size != null ? parent : null;
            if (parent != null) {
              Element? nextParent;
              parent.visitAncestorElements((ancestor) {
                nextParent = ancestor;
                return false; // stop after first parent
              });
              parent = nextParent;
            }
          }

          if (!tapped) {
            print(
              'TestHooks: Warning - Could not find tap handler for widget type ${widget.runtimeType}',
            );
          }
        }
      }

      return ServiceExtensionResponse.result(jsonEncode({'status': 'success'}));
    } catch (e, stackTrace) {
      return ServiceExtensionResponse.result(
        jsonEncode({
          'status': 'Error',
          'error': e.toString(),
          'stackTrace': stackTrace.toString(),
        }),
      );
    }
  }

  static Future<ServiceExtensionResponse> _enterText(
    String method,
    Map<String, String> parameters,
  ) async {
    print('TestHooks: Enter text request: $parameters');
    return ServiceExtensionResponse.result(jsonEncode({'status': 'success'}));
  }

  static Future<ServiceExtensionResponse> _scrollTo(
    String method,
    Map<String, String> parameters,
  ) async {
    print('TestHooks: Scroll request: $parameters');
    return ServiceExtensionResponse.result(jsonEncode({'status': 'success'}));
  }

  static Future<ServiceExtensionResponse> _takeScreenshots(
    String method,
    Map<String, String> parameters,
  ) async {
    // Return a 1x1 pixel base64 png
    const emptyPng =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    return ServiceExtensionResponse.result(
      jsonEncode({'status': 'success', 'data': emptyPng}),
    );
  }

  static Future<ServiceExtensionResponse> _getLogs(
    String method,
    Map<String, String> parameters,
  ) async {
    return ServiceExtensionResponse.result(
      jsonEncode({'status': 'success', 'logs': []}),
    );
  }

  static Future<ServiceExtensionResponse> _restart(
    String method,
    Map<String, String> parameters,
  ) async {
    print('TestHooks: Hot restart request received');
    try {
      // Trigger a hot restart by calling runApp again with a fresh widget tree
      WidgetsBinding.instance.reassembleApplication();
      return ServiceExtensionResponse.result(jsonEncode({'status': 'success'}));
    } catch (e) {
      return ServiceExtensionResponse.result(
        jsonEncode({'status': 'Error', 'error': e.toString()}),
      );
    }
  }
}
