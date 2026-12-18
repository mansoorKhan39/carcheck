import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Centres the content and stops it from getting too wide on big screens.
class ResponsiveBody extends StatelessWidget {
  const ResponsiveBody({super.key, required this.child, this.maxWidth = 1100});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// A soft white card: hairline outline and a gentle blurred shadow.
class ChunkyCard extends StatelessWidget {
  const ChunkyCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.hardShadow = true,
    this.radius = 28,
    this.glow,
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool hardShadow;
  final double radius;
  final Color? glow; // soft coloured light in the bottom-right corner

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: p.border, width: 1),
    );
    // On the dark theme a plain card is "glass": a faint white gradient over the page background.
    final glass = color == null && Theme.of(context).brightness == Brightness.dark;
    Widget inner = InkWell(
          onTap: onTap,
          child: glow == null
              ? Padding(padding: padding, child: child)
              : Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(1.05, 1.15),
                            radius: 1.1,
                            colors: [glow!.withAlpha(75), Colors.transparent],
                          ),
                        ),
                      ),
                    ),
                    Padding(padding: padding, child: child),
                  ],
                ),
        );
    if (glass) {
      inner = Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x2AFFFFFF), Color(0x0AFFFFFF)],
          ),
        ),
        child: inner,
      );
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: hardShadow ? [BoxShadow(color: p.shadow, offset: const Offset(0, 6), blurRadius: 18)] : null,
      ),
      child: Material(
        color: glass ? Colors.transparent : (color ?? p.surface),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: inner,
      ),
    );
  }
}

/// A rounded button with a soft shadow that shrinks slightly when you tap it.
/// Use `expand: true` only where the button gets a bounded width (a Column with stretch, or inside Expanded).
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color,
    this.textColor,
    this.busy = false,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? textColor;
  final bool busy;
  final bool expand;
  final bool compact;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final enabled = widget.onPressed != null && !widget.busy;
    final fill = enabled ? (widget.color ?? p.accent) : p.soft;
    final fg = enabled ? (widget.textColor ?? p.onAccent) : p.muted;
    final pressed = _down && enabled;

    final label = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: widget.compact ? 13 : 15),
    );
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.busy)
          SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
        else if (widget.icon != null)
          Icon(widget.icon, size: 20, color: fg),
        if (widget.busy || widget.icon != null) const SizedBox(width: 8),
        if (widget.expand) Flexible(child: label) else label,
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: pressed ? 0.97 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          margin: const EdgeInsets.only(bottom: 2),
          constraints: BoxConstraints(minHeight: widget.compact ? 42 : 56),
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 16 : 24, vertical: 10),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: (enabled && fill != p.surface) ? fill : p.border, width: 1),
            boxShadow: null,
          ),
          child: content,
        ),
        ),
      ),
    );
  }
}

/// A pill you can switch on and off (fuel, transmission).
class ChunkyChip extends StatelessWidget {
  const ChunkyChip({super.key, required this.label, required this.selected, required this.onTap, this.color});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final fill = selected ? (color ?? p.accent) : p.surface;
    final fg = selected ? p.onAccent : p.text;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.only(right: 2, bottom: 2),
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.border, width: 1),
            boxShadow: null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[Icon(Icons.check_rounded, size: 16, color: fg), const SizedBox(width: 6)],
              Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two or three choices side by side (Log in / Sign up, English / Roman Urdu).
class ChunkyToggle<T> extends StatelessWidget {
  const ChunkyToggle({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: p.border, width: 1),
      ),
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: values[i] == selected,
                label: labels[i],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(values[i]),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    alignment: Alignment.center,
                    constraints: const BoxConstraints(minHeight: 42),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    decoration: BoxDecoration(
                      color: values[i] == selected ? p.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: values[i] == selected ? p.onAccent : p.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A rubber stamp, slightly crooked, like it was pressed on the paper by hand.
class Stamp extends StatelessWidget {
  const Stamp({super.key, required this.text, required this.color, this.size = 28, this.angle = -0.07});

  final String text;
  final Color color;
  final double size;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: size * 0.5, vertical: size * 0.2),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text.toUpperCase(), style: displayStyle(size, color, spacing: 1)),
      ),
    );
  }
}

/// The car as a number plate. A plate is always cream and black, in light and dark mode.
class Plate extends StatelessWidget {
  const Plate({super.key, required this.year, required this.name, this.city});

  final int year;
  final String name;
  final String? city;

  static const Color _plate = Color(0xFFFFFBEA);
  static const Color _ink = Color(0xFF1D1A2F);

