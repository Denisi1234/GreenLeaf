import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/items/square_item_editor_screen.dart';
import 'package:aza_pos/ui/products/inventory_product_item.dart';
import 'support/ui_test_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => configureUiTestFonts());

  testWidgets('SquareItemEditorScreen renders without crashing',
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
          home: const SquareItemEditorScreen(nextCode: 'P001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create item'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Create item removes tax-exempt, quick portions, bulk pack and syncs bulk quantity to inventory stock',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);

    InventoryProductItem? savedItem;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    savedItem = await Navigator.of(context).push<InventoryProductItem>(
                      MaterialPageRoute<InventoryProductItem>(
                        builder: (_) => const SquareItemEditorScreen(nextCode: 'P001'),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Tax-exempt item'), findsNothing);
    expect(find.text('QUICK PORTIONS (OPTIONAL)'), findsNothing);
    expect(find.text('BULK PACK / CARTON (OPTIONAL)'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item name *'),
      'Cooking Oil',
    );
    await tester.tap(find.text('Measured'));
    await tester.pumpAndSettle();

    expect(find.text('QUICK PORTIONS (OPTIONAL)'), findsNothing);

    final scroll = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Unit'),
      200,
      scrollable: scroll,
    );
    await tester.tap(find.text('Unit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('L').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Price per L *'),
      -200,
      scrollable: scroll,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Price per L *'),
      '5000',
    );
    await tester.tap(find.text('Bought in bulk pack?'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Units inside'),
      '10',
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Stock on hand'),
      200,
      scrollable: scroll,
    );
    final stockField = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Stock on hand'),
    );
    expect(stockField.controller?.text, '10');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(savedItem, isNotNull);
    expect(savedItem!.name, 'Cooking Oil');
    expect(savedItem!.unit, 'L');
    expect(savedItem!.stockCount, 10.0);
    expect(tester.takeException(), isNull);
  });
}
