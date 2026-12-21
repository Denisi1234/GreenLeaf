import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../service/expense_model.dart';
import '../../service/pos_order_models.dart';
import '../../service/report_pdf/report_pdf_layout.dart';
import '../../service/tax_settings.dart';
import '../../ui/models/customer_data.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';

/// Real Square POS Mobile sales report timeframe tabs (`1D | 1W | 1M | 3M | 1Y`).
enum SqSalesRange { d1, w1, m1, m3, y1 }

class SqSalesMetric {
  const SqSalesMetric({
    required this.current,
    required this.previous,
    this.invertPolarity = false,
  });

  final double current;
  final double previous;

  /// True for metrics where an increase is unfavorable (Refunds, Discounts).
  final bool invertPolarity;

  double get delta => current - previous;

  double? get deltaPercent {
    if (previous.abs() < 0.0001) {
      if (current.abs() < 0.0001) return 0;
      return null;
    }
    return ((current - previous) / previous) * 100;
  }

  bool get isNeutral => delta.abs() < 0.005;

  bool get isFavorable => invertPolarity ? delta <= 0 : delta >= 0;
}

class SqSalesBucket {
  const SqSalesBucket({
    required this.label,
    required this.fullLabel,
    required this.currentAmount,
    required this.previousAmount,
    required this.orderCount,
  });

  final String label;
  final String fullLabel;
  final double currentAmount;
  final double previousAmount;
  final int orderCount;
}

class SqPaymentMixRow {
  const SqPaymentMixRow({
    required this.key,
    required this.label,
    required this.amount,
    required this.count,
    required this.share,
  });

  final String key;
  final String label;
  final double amount;
  final int count;
  final double share;
}

class SqItemSaleRow {
  const SqItemSaleRow({
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.netSales,
    this.costOfGoods = 0,
    this.grossProfit,
  });

  final String name;
  final String category;
  final double quantity;
  final String unit;
  final double netSales;
  final double costOfGoods;
  final double? grossProfit;

  double? get marginPercent => netSales > 0 && grossProfit != null
      ? (grossProfit! / netSales) * 100
      : null;
}

class SqCategorySaleRow {
  const SqCategorySaleRow({
    required this.category,
    required this.itemsSold,
    required this.netSales,
    required this.share,
  });

  final String category;
  final double itemsSold;
  final double netSales;
  final double share;
}

/// Complete factual sales snapshot powering the Square Sales & Reports screen
/// and the Square Monochrome Sales Summary PDF export.
class SquareSalesSnapshot {
  const SquareSalesSnapshot({
    required this.range,
    required this.anchorDate,
    required this.start,
    required this.end,
    required this.prevStart,
    required this.prevEnd,
    required this.periodHeadline,
    required this.comparisonLabel,
    required this.chartTitle,
    required this.currentLegendLabel,
    required this.previousLegendLabel,
    required this.grossSales,
    required this.netSales,
    required this.salesCount,
    required this.averageSale,
    required this.refunds,
    required this.discounts,
    required this.taxCollected,
    required this.totalCollected,
    required this.buckets,
    required this.paymentMix,
    required this.topItems,
    required this.categories,
    required this.activeOrders,
    this.staffFilter,
    this.registerFilter,
    this.groupByDay = false,
    this.availableStaff = const <String>[],
    this.availableRegisters = const <String>[],
    this.taxableSales = 0,
    this.nonTaxableSales = 0,
    this.expenses =
        const SqSalesMetric(current: 0, previous: 0, invertPolarity: true),
    this.expenseTax = 0,
    this.costOfGoods = 0,
    this.hasCompleteCost = false,
    this.grossProfit = 0,
    this.netProfit = 0,
    this.outOfStockCount = 0,
    this.lowStockCount = 0,
    this.activeCustomersCount = 0,
    this.returningCustomersCount = 0,
    this.outstandingDebit = 0,
    this.debtorCount = 0,
  });

  final SqSalesRange range;
  final DateTime anchorDate;
  final DateTime start;
  final DateTime end;
  final DateTime prevStart;
  final DateTime prevEnd;
  final String periodHeadline;
  final String comparisonLabel;
  final String chartTitle;
  final String currentLegendLabel;
  final String previousLegendLabel;

  final SqSalesMetric grossSales;
  final SqSalesMetric netSales;
  final SqSalesMetric salesCount;
  final SqSalesMetric averageSale;
  final SqSalesMetric refunds;
  final SqSalesMetric discounts;

  final double taxCollected;
  final double totalCollected;

  final List<SqSalesBucket> buckets;
  final List<SqPaymentMixRow> paymentMix;
  final List<SqItemSaleRow> topItems;
  final List<SqCategorySaleRow> categories;
  final List<CompletedOrder> activeOrders;

  final String? staffFilter;
  final String? registerFilter;
  final bool groupByDay;
  final List<String> availableStaff;
  final List<String> availableRegisters;

  final double taxableSales;
  final double nonTaxableSales;
  final SqSalesMetric expenses;
  final double expenseTax;
  final double costOfGoods;
  final bool hasCompleteCost;
  final double grossProfit;
  final double netProfit;

  final int outOfStockCount;
  final int lowStockCount;
  final int activeCustomersCount;
  final int returningCustomersCount;
  final double outstandingDebit;
  final int debtorCount;

  double get netMarginPercent {
    if (netSales.current <= 0) return 0;
    return (netProfit / netSales.current) * 100;
  }

  static bool isReversed(CompletedOrder o) {
    final s = o.status.trim().toLowerCase();
    return s == 'voided' || s == 'returned' || s == 'cancelled';
  }

  static DateTime? parseOrderDate(CompletedOrder o) {
    final direct = DateTime.tryParse(o.dateTime);
    if (direct != null) return direct.toLocal();
    if (o.date.trim().isNotEmpty) {
      final combined = DateTime.tryParse(
        '${o.date.trim()} ${o.time.trim()}'.trim(),
      );
      if (combined != null) return combined.toLocal();
    }
    return null;
  }