  Widget _screw() => Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFD9D3C0),
          border: Border.all(color: _ink, width: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = city;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _plate,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _ink, width: 2),
        boxShadow: [BoxShadow(color: p.shadow, offset: const Offset(0, 6), blurRadius: 18)],
      ),
      child: Row(
        children: [
          _screw(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c != null && c.isNotEmpty)
                  Text(
                    c.toUpperCase(),
                    style: const TextStyle(fontSize: 11, letterSpacing: 4, fontWeight: FontWeight.w800, color: _ink),
                  ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$year  ${name.toUpperCase()}', style: displayStyle(26, _ink, spacing: 1)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _screw(),
        ],
      ),
    );
  }
}

/// Logo and name.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.color, this.size = 22});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = color ?? p.text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size * 1.7,
          height: size * 1.7,
          decoration: BoxDecoration(
            color: p.accent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.border, width: 1),
          ),
          child: Icon(Icons.directions_car_filled_rounded, size: size, color: p.onAccent),
        ),
        SizedBox(width: size * 0.5),
        Text('CarCheck', style: displayStyle(size, c)),
        SizedBox(width: size * 0.3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: Plate._plate,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Plate._ink, width: 2),
          ),
          child: Text('PK', style: displayStyle(size * 0.6, Plate._ink)),
        ),
      ],
    );
  }
}

/// Our own title bar (instead of the stock AppBar).
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(hPad(context), 12, hPad(context), 8),
        child: Row(
          children: [
            if (onBack != null) ...[
              Semantics(
                button: true,
                label: 'Back',
                child: ChunkyCard(
                  radius: 23,
                  padding: EdgeInsets.zero,
                  onTap: onBack,
                  child: const SizedBox(width: 46, height: 46, child: Icon(Icons.arrow_back_rounded)),
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: displayStyle(22, p.text)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lays children out in 1, 2 or 3 columns depending on the width it gets.
class FieldGrid extends StatelessWidget {
  const FieldGrid({super.key, required this.children, this.minItemWidth = 250, this.spacing = 14});

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        var cols = (box.maxWidth / minItemWidth).floor();
        if (cols < 1) cols = 1;
        if (cols > 3) cols = 3;
        final itemWidth = (box.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final w in children) SizedBox(width: itemWidth, child: w)],
        );
      },
    );
  }
}

/// A dashed road line (used while waiting).
class RoadStripe extends StatelessWidget {
  const RoadStripe({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 8, width: double.infinity, child: CustomPaint(painter: _RoadPainter(color)));
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + 20, size.height / 2), paint);
      x += 38;
    }
  }

  @override
  bool shouldRepaint(covariant _RoadPainter oldDelegate) => oldDelegate.color != color;
}

/// A dialog that looks like our cards.
Future<T?> showChunkyDialog<T>(BuildContext context, {required Widget Function(BuildContext) builder}) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, minWidth: 320),
        child: ChunkyCard(padding: const EdgeInsets.all(20), child: builder(ctx)),
      ),
    ),
  );
}

Future<bool?> showChunkyConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool danger = false,
}) {
  return showChunkyDialog<bool>(
    context,
    builder: (ctx) {
      final p = Pal.of(ctx);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: displayStyle(22, p.text)),
          const SizedBox(height: 8),
          Text(body),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ChunkyButton(
                label: 'Cancel',
                compact: true,
                color: p.surface,
                textColor: p.text,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              const SizedBox(width: 12),
              ChunkyButton(
                label: confirmLabel,
                compact: true,
                color: danger ? p.chili : p.accent,
                textColor: danger ? Colors.white : p.onAccent,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ],
      );
    },
  );
}


/// The page background of the dark theme: grey light at the top, near-black in the middle, deep red at the bottom.
class Glow extends StatelessWidget {
  const Glow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness != Brightness.dark) return child;
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2C2C30), Color(0xFF161618), Color(0xFF0C0C0D), Color(0xFF220F11)],
                stops: [0, 0.34, 0.66, 1],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(1.05, 1.1),
                  radius: 0.95,
                  colors: [Color(0x66D3202B), Color(0x00D3202B)],
                ),
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.7, -1.15),
                  radius: 0.9,
                  colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// A round icon button (back, arrow, send).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.light = false, this.size = 46, this.label});

  final IconData icon;
  final VoidCallback? onTap;
  final bool light; // white circle with a dark icon
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: light ? Colors.white : p.surface,
            border: Border.all(color: light ? Colors.white : p.border, width: 1),
          ),
          child: Icon(icon, size: size * 0.46, color: light ? const Color(0xFF0B0B0C) : p.text),
        ),
      ),
    );
  }
}
