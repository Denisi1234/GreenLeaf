import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Captures uncaught Flutter framework and platform dispatcher errors into a
/// bounded rotating log file inside the app documents directory and renders a
/// safe monochrome fallback widget instead of a raw red error screen in
/// release builds.
class AppCrashReporter {
  AppCrashReporter._();

  static const String logFileName = 'azapos_crash_log.txt';
  static const int maxLogBytes = 64 * 1024;
  static const int _maxMemoryEntries = 30;

  static bool _installed = false;
  static final List<String> _recentEntries = <String>[];
  static Future<Directory> Function()? directoryOverrideForTests;
  static Future<void> _pendingWrite = Future<void>.value();

  static List<String> get recentEntries => List<String>.unmodifiable(_recentEntries);

  /// Registers global framework and platform error hooks once.
  static void install() {
    if (_installed) return;
    _installed = true;

    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      try {
        record(
          details.exception,
          details.stack ?? StackTrace.current,
          context: details.context?.toDescription() ?? 'FlutterError',
        );
      } catch (_) {
        // A failure inside the reporter must never mask the original error.
      }
      if (kDebugMode) {
        try {
          previousFlutterError?.call(details);
        } catch (_) {}
      }
    };

    final previousPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      try {
        record(error, stack, context: 'PlatformDispatcher');
      } catch (_) {}
      if (previousPlatformError != null) {
        try {
          return previousPlatformError(error, stack);
        } catch (_) {
          return true;
        }
      }
      // Prevent uncaught background async errors from terminating an active POS
      // till in release builds after logging them.
      return !kDebugMode;
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      if (kDebugMode) {
        return ErrorWidget(details.exception);
      }
      return buildFallbackWidget(details);
    };
  }

  /// Records an error synchronously into memory and schedules an async append
  /// to the rotating log file.
  static Future<void> record(
    Object error,
    StackTrace? stack, {
    String context = 'Runtime',
  }) {
    final stamp = DateTime.now().toUtc().toIso8601String();
    final stackLines = (stack ?? StackTrace.current)
        .toString()
        .trim()
        .split('\n')
        .take(12)
        .join('\n');
    final entry = '[$stamp] [$context] $error\n$stackLines\n---\n';

    _recentEntries.add(entry);
    if (_recentEntries.length > _maxMemoryEntries) {
      _recentEntries.removeAt(0);
    }

    // Recover from a previously failed write and never propagate disk errors.
    final previous = _pendingWrite.catchError((_) {});
    _pendingWrite = previous
        .then((_) => _appendToFile(entry))
        .catchError((_) {});
    return _pendingWrite;
  }

  static Future<void> _appendToFile(String entry) async {
    try {
      final dir = await (directoryOverrideForTests?.call() ??
          getApplicationDocumentsDirectory());
      final file = File('${dir.path}/$logFileName');
      // Append instead of read-modify-write so a burst of errors stays cheap
      // even when storage is slow or the log is near its size cap.
      await file.writeAsString(entry, mode: FileMode.append, flush: true);
      if (await file.length() > maxLogBytes) {
        await _trimLog(file);
      }
    } catch (_) {
      // Headless tests or locked storage paths never crash the error reporter.
    }
  }

  static Future<void> _trimLog(File file) async {
    try {
      final content = await file.readAsString();
      final start = content.length - maxLogBytes;
      // Trim from the first entry boundary after the cut point so the file
      // never begins halfway through a stack trace.
      final cut = content.indexOf('---\n', start);
      final trimmed =
          cut >= 0 ? content.substring(cut + 4) : content.substring(start);
      await file.writeAsString(trimmed, flush: true);
    } catch (_) {
      // A failed trim must not break error recording.
    }
  }

  /// Returns persisted diagnostics text (or recent in-memory entries).
  static Future<String> readLog() async {
    await _pendingWrite;
    try {
      final dir = await (directoryOverrideForTests?.call() ??
          getApplicationDocumentsDirectory());
      final file = File('${dir.path}/$logFileName');
      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) return content;
      }
    } catch (_) {
      // Fallback to in-memory buffer.
    }
    return _recentEntries.join();
  }

  /// Clears both persisted and in-memory diagnostic logs.
  static Future<void> clearLog() async {
    _recentEntries.clear();
    await _pendingWrite;
    try {
      final dir = await (directoryOverrideForTests?.call() ??
          getApplicationDocumentsDirectory());
      final file = File('${dir.path}/$logFileName');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static void resetForTests() {
    _installed = false;
    _recentEntries.clear();
    directoryOverrideForTests = null;
    _pendingWrite = Future<void>.value();
  }

  /// Clean monochrome widget shown instead of a raw red error screen when a
  /// subtree fails in release mode.
  static Widget buildFallbackWidget(FlutterErrorDetails details) {
    return Material(
      color: Colors.white,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFB42318),
                  size: 36,
                ),
                SizedBox(height: 10),
                Text(
                  'Unable to display this section',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF111111),
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Please navigate back or reopen this screen. Details were saved to the diagnostic log.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF6E6E6E),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
