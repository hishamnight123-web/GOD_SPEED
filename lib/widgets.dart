import 'dart:math' as math;
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Responds the moment a finger lands, and lets go if the finger drags away.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child, this.label, this.scale = 0.97});
  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  final double scale;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false, _focus = false;
  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap?.call();
            return null;
          }),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _set(true) : null,
          onTapUp: enabled ? (_) => _set(false) : null,
          onTapCancel: () => _set(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down && !still ? widget.scale : 1,
            duration: Duration(milliseconds: _down ? 80 : 220),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: !enabled ? 0.4 : _down ? 0.7 : 1,
              duration: const Duration(milliseconds: 80),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: _focus ? Border.all(color: c(context, P.accent), width: 2) : null,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum Kind { filled, tinted, plain, destructive }

class Button extends StatelessWidget {
  const Button(this.text, {super.key, required this.onTap, this.icon, this.kind = Kind.filled, this.expand = false});
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final Kind kind;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final accent = c(context, kind == Kind.destructive ? P.bad : P.accent);
    final bg = switch (kind) {
      Kind.filled => accent,
      Kind.plain => const Color(0x00000000),
      _ => accent.withValues(alpha: 0.12),
    };
    final fg = kind == Kind.filled ? c(context, P.onAccent) : accent;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: kind == Kind.filled ? null : bg,
          gradient: kind == Kind.filled
              ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                  Color.lerp(accent, const Color(0xFFFFFFFF), 0.14)!,
                  accent,
                ])
              : null,
          borderRadius: BorderRadius.circular(16),
          border: kind == Kind.plain ? null : Border.all(color: accent.withValues(alpha: kind == Kind.filled ? 0.0 : 0.22)),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 8)],
            Flexible(child: Text(text, textAlign: TextAlign.center, style: t(context, Type.headline).copyWith(color: fg))),
          ],
        ),
      ),
    );
  }
}

class IconAction extends StatelessWidget {
  const IconAction(this.icon, this.label, this.onTap, {super.key});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        label: label,
        scale: 0.9,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, color: c(context, P.accent), size: 24)),
      );
}

/// The assistant entry point: two sparkles and "AI", so it reads as AI at a glance.
class AiButton extends StatelessWidget {
  const AiButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = c(context, P.accent);
    return Pressable(
      onTap: onTap,
      label: 'Ask the AI assistant',
      scale: 0.94,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(size: const Size.square(18), painter: _SparklePainter(accent)),
              const SizedBox(width: 6),
              ExcludeSemantics(child: Text('AI', style: t(context, Type.subhead, weight: FontWeight.w800).copyWith(color: accent))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.color);
  final Color color;

  Path _star(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = color;
    canvas.drawPath(_star(Offset(s.width * 0.40, s.height * 0.60), s.width * 0.40), p);
    canvas.drawPath(_star(Offset(s.width * 0.80, s.height * 0.22), s.width * 0.20), p);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}

/// A frosted card: translucent gradient, bright edge, soft shadow and generous curves.
/// [blur] also frosts whatever is behind it (used over the front page's snow).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.blur = false});
  final Widget child;
  final EdgeInsets padding;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final solid = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(24);
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: solid
            ? null
            : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: dark
                ? const [Color(0x24FFFFFF), Color(0x0DFFFFFF)]
                : const [Color(0xE6FFFFFF), Color(0xB3FFFFFF)]),
        color: solid ? c(context, P.card) : null,
        border: Border.all(color: dark ? const Color(0x2EFFFFFF) : const Color(0xCCFFFFFF), width: 1),
      ),
      child: Container(width: double.infinity, padding: padding, child: child),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: dark ? const Color(0x59000000) : const Color(0x143451D1), blurRadius: 28, offset: const Offset(0, 10)),
          BoxShadow(color: dark ? const Color(0x00000000) : const Color(0x0A000000), blurRadius: 3, offset: const Offset(0, 1)),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: blur && !solid ? BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: card) : card,
      ),
    );
  }
}

