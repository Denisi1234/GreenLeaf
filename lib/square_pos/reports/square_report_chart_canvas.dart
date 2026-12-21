import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../ui/reports/pos_report_catalog.dart';
import '../../ui/reports/pos_report_data.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// Supported full-canvas monochrome chart visualizations for Graphical Reports.
enum SqChartKind { bar, line, donut }

/// Single numeric data point plotted on [SquareReportChartCanvas].
class SqChartDatum {
  const SqChartDatum({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;
}

/// Full-canvas, interactive Square monochrome chart surface built specifically
/// for `ReportGroup.graphical` reports — zero text walls or record lists.
///
/// Supports interactive switching between:
/// - Vertical Column Bar Chart (with touch selection & scrollable slots)
/// - Smooth Line & Area Trend Chart (with touch/drag scrubbing)
/// - Segmented Donut Chart (with polar arc hit-testing)
class SquareReportChartCanvas extends StatefulWidget {
  const SquareReportChartCanvas({
    super.key,
    required this.report,
    required this.table,
    required this.rows,
    required this.currency,
  });

  final PosReport report;
  final ReportTable table;
  final List<List<Object?>> rows;
  final String currency;

  @override
  State<SquareReportChartCanvas> createState() =>
      _SquareReportChartCanvasState();
}

class _SquareReportChartCanvasState extends State<SquareReportChartCanvas> {
  late SqChartKind _kind;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _kind = _defaultKindFor(widget.report.data);
  }

  @override
  void didUpdateWidget(covariant SquareReportChartCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report.data != widget.report.data) {
      _kind = _defaultKindFor(widget.report.data);
      _selectedIndex = null;
    }
  }

  SqChartKind _defaultKindFor(ReportData data) {
    return switch (data) {
      ReportData.sales ||
      ReportData.taxes ||
      ReportData.hourly ||
      ReportData.weekdays ||
      ReportData.monthly =>
        SqChartKind.line,
      ReportData.categories ||
      ReportData.payments ||
      ReportData.expenses ||
      ReportData.salesTaxes =>
        SqChartKind.donut,
      _ => SqChartKind.bar,
    };
  }

  String _formatFull(double v, bool isMoney) {
    if (isMoney) return formatMoney(v, widget.currency);
    return NumberFormat('#,##0.##').format(v);
  }

  String _formatCompact(double v) {
    final abs = v.abs();
    if (abs >= 1000000) {
      return '${(v / 1000000).toStringAsFixed(abs >= 10000000 ? 0 : 1)}M';
    }
    if (abs >= 1000) {
      return '${(v / 1000).toStringAsFixed(abs >= 10000 ? 0 : 1)}k';
    }
    return v.toStringAsFixed(0);
  }

  String _shortAxisLabel(String raw) {
    final clean = raw.trim();
    if (clean.length <= 7) return clean;
    final dateMatch = RegExp(r'^\d{4}-(\d{2})-(\d{2})$').firstMatch(clean);
    if (dateMatch != null) {
      return '${dateMatch[2]}/${dateMatch[1]}';
    }
    return '${clean.substring(0, 6)}…';
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final chartCol = widget.table.chartColumn ??
        widget.table.columns.lastIndexWhere((c) => c.money);
    final safeCol = (chartCol >= 0 && chartCol < widget.table.columns.length)
        ? chartCol
        : widget.table.columns.length - 1;
    final isMoney =
        safeCol >= 0 && safeCol < widget.table.columns.length
            ? widget.table.columns[safeCol].money
            : false;

    final points = <SqChartDatum>[];
    if (safeCol >= 0) {
      for (final row in widget.rows) {
        if (row.isEmpty || safeCol >= row.length) continue;
        final rawVal = row[safeCol];
        if (rawVal is num && rawVal.isFinite && rawVal > 0) {
          final rawLabel = row.first?.toString().trim() ?? '';
          points.add(
            SqChartDatum(
              label: rawLabel.isEmpty ? '—' : rawLabel,
              value: rawVal.toDouble(),
            ),
          );
        }
      }
    }

    final total = points.fold<double>(0, (s, p) => s + p.value);
    final activeIdx = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < points.length)
        ? _selectedIndex!
        : null;
    final activePoint = activeIdx != null ? points[activeIdx] : null;
    final activeShare =
        (activePoint != null && total > 0) ? (activePoint.value / total) * 100 : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top numeric hero + compact icon-only chart mode switcher
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SqAnimatedAmount(
                        text: _formatFull(
                          activePoint?.value ?? total,
                          isMoney,
                        ),
                        style: SqText.displayAmount.copyWith(fontSize: 28),
                      ),
                    ),
                    if (activePoint != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${activePoint.label} · ${activeShare!.toStringAsFixed(1)}%',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SqText.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: SqColors.accentBlue,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _ChartKindToggle(
                selected: _kind,
                onChanged: (k) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _kind = k;
                    _selectedIndex = null;
                  });
                },
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Full-height interactive graph surface
          Expanded(
            child: points.isEmpty
                ? const _EmptyGraphFrame()
                : switch (_kind) {
                    SqChartKind.bar => _FullBarChart(
                        points: points,
                        selectedIndex: activeIdx,
                        formatCompact: _formatCompact,
                        shortLabel: _shortAxisLabel,
                        onSelect: (i) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedIndex = _selectedIndex == i ? null : i;
                          });
                        },
                      ),
                    SqChartKind.line => _FullLineAreaChart(
                        points: points,
                        selectedIndex: activeIdx,
                        formatCompact: _formatCompact,
                        shortLabel: _shortAxisLabel,
                        onSelect: (i) {
                          if (_selectedIndex != i) {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedIndex = i);
                          }
                        },
                      ),
                    SqChartKind.donut => _FullDonutChart(
                        points: points,
                        total: total,
                        selectedIndex: activeIdx,
                        formatCenter: (v) => _formatCompact(v),
                        onSelect: (i) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedIndex = _selectedIndex == i ? null : i;
                          });
                        },
                      ),
                  },
          ),
        ],
      ),
    );
  }
}

