import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Width breakpoints.
bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 1000;
bool isPhone(BuildContext c) => MediaQuery.sizeOf(c).width < 640;

/// Page padding that shrinks on phones.
EdgeInsets pagePad(BuildContext c) => isPhone(c) ? const EdgeInsets.all(12) : const EdgeInsets.all(24);

void toast(BuildContext context, String msg, {bool bad = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: bad ? Fcp.bad : Fcp.text,
    duration: const Duration(seconds: 3),
  ));
}

Future<bool> confirm(BuildContext context, String title, String body, {String yes = 'Yes', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Fcp.bad) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r == true;
}

/// Title row at the top of a page: title, a line under it, and buttons on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Fcp.text)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: TextStyle(fontSize: 14, color: Fcp.muted)),
        ],
      ],
    );
    if (actions.isEmpty) return head;
    if (isPhone(context)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        head,
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: actions),
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: head),
      Wrap(spacing: 8, runSpacing: 8, children: actions),
    ]);
  }
}

/// A white card with an optional title bar.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Fcp.line))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Fcp.text)),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!, style: TextStyle(fontSize: 12.5, color: Fcp.muted)),
                      ),
                  ]),
                ),
                if (trailing != null) trailing!,
              ]),
            ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// One number with a label, for the row of figures at the top of a page.
class Kpi extends StatelessWidget {
  const Kpi({super.key, required this.label, required this.value, this.note, this.icon, this.tone});
  final String label;
  final String value;
  final String? note;
  final IconData? icon;

  /// null = neutral; Fcp.bad / Fcp.good / Fcp.warn colour the value.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: Fcp.muted),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: Fcp.muted, fontWeight: FontWeight.w500)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: tone ?? Fcp.text)),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Fcp.muted)),
          ],
        ]),
      ),
    );
  }
}

/// Lays children out in a grid that fits the width: [min] px per cell at least.
class AutoGrid extends StatelessWidget {
  const AutoGrid({super.key, required this.children, this.min = 200, this.gap = 12});
  final List<Widget> children;
  final double min;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, box) {
      final cols = ((box.maxWidth + gap) / (min + gap)).floor().clamp(1, 6);
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }
}

/// Small coloured label: OK, Over limit, Waiting...
enum Tone { neutral, good, bad, warn, info }

(Color, Color) toneColors(Tone t) => switch (t) {
      Tone.good => (Fcp.good, Fcp.goodSoft),
      Tone.bad => (Fcp.bad, Fcp.badSoft),
      Tone.warn => (Fcp.warn, Fcp.warnSoft),
      Tone.info => (Fcp.info, Fcp.infoSoft),
      Tone.neutral => (Fcp.muted, Fcp.bg),
    };

/// Small coloured label: OK, Over limit, Waiting...
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.tone = Tone.neutral, this.icon});
  const Tag.good(this.text, {super.key, this.icon}) : tone = Tone.good;
  const Tag.bad(this.text, {super.key, this.icon}) : tone = Tone.bad;
  const Tag.warn(this.text, {super.key, this.icon}) : tone = Tone.warn;
  const Tag.info(this.text, {super.key, this.icon}) : tone = Tone.info;

  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (color, soft) = toneColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action});
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: Fcp.bg, shape: BoxShape.circle),
          child: Icon(icon, color: Fcp.muted),
        ),
        const SizedBox(height: 12),
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Fcp.text)),
        if (body != null) ...[
          const SizedBox(height: 6),
          Text(body!, textAlign: TextAlign.center, style: TextStyle(color: Fcp.muted, fontSize: 13.5)),
        ],
        if (action != null) ...[const SizedBox(height: 14), action!],
      ]),
    );
  }
}

/// Coloured strip for a message across the top of a card or page.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.tone = Tone.info, this.icon = Icons.info_outline});
  const Notice.bad(this.text, {super.key, this.icon = Icons.error_outline}) : tone = Tone.bad;
  final String text;
  final Tone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final (color, soft) = toneColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13.5))),
      ]),
    );
  }
}

/// A simple table: header row and data rows, scrolling sideways on narrow screens.
/// Columns have flex widths; on phones each row can be replaced by [phoneRow].
class SimpleTable extends StatelessWidget {
  const SimpleTable({
    super.key,
    required this.columns,
    required this.rows,
    this.flex,
    this.numeric = const {},
    this.onTap,
    this.minWidth = 640,
  });

  final List<String> columns;
  final List<List<Widget>> rows;
  final List<int>? flex;

  /// column indexes aligned right
  final Set<int> numeric;
  final void Function(int row)? onTap;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, box) {
      final width = box.maxWidth < minWidth ? minWidth : box.maxWidth;
      Widget cell(Widget w, int i) => Expanded(
            flex: flex != null && i < flex!.length ? flex![i] : 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Align(alignment: numeric.contains(i) ? Alignment.centerRight : Alignment.centerLeft, child: w),
            ),
          );
      final table = SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            color: Fcp.head,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              for (var i = 0; i < columns.length; i++)
                cell(
                  Text(columns[i].toUpperCase(),
                      style: TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w600, color: Fcp.muted, letterSpacing: 0.4)),
                  i,
                ),
            ]),
          ),
          for (var r = 0; r < rows.length; r++)
            InkWell(
              onTap: onTap == null ? null : () => onTap!(r),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Fcp.line))),
                child: Row(children: [
                  for (var i = 0; i < rows[r].length; i++)
                    cell(DefaultTextStyle.merge(style: TextStyle(fontSize: 13.5, color: Fcp.text), child: rows[r][i]), i),
                ]),
              ),
            ),
        ]),
      );
      if (width > box.maxWidth) {
        return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);
      }
      return table;
    });
  }
}

/// Label above a field, as in most office software.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child, this.help});
  final String label;
  final Widget child;
  final String? help;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Fcp.text)),
      const SizedBox(height: 6),
      child,
      if (help != null) ...[
        const SizedBox(height: 4),
        Text(help!, style: TextStyle(fontSize: 12, color: Fcp.muted)),
      ],
    ]);
  }
}

/// Spinner in the middle of a box.
class Busy extends StatelessWidget {
  const Busy({super.key, this.height = 160});
  final double height;
  @override
  Widget build(BuildContext context) =>
      SizedBox(height: height, child: const Center(child: CircularProgressIndicator(strokeWidth: 2.5)));
}

/// Wraps a page body: scrolls, pads, and keeps content from getting too wide on big screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 1280});
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: pagePad(context),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

/// Round initials, for people.
class Avatar extends StatelessWidget {
  const Avatar(this.initials, {super.key, this.size = 32, this.dark = false});
  final String initials;
  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: dark ? Fcp.navyActive : Fcp.primarySoft, shape: BoxShape.circle),
      child: Text(initials,
          style: TextStyle(
              fontSize: size * 0.38, fontWeight: FontWeight.w700, color: dark ? Colors.white : Fcp.primary)),
    );
  }
}
