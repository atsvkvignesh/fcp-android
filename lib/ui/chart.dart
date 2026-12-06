import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/db.dart';
import 'theme.dart';

class ChartSeries {
  const ChartSeries(this.name, this.color, this.values, {this.join = true});
  final String name;
  final Color color;

  /// one value per x label; null = no reading there
  final List<double?> values;

  /// true: the line runs on past empty places; false: it breaks there
  final bool join;
}

class RefLine {
  const RefLine(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// A plain line chart: lines with dots, dashed limit lines, tap to read the values.
class LineChart extends StatefulWidget {
  const LineChart({
    super.key,
    required this.labels,
    required this.series,
    this.refs = const [],
    this.height = 220,
    this.details,
  });

  final List<String> labels;

  /// what the read-out says for each point (defaults to the label)
  final List<String>? details;
  final List<ChartSeries> series;
  final List<RefLine> refs;
  final double height;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? picked;

  @override
  void didUpdateWidget(covariant LineChart old) {
    super.didUpdateWidget(old);
    if (picked != null && picked! >= widget.labels.length) picked = null;
  }

  void _pick(Offset p, double width) {
    final n = widget.labels.length;
    if (n == 0) return;
    const left = _ChartPainter.padLeft, right = _ChartPainter.padRight;
    final w = width - left - right;
    int i;
    if (n == 1) {
      i = 0;
    } else {
      i = (((p.dx - left) / w) * (n - 1)).round().clamp(0, n - 1);
    }
    setState(() => picked = i);
  }

  @override
  Widget build(BuildContext context) {
    final i = picked;
    final readout = i == null
        ? 'Tap the chart to read values'
        : '${widget.details != null && i < widget.details!.length ? widget.details![i] : widget.labels[i]}:  ' +
            widget.series
                .where((s) => i < s.values.length && s.values[i] != null)
                .map((s) => '${s.name} ${num3(s.values[i])}')
                .join('   ·   ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(readout,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: i == null ? Fcp.faint : Fcp.text, fontWeight: FontWeight.w500)),
      const SizedBox(height: 8),
      LayoutBuilder(builder: (c, box) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition, box.maxWidth),
          onHorizontalDragUpdate: (d) => _pick(d.localPosition, box.maxWidth),
          child: SizedBox(
            height: widget.height,
            width: box.maxWidth,
            child: CustomPaint(
              painter: _ChartPainter(widget.labels, widget.series, widget.refs, picked),
            ),
          ),
        );
      }),
      const SizedBox(height: 10),
      Wrap(spacing: 16, runSpacing: 6, children: [
        for (final s in widget.series) _Key(color: s.color, label: s.name),
        for (final r in widget.refs) _Key(color: r.color, label: '${r.label} ${num3(r.value)}', dashed: true),
      ]),
    ]);
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label, this.dashed = false});
  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      dashed
          ? SizedBox(
              width: 16,
              height: 2,
              child: Row(children: [
                Expanded(child: Container(color: color)),
                const SizedBox(width: 3),
                Expanded(child: Container(color: color)),
              ]))
          : Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 12, color: Fcp.muted)),
    ]);
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.labels, this.series, this.refs, this.picked);

  static const padLeft = 44.0, padRight = 12.0, padTop = 8.0, padBottom = 26.0;

  final List<String> labels;
  final List<ChartSeries> series;
  final List<RefLine> refs;
  final int? picked;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    final w = size.width - padLeft - padRight;
    final h = size.height - padTop - padBottom;
    if (w <= 0 || h <= 0) return;

    var hi = 0.0;
    for (final s in series) {
      for (final v in s.values) {
        if (v != null && v > hi) hi = v;
      }
    }
    for (final r in refs) {
      if (r.value > hi) hi = r.value;
    }
    if (hi <= 0) hi = 1;
    final step = _niceStep(hi / 4);
    final top = (hi / step).ceil() * step;

    double x(int i) => n <= 1 ? padLeft + w / 2 : padLeft + w * i / (n - 1);
    double y(double v) => padTop + h - (v / top) * h;

    final grid = Paint()
      ..color = Fcp.line
      ..strokeWidth = 1;
    for (var v = 0.0; v <= top + step / 2; v += step) {
      final yy = y(v);
      canvas.drawLine(Offset(padLeft, yy), Offset(size.width - padRight, yy), grid);
      _text(canvas, num3(double.parse(v.toStringAsFixed(3))), Offset(padLeft - 6, yy), align: _Align.right);
    }

    // x labels: at most about 6
    if (n > 0) {
      final every = math.max(1, (n / 6).ceil());
      for (var i = 0; i < n; i += every) {
        _text(canvas, labels[i], Offset(x(i), size.height - padBottom + 8), align: _Align.center, top: true);
      }
    }

    // limit lines
    for (final r in refs) {
      final yy = y(r.value);
      final p = Paint()
        ..color = r.color
        ..strokeWidth = 1.4;
      var xx = padLeft;
      while (xx < size.width - padRight) {
        canvas.drawLine(Offset(xx, yy), Offset(math.min(xx + 6, size.width - padRight), yy), p);
        xx += 10;
      }
    }

    // picked column
    if (picked != null && picked! < n) {
      final p = Paint()
        ..color = Fcp.faint
        ..strokeWidth = 1;
      canvas.drawLine(Offset(x(picked!), padTop), Offset(x(picked!), padTop + h), p);
    }

    // lines
    for (final s in series) {
      final line = Paint()
        ..color = s.color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      final dot = Paint()..color = s.color;
      final path = Path();
      var open = false;
      for (var i = 0; i < n && i < s.values.length; i++) {
        final v = s.values[i];
        if (v == null) {
          if (!s.join) open = false;
          continue;
        }
        final o = Offset(x(i), y(v));
        if (!open) {
          path.moveTo(o.dx, o.dy);
          open = true;
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      canvas.drawPath(path, line);
      for (var i = 0; i < n && i < s.values.length; i++) {
        final v = s.values[i];
        if (v == null) continue;
        final big = picked == i;
        if (n <= 60 || big) {
          canvas.drawCircle(Offset(x(i), y(v)), big ? 4.5 : 3, dot);
          if (big) {
            canvas.drawCircle(
                Offset(x(i), y(v)),
                4.5,
                Paint()
                  ..color = Colors.white
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 1.5);
          }
        }
      }
    }
  }

  static double _niceStep(double raw) {
    if (raw <= 0) return 0.25;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final f = raw / mag;
    final double nice = f <= 1
        ? 1.0
        : f <= 2
            ? 2.0
            : f <= 2.5
                ? 2.5
                : f <= 5
                    ? 5.0
                    : 10.0;
    return nice * mag;
  }

  void _text(Canvas c, String s, Offset at, {_Align align = _Align.left, bool top = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: const TextStyle(fontSize: 10.5, color: Fcp.muted)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 90);
    var dx = at.dx;
    if (align == _Align.right) dx -= tp.width;
    if (align == _Align.center) dx -= tp.width / 2;
    final dy = top ? at.dy : at.dy - tp.height / 2;
    tp.paint(c, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      old.labels != labels || old.series != series || old.refs != refs || old.picked != picked;
}

enum _Align { left, right, center }
