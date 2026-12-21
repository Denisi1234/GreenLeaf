import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:aza_pos/app.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/square_pos/auth/square_login_screen.dart';
import 'package:aza_pos/square_pos/auth/square_onboarding_wizard.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/simple/square_simple_sheet_screen.dart';
import 'support/memory_pos_database.dart';
import 'support/ui_test_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    sqfliteFfiInit();
    await configureUiTestFonts();
  });

  testWidgets(
      'Welcome switches language and opens sign-in',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final db = MemoryPosLocalDatabase();
    final store = PosLocalStore(database: db);
    await tester.runAsync(
      () => store.saveStaffRole(
        const StaffRoleData(
          id: 'role-owner',
          title: 'Owner',
          subtitle: 'Full store access',
          permissions: [
            'System Settings',
            'Manage Inventory',
            'Manage Staff',
            'View Reports',
            'Manage Payments',
          ],
          sortOrder: 0,
        ),
      ),
    );
    addTearDown(() async {
      store.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SquareWelcomeScreen), findsOneWidget);
    expect(find.text('Aza POS'), findsOneWidget);
    expect(find.text('Create store'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    Future<void> switchLanguage(String label) async {
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void onSaved() {
          if (!saved.isCompleted) saved.complete();
        }
        store.addListener(onSaved);
        try {
          await tester.tap(find.text(label));
          await saved.future.timeout(const Duration(seconds: 5));
        } finally {
          store.removeListener(onSaved);
        }
      });
      await tester.pumpAndSettle();
    }

    await switchLanguage('Kiswahili');
    expect(find.text('Ingia'), findsOneWidget);
    await switchLanguage('English');

    // Navigate to Sign In and back to Welcome
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareLoginScreen), findsOneWidget);

    await tester.tap(find.byIcon(SqIcons.back));
    await tester.pumpAndSettle();
    expect(find.byType(SquareWelcomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'completes single-screen store onboarding into SquareSimpleSheetScreen',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final db = MemoryPosLocalDatabase();
    final store = PosLocalStore(database: db);
    await tester.runAsync(
      () => store.saveStaffRole(
        const StaffRoleData(
          id: 'role-owner',
          title: 'Owner',
          subtitle: 'Full store access',
          permissions: [
            'System Settings',
            'Manage Inventory',
            'Manage Staff',
            'View Reports',
            'Manage Payments',
          ],
          sortOrder: 0,
        ),
      ),
    );
    addTearDown(() async {
      store.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Create store -> Single-screen store creation
    await tester.tap(find.text('Create store'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareOnboardingWizard), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('quick-store-name')),
      'GreenLeaf Shop',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-owner-name')),
      'Amina Owner',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-phone')),
      '0712345678',
    );
    await tester.enterText(
      find.byKey(const ValueKey('wizard-password')),
      'secret123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('wizard-confirm-password')),
      'secret123',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create store & start selling'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pumpAndSettle();

    // Lands directly in SquareSimpleSheetScreen with onboarding marked complete
    expect(find.byType(SquareSimpleSheetScreen), findsOneWidget);
    expect(store.hasCompletedOnboarding, isTrue);
    expect(store.profile.storeName, 'GreenLeaf Shop');
    expect(tester.takeException(), isNull);
  });
}