  /// Known gross profit across lines with positive recorded unit cost, or
  /// `null` if reversed or no line has a recorded positive cost.
  static double? orderKnownProfit(CompletedOrder order) {
    if (order.isReversed || order.lines.isEmpty) return null;
    final grossLines = order.lines.fold<double>(0.0, (s, l) => s + l.lineTotal);
    final scale = grossLines > 0
        ? (order.total / grossLines).clamp(0.0, 1.5)
        : 1.0;
    var hasKnownCost = false;
    var profit = 0.0;
    for (final l in order.lines) {
      final unitCost = l.unitCost;
      if (unitCost != null && unitCost > 0) {
        hasKnownCost = true;
        profit += (l.lineTotal * scale) - (unitCost * l.quantity);
      }
    }
    return hasKnownCost ? profit : null;
  }

  static DateTime? _parseOrderDate(CompletedOrder o) => parseOrderDate(o);

  static DateFormat _safeFmt(String pattern, String locale) {
    try {
      return DateFormat(pattern, locale);
    } catch (_) {
      return DateFormat(pattern);
    }
  }

  static SquareSalesSnapshot compute({
    required List<CompletedOrder> orders,
    required TaxSettings taxSettings,
    required SqSalesRange range,
    required String languageCode,
    DateTime? anchorDate,
    String? staffFilter,
    String? registerFilter,
    bool groupByDay = false,
    List<Expense> expenses = const <Expense>[],
    List<InventoryProductItem> inventory = const <InventoryProductItem>[],
    List<CustomerData> customers = const <CustomerData>[],
  }) {
    final sw = languageCode == 'sw';
    final now = DateTime.now();
    final rawAnchor = anchorDate ?? now;
    final dayStart = DateTime(rawAnchor.year, rawAnchor.month, rawAnchor.day);
    final dayEnd =
        DateTime(rawAnchor.year, rawAnchor.month, rawAnchor.day, 23, 59, 59);
    final isToday = dayStart.year == now.year &&
        dayStart.month == now.month &&
        dayStart.day == now.day;

    late DateTime start;
    late DateTime end;
    late DateTime prevStart;
    late DateTime prevEnd;
    late String periodHeadline;
    late String comparisonLabel;
    late String chartTitle;
    late String currentLegendLabel;
    late String previousLegendLabel;

    final shortDate = _safeFmt('MMM d', languageCode);
    final fullDate = _safeFmt('MMM d, yyyy', languageCode);

    switch (range) {
      case SqSalesRange.d1:
        start = dayStart;
        end = dayEnd;
        // Real Square 1D compares today vs same weekday last week
        prevStart = dayStart.subtract(const Duration(days: 7));
        prevEnd = dayEnd.subtract(const Duration(days: 7));
        periodHeadline = isToday
            ? '${sw ? 'Leo' : 'Today'}, ${shortDate.format(dayStart)}'
            : _safeFmt('EEEE, MMM d', languageCode).format(dayStart);
        comparisonLabel =
            sw ? 'vs siku kama hii wiki iliyopita' : 'vs same day last week';
        chartTitle = groupByDay
            ? (sw ? 'MAUZO YA SIKU' : 'DAILY GROSS SALES')
            : (sw ? 'MAUZO YA KILA SAA' : 'HOURLY GROSS SALES');
        currentLegendLabel = isToday
            ? (sw ? 'Leo' : 'Today')
            : shortDate.format(dayStart);
        previousLegendLabel =
            sw ? 'Wiki iliyopita' : 'Same day last week';
        break;
      case SqSalesRange.w1:
        start = dayStart.subtract(const Duration(days: 6));
        end = dayEnd;
        prevStart = start.subtract(const Duration(days: 7));
        prevEnd = start.subtract(const Duration(seconds: 1));
        periodHeadline =
            '${shortDate.format(start)} – ${shortDate.format(dayStart)}';
        comparisonLabel =
            sw ? 'vs siku 7 zilizotangulia' : 'vs prior 7 days';
        chartTitle = sw ? 'MAUZO YA KILA SIKU' : 'DAILY GROSS SALES';
        currentLegendLabel = sw ? 'Siku 7 hizi' : 'Last 7 days';
        previousLegendLabel = sw ? 'Siku 7 kabla' : 'Prior 7 days';
        break;
      case SqSalesRange.m1:
        start = dayStart.subtract(const Duration(days: 29));
        end = dayEnd;
        prevStart = start.subtract(const Duration(days: 30));
        prevEnd = start.subtract(const Duration(seconds: 1));
        periodHeadline =
            '${shortDate.format(start)} – ${shortDate.format(dayStart)}';
        comparisonLabel =
            sw ? 'vs siku 30 zilizotangulia' : 'vs prior 30 days';
        chartTitle = sw ? 'MAUZO YA MWEZI' : '30-DAY GROSS SALES';
        currentLegendLabel = sw ? 'Siku 30 hizi' : 'Last 30 days';
        previousLegendLabel = sw ? 'Siku 30 kabla' : 'Prior 30 days';
        break;
      case SqSalesRange.m3:
        start = dayStart.subtract(const Duration(days: 89));
        end = dayEnd;
        prevStart = start.subtract(const Duration(days: 90));
        prevEnd = start.subtract(const Duration(seconds: 1));
        periodHeadline =
            '${shortDate.format(start)} – ${fullDate.format(dayStart)}';
        comparisonLabel =
            sw ? 'vs miezi 3 iliyotangulia' : 'vs prior 90 days';
        chartTitle = sw ? 'MAUZO YA MIEZI 3' : 'QUARTERLY GROSS SALES';
        currentLegendLabel = sw ? 'Miezi 3 hii' : 'Last 90 days';
        previousLegendLabel = sw ? 'Miezi 3 kabla' : 'Prior 90 days';
        break;
      case SqSalesRange.y1:
        start = DateTime(dayStart.year, dayStart.month - 11, 1);
        end = dayEnd;
        prevStart = DateTime(start.year - 1, start.month, 1);
        prevEnd = start.subtract(const Duration(seconds: 1));
        periodHeadline =
            '${_safeFmt('MMM yyyy', languageCode).format(start)} – ${_safeFmt('MMM yyyy', languageCode).format(dayStart)}';
        comparisonLabel =
            sw ? 'vs mwaka uliotangulia' : 'vs prior 12 months';
        chartTitle = sw ? 'MAUZO YA KILA MWEZI' : 'MONTHLY GROSS SALES';
        currentLegendLabel = sw ? 'Miezi 12 hii' : 'Last 12 months';
        previousLegendLabel = sw ? 'Miezi 12 kabla' : 'Prior 12 months';
        break;
    }

    final staffSet = <String>{};
    final registerSet = <String>{};
    final cleanStaff =
        (staffFilter?.trim().isEmpty ?? true) ? null : staffFilter!.trim();
    final cleanRegister = (registerFilter?.trim().isEmpty ?? true)
        ? null
        : registerFilter!.trim();

    final datedOrders = <(CompletedOrder, DateTime)>[];
    for (final o in orders) {
      if (o.cashierName.trim().isNotEmpty) {
        staffSet.add(o.cashierName.trim());
      }
      if (o.register.trim().isNotEmpty) {
        registerSet.add(o.register.trim());
      }
      if (cleanStaff != null && o.cashierName.trim() != cleanStaff) {
        continue;
      }
      if (cleanRegister != null && o.register.trim() != cleanRegister) {
        continue;
      }
      final d = _parseOrderDate(o);
      if (d != null) datedOrders.add((o, d));
    }
    final availableStaff = staffSet.toList()..sort();
    final availableRegisters = registerSet.toList()..sort();

    final currentWindow = <(CompletedOrder, DateTime)>[];
    final prevWindow = <(CompletedOrder, DateTime)>[];
    for (final pair in datedOrders) {
      final d = pair.$2;
      if (!d.isBefore(start) && !d.isAfter(end)) {
        currentWindow.add(pair);
      } else if (!d.isBefore(prevStart) && !d.isAfter(prevEnd)) {
        prevWindow.add(pair);
      }
    }

    _WindowTotals summarize(List<(CompletedOrder, DateTime)> list) {
      double gross = 0;
      double returnsAmt = 0;
      double discountsAmt = 0;
      int count = 0;
      for (final (o, _) in list) {
        final disc = (o.discountAmount ?? 0).clamp(0.0, double.infinity);
        if (isReversed(o)) {
          returnsAmt += o.total;
          gross += o.total;
        } else {
          count++;
          discountsAmt += disc;
          gross += o.total + disc;
        }
      }
      final net = (gross - returnsAmt - discountsAmt).clamp(0.0, double.infinity);
      final avg = count > 0 ? net / count : 0.0;
      return _WindowTotals(
        gross: gross,
        returnsAmt: returnsAmt,
        discounts: discountsAmt,
        net: net,
        count: count,
        avg: avg,
      );
    }

    final cur = summarize(currentWindow);
    final prev = summarize(prevWindow);

    // Inventory lookup for optional tax-exemption metadata & stock alerts
    final invByCode = <String, InventoryProductItem>{};
    final invByName = <String, InventoryProductItem>{};
    var outOfStockCount = 0;
    var lowStockCount = 0;
    for (final item in inventory) {
      if (item.code.trim().isNotEmpty) {
        invByCode[item.code.trim().toLowerCase()] = item;
      }
      invByName[item.name.trim().toLowerCase()] = item;
      if (item.stockState == InventoryStockState.outOfStock) {
        outOfStockCount++;
      } else if (item.stockState == InventoryStockState.lowStock) {
        lowStockCount++;
      }
    }

    // Active orders for Payment Mix, Tax Split, Cost/Profit, Item & Category Sales
    final activeCurrent = <CompletedOrder>[
      for (final (o, _) in currentWindow)
        if (!isReversed(o)) o,
    ];

    // Taxable vs non-taxable split respecting per-item taxExempt metadata
    var taxableSales = 0.0;
    var nonTaxableSales = 0.0;
    final taxActive = taxSettings.enabled && taxSettings.ratePercent > 0;
    for (final o in activeCurrent) {
      if (!taxActive) {
        nonTaxableSales += o.total;
        continue;
      }
      if (o.lines.isEmpty) {
        taxableSales += o.total;
        continue;
      }
      var rawTaxable = 0.0;
      var rawExempt = 0.0;
      for (final line in o.lines) {
        final code = (line.itemCode ?? '').trim().toLowerCase();
        final inv = (code.isNotEmpty ? invByCode[code] : null) ??
            invByName[line.itemName.trim().toLowerCase()];
        final exempt = inv?.categoryData['taxExempt'] == true ||
            inv?.categoryData['tax_exempt'] == true;
        if (exempt) {
          rawExempt += line.lineTotal;
        } else {
          rawTaxable += line.lineTotal;
        }
      }
      final rawTotal = rawTaxable + rawExempt;
      if (rawTotal <= 0) {
        taxableSales += o.total;
      } else {
        final ratio = rawTaxable / rawTotal;
        taxableSales += o.total * ratio;
        nonTaxableSales += o.total * (1 - ratio);
      }
    }

    final double taxAmt;
    final double totalCollected;
    if (taxActive) {
      if (taxSettings.pricesIncludeTax) {
        taxAmt = taxSettings.taxFromGross(taxableSales);
        totalCollected = cur.net;
      } else {
        taxAmt = taxSettings.taxFromNet(taxableSales);
        totalCollected = cur.net + taxAmt;
      }
    } else {
      taxAmt = 0;
      totalCollected = cur.net;
    }

    // Build chart buckets matching active Square timeframe
    final buckets = _buildBuckets(
      range: range,
      start: start,
      prevStart: prevStart,
      currentWindow: currentWindow,
      prevWindow: prevWindow,
      languageCode: languageCode,
      groupByDay: groupByDay,
    );

    // Payment methods breakdown
    final payTotals = <String, ({String label, double amount, int count})>{};
    double payGrand = 0;
    for (final o in activeCurrent) {
      final norm = _normalizePayment(o.paymentMethod, sw);
      final existing = payTotals[norm.key];
      payTotals[norm.key] = (
        label: norm.label,
        amount: (existing?.amount ?? 0) + o.total,
        count: (existing?.count ?? 0) + 1,
      );
      payGrand += o.total;
    }
    final paymentMix = payTotals.entries.map((e) {
      return SqPaymentMixRow(
        key: e.key,
        label: e.value.label,
        amount: e.value.amount,
        count: e.value.count,
        share: payGrand > 0 ? e.value.amount / payGrand : 0,
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    // Item sales, COGS & Category sales
    final itemAcc = <String,
        ({
          String name,
          String category,
          double qty,
          String unit,
          double rev,
          double cost,
          bool completeCost,
        })>{};
    final catAcc = <String, ({double qty, double rev})>{};
    double catGrand = 0;
    double totalCostOfGoods = 0;
    bool allLinesHaveCost = activeCurrent.isNotEmpty;

    for (final o in activeCurrent) {
      final orderGrossLines = o.lines.fold<double>(
        0,
        (s, l) => s + l.lineTotal,
      );
      final discountScale = orderGrossLines > 0
          ? (o.total / orderGrossLines).clamp(0.0, 1.5)
          : 1.0;

      for (final line in o.lines) {
        final name = line.itemName.trim().isEmpty
            ? (sw ? 'Bidhaa maalum' : 'Custom item')
            : line.itemName.trim();
        final rawCat = (line.itemCategory ?? '').trim();
        final cat = rawCat.isEmpty
            ? (sw ? 'Bila kundi' : 'Uncategorized')
            : rawCat;
        final unit = line.unit.trim().isEmpty ? 'Pcs' : line.unit.trim();
        final key = '${name.toLowerCase()}|${unit.toLowerCase()}';
        final lineNet = line.lineTotal * discountScale;
        final hasLineCost = line.unitCost != null;
        final lineCost = hasLineCost ? line.unitCost! * line.quantity : 0.0;
        if (hasLineCost) {
          totalCostOfGoods += lineCost;
        } else {
          allLinesHaveCost = false;
        }

        final prevItem = itemAcc[key];
        itemAcc[key] = (
          name: name,
          category: cat,
          qty: (prevItem?.qty ?? 0) + line.quantity,
          unit: unit,
          rev: (prevItem?.rev ?? 0) + lineNet,
          cost: (prevItem?.cost ?? 0) + lineCost,
          completeCost: (prevItem?.completeCost ?? true) && hasLineCost,
        );
        final prevCat = catAcc[cat];
        catAcc[cat] = (
          qty: (prevCat?.qty ?? 0) + line.quantity,
          rev: (prevCat?.rev ?? 0) + lineNet,
        );
        catGrand += lineNet;
      }
    }

    final topItems = itemAcc.values
        .map(
          (v) => SqItemSaleRow(
            name: v.name,
            category: v.category,
            quantity: v.qty,
            unit: v.unit,
            netSales: v.rev,
            costOfGoods: v.cost,
            grossProfit: v.completeCost ? v.rev - v.cost : null,
          ),
        )
        .toList()
      ..sort((a, b) => b.netSales.compareTo(a.netSales));

    final categories = catAcc.entries
        .map(
          (e) => SqCategorySaleRow(
            category: e.key,
            itemsSold: e.value.qty,
            netSales: e.value.rev,
            share: catGrand > 0 ? e.value.rev / catGrand : 0,
          ),
        )
        .toList()
      ..sort((a, b) => b.netSales.compareTo(a.netSales));

    // Expenses & Profit
    var curExpenses = 0.0;
    var prevExpenses = 0.0;
    var curExpenseTax = 0.0;
    for (final exp in expenses) {
      final d = exp.date;
      if (!d.isBefore(start) && !d.isAfter(end)) {
        curExpenses += exp.amount;
        if (taxSettings.trackExpenseTax) curExpenseTax += exp.taxAmount;
      } else if (!d.isBefore(prevStart) && !d.isAfter(prevEnd)) {
        prevExpenses += exp.amount;
      }
    }
    final grossProfit =
        allLinesHaveCost ? (cur.net - totalCostOfGoods) : 0.0;
    final netProfit =
        (allLinesHaveCost ? grossProfit : cur.net) - curExpenses;

    // Customer & Credit stats
    final activeBuyerNames = <String>{};
    for (final o in activeCurrent) {
      final name = (o.customerName ?? '').trim().toLowerCase();
      if (name.isNotEmpty) activeBuyerNames.add(name);
    }
    var returningCustomersCount = 0;
    var outstandingDebit = 0.0;
    var debtorCount = 0;
    for (final c in customers) {
      if (c.totalOrders > 1) returningCustomersCount++;
      if (c.debitBalance > 0) {
        outstandingDebit += c.debitBalance;
        debtorCount++;
      }
    }
    final activeCustomersCount = activeBuyerNames.isNotEmpty
        ? activeBuyerNames.length
        : customers.where((c) => c.totalOrders > 0).length;

    final netMetric = SqSalesMetric(current: cur.net, previous: prev.net);
    final countMetric = SqSalesMetric(
      current: cur.count.toDouble(),
      previous: prev.count.toDouble(),
    );
    final expenseMetric = SqSalesMetric(
      current: curExpenses,
      previous: prevExpenses,
      invertPolarity: true,
    );

    return SquareSalesSnapshot(
      range: range,
      anchorDate: dayStart,
      start: start,
      end: end,
      prevStart: prevStart,
      prevEnd: prevEnd,
      periodHeadline: periodHeadline,
      comparisonLabel: comparisonLabel,
      chartTitle: chartTitle,
      currentLegendLabel: currentLegendLabel,
      previousLegendLabel: previousLegendLabel,
      grossSales: SqSalesMetric(current: cur.gross, previous: prev.gross),
      netSales: netMetric,
      salesCount: countMetric,
      averageSale: SqSalesMetric(current: cur.avg, previous: prev.avg),
      refunds: SqSalesMetric(
        current: cur.returnsAmt,
        previous: prev.returnsAmt,
        invertPolarity: true,
      ),
      discounts: SqSalesMetric(
        current: cur.discounts,
        previous: prev.discounts,
        invertPolarity: true,
      ),
      taxCollected: taxAmt,
      totalCollected: totalCollected,
      buckets: buckets,
      paymentMix: paymentMix,
      topItems: topItems,
      categories: categories,
      activeOrders: activeCurrent,
      staffFilter: cleanStaff,
      registerFilter: cleanRegister,
      groupByDay: groupByDay,
      availableStaff: availableStaff,
      availableRegisters: availableRegisters,
      taxableSales: taxableSales,
      nonTaxableSales: nonTaxableSales,
      expenses: expenseMetric,
      expenseTax: curExpenseTax,
      costOfGoods: totalCostOfGoods,
      hasCompleteCost: allLinesHaveCost,
      grossProfit: grossProfit,
      netProfit: netProfit,
      outOfStockCount: outOfStockCount,
      lowStockCount: lowStockCount,
      activeCustomersCount: activeCustomersCount,
      returningCustomersCount: returningCustomersCount,
      outstandingDebit: outstandingDebit,
      debtorCount: debtorCount,
    );
  }

  static ({String key, String label}) _normalizePayment(
    String raw,
    bool sw,
  ) {
    final lower = raw.trim().toLowerCase();
    if (lower.startsWith('split')) {
      return (key: 'split', label: sw ? 'Malipo mchanganyiko' : 'Split');
    }
    if (lower.contains('mobile') ||
        lower.contains('mpesa') ||
        lower.contains('m-pesa') ||
        lower.contains('tigo') ||
        lower.contains('airtel')) {
      return (key: 'mobile', label: 'Mobile Money');
    }
    if (lower.contains('card') || lower.contains('visa')) {
      return (key: 'card', label: sw ? 'Kadi' : 'Card');
    }
    if (lower.contains('credit') || lower.contains('debit')) {
      return (key: 'credit', label: sw ? 'Mkopo wa mteja' : 'Customer Credit');
    }
    return (key: 'cash', label: sw ? 'Taslimu' : 'Cash');
  }

  static List<SqSalesBucket> _buildBuckets({
    required SqSalesRange range,
    required DateTime start,
    required DateTime prevStart,
    required List<(CompletedOrder, DateTime)> currentWindow,
    required List<(CompletedOrder, DateTime)> prevWindow,
    required String languageCode,
    bool groupByDay = false,
  }) {
    double grossOf(CompletedOrder o) => isReversed(o)
        ? o.total
        : o.total + (o.discountAmount ?? 0).clamp(0.0, double.infinity);

    switch (range) {
      case SqSalesRange.d1:
        if (groupByDay) {
          var curTotal = 0.0;
          var prevTotal = 0.0;
          var count = 0;
          for (final (o, _) in currentWindow) {
            curTotal += grossOf(o);
            if (!isReversed(o)) count++;
          }
          for (final (o, _) in prevWindow) {
            prevTotal += grossOf(o);
          }
          return [
            SqSalesBucket(
              label: _safeFmt('MMM d', languageCode).format(start),
              fullLabel: _safeFmt('EEEE, MMM d', languageCode).format(start),
              currentAmount: curTotal,
              previousAmount: prevTotal,
              orderCount: count,
            ),
          ];
        }
        const labels = ['12a', '4a', '8a', '12p', '4p', '8p'];
        const fullLabels = [
          '00:00–04:00',
          '04:00–08:00',
          '08:00–12:00',
          '12:00–16:00',
          '16:00–20:00',
          '20:00–24:00',
        ];
        final curSums = List<double>.filled(6, 0);
        final prevSums = List<double>.filled(6, 0);
        final counts = List<int>.filled(6, 0);
        for (final (o, d) in currentWindow) {
          final idx = (d.hour ~/ 4).clamp(0, 5);
          curSums[idx] += grossOf(o);
          if (!isReversed(o)) counts[idx]++;
        }
        for (final (o, d) in prevWindow) {
          final idx = (d.hour ~/ 4).clamp(0, 5);
          prevSums[idx] += grossOf(o);
        }
        return List.generate(
          6,
          (i) => SqSalesBucket(
            label: labels[i],
            fullLabel: fullLabels[i],
            currentAmount: curSums[i],
            previousAmount: prevSums[i],
            orderCount: counts[i],
          ),
        );

      case SqSalesRange.w1:
        final dayFmt = _safeFmt('E', languageCode);
        final fullFmt = _safeFmt('EEE, MMM d', languageCode);
        final curSums = List<double>.filled(7, 0);
        final prevSums = List<double>.filled(7, 0);
        final counts = List<int>.filled(7, 0);
        for (final (o, d) in currentWindow) {
          final dayOnly = DateTime(d.year, d.month, d.day);
          final idx = dayOnly.difference(start).inDays;
          if (idx >= 0 && idx < 7) {
            curSums[idx] += grossOf(o);
            if (!isReversed(o)) counts[idx]++;
          }
        }
        for (final (o, d) in prevWindow) {
          final dayOnly = DateTime(d.year, d.month, d.day);
          final idx = dayOnly.difference(prevStart).inDays;
          if (idx >= 0 && idx < 7) {
            prevSums[idx] += grossOf(o);
          }
        }
        return List.generate(7, (i) {
          final day = start.add(Duration(days: i));
          return SqSalesBucket(
            label: dayFmt.format(day),
            fullLabel: fullFmt.format(day),
            currentAmount: curSums[i],
            previousAmount: prevSums[i],
            orderCount: counts[i],
          );
        });

      case SqSalesRange.m1:
        if (groupByDay) {
          // 30 individual daily buckets across 30 days ("Group by day" mode)
          final fmt = _safeFmt('MMM d', languageCode);
          final curSums = List<double>.filled(30, 0);
          final prevSums = List<double>.filled(30, 0);
          final counts = List<int>.filled(30, 0);
          for (final (o, d) in currentWindow) {
            final dayOnly = DateTime(d.year, d.month, d.day);
            final idx = dayOnly.difference(start).inDays;
            if (idx >= 0 && idx < 30) {
              curSums[idx] += grossOf(o);
              if (!isReversed(o)) counts[idx]++;
            }
          }
          for (final (o, d) in prevWindow) {
            final dayOnly = DateTime(d.year, d.month, d.day);
            final idx = dayOnly.difference(prevStart).inDays;
            if (idx >= 0 && idx < 30) {
              prevSums[idx] += grossOf(o);
            }
          }
          return List.generate(30, (i) {
            final day = start.add(Duration(days: i));
            return SqSalesBucket(
              label: i % 5 == 0 || i == 29 ? DateFormat('d/M').format(day) : '',
              fullLabel: fmt.format(day),
              currentAmount: curSums[i],
              previousAmount: prevSums[i],
              orderCount: counts[i],
            );
          });
        }
        // 6 five-day buckets across 30 days
        final fmt = _safeFmt('MMM d', languageCode);
        final curSums = List<double>.filled(6, 0);
        final prevSums = List<double>.filled(6, 0);
        final counts = List<int>.filled(6, 0);
        for (final (o, d) in currentWindow) {
          final dayOnly = DateTime(d.year, d.month, d.day);
          final idx = (dayOnly.difference(start).inDays ~/ 5).clamp(0, 5);
          curSums[idx] += grossOf(o);
          if (!isReversed(o)) counts[idx]++;
        }
        for (final (o, d) in prevWindow) {
          final dayOnly = DateTime(d.year, d.month, d.day);
          final idx = (dayOnly.difference(prevStart).inDays ~/ 5).clamp(0, 5);
          prevSums[idx] += grossOf(o);
        }
        return List.generate(6, (i) {
          final bStart = start.add(Duration(days: i * 5));
          final bEnd = start.add(Duration(days: i * 5 + 4));
          return SqSalesBucket(
            label: DateFormat('d/M').format(bStart),
            fullLabel: '${fmt.format(bStart)} – ${fmt.format(bEnd)}',
            currentAmount: curSums[i],
            previousAmount: prevSums[i],
            orderCount: counts[i],
          );
        });

      case SqSalesRange.m3:
        // 6 fifteen-day buckets across 90 days
        final fmt = _safeFmt('MMM d', languageCode);
        final curSums = List<double>.filled(6, 0);
        final prevSums = List<double>.filled(6, 0);
        final counts = List<int>.filled(6, 0);
        for (final (o, d) in currentWindow) {
          final dayOnly = DateTime(d.year, d.month, d.day);
          final idx = (dayOnly.difference(start).inDays ~/ 15).clamp(0, 5);
          curSums[idx] += grossOf(o);
          if (!isReversed(o)) counts[idx]++;
        }
        for (final (o, d) in prevWindow) {
          final dayOnly = DateTime(d.year, d.month, d.day);
          final idx = (dayOnly.difference(prevStart).inDays ~/ 15).clamp(0, 5);
          prevSums[idx] += grossOf(o);
        }
        return List.generate(6, (i) {
          final bStart = start.add(Duration(days: i * 15));
          final bEnd = start.add(Duration(days: i * 15 + 14));
          return SqSalesBucket(
            label: DateFormat('d/M').format(bStart),
            fullLabel: '${fmt.format(bStart)} – ${fmt.format(bEnd)}',
            currentAmount: curSums[i],
            previousAmount: prevSums[i],
            orderCount: counts[i],
          );
        });

      case SqSalesRange.y1:
        // 12 monthly buckets
        final shortMonth = _safeFmt('MMM', languageCode);
        final fullMonth = _safeFmt('MMMM yyyy', languageCode);
        final curSums = List<double>.filled(12, 0);
        final prevSums = List<double>.filled(12, 0);
        final counts = List<int>.filled(12, 0);
        for (final (o, d) in currentWindow) {
          final idx = (d.year - start.year) * 12 + (d.month - start.month);
          if (idx >= 0 && idx < 12) {
            curSums[idx] += grossOf(o);
            if (!isReversed(o)) counts[idx]++;
          }
        }
        for (final (o, d) in prevWindow) {
          final idx =
              (d.year - prevStart.year) * 12 + (d.month - prevStart.month);
          if (idx >= 0 && idx < 12) {
            prevSums[idx] += grossOf(o);
          }
        }
        return List.generate(12, (i) {
          final mDate = DateTime(start.year, start.month + i, 1);
          final mShort = shortMonth.format(mDate);
          return SqSalesBucket(
            label: mShort.length > 3 ? mShort.substring(0, 3) : mShort,
            fullLabel: fullMonth.format(mDate),
            currentAmount: curSums[i],
            previousAmount: prevSums[i],
            orderCount: counts[i],
          );
        });
    }
  }
}

class _WindowTotals {
  const _WindowTotals({
    required this.gross,
    required this.returnsAmt,
    required this.discounts,
    required this.net,
    required this.count,
    required this.avg,
  });

  final double gross;
  final double returnsAmt;
  final double discounts;
  final double net;
  final int count;
  final double avg;
}

/// Square Monochrome Editorial PDF generator for Sales Summary & Intelligence Reports.
class SquareSalesPdfBuilder {
  static Future<Uint8List> buildSalesSummaryPdf({
    required SquareSalesSnapshot snapshot,
    required ReportPdfContext pdfContext,
    required String currency,
    required TaxSettings taxSettings,
  }) =>
      _buildSalesDocumentPdf(
        snapshot: snapshot,
        pdfContext: pdfContext,
        currency: currency,
        taxSettings: taxSettings,
      );

  static Future<Uint8List> _buildSalesDocumentPdf({
    required SquareSalesSnapshot snapshot,
    required ReportPdfContext pdfContext,
    required String currency,
    required TaxSettings taxSettings,
  }) {
    final sw = pdfContext.strings.isSwahili;
    String money(double v) => formatMoney(v, currency);
    String deltaLabel(SqSalesMetric m, {bool isCount = false}) {
      if (m.isNeutral) return '0%';
      final sign = m.delta >= 0 ? '+' : '-';
      final amt = isCount
          ? m.delta.abs().toStringAsFixed(0)
          : money(m.delta.abs());
      final pct = m.deltaPercent;
      return pct == null
          ? '$sign$amt'
          : '$sign$amt (${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%)';
    }

    final filterNotes = <String>[
      if (snapshot.staffFilter != null)
        '${sw ? 'Mhudumu' : 'Staff'}: ${snapshot.staffFilter}',
      if (snapshot.registerFilter != null)
        '${sw ? 'Rejista' : 'Register'}: ${snapshot.registerFilter}',
    ];
    final baseCtx = pdfContext.withPeriod(snapshot.periodHeadline);
    final contextWithMeta = filterNotes.isEmpty
        ? baseCtx
        : ReportPdfContext(
            businessName: baseCtx.businessName,
            preparedBy: baseCtx.preparedBy,
            languageCode: baseCtx.languageCode,
            currency: baseCtx.currency,
            generatedAt: baseCtx.generatedAt,
            reference: baseCtx.reference,
            dateFormat: baseCtx.dateFormat,
            uses24HourTime: baseCtx.uses24HourTime,
            period: baseCtx.period,
            filterSummary: baseCtx.filterSummary.trim().isEmpty
                ? filterNotes.join(' · ')
                : '${baseCtx.filterSummary} · ${filterNotes.join(' · ')}',
          );

    return ReportPdfLayout.buildDocument(
      title: sw ? 'Muhtasari wa Mauzo' : 'Sales Summary',
      subtitle: '${snapshot.periodHeadline} · ${snapshot.comparisonLabel}',
      context: contextWithMeta,
      body: (_) => [
        // 1. SALES OVERVIEW KPI GRID (3x2 Square monochrome editorial strip)
        ReportPdfLayout.sectionTitle(
          sw ? 'MUHTASARI WA MAUZO' : 'SALES OVERVIEW',
        ),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: ReportPdfLayout.grid, width: 0.6),
          children: [
            pw.TableRow(
              children: [
                _kpiBox(
                  sw ? 'Mauzo ghafi' : 'Gross sales',
                  money(snapshot.grossSales.current),
                  deltaLabel(snapshot.grossSales),
                ),
                _kpiBox(
                  sw ? 'Mauzo halisi' : 'Net sales',
                  money(snapshot.netSales.current),
                  deltaLabel(snapshot.netSales),
                ),
                _kpiBox(
                  sw ? 'Idadi ya mauzo' : 'Sales',
                  snapshot.salesCount.current.toStringAsFixed(0),
                  deltaLabel(snapshot.salesCount, isCount: true),
                ),
              ],
            ),
            pw.TableRow(
              children: [
                _kpiBox(
                  sw ? 'Wastani wa mauzo' : 'Average sale',
                  money(snapshot.averageSale.current),
                  deltaLabel(snapshot.averageSale),
                ),
                _kpiBox(
                  sw ? 'Marejesho' : 'Refunds',
                  money(snapshot.refunds.current),
                  deltaLabel(snapshot.refunds),
                ),
                _kpiBox(
                  sw ? 'Punguzo' : 'Discounts',
                  money(snapshot.discounts.current),
                  deltaLabel(snapshot.discounts),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 18),

        // 2. SALES SUMMARY WATERFALL
        ReportPdfLayout.sectionTitle(
          sw ? 'MCHANGANUO WA MAUZO' : 'SALES SUMMARY',
        ),
        pw.SizedBox(height: 6),
        pw.Table(
          border: const pw.TableBorder(
            top: pw.BorderSide(color: ReportPdfLayout.ink, width: 1.2),
            bottom: pw.BorderSide(color: ReportPdfLayout.ink, width: 1.2),
            horizontalInside:
                pw.BorderSide(color: ReportPdfLayout.grid, width: 0.5),
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(2),
          },
          children: [
            _waterfallRow(
              sw ? 'Mauzo ghafi' : 'Gross sales',
              money(snapshot.grossSales.current),
            ),
            _waterfallRow(
              sw ? 'Marejesho' : 'Returns',
              snapshot.refunds.current > 0
                  ? '-${money(snapshot.refunds.current)}'
                  : money(0),
            ),
            _waterfallRow(
              sw ? 'Punguzo' : 'Discounts & comps',
              snapshot.discounts.current > 0
                  ? '-${money(snapshot.discounts.current)}'
                  : money(0),
            ),
            _waterfallRow(
              sw ? 'Mauzo halisi' : 'Net sales',
              money(snapshot.netSales.current),
              bold: true,
            ),
            _waterfallRow(
              taxSettings.enabled
                  ? '${taxSettings.taxLabel} (${taxSettings.ratePercent.toStringAsFixed(1)}%)'
                  : (sw ? 'Kodi' : 'Taxes'),
              money(snapshot.taxCollected),
            ),
            _waterfallRow(
              sw ? 'Jumla iliyokusanywa' : 'Total collected',
              money(snapshot.totalCollected),
              bold: true,
              shaded: true,
            ),
          ],
        ),

        // 3. PAYMENT METHODS
        if (snapshot.paymentMix.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          ReportPdfLayout.sectionTitle(
            sw ? 'NJIA ZA MALIPO' : 'PAYMENT METHODS',
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: const pw.TableBorder(
              bottom: pw.BorderSide(color: ReportPdfLayout.grid, width: 0.6),
              horizontalInside:
                  pw.BorderSide(color: ReportPdfLayout.grid, width: 0.5),
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1.2),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration:
                    const pw.BoxDecoration(color: ReportPdfLayout.ink),
                children: [
                  ReportPdfLayout.cell(
                    sw ? 'Njia' : 'Method',
                    header: true,
                    fontSize: 9,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Idadi' : 'Sales',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Asilimia' : 'Share',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Jumla' : 'Total',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              for (final p in snapshot.paymentMix)
                pw.TableRow(
                  children: [
                    ReportPdfLayout.cell(p.label, fontSize: 9.5),
                    ReportPdfLayout.cell(
                      '${p.count}',
                      fontSize: 9.5,
                      align: pw.TextAlign.right,
                    ),
                    ReportPdfLayout.cell(
                      '${(p.share * 100).toStringAsFixed(1)}%',
                      fontSize: 9.5,
                      align: pw.TextAlign.right,
                    ),
                    ReportPdfLayout.cell(
                      money(p.amount),
                      bold: true,
                      fontSize: 9.5,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
            ],
          ),
        ],

        // 4. TOP ITEM SALES
        if (snapshot.topItems.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          ReportPdfLayout.sectionTitle(
            sw ? 'MAUZO YA BIDHAA BORA' : 'TOP ITEM SALES',
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: const pw.TableBorder(
              bottom: pw.BorderSide(color: ReportPdfLayout.grid, width: 0.6),
              horizontalInside:
                  pw.BorderSide(color: ReportPdfLayout.grid, width: 0.5),
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(3.4),
              1: pw.FlexColumnWidth(1.8),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration:
                    const pw.BoxDecoration(color: ReportPdfLayout.ink),
                children: [
                  ReportPdfLayout.cell(
                    sw ? 'Bidhaa' : 'Item',
                    header: true,
                    fontSize: 9,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Kundi' : 'Category',
                    header: true,
                    fontSize: 9,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Idadi' : 'Qty sold',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Mauzo' : 'Net sales',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              for (final item in snapshot.topItems.take(15))
                pw.TableRow(
                  children: [
                    ReportPdfLayout.cell(item.name, fontSize: 9.2),
                    ReportPdfLayout.cell(item.category, fontSize: 9.2),
                    ReportPdfLayout.cell(
                      '${formatQuantity(item.quantity)} ${item.unit}',
                      fontSize: 9.2,
                      align: pw.TextAlign.right,
                    ),
                    ReportPdfLayout.cell(
                      money(item.netSales),
                      bold: true,
                      fontSize: 9.2,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
            ],
          ),
        ],

        // 5. CATEGORY SALES
        if (snapshot.categories.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          ReportPdfLayout.sectionTitle(
            sw ? 'MAUZO KWA MAKUNDI' : 'CATEGORY SALES',
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: const pw.TableBorder(
              bottom: pw.BorderSide(color: ReportPdfLayout.grid, width: 0.6),
              horizontalInside:
                  pw.BorderSide(color: ReportPdfLayout.grid, width: 0.5),
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1.5),
              2: pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration:
                    const pw.BoxDecoration(color: ReportPdfLayout.ink),
                children: [
                  ReportPdfLayout.cell(
                    sw ? 'Kundi' : 'Category',
                    header: true,
                    fontSize: 9,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Asilimia' : 'Share',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                  ReportPdfLayout.cell(
                    sw ? 'Mauzo' : 'Net sales',
                    header: true,
                    fontSize: 9,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              for (final c in snapshot.categories.take(12))
                pw.TableRow(
                  children: [
                    ReportPdfLayout.cell(c.category, fontSize: 9.2),
                    ReportPdfLayout.cell(
                      '${(c.share * 100).toStringAsFixed(1)}%',
                      fontSize: 9.2,
                      align: pw.TextAlign.right,
                    ),
                    ReportPdfLayout.cell(
                      money(c.netSales),
                      bold: true,
                      fontSize: 9.2,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }

  static pw.Widget _kpiBox(String label, String value, String delta) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label.toUpperCase(),
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: ReportPdfLayout.muted,
                letterSpacing: 0.5,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: ReportPdfLayout.ink,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              delta,
              style: const pw.TextStyle(
                fontSize: 8,
                color: ReportPdfLayout.muted,
              ),
            ),
          ],
        ),
      );

  static pw.TableRow _waterfallRow(
    String label,
    String value, {
    bool bold = false,
    bool shaded = false,
  }) =>
      pw.TableRow(
        decoration:
            shaded ? const pw.BoxDecoration(color: ReportPdfLayout.pale) : null,
        children: [
          ReportPdfLayout.cell(label, bold: bold, fontSize: bold ? 10 : 9.5),
          ReportPdfLayout.cell(
            value,
            bold: bold,
            fontSize: bold ? 10 : 9.5,
            align: pw.TextAlign.right,
          ),
        ],
      );
}
