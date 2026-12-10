import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aza_pos/service/accounting_model.dart';
import 'package:aza_pos/service/app_crash_reporter.dart';
import 'package:aza_pos/service/debit_entry_model.dart';
import 'package:aza_pos/service/expense_model.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/service/register_shift_model.dart';
import 'package:aza_pos/service/staff_credentials.dart';
import 'package:aza_pos/service/supplier_model.dart';
import 'package:aza_pos/service/tax_settings.dart';
import 'package:aza_pos/ui/models/customer_data.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/products/inventory_product_item.dart';

import 'support/memory_pos_database.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late MemoryPosLocalDatabase database;
  late PosLocalStore store;

  setUp(() {
    database = MemoryPosLocalDatabase();
    store = PosLocalStore(database: database);
  });

  tearDown(() async {
    store.dispose();
    await database.close();
  });

  Future<InventoryProductItem> addProduct({
    String code = 'P001',
    String name = 'Mineral Water',
    double purchasePrice = 10,
    double sellingPrice = 20,
    double stockCount = 10,
  }) async {
    final product = InventoryProductItem(
      code: code,
      name: name,
      category: 'Drinks',
      purchasePrice: purchasePrice,
      sellingPrice: sellingPrice,
      stockCount: stockCount,
      stockState: InventoryStockState.inStock,
      artType: ProductArtType.aquafina,
    );
    return store.addProduct(product);
  }

  group('PosRegisterStore', () {
    test('starts one shift at a time and blocks a second open shift', () async {
      final shift = await store.startShift(
        register: 'Till 1',
        openedBy: 'Owner',
        openingFloat: 100,
      );

      expect(shift, isNotNull);
      expect(shift!.id, isNotNull);
      expect(shift.openingFloat, 100);
      expect(store.openShift?.id, shift.id);
      expect(store.registerShifts, hasLength(1));

      final second = await store.startShift(
        register: 'Till 2',
        openedBy: 'Owner',
        openingFloat: 50,
      );

      expect(second, isNull);
      expect(store.registerShifts, hasLength(1));
    });

    test('records drawer movements only while a shift is open', () async {
      await store.addCashMovement(
        type: CashMovementType.cashIn,
        amount: 100,
        recordedBy: 'Owner',
      );
      expect(store.cashMovements, isEmpty);

      await store.startShift(
        register: 'Till 1',
        openedBy: 'Owner',
        openingFloat: 50,
      );
      await store.addCashMovement(
        type: CashMovementType.cashIn,
        amount: 100,
        reason: 'Float top-up',
        recordedBy: 'Owner',
      );
      await store.addCashMovement(
        type: CashMovementType.payout,
        amount: 30,
        reason: 'Delivery',
        recordedBy: 'Owner',
      );
      await store.addCashMovement(
        type: CashMovementType.cashIn,
        amount: 0,
        recordedBy: 'Owner',
      );

      expect(store.cashMovements, hasLength(2));
      expect(store.openShift!.movements, hasLength(2));
    });

    test('cash-up reconciles float, sales and movements', () async {
      await addProduct(sellingPrice: 20);
      final shift = await store.startShift(
        register: 'Till 1',
        openedBy: 'Owner',
        openingFloat: 100,
      );
      await store.completeCashSale(
        items: [
          OrderLineItem(product: store.products.single, quantity: 2),
        ],
        cashTendered: 40,
        cashierName: 'Cashier',
        registerName: 'Till 1',
      );
      await store.addCashMovement(
        type: CashMovementType.cashIn,
        amount: 10,
        recordedBy: 'Owner',
      );

      final open = store.registerShifts.single;
      final beforeClose = store.cashUpFor(open);
      expect(beforeClose.cashSales, 40);
      expect(beforeClose.cashIn, 10);
      expect(beforeClose.expected, 150);
      expect(beforeClose.counted, 0);

      await store.closeShift(
        shift!.id!,
        countedCash: 150,
        closedBy: 'Owner',
      );

      final closed = store.registerShifts.single;
      expect(store.openShift, isNull);
      expect(closed.isOpen, isFalse);
      final summary = store.cashUpFor(closed);
      expect(summary.counted, 150);
      expect(summary.variance, 0);
      expect(summary.isBalanced, isTrue);
    });

    test('cash sales window excludes credit and outside orders', () async {
      await addProduct(sellingPrice: 25);
      final from = DateTime.now().subtract(const Duration(minutes: 1));
      await store.completeCashSale(
        items: [
          OrderLineItem(product: store.products.single, quantity: 2),
        ],
        cashTendered: 50,
        cashierName: 'Cashier',
        registerName: 'Till 1',
        paymentMethod: 'Cash',
      );
      await store.completeCashSale(
        items: [
          OrderLineItem(product: store.products.single, quantity: 2),
        ],
        cashTendered: 0,
        cashierName: 'Cashier',
        registerName: 'Till 1',
        paymentMethod: 'Card',
      );

      final to = DateTime.now().add(const Duration(minutes: 1));
      expect(store.cashSalesBetween(from, to), 50);
      expect(
        store.cashSalesBetween(
          from.subtract(const Duration(hours: 2)),
          from.subtract(const Duration(hours: 1)),
        ),
        0,
      );
    });

    test('closes, reopens and deletes shifts', () async {
      final shift = await store.startShift(
        register: 'Till 1',
        openedBy: 'Owner',
        openingFloat: 20,
      );
      await store.closeShift(
        shift!.id!,
        countedCash: 25,
        closedBy: 'Owner',
        notes: 'Short by 5',
      );
      expect(store.registerShifts.single.notes, 'Short by 5');
      expect(store.registerShifts.single.countedCash, 25);

      await store.reopenShift(shift.id!);
      expect(store.registerShifts.single.isOpen, isTrue);
      expect(store.registerShifts.single.countedCash, 0);
    });
  });

  group('PosCustomerStore', () {
    CustomerData customer({
      String id = 'C1',
      String name = 'Amina',
      double debitBalance = 100,
      String phone = '0700000000',
    }) {
      return CustomerData(
        id: id,
        name: name,
        phone: phone,
        debitBalance: debitBalance,
        createdAt: DateTime(2026, 1, 1),
        tags: const ['wholesale'],
      );
    }

    test('records a payment capped at the outstanding balance', () async {
      await store.addCustomer(customer());

      final updated = await store.recordDebtPayment(
        customerId: 'C1',
        amount: 150,
        note: 'Cleared',
        recordedBy: 'Owner',
      );

      expect(updated, isNotNull);
      expect(updated!.debitBalance, 0);
      expect(store.outstandingDebit, 0);
      expect(store.debtorCount, 0);
      expect(store.debitEntries, hasLength(1));
      expect(store.debitEntries.single.amount, 100);
      expect(store.debitEntries.single.isPayment, isTrue);
      expect(store.debitEntries.single.recordedBy, 'Owner');
      expect(
        store.debitCollectedSince(DateTime.now().subtract(
          const Duration(minutes: 1),
        )),
        100,
      );
    });

    test('rejects invalid payments', () async {
      await store.addCustomer(customer());

      expect(
        await store.recordDebtPayment(customerId: 'missing', amount: 10),
        isNull,
      );
      expect(
        await store.recordDebtPayment(customerId: 'C1', amount: 0),
        isNull,
      );
      expect(
        await store.recordDebtPayment(customerId: 'C1', amount: -5),
        isNull,
      );

      await store
          .addCustomer(customer(id: 'C2', name: 'Paid up', debitBalance: 0));
      expect(
        await store.recordDebtPayment(customerId: 'C2', amount: 10),
        isNull,
      );
    });

    test('partial payment keeps the remaining balance', () async {
      await store.addCustomer(customer());

      final updated = await store.recordDebtPayment(
        customerId: 'C1',
        amount: 40,
      );

      expect(updated!.debitBalance, 60);
      expect(store.outstandingDebit, 60);
      expect(store.debtorCount, 1);
      expect(store.debitEntries.single.amount, 40);
      expect(store.debitEntriesFor('C1'), hasLength(1));
    });

    test('deleting a payment re-applies its amount to the balance', () async {
      await store.addCustomer(customer());
      await store.recordDebtPayment(customerId: 'C1', amount: 40);
      final entryId = store.debitEntries.single.id;

      await store.deleteDebitEntry(entryId);

      expect(store.debitEntries, isEmpty);
      expect(store.customerById('C1')!.debitBalance, 100);
    });

    test('clearing all debits resets entries and balances', () async {
      await store.addCustomer(customer());
      await store
          .addCustomer(customer(id: 'C2', name: 'Juma', debitBalance: 20));
      await store.recordDebtPayment(customerId: 'C1', amount: 10);

      await store.clearAllDebits();

      expect(store.debitEntries, isEmpty);
      expect(store.outstandingDebit, 0);
      expect(store.customers.every((item) => item.debitBalance == 0), isTrue);
    });

    test('deleting a customer removes their ledger entries', () async {
      await store.addCustomer(customer());
      await store.recordDebtPayment(customerId: 'C1', amount: 10);
      expect(store.debitEntries, isNotEmpty);

      await store.deleteCustomer('C1');

      expect(store.customers, isEmpty);
      expect(store.debitEntries, isEmpty);
    });

    test('lookup helpers and updateCustomer work', () async {
      await store.addCustomer(customer());
      expect(store.customerByName('Amina')?.id, 'C1');

      await store.updateCustomer(
        store.customerById('C1')!.copyWith(name: 'Amina Trading'),
      );

      expect(store.customerById('C1')!.name, 'Amina Trading');
      expect(store.customerByName('Amina'), isNull);
      expect(store.ordersForCustomer('Amina Trading'), isEmpty);
    });

    test('credit sales create a debtor and a charge entry', () async {
      await addProduct(sellingPrice: 50);

      final order = await store.completeCashSale(
        items: [
          OrderLineItem(product: store.products.single, quantity: 2),
        ],
        cashTendered: 0,
        cashierName: 'Cashier',
        registerName: 'Till 1',
        customerName: 'New Customer',
        paymentMethod: 'Credit',
      );

      expect(order.total, 100);
      expect(store.customers.single.name, 'New Customer');
      expect(store.customers.single.debitBalance, 100);
      expect(store.debitEntries.single.isPayment, isFalse);
      expect(store.debitEntries.single.amount, 100);
      expect(store.debitEntries.single.orderId, order.id);
    });
  });

  group('PosExpenseStore', () {
    test('adds, updates and deletes expenses', () async {
      await store.addExpense(Expense(
        title: 'Electricity',
        amount: 120,
        category: 'Utilities',
        paymentMethod: 'Cash',
        date: DateTime(2026, 1, 1),
      ));

      expect(store.expenses, hasLength(1));
      final saved = store.expenses.single;
      expect(saved.id, isNotNull);

      await store.updateExpense(saved.copyWith(title: 'Electricity bill'));
      expect(store.expenses.single.title, 'Electricity bill');

      await store.deleteExpense(saved.id!);
      expect(store.expenses, isEmpty);
    });

    test('ignores updates to an unsaved expense', () async {
      await store.updateExpense(Expense(
        title: 'Draft',
        amount: 1,
        category: 'Other',
        paymentMethod: 'Cash',
        date: DateTime(2026, 1, 1),
      ));

      expect(store.expenses, isEmpty);
    });
  });

  group('PosSupplierStore', () {
    test('saves and updates suppliers', () async {
      final created = await store.saveSupplier(
        Supplier(name: 'Acme', openingBalance: 100),
      );

      expect(created.id, isNotNull);
      expect(store.suppliers.single.name, 'Acme');
      expect(store.supplierById(created.id!)!.openingBalance, 100);

      await store.saveSupplier(
        Supplier(id: created.id, name: 'Acme Ltd', openingBalance: 150),
      );

      expect(store.suppliers.single.name, 'Acme Ltd');
      expect(store.supplierById(created.id!)!.openingBalance, 150);
      expect(store.supplierById(999), isNull);
    });

    test('receiving updates stock with weighted average cost', () async {
      final supplier = await store.saveSupplier(
        Supplier(name: 'Acme', openingBalance: 100),
      );
      await addProduct(purchasePrice: 10, stockCount: 10, sellingPrice: 15);

      final receiving = await store.saveReceiving(Receiving(
        supplierId: supplier.id,
        supplierName: 'Acme',
        date: DateTime(2026, 1, 2),
        invoiceNo: 'INV-1',
        total: 200,
        lines: const [
          ReceivingLine(
            productName: 'Mineral Water',
            quantity: 10,
            unitCost: 20,
            sellingPrice: 25,
          ),
        ],
      ));

      expect(receiving.id, isNotNull);
      expect(store.receivings, hasLength(1));
      expect(store.receivings.single.lines, hasLength(1));
      final item = store.inventory.single;
      expect(item.stockCount, 20);
      expect(item.purchasePrice, 15);
      expect(item.sellingPrice, 25);
      expect(store.supplierBalance(supplier.id!), 300);
    });

    test('receiving auto-creates unknown products', () async {
      await addProduct();

      await store.saveReceiving(Receiving(
        supplierName: 'Acme',
        date: DateTime(2026, 1, 2),
        total: 20,
        lines: const [
          ReceivingLine(productName: 'Milk', quantity: 5, unitCost: 4),
        ],
      ));

      final created = store.inventory.firstWhere((item) => item.name == 'Milk');
      expect(created.code, 'P002');
      expect(created.stockCount, 5);
      expect(created.purchasePrice, 4);
      expect(created.sellingPrice, 5);
    });

    test('deletes suppliers and receivings', () async {
      final supplier = await store.saveSupplier(Supplier(name: 'Acme'));
      final receiving = await store.saveReceiving(Receiving(
        supplierId: supplier.id,
        supplierName: 'Acme',
        date: DateTime(2026, 1, 2),
        total: 10,
      ));

      await store.deleteReceiving(receiving.id!);
      expect(store.receivings, isEmpty);

      await store.deleteSupplier(supplier.id!);
      expect(store.suppliers, isEmpty);
    });
  });

  group('PosAccountingStore', () {
    test('seeds the default chart of accounts', () async {
      await store.deleteAccount(999);

      expect(store.accounts, hasLength(Account.defaults().length));
      final codes = store.accounts.map((item) => item.code).toList();
      expect(codes, orderedEquals(List<String>.from(codes)..sort()));
      expect(codes, containsAll(['1000', '4000', '5000']));
    });

    test('creates, updates and deletes accounts', () async {
      final created = await store.saveAccount(const Account(
        code: '9999',
        name: 'Petty cash',
        type: AccountType.asset,
        openingBalance: 250,
      ));

      expect(created.id, isNotNull);
      expect(store.accounts.single.code, '9999');
      expect(
        store
            .ledgerPostings()
            .singleWhere((p) => p.accountCode == '9999')
            .debit,
        250,
      );

      await store.saveAccount(Account(
        id: created.id,
        code: '9999',
        name: 'Petty cash box',
        type: AccountType.asset,
        openingBalance: 250,
      ));
      expect(store.accounts.single.name, 'Petty cash box');

      await store.deleteAccount(created.id!);
      expect(store.accounts.map((item) => item.code), isNot(contains('9999')));
      expect(store.accounts, hasLength(Account.defaults().length));
    });

    test('saves journal entries with their lines', () async {
      await store.deleteAccount(999);
      final cash = store.accounts.firstWhere((item) => item.code == '1000');
      final sales = store.accounts.firstWhere((item) => item.code == '4000');

      await store.saveJournalEntry(JournalEntry(
        date: DateTime(2026, 1, 1),
        memo: 'Cash sale',
        createdBy: 'Owner',
        lines: [
          JournalLine(accountId: cash.id, debit: 100),
          JournalLine(accountId: sales.id, credit: 100),
        ],
      ));

      expect(store.journalEntries, hasLength(1));
      expect(store.journalEntries.single.lines, hasLength(2));
      expect(store.journalEntries.single.isBalanced, isTrue);

      final trial = store.trialBalance();
      expect(
        trial.singleWhere((row) => row.code == '1000').debit,
        100,
      );
      expect(
        trial.singleWhere((row) => row.code == '4000').credit,
        100,
      );

      await store.deleteJournalEntry(store.journalEntries.single.id!);
      expect(store.journalEntries, isEmpty);
    });

    test('saves and deletes fixed assets', () async {
      await store.saveFixedAsset(FixedAsset(
        name: 'Laptop',
        category: 'Equipment',
        purchaseDate: DateTime.now(),
        cost: 1200,
      ));

      expect(store.fixedAssets, hasLength(1));
      expect(
        store
            .ledgerPostings()
            .singleWhere((p) => p.accountCode == '1500')
            .debit,
        1200,
      );

      await store.deleteFixedAsset(store.fixedAssets.single.id!);
      expect(store.fixedAssets, isEmpty);
    });

    test('matches bank statement lines to non-cash sales', () async {
      await addProduct(sellingPrice: 50);
      await store.completeCashSale(
        items: [
          OrderLineItem(product: store.products.single, quantity: 2),
        ],
        cashTendered: 0,
        cashierName: 'Cashier',
        registerName: 'Till 1',
        paymentMethod: 'Card',
      );
      await store.addBankTransaction(BankTransaction(
        date: DateTime.now(),
        description: 'Card settlement',
        amount: 100,
      ));
      await store.addBankTransaction(BankTransaction(
        date: DateTime.now(),
        description: 'Unrelated',
        amount: 999,
      ));

      final matched = await store.autoMatchBankTransactions();

      expect(matched, 1);
      expect(
        store.bankTransactions.where((entry) => entry.matched),
        hasLength(1),
      );
      expect(
        store.bankTransactions.firstWhere((entry) => entry.matched).amount,
        100,
      );

      final entry = store.bankTransactions
          .firstWhere((item) => item.description == 'Unrelated');
      await store.setBankTransactionMatched(entry.id!, true);
      expect(
        store.bankTransactions
            .firstWhere((item) => item.id == entry.id)
            .matched,
        isTrue,
      );

      await store.deleteBankTransaction(entry.id!);
      expect(store.bankTransactions, hasLength(1));
    });

    test('cash on hand reflects cash sales', () async {
      await addProduct(sellingPrice: 20);
      await store.completeCashSale(
        items: [
          OrderLineItem(product: store.products.single, quantity: 2),
        ],
        cashTendered: 40,
        cashierName: 'Cashier',
        registerName: 'Till 1',
      );

      expect(store.cashOnHand(), 40);
      expect(
        store
            .ledgerPostings()
            .where((p) => p.accountCode == '1000')
            .single
            .debit,
        40,
      );
    });
  });

  group('PosStaffStore', () {
    test('saves roles in sort order and updates permissions', () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'Front desk',
        permissions: ['View Sales'],
        sortOrder: 0,
      ));
      await store.saveStaffRole(const StaffRoleData(
        id: 'manager',
        title: 'Manager',
        subtitle: 'Operations',
        permissions: ['View Reports'],
        sortOrder: 0,
      ));

      expect(store.staffRoles.map((role) => role.id), ['cashier', 'manager']);
      expect(store.staffRoles.first.sortOrder, 0);
      expect(store.staffRoles.last.sortOrder, 1);

      await store
          .updateStaffRolePermissions('cashier', ['View Sales', 'Discounts']);
      expect(store.staffRoleById('cashier')!.permissions,
          ['View Sales', 'Discounts']);
      expect(store.staffRoleByTitle('Manager')?.id, 'manager');
      expect(store.staffRoleById('missing'), isNull);
    });

    test('staff member passwords are salted and verifiable', () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'Front desk',
        permissions: [],
        sortOrder: 0,
      ));

      final member = await store.addStaffMember(
        name: 'Jane Cashier',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane',
        password: 'secret123',
        employeeNumber: 'EMP-1',
      );

      expect(member.passwordHash, isNotEmpty);
      expect(member.passwordSalt, isNotEmpty);
      expect(member.passwordHash, isNot('secret123'));
      expect(store.staffUsernameExists('JANE'), isTrue);
      expect(
          store.staffUsernameExists('JANE', excludingId: member.id), isFalse);
      expect(store.staffEmployeeNumberExists('emp-1'), isTrue);
      expect(store.staffMembersForRole('cashier').single.id, member.id);

      expect(await store.login('jane', 'secret123'), isTrue);
      expect(store.isLoggedIn, isTrue);
      expect(store.currentUser?.id, member.id);

      expect(await store.login('jane', 'wrong'), isFalse);
      expect(store.lastAuthError, 'invalid_password');

      expect(await store.login('unknown', 'secret123'), isFalse);
      expect(store.lastAuthError, 'user_not_found');

      expect(await store.login('', ''), isFalse);
      expect(store.lastAuthError, 'missing_credentials');
    });

    test('a staff member can sign in again after logout', () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'Front desk',
        permissions: [],
        sortOrder: 0,
      ));
      await store.addStaffMember(
        name: 'Jane Cashier',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane.cashier',
        password: 'secret123',
      );

      expect(await store.login('jane.cashier', 'secret123'), isTrue);
      await store.logout();

      expect(store.isLoggedIn, isFalse);
      expect(await store.login('jane.cashier', 'secret123'), isTrue);
    });

    test(
        'employee username containing digits does not collide with owner phone suffix and supports @username',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'Full access',
        permissions: ['Manage Staff', 'System Settings'],
        sortOrder: 0,
      ));
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'POS only',
        permissions: ['View Sales'],
        sortOrder: 1,
      ));
      await store.addStaffMember(
        name: 'Owner One',
        phone: '0712345671',
        roleId: 'owner',
        username: 'ownerone',
        password: 'ownerpass1',
      );
      final employee = await store.addStaffMember(
        name: 'Asha Cashier',
        phone: '',
        roleId: 'cashier',
        username: '@cashier1',
        password: 'employeepass1',
      );
      expect(employee.username, 'cashier1');

      expect(await store.login('cashier1', 'employeepass1'), isTrue);
      expect(store.currentUser?.id, employee.id);
      expect(store.hasPermission('System Settings'), isFalse);

      await store.logout();
      expect(await store.login('@CASHIER1', 'employeepass1'), isTrue);
      expect(store.currentUser?.id, employee.id);

      // Simulate server pull replacing staff rows with empty server password hashes;
      // cached local PBKDF2 hash must be preserved by username fallback.
      await database.replaceStaffMembers([
        {
          'id': 'server-99',
          'store_id': store.activeStoreId,
          'name': 'Asha Cashier',
          'email': '',
          'phone': '',
          'role_id': 'cashier',
          'created_at': employee.createdAt,
          'username': 'cashier1',
          'password_hash': '',
          'password_salt': '',
          'status': 'active',
        },
      ], store.activeStoreId);
      await store.logout();
      await store.reloadFromLocal();
      expect(await store.login('cashier1', 'employeepass1'), isTrue);
      expect(store.currentUser?.id, 'server-99');
    });

    test('inactive staff cannot sign in', () async {
      final member = await store.addStaffMember(
        name: 'Jane',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane',
        password: 'secret123',
      );
      await store.setStaffStatus(member.id, StaffStatus.inactive);

      expect(await store.login('jane', 'secret123'), isFalse);
      expect(store.lastAuthError, 'account_inactive');
    });

    test('changes the current user password', () async {
      await store.addStaffMember(
        name: 'Jane',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane',
        password: 'secret123',
      );
      await store.login('jane', 'secret123');

      expect(
        await store.changeCurrentUserPassword(
          currentPassword: 'wrong',
          newPassword: 'newsecret',
        ),
        isFalse,
      );
      expect(store.lastAuthError, 'current_password_incorrect');

      expect(
        await store.changeCurrentUserPassword(
          currentPassword: 'secret123',
          newPassword: 'newsecret',
        ),
        isTrue,
      );

      expect(await store.login('jane', 'secret123'), isFalse);
      expect(await store.login('jane', 'newsecret'), isTrue);
    });

    test('rejects short new passwords', () async {
      await store.addStaffMember(
        name: 'Jane',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane',
        password: 'secret123',
      );
      await store.login('jane', 'secret123');

      expect(
        await store.changeCurrentUserPassword(
          currentPassword: 'secret123',
          newPassword: '123',
        ),
        isFalse,
      );
      expect(store.lastAuthError, 'password_too_short');
    });

    test('resets a password by phone number', () async {
      await store.addStaffMember(
        name: 'Jane',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane',
        password: 'secret123',
      );

      expect(
        await store.resetPassword(
            phone: '0700000000', newPassword: 'newsecret'),
        isFalse,
      );
      expect(store.lastAuthError, 'user_not_found');

      expect(
        await store.resetPassword(
            phone: '0712345678', newPassword: 'newsecret'),
        isTrue,
      );
      expect(await store.login('jane', 'newsecret'), isTrue);
    });

    test('deleting a role is blocked while staff use it', () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'Front desk',
        permissions: [],
        sortOrder: 0,
      ));
      final member = await store.addStaffMember(
        name: 'Jane',
        email: 'jane@example.test',
        phone: '0712345678',
        roleId: 'cashier',
        username: 'jane',
        password: 'secret123',
      );

      await store.deleteStaffRole('cashier');
      expect(store.staffRoles, hasLength(1));

      await store.deleteStaffMember(member.id);
      expect(store.staffMembers, isEmpty);

      await store.deleteStaffRole('cashier');
      expect(store.staffRoles, isEmpty);
    });

    test('register creates an owner account and signs in', () async {
      expect(
        await store.register(
          name: 'Owner',
          phone: '0712345678',
          password: '123',
        ),
        isFalse,
      );
      expect(store.lastAuthError, 'invalid_password');

      expect(
        await store.register(
          name: 'Owner',
          phone: '0712345678',
          password: 'secret123',
        ),
        isTrue,
      );
      expect(store.isLoggedIn, isTrue);
      expect(store.currentUser?.name, 'Owner');

      expect(
        await store.register(
          name: 'Duplicate',
          phone: '0712345678',
          password: 'secret123',
        ),
        isFalse,
      );
      expect(store.lastAuthError, 'phone_taken');
    });
  });

  group('Checkout, tax, cart stock and security guards', () {
    test('addToCart and addToCartQuantity block out-of-stock inventory items',
        () async {
      await addProduct(code: 'P000', name: 'Empty Stock', stockCount: 0);
      final product = store.products.single;

      expect(store.addToCart(product), isFalse);
      expect(store.addToCartQuantity(product, 2), isFalse);
      expect(store.cartItems, isEmpty);
    });

    test('completeCashSale validates discounts and applies TaxSettings',
        () async {
      await addProduct(
        code: 'P100',
        name: 'Soap',
        sellingPrice: 1000,
        stockCount: 10,
      );
      final product = store.products.single;

      await expectLater(
        () => store.completeCashSale(
          items: [OrderLineItem(product: product, quantity: 1)],
          cashTendered: 1000,
          cashierName: 'Cashier',
          registerName: 'POS-01',
          discountAmount: -50,
        ),
        throwsStateError,
      );

      final clampedOrder = await store.completeCashSale(
        items: [OrderLineItem(product: product, quantity: 1)],
        cashTendered: 0,
        cashierName: 'Cashier',
        registerName: 'POS-01',
        discountAmount: 5000,
        discountLabel: 'Full comp',
      );
      expect(clampedOrder.total, 0);
      expect(clampedOrder.discountAmount, 1000);

      await store.updateTaxSettings(
        const TaxSettings(
          enabled: true,
          ratePercent: 18,
          pricesIncludeTax: false,
        ),
      );
      final exclusiveOrder = await store.completeCashSale(
        items: [OrderLineItem(product: product, quantity: 1)],
        cashTendered: 1180,
        cashierName: 'Cashier',
        registerName: 'POS-01',
      );
      expect(exclusiveOrder.total, 1180);

      await store.updateTaxSettings(
        const TaxSettings(
          enabled: true,
          ratePercent: 18,
          pricesIncludeTax: true,
        ),
      );
      final inclusiveOrder = await store.completeCashSale(
        items: [OrderLineItem(product: product, quantity: 1)],
        cashTendered: 1000,
        cashierName: 'Cashier',
        registerName: 'POS-01',
      );
      expect(inclusiveOrder.total, 1000);
    });

    test('StaffCredentials uses PBKDF2-SHA256 and still verifies legacy hashes',
        () {
      final creds = StaffCredentials.hashPassword('secret123');
      expect(creds.hash, startsWith('pbkdf2_sha256\$'));
      expect(
        StaffCredentials.verifyPassword(
          'secret123',
          salt: creds.salt,
          hash: creds.hash,
        ),
        isTrue,
      );
      expect(
        StaffCredentials.verifyPassword(
          'wrongpass',
          salt: creds.salt,
          hash: creds.hash,
        ),
        isFalse,
      );

      const legacySalt = 'legacy-salt';
      final legacyHash =
          sha256.convert(utf8.encode('$legacySalt:secret123')).toString();
      expect(
        StaffCredentials.verifyPassword(
          'secret123',
          salt: legacySalt,
          hash: legacyHash,
        ),
        isTrue,
      );
    });

    test('currentUser returns null when signed-in staff member is deleted',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'All access',
        permissions: ['View Sales', 'Discounts', 'Process Returns'],
        sortOrder: 0,
      ));
      await store.addStaffMember(
        name: 'Alice',
        email: 'alice@example.test',
        phone: '0700000001',
        roleId: 'owner',
        username: 'alice',
        password: 'password123',
      );
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'POS only',
        permissions: ['View Sales', 'Manage Staff'],
        sortOrder: 1,
      ));
      final cashier = await store.addStaffMember(
        name: 'Bob',
        email: 'bob@example.test',
        phone: '0700000002',
        roleId: 'cashier',
        username: 'bob',
        password: 'password123',
      );

      expect(await store.login('bob', 'password123'), isTrue);
      expect(store.currentUser?.id, cashier.id);

      await store.deleteStaffMember(cashier.id);
      expect(store.currentUser, isNull);
    });

    test('cashier without permissions cannot apply discounts or void orders',
        () async {
      await addProduct(
        code: 'P200',
        name: 'Juice',
        sellingPrice: 500,
        stockCount: 10,
      );
      await store.saveStaffRole(const StaffRoleData(
        id: 'cashier',
        title: 'Cashier',
        subtitle: 'POS only',
        permissions: ['View Sales'],
        sortOrder: 0,
      ));
      await store.addStaffMember(
        name: 'Bob',
        email: 'bob@example.test',
        phone: '0700000002',
        roleId: 'cashier',
        username: 'bob',
        password: 'password123',
      );
      expect(await store.login('bob', 'password123'), isTrue);

      final product = store.products.single;
      await expectLater(
        () => store.completeCashSale(
          items: [OrderLineItem(product: product, quantity: 1)],
          cashTendered: 500,
          cashierName: 'Bob',
          registerName: 'POS-01',
          discountAmount: 50,
        ),
        throwsStateError,
      );

      final order = await store.completeCashSale(
        items: [OrderLineItem(product: product, quantity: 1)],
        cashTendered: 500,
        cashierName: 'Bob',
        registerName: 'POS-01',
      );

      await expectLater(
        () => store.voidOrder(order.id),
        throwsStateError,
      );
      expect(store.orders, hasLength(1));
    });

    test('adding more than 3 items rapidly and reloading preserves full cart',
        () async {
      for (var i = 1; i <= 6; i++) {
        await addProduct(
          code: 'P30$i',
          name: 'Product $i',
          sellingPrice: 500.0 * i,
          stockCount: 10,
        );
      }

      for (final product in store.products) {
        expect(store.addToCart(product), isTrue);
      }
      expect(store.cartItems, hasLength(6));
      expect(store.cartCount, 6);

      // Simulate background sync reload while cashier has 6 items in active cart.
      await store.reloadFromLocal();
      expect(store.cartItems, hasLength(6));
      expect(store.cartCount, 6);

      // Let serialized SQLite cart writes settle and confirm all 6 persisted.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final persisted = await database.loadCart(store.activeStoreId);
      expect(persisted, hasLength(6));
    });

    test('hasPermission fails closed when active session loses staff profile',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'Full access',
        permissions: ['Manage Staff', 'System Settings'],
        sortOrder: 0,
      ));
      await store.addStaffMember(
        name: 'Alice',
        phone: '0700000011',
        roleId: 'owner',
        username: 'alice',
        password: 'password123',
      );
      final second = await store.addStaffMember(
        name: 'Bob',
        phone: '0700000012',
        roleId: 'owner',
        username: 'bob',
        password: 'password123',
      );
      expect(await store.login('bob', 'password123'), isTrue);
      expect(store.hasPermission('System Settings'), isTrue);

      await store.deleteStaffMember(second.id);
      expect(store.currentUser, isNull);
      expect(store.isLoggedIn, isTrue);
      expect(store.hasPermission('System Settings'), isFalse);
    });
  });

  group('AppCrashReporter', () {
    test('records, bounds size, and clears diagnostic logs', () async {
      AppCrashReporter.resetForTests();
      final tempDir = Directory.systemTemp.createTempSync('azapos_crash_test_');
      addTearDown(() {
        AppCrashReporter.resetForTests();
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      AppCrashReporter.directoryOverrideForTests = () async => tempDir;

      await AppCrashReporter.record(
        StateError('Sample checkout failure'),
        StackTrace.current,
        context: 'UnitTest',
      );
      final log = await AppCrashReporter.readLog();
      expect(log, contains('[UnitTest] Bad state: Sample checkout failure'));

      // Verify log rotation keeps file bounded near maxLogBytes.
      final bigMessage = 'X' * 20000;
      for (var i = 0; i < 6; i++) {
        await AppCrashReporter.record(bigMessage, StackTrace.empty);
      }
      final rotated = await AppCrashReporter.readLog();
      expect(rotated.length, lessThanOrEqualTo(AppCrashReporter.maxLogBytes));

      await AppCrashReporter.clearLog();
      expect(await AppCrashReporter.readLog(), isEmpty);
    });
  });

  group('Multi-Store branches & stock transfers', () {
    test(
        'creating branch copies catalog and owner, preserves sign-in, and transfers stock cleanly',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'Full access',
        permissions: [
          'View Sales',
          'Manage Inventory',
          'Manage Staff',
          'System Settings',
        ],
        sortOrder: 0,
      ));
      await store.register(
        name: 'Branch Owner',
        phone: '0712000111',
        password: 'ownerpass1',
      );
      await addProduct(
        code: 'SKU-1',
        name: 'Rice 5kg',
        sellingPrice: 12000,
        stockCount: 15,
      );

      final branch = await store.createStore(
        name: 'Mwanza Branch',
        address: 'Nyerere Rd',
        contact: '0712000222',
        copyProductsFromStoreId: store.activeStoreId,
        copyStockQuantities: false,
      );
      expect(store.stores.any((s) => s.id == branch.id), isTrue);

      final branchInventory = await database.loadInventory(branch.id);
      expect(branchInventory.single.code, 'SKU-1');
      expect(branchInventory.single.stockCount, 0);

      await store.transferStockBetweenStores(
        fromStoreId: 'store-default',
        toStoreId: branch.id,
        productCode: 'SKU-1',
        quantity: 4,
        notes: 'Initial dispatch',
      );
      expect(store.inventory.single.stockCount, 11);
      expect((await database.loadInventory(branch.id)).single.stockCount, 4);

      await expectLater(
        store.transferStockBetweenStores(
          fromStoreId: 'store-default',
          toStoreId: branch.id,
          productCode: 'SKU-1',
          quantity: 50,
        ),
        throwsStateError,
      );

      // Transfer a brand-new SKU not yet in destination branch.
      await addProduct(
        code: 'SKU-2',
        name: 'Sugar 1kg',
        sellingPrice: 3500,
        stockCount: 5,
      );
      await store.transferStockBetweenStores(
        fromStoreId: 'store-default',
        toStoreId: branch.id,
        productCode: 'SKU-2',
        quantity: 2,
      );
      final destAfter = await database.loadInventory(branch.id);
      expect(destAfter.firstWhere((i) => i.code == 'SKU-2').stockCount, 2);

      // Switch active branch and verify owner remains Store Admin (not cashier)
      // even when the branch has separate local cashiers and no copied admin row.
      await store.switchStore(branch.id);
      expect(store.activeStoreId, branch.id);
      expect(store.currentUser, isNotNull);
      expect(store.currentUser?.name, 'Branch Owner');
      expect(store.hasPermission('System Settings'), isTrue);
      expect(store.hasPermission('Manage Staff'), isTrue);
      expect(store.profile.storeName, 'Mwanza Branch');

      await store.saveStaffRole(const StaffRoleData(
        id: 'role-cashier',
        title: 'Cashier',
        subtitle: 'Till only',
        permissions: ['View Sales'],
        sortOrder: 1,
      ));
      await store.addStaffMember(
        name: 'Mwanza Cashier',
        phone: '0712000999',
        roleId: 'role-cashier',
        username: 'mwanzacash1',
        password: 'cashierpass',
      );
      // Owner still stays Admin in Mwanza Branch despite cashier existing there.
      expect(store.hasPermission('System Settings'), isTrue);

      // Switching back to default store preserves default store's own staff & profile
      // (composite PK (id, store_id) prevented role/staff overwrite).
      await store.switchStore('store-default');
      expect(store.activeStoreId, 'store-default');
      expect(store.staffMembers.any((m) => m.username == 'mwanzacash1'), isFalse);
      expect(store.staffMembers.any((m) => m.name == 'Branch Owner'), isTrue);
      expect(store.hasPermission('System Settings'), isTrue);

      // Logging out from Branch 2 and logging back in as Owner keeps Admin role.
      await store.switchStore(branch.id);
      await store.logout();
      expect(await store.login('0712000111', 'ownerpass1'), isTrue);
      expect(store.currentUser?.name, 'Branch Owner');
      expect(store.hasPermission('System Settings'), isTrue);

      // Logging in as Branch 2 cashier routes directly into Branch 2 as Cashier.
      await store.switchStore('store-default');
      await store.logout();
      expect(await store.login('mwanzacash1', 'cashierpass'), isTrue);
      expect(store.activeStoreId, branch.id);
      expect(store.currentUser?.name, 'Mwanza Cashier');
      expect(store.hasPermission('System Settings'), isFalse);
    });

    test(
        'switchCashier prevents admin from switching to cashier and blocks cashier->admin escalation',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'Full access',
        permissions: ['View Sales', 'Manage Staff', 'System Settings'],
        sortOrder: 0,
      ));
      await store.saveStaffRole(const StaffRoleData(
        id: 'role-cashier',
        title: 'Cashier',
        subtitle: 'POS only',
        permissions: ['View Sales'],
        sortOrder: 1,
      ));
      final owner = await store.addStaffMember(
        name: 'Store Owner',
        phone: '0700000100',
        roleId: 'owner',
        username: 'owneruser',
        password: 'ownerpass1',
      );
      final cashierA = await store.addStaffMember(
        name: 'Cashier A',
        phone: '0700000101',
        roleId: 'role-cashier',
        username: 'cashiera',
        password: 'pass1234',
      );
      final cashierB = await store.addStaffMember(
        name: 'Cashier B',
        phone: '0700000102',
        roleId: 'role-cashier',
        username: 'cashierb',
        password: 'pass1234',
      );

      expect(await store.login('owneruser', 'ownerpass1'), isTrue);
      expect(await store.switchCashier(cashierA.id), isFalse);
      expect(store.lastAuthError, 'admin_cannot_switch_to_cashier');
      expect(store.currentUser?.id, owner.id);

      await store.logout();
      expect(await store.login('cashiera', 'pass1234'), isTrue);
      // Cashier cannot tap into Owner account without a PIN.
      expect(await store.switchCashier(owner.id), isFalse);
      expect(store.lastAuthError, 'pin_required');
      expect(store.currentUser?.id, cashierA.id);

      // Cashier A can still switch to Cashier B.
      expect(await store.switchCashier(cashierB.id), isTrue);
      expect(store.currentUser?.id, cashierB.id);
    });

    test(
        'clearStoreInventory empties a branch catalog without affecting Default Store',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'Full access',
        permissions: [
          'View Sales',
          'Manage Inventory',
          'Manage Staff',
          'System Settings',
        ],
        sortOrder: 0,
      ));
      await store.addStaffMember(
        name: 'Branch Owner',
        phone: '0700000200',
        roleId: 'owner',
        username: 'branchowner2',
        password: 'ownerpass2',
      );
      expect(await store.login('branchowner2', 'ownerpass2'), isTrue);

      await addProduct(
        code: 'SKU-DEF',
        name: 'Default Flour',
        sellingPrice: 2500,
        stockCount: 12,
      );

      final branch = await store.createStore(
        name: 'Arusha Branch',
        copyProductsFromStoreId: 'store-default',
        copyStockQuantities: true,
      );
      expect((await database.loadInventory(branch.id)).map((e) => e.code),
          ['SKU-DEF']);

      final removed = await store.clearStoreInventory(branch.id);
      expect(removed, 1);
      expect(await database.loadInventory(branch.id), isEmpty);
      expect(store.inventory.map((e) => e.code), ['SKU-DEF']);

      await store.switchStore(branch.id);
      expect(store.inventory, isEmpty);

      await expectLater(
        store.clearStoreInventory('store-default'),
        throwsStateError,
      );
    });

    test(
        'cashiers belong strictly to the store where admin created them and cannot switch stores',
        () async {
      await store.saveStaffRole(const StaffRoleData(
        id: 'owner',
        title: 'Owner',
        subtitle: 'Full access',
        permissions: [
          'View Sales',
          'Manage Inventory',
          'Manage Staff',
          'System Settings',
        ],
        sortOrder: 0,
      ));
      await store.saveStaffRole(const StaffRoleData(
        id: 'role-cashier',
        title: 'Cashier',
        subtitle: 'POS only',
        permissions: ['View Sales', 'Process Returns', 'Discounts'],
        sortOrder: 1,
      ));
      await store.addStaffMember(
        name: 'Store Owner',
        phone: '0700000300',
        roleId: 'owner',
        username: 'multiowner',
        password: 'ownerpass3',
      );
      expect(await store.login('multiowner', 'ownerpass3'), isTrue);

      // Admin creates Store X cashier in Default Store.
      final cashierX = await store.addStaffMember(
        name: 'Cashier X',
        phone: '0700000301',
        roleId: 'role-cashier',
        username: 'cashier1',
        password: 'passX123',
      );

      // Admin creates Store Y and switches into Store Y to create Cashier Y.
      final branchY = await store.createStore(name: 'Store Y');
      await store.switchStore(branchY.id);
      // Store Y must NOT include Cashier X from Default Store.
      expect(store.staffMembers.any((m) => m.id == cashierX.id), isFalse);

      final cashierY = await store.addStaffMember(
        name: 'Cashier Y',
        phone: '0700000302',
        roleId: 'role-cashier',
        username: 'cashier1',
        password: 'passY123',
      );
      expect(store.staffMembers.any((m) => m.id == cashierY.id), isTrue);

      // Switching back to Default Store does NOT include Cashier Y.
      await store.switchStore('store-default');
      expect(store.staffMembers.any((m) => m.id == cashierY.id), isFalse);
      expect(store.staffMembers.any((m) => m.id == cashierX.id), isTrue);

      // Even if Store Y is open on the device, logging in with Cashier X's
      // credentials routes straight to Store X and blocks store switching.
      await store.switchStore(branchY.id);
      await store.logout();
      expect(await store.login('cashier1', 'passX123'), isTrue);
      expect(store.activeStoreId, 'store-default');
      expect(store.currentUser?.id, cashierX.id);
      expect(store.canSwitchStores, isFalse);
      await expectLater(store.switchStore(branchY.id), throwsStateError);

      // From Default Store, logging in with Cashier Y's credentials routes
      // straight to Store Y and also blocks store switching back to Store X.
      await store.logout();
      expect(await store.login('cashier1', 'passY123'), isTrue);
      expect(store.activeStoreId, branchY.id);
      expect(store.currentUser?.id, cashierY.id);
      expect(store.canSwitchStores, isFalse);
      await expectLater(store.switchStore('store-default'), throwsStateError);
    });

    test(
        'recordDebtCharge tracks standalone debit without sales and reverses cleanly',
        () async {
      final customer = CustomerData(
        id: 'CUST-MANUAL-1',
        name: 'Juma Ally',
        phone: '0711223344',
      );
      await store.addCustomer(customer);

      final charged = await store.recordDebtCharge(
        customerId: customer.id,
        amount: 12000,
        note: 'Opening balance',
      );
      expect(charged?.debitBalance, 12000);
      expect(store.outstandingDebit, 12000);
      final ledger = store.debitEntriesFor(customer.id);
      expect(ledger, hasLength(1));
      expect(ledger.single.type, DebitType.charge);
      expect(ledger.single.orderId, isNull);
      expect(ledger.single.note, 'Opening balance');

      final afterPay = await store.recordDebtPayment(
        customerId: customer.id,
        amount: 5000,
        note: 'Cash',
      );
      expect(afterPay?.debitBalance, 7000);

      await store.deleteDebitEntry(ledger.single.id);
      expect(store.customerById(customer.id)?.debitBalance, 0);
    });
  });
}
