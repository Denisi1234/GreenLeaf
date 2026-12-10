import 'dart:io';

import 'package:aza_pos/service/app_crash_reporter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Crash resilience', () {
    tearDown(AppCrashReporter.resetForTests);

    testWidgets('fallback widget renders a safe recovery screen',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppCrashReporter.buildFallbackWidget(
            FlutterErrorDetails(exception: StateError('boom')),
          ),
        ),
      );

      expect(find.text('Unable to display this section'), findsOneWidget);
      expect(find.textContaining('diagnostic log'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('records errors even when the log directory is unavailable', () async {
      AppCrashReporter.resetForTests();
      final missing = Directory(
        '${Directory.systemTemp.path}/azapos_missing_'
        '${DateTime.now().microsecondsSinceEpoch}/nested',
      );
      AppCrashReporter.directoryOverrideForTests = () async => missing;

      await expectLater(
        AppCrashReporter.record(
          StateError('disk offline'),
          StackTrace.current,
          context: 'ResilienceTest',
        ),
        completes,
      );

      expect(AppCrashReporter.recentEntries.join(), contains('disk offline'));
      expect(
        await AppCrashReporter.readLog(),
        contains('disk offline'),
      );
    });

    test('many rapid failures never throw and stay bounded in memory',
        () async {
      AppCrashReporter.resetForTests();
      final dir = Directory.systemTemp.createTempSync('azapos_crash_burst_');
      addTearDown(() {
        try {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        } catch (_) {
          // Ignore transient Windows file-handle locks during temp cleanup.
        }
      });
      AppCrashReporter.directoryOverrideForTests = () async => dir;

      for (var i = 0; i < 200; i++) {
        await AppCrashReporter.record(
          StateError('failure $i'),
          StackTrace.empty,
          context: 'Burst',
        );
      }

      expect(AppCrashReporter.recentEntries.length, lessThanOrEqualTo(30));
      final log = await AppCrashReporter.readLog();
      expect(log.length, lessThanOrEqualTo(AppCrashReporter.maxLogBytes));
    }, timeout: const Timeout(Duration(seconds: 90)));
  });
}