class _ChartKindToggle extends StatelessWidget {
  const _ChartKindToggle({
    required this.selected,
    required this.onChanged,
  });

  final SqChartKind selected;
  final ValueChanged<SqChartKind> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: SqColors.surfaceMuted,
        borderRadius: BorderRadius.circular(SqRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _KindPill(
            icon: Icons.bar_chart_rounded,
            active: selected == SqChartKind.bar,
            onTap: () => onChanged(SqChartKind.bar),
          ),
          _KindPill(
            icon: Icons.show_chart_rounded,
            active: selected == SqChartKind.line,
            onTap: () => onChanged(SqChartKind.line),
          ),
          _KindPill(
            icon: Icons.donut_large_rounded,
            active: selected == SqChartKind.donut,
            onTap: () => onChanged(SqChartKind.donut),
          ),
        ],
      ),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: SqMotion.fast,
        width: 36,
        height: 32,
        decoration: BoxDecoration(
          color: active ? SqColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(SqRadius.pill),
        ),
        child: Icon(
          icon,
          size: 18,
          color: active ? SqColors.onPrimary : SqColors.inkMuted,
        ),
      ),
    );
  }
}

class _EmptyGraphFrame extends StatelessWidget {
  const _EmptyGraphFrame();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SqColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(SqRadius.lg),
        border: Border.all(color: SqColors.divider),
      ),
      child: CustomPaint(
        painter: _EmptyGridPainter(),
        child: Center(
          child: Icon(
            Icons.bar_chart_rounded,
            size: 44,
            color: SqColors.borderStrong,
          ),
        ),
      ),
    );
  }
}