/// Inset grouped list.
class Group extends StatelessWidget {
  const Group({super.key, this.header, this.footer, this.blur = false, required this.children});
  final String? header, footer;
  final bool blur;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (header != null) Heading(header!),
        Panel(
          padding: EdgeInsets.zero,
          blur: blur,
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Container(height: 0.6, margin: const EdgeInsets.only(left: 16), color: c(context, P.separator)),
              children[i],
            ],
          ]),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(footer!, style: t(context, Type.footnote, color: P.secondary)),
          ),
      ]);
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: t(context, Type.title)))),
          ?trailing,
        ]),
      );
}

class Tile extends StatelessWidget {
  const Tile({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap});
  final String title;
  final String? subtitle;
  final Widget? leading, trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t(context, Type.body)),
            if (subtitle != null) Text(subtitle!, style: t(context, Type.footnote, color: P.secondary)),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        if (onTap != null) ...[
          const SizedBox(width: 6),
          Icon(CupertinoIcons.chevron_forward, size: 16, color: c(context, P.secondary)),
        ],
      ]),
    );
    return onTap == null ? body : Pressable(onTap: onTap, scale: 0.99, child: body);
  }
}

class Badge extends StatelessWidget {
  const Badge(this.text, this.color, {super.key, this.icon});
  final String text;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final fg = c(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: fg.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Text(text, style: t(context, Type.footnote, weight: FontWeight.w600).copyWith(color: fg)),
      ]),
    );
  }
}

class Initials extends StatelessWidget {
  const Initials(this.text, {super.key, this.size = 40});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c(context, P.accent)),
          child: Text(text,
              textScaler: TextScaler.noScaling,
              style: t(context, Type.headline, color: P.onAccent).copyWith(fontSize: size * 0.36)),
        ),
      );
}

/// Progress ring. The number inside repeats the value, so colour is never the only cue.
class Ring extends StatelessWidget {
  const Ring({super.key, required this.value, required this.center, this.size = 96, this.color = P.accent, this.label});
  final double value;
  final String center;
  final double size;
  final Color color;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label ?? center,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => CustomPaint(
            painter: _RingPainter(v, c(context, color), c(context, P.field), size * 0.1),
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: ExcludeSemantics(
                  child: Text(center,
                      textScaler: TextScaler.noScaling,
                      style: t(context, Type.title).copyWith(fontSize: size * 0.23)),
                ),
              ),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track, this.width);
  final double v, width;
  final Color color, track;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (v > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color || o.track != track;
}

/// Translucent material for floating bars only; solid when high contrast is on.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 28});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final solid = MediaQuery.highContrastOf(context);
    final base = c(context, P.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: solid ? 0 : 24, sigmaY: solid ? 0 : 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: base.withValues(alpha: solid ? 1 : 0.72),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: c(context, P.separator), width: 0.6),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Large-title page with a readable content width.
class LargePage extends StatelessWidget {
  const LargePage({super.key, required this.title, required this.children, this.actions = const [], this.onRefresh});
  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(16.0, (width - 900) / 2);
    return CupertinoPageScaffold(
      child: Stack(children: [
        const Positioned.fill(child: _SoftBackdrop()),
        CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            transitionBetweenRoutes: false,
            border: null,
            trailing: actions.isEmpty ? null : Row(mainAxisSize: MainAxisSize.min, children: actions),
          ),
          if (onRefresh != null) CupertinoSliverRefreshControl(onRefresh: onRefresh),
          SliverSafeArea(
            top: false,
            sliver: SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 12, side, 120),
              sliver: SliverList.separated(
                itemCount: children.length,
                separatorBuilder: (_, _) => const SizedBox(height: 20),
                itemBuilder: (_, i) => children[i],
              ),
            ),
          ),
        ],
        ),
      ]),
    );
  }
}

