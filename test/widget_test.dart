import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:aza_pos/app.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/square_pos/auth/square_login_screen.dart';
import 'package:aza_pos/square_pos/auth/square_onboarding_wizard.dart';
import 'package:aza_pos/square_pos/auth/square_setup_guide_sheet.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/shell/square_app_shell.dart';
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
    expect(find.text('Create account'), findsOneWidget);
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
      'completes full 4-step Square Onboarding Wizard into SquareAppShell',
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

    // Tap Create account -> Step 1 of 4
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareOnboardingWizard), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(find.text('Create your account'), findsOneWidget);

    final step1Fields = find.byType(TextField);
    await tester.enterText(step1Fields.at(0), 'Amina Owner');
    await tester.enterText(step1Fields.at(1), '0712345678');
    await tester.enterText(step1Fields.at(2), 'secret123');
    await tester.enterText(step1Fields.at(3), 'secret123');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 2 of 4: Tell us about your business
    expect(find.text('Step 2 of 4'), findsOneWidget);
    expect(find.text('Tell us about your business'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'GreenLeaf Shop');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 3 of 4: Choose your POS mode
    expect(find.text('Step 3 of 4'), findsOneWidget);
    expect(find.text('Choose your POS mode'), findsOneWidget);
    await tester.tap(find.text('Quick Service'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pumpAndSettle();

    // Step 4 of 4: Set up your register
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(find.text('Set up your register'), findsOneWidget);
    await tester.tap(find.text('Start selling'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pumpAndSettle();

    // Lands in SquareAppShell with saved store name & onboarding marked done
    expect(find.byType(SquareAppShell), findsOneWidget);
    expect(store.hasCompletedOnboarding, isTrue);
    expect(store.profile.storeName, 'GreenLeaf Shop');
    expect(tester.takeException(), isNull);
  });

  testWidgets('SquareSetupGuideSheet renders all 4 milestones cleanly',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: const Scaffold(body: SquareSetupGuideSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Setup Guide'), findsOneWidget);
    expect(find.text('Set up business profile'), findsOneWidget);
    expect(find.text('Add your first item'), findsOneWidget);
    expect(find.text('Connect receipt printer'), findsOneWidget);
    expect(find.text('Take your first payment'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