class _EmptyGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = SqColors.hairline
      ..strokeWidth = 1;
    for (var i = 1; i <= 4; i++) {
      final y = size.height * (i / 5);
      canvas.drawLine(Offset(16, y), Offset(size.width - 16, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FullBarChart extends StatelessWidget {
  const _FullBarChart({
    required this.points,
    required this.selectedIndex,
    required this.formatCompact,
    required this.shortLabel,
    required this.onSelect,
  });

  final List<SqChartDatum> points;
  final int? selectedIndex;
  final String Function(double) formatCompact;
  final String Function(String) shortLabel;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final maxVal = points.fold<double>(0, (m, p) => math.max(m, p.value));
    final safeMax = maxVal <= 0 ? 1.0 : maxVal;

    return LayoutBuilder(
      builder: (context, constraints) {
        const axisWidth = 44.0;
        final chartWidth = math.max(120.0, constraints.maxWidth - axisWidth);
        final needsScroll = points.length > 7;
        final slotWidth = needsScroll
            ? math.max(48.0, chartWidth / 7)
            : chartWidth / math.max(1, points.length);
        final barWidth = (slotWidth * 0.52).clamp(14.0, 38.0);

        final barsRow = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < points.length; i++)
              SizedBox(
                width: slotWidth,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(i),
                  child: Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (_, barBox) {
                            final ratio =
                                (points[i].value / safeMax).clamp(0.03, 1.0);
                            final h = math.max(
                              6.0,
                              ratio * math.max(12.0, barBox.maxHeight - 24),
                            );
                            final isSelected = selectedIndex == i;
                            final isDimmed =
                                selectedIndex != null && !isSelected;
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  formatCompact(points[i].value),
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: SqText.caption.copyWith(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? SqColors.accentBlue
                                        : SqColors.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                AnimatedContainer(
                                  duration: SqMotion.medium,
                                  curve: SqMotion.curve,
                                  width: barWidth,
                                  height: h,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? SqColors.accentBlue
                                        : isDimmed
                                            ? SqColors.primary
                                                .withValues(alpha: 0.25)
                                            : SqColors.primary,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 20),
                        child: Text(
                          shortLabel(points[i].label),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: SqText.caption.copyWith(
                            fontSize: 12,
                            fontWeight: selectedIndex == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selectedIndex == i
                                ? SqColors.ink
                                : SqColors.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: axisWidth,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(formatCompact(safeMax), style: SqText.caption),
                    Text(formatCompact(safeMax * 0.5), style: SqText.caption),
                    Text('0', style: SqText.caption),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 26,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Divider(height: 1, color: SqColors.hairline),
                        Divider(height: 1, color: SqColors.hairline),
                        Divider(height: 1, color: SqColors.divider),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: needsScroll
                        ? SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: barsRow,
                          )
                        : barsRow,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FullLineAreaChart extends StatelessWidget {
  const _FullLineAreaChart({
    required this.points,
    required this.selectedIndex,
    required this.formatCompact,
    required this.shortLabel,
    required this.onSelect,
  });

  final List<SqChartDatum> points;
  final int? selectedIndex;
  final String Function(double) formatCompact;
  final String Function(String) shortLabel;
  final ValueChanged<int> onSelect;

  void _handlePointer(double dx, double width) {
    if (points.isEmpty || width <= 0) return;
    if (points.length == 1) {
      onSelect(0);
      return;
    }
    final step = width / (points.length - 1);
    final idx = (dx / step).round().clamp(0, points.length - 1);
    onSelect(idx);
  }

  @override
  Widget build(BuildContext context) {
    final maxVal = points.fold<double>(0, (m, p) => math.max(m, p.value));
    final safeMax = maxVal <= 0 ? 1.0 : maxVal;

    return LayoutBuilder(
      builder: (context, constraints) {
        const axisWidth = 44.0;
        final plotWidth = math.max(100.0, constraints.maxWidth - axisWidth);

        final labelIndices = points.length <= 5
            ? List<int>.generate(points.length, (i) => i)
            : <int>[
                0,
                points.length ~/ 3,
                (points.length * 2) ~/ 3,
                points.length - 1,
              ];

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: axisWidth,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24, top: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(formatCompact(safeMax), style: SqText.caption),
                    Text(formatCompact(safeMax * 0.5), style: SqText.caption),
                    Text('0', style: SqText.caption),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) =>
                          _handlePointer(d.localPosition.dx, plotWidth),
                      onHorizontalDragUpdate: (d) =>
                          _handlePointer(d.localPosition.dx, plotWidth),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _LineAreaPainter(
                          points: points,
                          maxVal: safeMax,
                          selectedIndex: selectedIndex,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 18),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final idx in labelIndices)
                          Text(
                            shortLabel(points[idx].label),
                            style: SqText.caption.copyWith(fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LineAreaPainter extends CustomPainter {
  _LineAreaPainter({
    required this.points,
    required this.maxVal,
    required this.selectedIndex,
  });

  final List<SqChartDatum> points;
  final double maxVal;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    const topPad = 12.0;
    const bottomPad = 6.0;
    final usableH = math.max(12.0, size.height - topPad - bottomPad);

    final gridPaint = Paint()
      ..color = SqColors.hairline
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = topPad + usableH * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : (size.width * i) / (points.length - 1);
      final ratio = (points[i].value / maxVal).clamp(0.0, 1.0);
      final y = topPad + usableH * (1 - ratio);
      coords.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      final prev = coords[i - 1];
      final curr = coords[i];
      final midX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(coords.last.dx, topPad + usableH)
      ..lineTo(coords.first.dx, topPad + usableH)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          SqColors.primary.withValues(alpha: SqColors.isDark ? 0.20 : 0.14),
          SqColors.primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, usableH));
    canvas.drawPath(areaPath, areaPaint);

    final strokePaint = Paint()
      ..color = SqColors.primary
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    // Draw subtle vertical guide & nodes
    for (var i = 0; i < coords.length; i++) {
      final isSelected = selectedIndex == i;
      if (isSelected) {
        canvas.drawLine(
          Offset(coords[i].dx, topPad),
          Offset(coords[i].dx, topPad + usableH),
          Paint()
            ..color = SqColors.accentBlue.withValues(alpha: 0.45)
            ..strokeWidth = 1.4,
        );
      }
      if (isSelected || coords.length <= 14) {
        canvas.drawCircle(
          coords[i],
          isSelected ? 6.5 : 3.5,
          Paint()..color = SqColors.canvas,
        );
        canvas.drawCircle(
          coords[i],
          isSelected ? 4.8 : 2.6,
          Paint()..color = isSelected ? SqColors.accentBlue : SqColors.primary,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LineAreaPainter oldDelegate) => true;
}

class _FullDonutChart extends StatelessWidget {
  const _FullDonutChart({
    required this.points,
    required this.total,
    required this.selectedIndex,
    required this.formatCenter,
    required this.onSelect,
  });

  final List<SqChartDatum> points;
  final double total;
  final int? selectedIndex;
  final String Function(double) formatCenter;
  final ValueChanged<int> onSelect;

  static List<Color> get _palette => SqColors.isDark
      ? <Color>[
          SqColors.primary,
          SqColors.accentBlue,
          const Color(0xFFB4B4BE),
          const Color(0xFF888894),
          const Color(0xFF646470),
          const Color(0xFF474752),
          const Color(0xFF60A5FA),
          const Color(0xFF94A3B8),
        ]
      : const <Color>[
          Color(0xFF000000),
          Color(0xFF006AFF),
          Color(0xFF444444),
          Color(0xFF777777),
          Color(0xFFA3A3A3),
          Color(0xFFC9C9C9),
          Color(0xFF2B6CB0),
          Color(0xFF1F2937),
        ];

  void _handleTap(Offset pos, Size size, List<SqChartDatum> slices) {
    final center = Offset(size.width / 2, size.height / 2);
    final dx = pos.dx - center.dx;
    final dy = pos.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final radius = math.min(size.width, size.height) * 0.44;
    if (dist < radius * 0.42 || dist > radius * 1.1) return;

    var angle = math.atan2(dy, dx) + (math.pi / 2);
    if (angle < 0) angle += 2 * math.pi;

    double acc = 0;
    for (var i = 0; i < slices.length; i++) {
      final sweep = total > 0 ? (slices[i].value / total) * 2 * math.pi : 0.0;
      if (angle >= acc && angle <= acc + sweep) {
        onSelect(i);
        return;
      }
      acc += sweep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final slices = points.take(8).toList();
    final safeTotal = slices.fold<double>(0, (s, p) => s + p.value);
    final active = (selectedIndex != null && selectedIndex! < slices.length)
        ? slices[selectedIndex!]
        : null;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boxSize = Size(constraints.maxWidth, constraints.maxHeight);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _handleTap(d.localPosition, boxSize, slices),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: boxSize,
                      painter: _DonutPainter(
                        slices: slices,
                        total: safeTotal <= 0 ? 1 : safeTotal,
                        selectedIndex: selectedIndex,
                        palette: _palette,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          active != null
                              ? '${((active.value / (safeTotal <= 0 ? 1 : safeTotal)) * 100).toStringAsFixed(0)}%'
                              : formatCenter(safeTotal),
                          style: SqText.displayAmount.copyWith(fontSize: 26),
                        ),
                        if (active != null)
                          Text(
                            formatCenter(active.value),
                            style: SqText.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: SqColors.accentBlue,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Compact color-dot pills only (bounded & scrollable so donut never overflows)
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 108),
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < slices.length; i++)
                  GestureDetector(
                    onTap: () => onSelect(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selectedIndex == i
                            ? SqColors.primary
                            : SqColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(SqRadius.pill),
                        border: Border.all(
                          color: selectedIndex == i
                              ? SqColors.primary
                              : SqColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selectedIndex == i
                                  ? SqColors.onPrimary
                                  : _palette[i % _palette.length],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${slices[i].label} · ${((slices[i].value / (safeTotal <= 0 ? 1 : safeTotal)) * 100).toStringAsFixed(0)}%',
                            style: SqText.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: selectedIndex == i
                                  ? SqColors.onPrimary
                                  : SqColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.total,
    required this.selectedIndex,
    required this.palette,
  });

  final List<SqChartDatum> slices;
  final double total;
  final int? selectedIndex;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = math.min(size.width, size.height) * 0.39;
    final strokeW = math.max(22.0, baseRadius * 0.34);

    var startAngle = -math.pi / 2;
    const gap = 0.035;

    for (var i = 0; i < slices.length; i++) {
      final rawSweep = (slices[i].value / total) * 2 * math.pi;
      final sweep = math.max(0.01, rawSweep - (slices.length > 1 ? gap : 0));
      final isSelected = selectedIndex == i;
      final r = isSelected ? baseRadius + 6 : baseRadius;
      final paint = Paint()
        ..color = selectedIndex != null && !isSelected
            ? palette[i % palette.length].withValues(alpha: 0.35)
            : palette[i % palette.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? strokeW + 4 : strokeW
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.slices != slices ||
      oldDelegate.total != total ||
      oldDelegate.selectedIndex != selectedIndex;
}
