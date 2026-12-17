import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

import '../models/marketplace_models.dart';
import '../theme/marketplace_theme.dart';

enum _ChartRange { d30, d90, m6, all }

class PriceHistoryChart extends StatefulWidget {
  const PriceHistoryChart({
    super.key,
    required this.observations,
  });

  final List<PriceObservation> observations;

  @override
  State<PriceHistoryChart> createState() => _PriceHistoryChartState();
}

class _PriceHistoryChartState extends State<PriceHistoryChart> {
  _ChartRange _range = _ChartRange.m6;
  int? _selectedIndex;

  List<PriceObservation> get _filtered {
    final sorted = [...widget.observations]
      ..sort((a, b) => a.date.compareTo(b.date));
    if (sorted.length <= 2 || _range == _ChartRange.all) return sorted;

    final days = switch (_range) {
      _ChartRange.d30 => 35,
      _ChartRange.d90 => 95,
      _ChartRange.m6 => 185,
      _ChartRange.all => 3650,
    };
    final cutoff = sorted.last.date.subtract(Duration(days: days));
    final subset = sorted.where((o) => !o.date.isBefore(cutoff)).toList();
    if (subset.length >= 2) return subset;
    return sorted.sublist(math.max(0, sorted.length - 3));
  }

  void _scrubAt(double localX, double width) {
    final pts = _filtered;
    if (pts.isEmpty) return;
    const padLeft = 44.0;
    const padRight = 12.0;
    final usableWidth = math.max(1.0, width - padLeft - padRight);
    final ratio = ((localX - padLeft) / usableWidth).clamp(0.0, 1.0);
    final idx = pts.length == 1 ? 0 : (ratio * (pts.length - 1)).round();
    if (_selectedIndex != idx) {
      setState(() => _selectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pts = _filtered;
    if (pts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: MarketplaceTheme.mutedSurface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'No dated price observations yet.',
          style: TextStyle(fontSize: 12, color: MarketplaceTheme.subInk),
        ),
      );
    }

    final prices = pts.map((p) => p.priceTzs).toList();
    final minPrice = prices.reduce(math.min);
    final maxPrice = prices.reduce(math.max);
    final avgPrice = prices.reduce((a, b) => a + b) / prices.length;

    final activeIdx = (_selectedIndex ?? (pts.length - 1)).clamp(0, pts.length - 1);
    final activePt = pts[activeIdx];
    final dateFmt = intl.DateFormat('d MMM yyyy');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MarketplaceTheme.surface,
        borderRadius: BorderRadius.circular(AzaRadius.lg),
        border: Border.all(color: MarketplaceTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Price history',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: MarketplaceTheme.ink,
                ),
              ),
              const Spacer(),
              _RangeSelector(
                selected: _range,
                onChanged: (r) => setState(() {
                  _range = r;
                  _selectedIndex = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formatTzs(activePt.priceTzs),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: MarketplaceTheme.ink,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${dateFmt.format(activePt.date)} · ${activePt.shopName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: MarketplaceTheme.subInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 145,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  onTapDown: (d) =>
                      _scrubAt(d.localPosition.dx, constraints.maxWidth),
                  onHorizontalDragUpdate: (d) =>
                      _scrubAt(d.localPosition.dx, constraints.maxWidth),
                  child: CustomPaint(
                    painter: _PriceChartPainter(
                      points: pts,
                      activeIndex: activeIdx,
                      minPrice: minPrice,
                      maxPrice: maxPrice,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StatText('Low', formatTzs(minPrice)),
              _StatText('Avg', formatTzs(avgPrice)),
              _StatText('High', formatTzs(maxPrice)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.selected, required this.onChanged});
  final _ChartRange selected;
  final ValueChanged<_ChartRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = <(_ChartRange, String)>[
      (_ChartRange.d30, '30D'),
      (_ChartRange.d90, '90D'),
      (_ChartRange.m6, '6M'),
      (_ChartRange.all, 'ALL'),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: items.map((entry) {
        final active = entry.$1 == selected;
        return GestureDetector(
          onTap: () => onChanged(entry.$1),
          child: Container(
            margin: const EdgeInsets.only(left: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: active
                  ? MarketplaceTheme.ink
                  : MarketplaceTheme.mutedSurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              entry.$2,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : MarketplaceTheme.subInk,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _StatText extends StatelessWidget {
  const _StatText(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 11, color: MarketplaceTheme.subInk),
        children: [
          TextSpan(text: '$label: '),
          TextSpan(
            text: value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: MarketplaceTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceChartPainter extends CustomPainter {
  _PriceChartPainter({
    required this.points,
    required this.activeIndex,
    required this.minPrice,
    required this.maxPrice,
  });

  final List<PriceObservation> points;
  final int activeIndex;
  final int minPrice;
  final int maxPrice;

  @override
  void paint(Canvas canvas, Size size) {
    const padLeft = 44.0;
    const padRight = 12.0;
    const padTop = 12.0;
    const padBottom = 22.0;

    final innerW = math.max(1.0, size.width - padLeft - padRight);
    final innerH = math.max(1.0, size.height - padTop - padBottom);
    final span = math.max(100.0, (maxPrice - minPrice).toDouble());

    final gridPaint = Paint()
      ..color = MarketplaceTheme.hairline
      ..strokeWidth = 1;

    for (final ratio in <double>[0, 0.5, 1]) {
      final y = padTop + innerH * (1 - ratio);
      canvas.drawLine(
          Offset(padLeft, y), Offset(size.width - padRight, y), gridPaint);
      final labelVal = minPrice + span * ratio;
      final tp = TextPainter(
        text: TextSpan(
          text: formatShortTzs(labelVal),
          style: const TextStyle(fontSize: 10, color: MarketplaceTheme.subInk),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padLeft - tp.width - 6, y - tp.height / 2));
    }

    final offsets = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? padLeft + innerW / 2
          : padLeft + (i / (points.length - 1)) * innerW;
      final y =
          padTop + innerH - ((points[i].priceTzs - minPrice) / span) * innerH;
      offsets.add(Offset(x, y));
    }

    if (offsets.length > 1) {
      final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (var i = 1; i < offsets.length; i++) {
        linePath.lineTo(offsets[i].dx, offsets[i].dy);
      }
      final fillPath = Path.from(linePath)
        ..lineTo(offsets.last.dx, padTop + innerH)
        ..lineTo(offsets.first.dx, padTop + innerH)
        ..close();

      canvas.drawPath(
        fillPath,
        Paint()..color = const Color(0x0D111111),
      );
      canvas.drawPath(
        linePath,
        Paint()
          ..color = MarketplaceTheme.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final active = offsets[activeIndex];
    canvas.drawLine(
      Offset(active.dx, padTop),
      Offset(active.dx, padTop + innerH),
      Paint()
        ..color = const Color(0x33111111)
        ..strokeWidth = 1,
    );

    for (var i = 0; i < offsets.length; i++) {
      final isSel = i == activeIndex;
      canvas.drawCircle(
        offsets[i],
        isSel ? 4.5 : 2.8,
        Paint()..color = isSel ? MarketplaceTheme.ink : Colors.white,
      );
      canvas.drawCircle(
        offsets[i],
        isSel ? 4.5 : 2.8,
        Paint()
          ..color = MarketplaceTheme.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    final dateFmt = intl.DateFormat('d MMM');
    final firstTp = TextPainter(
      text: TextSpan(
        text: dateFmt.format(points.first.date),
        style: const TextStyle(fontSize: 10, color: MarketplaceTheme.subInk),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    firstTp.paint(canvas, Offset(padLeft, padTop + innerH + 6));

    if (points.length > 1) {
      final lastTp = TextPainter(
        text: TextSpan(
          text: dateFmt.format(points.last.date),
          style: const TextStyle(fontSize: 10, color: MarketplaceTheme.subInk),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      lastTp.paint(
        canvas,
        Offset(size.width - padRight - lastTp.width, padTop + innerH + 6),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PriceChartPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.activeIndex != activeIndex;
  }
}