/// A still, quiet gradient behind every page, so the frosted cards have something to sit on.
class _SoftBackdrop extends StatelessWidget {
  const _SoftBackdrop();
  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark ? const [Color(0xFF101A3D), Color(0xFF05070F)] : const [Color(0xFFDDE6FA), Color(0xFFF2F3F7)],
            stops: const [0, 0.55],
          ),
        ),
      ),
    );
  }
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, this.message, {super.key, this.action});
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.all(28),
        child: Column(children: [
          Icon(icon, size: 40, color: c(context, P.secondary)),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: t(context, Type.headline)),
          const SizedBox(height: 4),
          Text(message, textAlign: TextAlign.center, style: t(context, Type.subhead, color: P.secondary)),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

class Field extends StatelessWidget {
  const Field(this.label, this.controller,
      {super.key, this.hint, this.obscure = false, this.keyboard, this.lines = 1, this.autofill, this.onSubmitted});
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboard;
  final int lines;
  final Iterable<String>? autofill;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: Text(label, style: t(context, Type.footnote, color: P.secondary, weight: FontWeight.w600))),
          const SizedBox(height: 6),
          Semantics(
            label: label,
            child: CupertinoTextField(
              controller: controller,
              placeholder: hint,
              obscureText: obscure,
              keyboardType: keyboard,
              autofillHints: autofill,
              autocorrect: false,
              minLines: lines,
              maxLines: obscure ? 1 : lines + (lines > 1 ? 2 : 0),
              onSubmitted: onSubmitted,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              style: t(context, Type.body),
              decoration: BoxDecoration(color: c(context, P.field), borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ]),
      );
}

/// A row that opens a list of choices.
class Choice<T> extends StatelessWidget {
  const Choice(this.label, {super.key, required this.value, required this.options, required this.name, required this.onChanged});
  final String label;
  final T value;
  final List<T> options;
  final String Function(T) name;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Pressable(
          onTap: () => showCupertinoModalPopup<void>(
            context: context,
            builder: (popup) => CupertinoActionSheet(
              title: Text(label),
              actions: [
                for (final o in options)
                  CupertinoActionSheetAction(
                    isDefaultAction: o == value,
                    onPressed: () {
                      Navigator.pop(popup);
                      onChanged(o);
                    },
                    child: Text(name(o)),
                  ),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(popup), child: const Text('Cancel')),
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: c(context, P.field), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Text(label, style: t(context, Type.subhead, color: P.secondary)),
              const SizedBox(width: 12),
              Expanded(child: Text(name(value), textAlign: TextAlign.end, style: t(context, Type.body))),
              const SizedBox(width: 6),
              Icon(CupertinoIcons.chevron_up_chevron_down, size: 14, color: c(context, P.secondary)),
            ]),
          ),
        ),
      );
}

/// Bottom sheet on phones, centred card on wide screens. Swipe the header down to close.
Future<T?> showSheet<T>(BuildContext context, String title, Widget Function(BuildContext) body) =>
    Navigator.of(context, rootNavigator: true).push<T>(PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: const Color(0x66000000),
      barrierLabel: 'Close',
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, _, _) => DefaultTextStyle(
          style: t(context, Type.body), child: _Sheet(title: title, child: Builder(builder: body))),
      transitionsBuilder: (context, a, _, child) {
        if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: a, child: child);
        final curved = CurvedAnimation(parent: a, curve: Curves.fastEaseInToSlowEaseOut, reverseCurve: Curves.easeInCubic);
        return SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved), child: child);
      },
    ));

