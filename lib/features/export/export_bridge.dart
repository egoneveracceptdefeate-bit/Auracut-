import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

enum ExportEventKind { progress, completed, failed, cancelled }

class ExportEvent {
  const ExportEvent(
    this.kind, {
    this.progress = 0,
    this.message = '',
    this.uri = '',
    this.name = '',
    this.canOpen = false,
    this.location = '',
  });

  final ExportEventKind kind;
  final double progress;
  final String message;
  final String uri;
  final String name;
  final bool canOpen;
  final String location;
}

/// Talks to the Kotlin Media3 exporter over a method channel.
class ExportBridge {
  ExportBridge._();

  static const _channel = MethodChannel('auracut/export');
  static final _events = StreamController<ExportEvent>.broadcast();
  static bool _ready = false;

  static Stream<ExportEvent> get events {
    _init();
    return _events.stream;
  }

  static void _init() {
    if (_ready) return;
    _ready = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'progress':
          _events.add(ExportEvent(ExportEventKind.progress,
              progress: (call.arguments as num).toDouble().clamp(0.0, 1.0)));
        case 'completed':
          final m = Map<String, dynamic>.from(call.arguments as Map);
          _events.add(ExportEvent(
            ExportEventKind.completed,
            uri: m['uri'] as String? ?? '',
            name: m['name'] as String? ?? '',
            canOpen: m['canOpen'] as bool? ?? false,
            location: m['location'] as String? ?? '',
          ));
        case 'failed':
          final msg = call.arguments as String? ?? 'Export failed';
          _events.add(msg == 'cancelled'
              ? const ExportEvent(ExportEventKind.cancelled)
              : ExportEvent(ExportEventKind.failed, message: msg));
      }
    });
  }

  /// Frame rate of a video file (30 when it cannot be read).
  static Future<double> probeFps(String path) async {
    try {
      final v = await _channel.invokeMethod<num>('probe', {'path': path});
      return v?.toDouble() ?? 30;
    } on PlatformException {
      return 30;
    } on MissingPluginException {
      return 30;
    }
  }

  static Future<void> start(Map<String, dynamic> job) {
    _init();
    return _channel.invokeMethod<void>('export', jsonEncode(job));
  }

  /// Copies the audio track of [src] to [dest] (.m4a). Returns an error
  /// message, or null on success.
  static Future<String?> extractAudio(String src, String dest) async {
    try {
      return await _channel
          .invokeMethod<String>('extractAudio', {'src': src, 'dest': dest});
    } on PlatformException catch (e) {
      return e.message ?? 'Could not extract audio.';
    }
  }

  static Future<void> cancel() => _channel.invokeMethod<void>('cancel');

  static Future<bool> open(String uri) async =>
      await _channel.invokeMethod<bool>('open', uri) ?? false;

  static Future<void> keepScreenOn(bool on) async {
    try {
      await _channel.invokeMethod<void>('keepScreenOn', on);
    } on MissingPluginException {
      // Not running on Android (tests).
    }
  }
}
