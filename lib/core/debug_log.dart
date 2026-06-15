import 'package:flutter/foundation.dart';

/// Centralized debug logging for PDF Pro feature tracing.
/// Logs only run in debug mode (`kDebugMode`).
class DebugLog {
  DebugLog._();

  /// Set to false to silence logs even in debug builds.
  static bool enabled = kDebugMode;

  static void feature(
    String tag,
    String message, {
    Map<String, Object?>? data,
  }) {
    if (!enabled) return;
    final extra = data == null || data.isEmpty
        ? ''
        : ' | ${data.entries.map((e) => '${e.key}=${e.value}').join(', ')}';
    debugPrint('[PdfPro:$tag] $message$extra');
  }

  static void enter(String tag, String fn, {Map<String, Object?>? args}) =>
      feature(tag, '→ $fn', data: args);

  static void exit(String tag, String fn, {Map<String, Object?>? result}) =>
      feature(tag, '← $fn', data: result);

  static void warn(String tag, String message, {Map<String, Object?>? data}) =>
      feature(tag, '⚠ $message', data: data);

  static void error(
    String tag,
    String fn,
    Object error, [
    StackTrace? stackTrace,
  ]) {
    if (!enabled) return;
    debugPrint('[PdfPro:$tag] ✗ $fn failed: $error');
    if (stackTrace != null) {
      debugPrint(stackTrace.toString());
    }
  }

  static Future<T> trace<T>(
    String tag,
    String fn,
    Future<T> Function() body, {
    Map<String, Object?>? args,
  }) async {
    enter(tag, fn, args: args);
    try {
      final value = await body();
      exit(tag, fn, result: {'ok': true});
      return value;
    } catch (e, st) {
      error(tag, fn, e, st);
      rethrow;
    }
  }

  static T traceSync<T>(
    String tag,
    String fn,
    T Function() body, {
    Map<String, Object?>? args,
  }) {
    enter(tag, fn, args: args);
    try {
      final value = body();
      exit(tag, fn, result: {'ok': true});
      return value;
    } catch (e, st) {
      error(tag, fn, e, st);
      rethrow;
    }
  }
}