/// The sheet's frosted surface.
class _SheetGlass extends StatelessWidget {
  const _SheetGlass({required this.radius, required this.child});
  final BorderRadius radius;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final solid = MediaQuery.highContrastOf(context);
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: c(context, P.background).withValues(alpha: solid ? 1 : 0.86),
        borderRadius: radius,
        border: Border.all(color: dark ? const Color(0x2EFFFFFF) : const Color(0xCCFFFFFF)),
      ),
      child: SizedBox(width: double.infinity, child: child),
    );
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 40, offset: Offset(0, 12))]),
      child: ClipRRect(
        borderRadius: radius,
        child: solid ? surface : BackdropFilter(filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30), child: surface),
      ),
    );
  }
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SingleTickerProviderStateMixin {
  late final _drag = AnimationController.unbounded(vsync: this);
  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final wide = media.size.width >= 700;
    final header = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _drag.stop(),
      onVerticalDragUpdate: (d) => _drag.value = math.max(0, _drag.value + d.delta.dy),
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (_drag.value + v * 0.2 > 140) {
          Navigator.pop(context);
        } else {
          _drag.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
        child: Column(children: [
          Container(width: 36, height: 5, decoration: BoxDecoration(color: c(context, P.separator), borderRadius: BorderRadius.circular(3))),
          Row(children: [
            Expanded(child: Semantics(header: true, child: Text(widget.title, style: t(context, Type.title)))),
            IconAction(CupertinoIcons.xmark_circle_fill, 'Close', () => Navigator.pop(context)),
          ]),
        ]),
      ),
    );
    return AnimatedBuilder(
      animation: _drag,
      builder: (context, child) => Transform.translate(offset: Offset(0, _drag.value), child: child),
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom + (wide ? 24 : 0), top: media.padding.top + 12),
        child: Align(
          alignment: wide ? Alignment.center : Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _SheetGlass(
              radius: wide ? BorderRadius.circular(30) : const BorderRadius.vertical(top: Radius.circular(30)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                header,
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + media.padding.bottom),
                    child: SizedBox(width: double.infinity, child: widget.child),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

void toast(BuildContext context, String message, {bool error = false}) =>
    _showToast(Navigator.of(context, rootNavigator: true).overlay!, message, error);

void _showToast(OverlayState overlay, String message, bool error) {
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 10,
      child: Center(
        child: Semantics(
          liveRegion: true,
          child: Glass(
            radius: 22,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(error ? CupertinoIcons.exclamationmark_circle_fill : CupertinoIcons.checkmark_circle_fill,
                    color: c(context, error ? P.bad : P.good), size: 20),
                const SizedBox(width: 10),
                Flexible(child: Text(message, style: t(context, Type.subhead, weight: FontWeight.w600))),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  Future.delayed(Duration(seconds: error ? 5 : 2), () {
    entry.remove();
    entry.dispose();
  });
}

/// Runs work and reports the outcome. Returns true on success.
Future<bool> attempt(BuildContext context, Future<void> Function() work, [String? success]) async {
  // Held up front: the calling screen may be gone by the time work finishes.
  final overlay = Navigator.of(context, rootNavigator: true).overlay!;
  void report(String m, {bool error = false}) {
    if (overlay.mounted) _showToast(overlay, m, error);
  }

  try {
    await work();
    if (success != null) report(success);
    return true;
  } catch (e) {
    debugPrint('$e');
    report('$e', error: true);
    return false;
  }
}

Future<bool> confirm(BuildContext context, String title, String message, String action) async =>
    await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// A one-field form in a sheet. Returns the trimmed text.
Future<String?> askText(BuildContext context, String title, String label, {String initial = '', int lines = 1}) {
  final field = TextEditingController(text: initial);
  return showSheet<String>(
    context,
    title,
    (sheet) => Column(children: [
      Field(label, field, lines: lines),
      Button('Save', expand: true, onTap: () {
        if (field.text.trim().isNotEmpty) Navigator.pop(sheet, field.text.trim());
      }),
    ]),
  );
}

/// One or more files, read into memory. Empty when the picker is cancelled.
Future<List<(String, Uint8List)>> pickMany() async {
  final files = await FilePicker.pickFiles();
  return [for (final f in files) (f.name, await f.readAsBytes())];
}

Future<(String, Uint8List)?> pickFile({List<String>? extensions}) async {
  final files = await FilePicker.pickFiles(
      type: extensions == null ? FileType.any : FileType.custom, allowedExtensions: extensions);
  if (files.isEmpty) return null;
  return (files.first.name, await files.first.readAsBytes());
}

/// Downloads on the web; opens the system "Save to" screen on Android.
Future<void> saveFile(BuildContext context, String name, Uint8List bytes) async {
  final uri = await FilePicker.saveFile(fileName: name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_'), bytes: bytes);
  if (context.mounted && (kIsWeb || uri != null)) toast(context, kIsWeb ? 'Downloaded $name' : 'Saved $name');
}
