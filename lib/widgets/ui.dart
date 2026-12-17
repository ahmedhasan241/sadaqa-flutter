import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'feature_glyph.dart';
import 'motion.dart';

/// Scrolling page with the standard padding and spacing between children (same as RN `Screen`).
class AppPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final bool scroll;
  final Widget? body;
  const AppPage({super.key, required this.title, this.children = const [], this.actions, this.scroll = true, this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: body ??
          ListView.separated(
            padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, 48),
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(height: S.md),
            // Every screen opens with the same gentle, staggered entrance as the RN app.
            itemBuilder: (_, i) => FadeIn(index: i, child: children[i]),
          ),
    );
  }
}

/// White surface with a soft shadow; pressable when [onTap] is set.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  /// A band of light sweeps across now and then, for the cards that matter most.
  final bool shine;
  final Gradient? gradient;
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(S.lg), this.color, this.shine = false, this.gradient});

  @override
  Widget build(BuildContext context) {
    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      clipBehavior: shine ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: color ?? C.card,
        gradient: gradient,
        borderRadius: BorderRadius.circular(R.card),
        // v1.32: a hairline edge on both themes and a very soft lift (none on dark, where it can't be seen).
        border: gradient == null ? Border.all(color: C.hairline) : null,
        boxShadow: C.dark ? null : cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(R.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.card),
          onTap: onTap,
          splashColor: C.primary.withValues(alpha: 0.06),
          highlightColor: C.primary.withValues(alpha: 0.03),
          child: shine ? Stack(children: [const Shine(everyMs: 5200, opacity: 0.5), Padding(padding: padding, child: child)]) : Padding(padding: padding, child: child),
        ),
      ),
    );
    // Pressable cards shrink a touch under the finger, like PressableScale in the RN app.
    return onTap == null ? box : PressScale(scale: 0.985, child: box);
  }
}

/// Section heading: a short gold bar, the title, and an optional action pill on the other side.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.text, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: S.md),
      child: Row(children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: const LinearGradient(colors: G.gold, begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        ),
        const SizedBox(width: S.sm + 2),
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18.5, height: 1.4))),
        if (action != null)
          PressScale(
            onTap: onAction,
            scale: 0.94,
            child: Container(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 6, top: 3, bottom: 3),
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(action!, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                Icon(Icons.chevron_right_rounded, color: C.primary, size: 18),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Gradient banner at the top of a section: kicker, title, subtitle and stat pills.
class HeroBanner extends StatelessWidget {
  final String title;
  final String? kicker, subtitle;
  final IconData? icon;
  final List<(int, String)> stats;
  /// The banner's gradient; by default the main one, in the colours of the part of the day.
  final List<Color>? colors;
  final Widget? child;
  const HeroBanner({super.key, required this.title, this.kicker, this.subtitle, this.icon, this.stats = const [], this.colors, this.child});

  @override
  Widget build(BuildContext context) {
    final colors = this.colors ?? G.primary;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(R.xl),
        boxShadow: raisedShadow,
      ),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.07)))),
        const Shine(everyMs: 5500, opacity: 0.22),
        // A soft light blob, like the RN banners' Blobs.
        PositionedDirectional(start: -40, bottom: -50, child: Container(width: 160, height: 160, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.06)))),
        if (icon != null)
          PositionedDirectional(
            end: 12,
            top: 12,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.7, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Float(distance: 5, ms: 4000, child: Icon(icon, size: 64, color: Colors.white.withValues(alpha: 0.22))),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(S.xl, S.lg + 2, S.xl, S.lg + 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (kicker != null) Text(kicker!, style: TextStyle(color: C.goldLight, fontWeight: FontWeight.w700, fontSize: 12.5)),
            Padding(
              padding: EdgeInsetsDirectional.only(end: icon != null ? 70 : 0),
              // One line always: a long title shrinks a little instead of breaking in two.
              child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(title, maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 22, height: 1.5))),
            ),
            if (subtitle != null)
              Padding(
                padding: EdgeInsetsDirectional.only(end: icon != null ? 70 : 0, top: 2),
                child: Text(subtitle!, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5, height: 1.6)),
              ),
            if (stats.isNotEmpty) ...[
              const SizedBox(height: S.sm),
              Wrap(spacing: 5, runSpacing: 5, children: [
                for (final s in stats)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${toAr(s.$1)} ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                      TextSpan(text: s.$2, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11.5)),
                    ])),
                  ),
              ]),
            ],
            if (child != null) ...[const SizedBox(height: S.md), child!],
          ]),
        ),
      ]),
    );
  }
}

/// Round, softly tinted icon holder.
class IconCircle extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color, bg;

  /// v1.62.3: the real-shape drawing to show instead of [icon] (see [glyphFor]); by default the one for the icon.
  final String? glyph;

  /// v1.62.6: a tile's press (0 → 1), played by the picture as a gleam and a hop.
  final Animation<double>? pulse;
  const IconCircle(this.icon, {super.key, this.size = 44, this.color, this.bg, this.glyph, this.pulse});
  @override
  Widget build(BuildContext context) {
    final g = glyph ?? glyphFor(icon: icon);
    // v1.62.6: the picture, when the shape has one; greyed out where the muted colour marks a feature switched off.
    if (FeaturePicture.has(g)) return FeaturePicture(g!, size: size, pulse: pulse, dimmed: color == C.muted);
    final ink = color ?? C.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg ?? C.primarySoft, borderRadius: BorderRadius.circular(size * 0.34)),
      alignment: Alignment.center,
      child: g == null ? Icon(icon, size: size * 0.5, color: ink) : FeatureGlyph(g, size: size * 0.64, color: ink, accent: ink == C.gold ? C.primary : C.gold),
    );
  }
}

/// Square shortcut: icon + short label (3 per row on phones).
/// Labels of the tiles opened last (Store recentTiles), newest first: «آخر ما فتحته» in «المزيد».
final recentTiles = ValueNotifier<List<String>>(const []);

/// How often each tile was opened (Store tileUses), so a grid with `byUse` puts the most used first.
final tileUses = <String, int>{};

/// A tile's usage key: its label without counters such as «صلواتي ٣/٥».
String tileKey(String label) => label.replaceAll(RegExp('[0-9٠-٩/]'), '').trim();

Future<void> loadRecentTiles() async {
  recentTiles.value = (await Store.get<List>('recentTiles', const [])).whereType<String>().toList();
  final m = await Store.get<Map>('tileUses', const {});
  tileUses
    ..clear()
    ..addAll({for (final e in m.entries) if (e.value is num) '${e.key}': (e.value as num).toInt()});
}

void _noteRecent(String label) {
  final l = [label, ...recentTiles.value.where((x) => x != label)].take(20).toList();
  recentTiles.value = l;
  Store.set('recentTiles', l);
  final k = tileKey(label);
  tileUses[k] = (tileUses[k] ?? 0) + 1;
  Store.set('tileUses', tileUses);
}

class Tile extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? tint, bg;
  /// When set, the icon sits on a colourful gradient square instead of a tinted circle.
  final List<Color>? colors;
  const Tile({super.key, required this.icon, required this.label, required this.onTap, this.tint, this.bg, this.colors});
  @override
  State<Tile> createState() => _TileState();
}

class _TileState extends State<Tile> with SingleTickerProviderStateMixin {
  // The icon gives a happy little wiggle and hop when the tile is touched.
  late final AnimationController w = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void dispose() {
    w.dispose();
    super.dispose();
  }

  void _tap() {
    _noteRecent(widget.label);
    widget.onTap();
  }

  Widget _wiggle(Widget icon) => AnimatedBuilder(
        animation: w,
        child: icon,
        builder: (_, c) {
          final t = Curves.easeOutQuad.transform(w.value);
          final hop = t < 0.3 ? -5 * t / 0.3 : (t < 0.7 ? -5 * (0.7 - t) / 0.4 : 0.0);
          final rot = w.value == 0 || w.value == 1 ? 0.0 : math.sin(t * math.pi * 4) * (1 - t) * 0.21;
          return Transform.translate(offset: Offset(0, hop), child: Transform.rotate(angle: rot, child: c));
        },
      );

  @override
  Widget build(BuildContext context) {
    final panel = _TilePanel.of(context);
    if (panel != null) return _flat(context, panel.columns);
    final g = glyphFor(label: widget.label, icon: widget.icon);
    final pic = FeaturePicture.has(g);
    final icon = widget.colors != null
        ? GradientIcon(widget.icon, widget.colors!, size: 44, glyph: g, pulse: pic ? w : null)
        : IconCircle(widget.icon, color: widget.tint, bg: widget.bg, glyph: g, pulse: pic ? w : null);
    // Every tile has the same shape: the icon at a fixed spot on top and a one-line label (a long
    // one shrinks to fit rather than wrapping), so icons and labels line up across the grid.
    const fontSize = 12.5, lineHeight = 1.45;
    final labelBox = MediaQuery.textScalerOf(context).scale(fontSize) * lineHeight + 2;
    return Listener(
      onPointerDown: (_) => MediaQuery.of(context).disableAnimations ? null : w.forward(from: 0),
      child: AppCard(
      onTap: _tap,
      padding: const EdgeInsets.fromLTRB(S.xs, S.md + 2, S.xs, S.md),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        pic ? icon : _wiggle(icon),
        const SizedBox(height: S.sm),
        SizedBox(
          height: labelBox,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: fontSize, height: lineHeight),
            ),
          ),
        ),
      ]),
      ),
    );
  }

  /// v1.32: no card of its own — a bright icon squircle and a one-line label sitting on the grid's panel.
  Widget _flat(BuildContext context, int columns) {
    final size = columns >= 4 ? 46.0 : 52.0;
    final g = glyphFor(label: widget.label, icon: widget.icon);
    final pic = FeaturePicture.has(g);
    final icon = widget.colors != null
        ? GradientIcon(widget.icon, widget.colors!, size: size, glyph: g, pulse: pic ? w : null)
        : IconCircle(widget.icon, size: size, color: widget.tint, bg: widget.bg, glyph: g, pulse: pic ? w : null);
    const fontSize = 12.0, lineHeight = 1.45;
    final labelBox = MediaQuery.textScalerOf(context).scale(fontSize) * lineHeight + 2;
    return Listener(
      onPointerDown: (_) => MediaQuery.of(context).disableAnimations ? null : w.forward(from: 0),
      child: PressScale(
        scale: 0.93,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(R.tile),
          child: InkWell(
            borderRadius: BorderRadius.circular(R.tile),
            onTap: _tap,
            splashColor: C.primary.withValues(alpha: 0.07),
            highlightColor: C.primary.withValues(alpha: 0.04),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, S.sm, 2, S.sm - 2),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                pic ? icon : _wiggle(icon),
                const SizedBox(height: S.sm - 1),
                SizedBox(
                  height: labelBox,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(widget.label, textAlign: TextAlign.center, maxLines: 1, softWrap: false, style: TextStyle(fontWeight: FontWeight.w700, fontSize: fontSize, height: lineHeight, color: C.text)),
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

/// Tells the [Tile]s of a grid that they sit on one shared panel, so they drop their own cards.
class _TilePanel extends InheritedWidget {
  final int columns;
  const _TilePanel({required this.columns, required super.child});
  static _TilePanel? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_TilePanel>();
  @override
  bool updateShouldNotify(_TilePanel old) => old.columns != columns;
}

/// Grid of [Tile]s, 3 per row, all the same width; tiles in a row share one height. A last row
/// that is not full is centred instead of hugging one side.
class TileGrid extends StatefulWidget {
  final List<Widget> tiles;
  final int columns;
  /// Keeps a busy screen simple: only this many tiles at first, the rest behind «عرض المزيد».
  final int? limit;
  /// Remembers an unfolded grid while the app runs (e.g. 'more-quran').
  final String? id;
  /// Puts the tiles opened most often first (ties keep their order); the order is taken once when
  /// the grid appears, so tiles never jump around under the finger.
  final bool byUse;
  /// v1.32: the tiles share one card ("panel") instead of a card each. Defaults to on when every
  /// child is a plain [Tile]; grids of custom cards keep their own cards.
  final bool? panel;
  const TileGrid(this.tiles, {super.key, this.columns = 3, this.limit, this.id, this.byUse = false, this.panel});
  @override
  State<TileGrid> createState() => _TileGridState();
}

class _TileGridState extends State<TileGrid> {
  static final _open = <String>{};
  late bool open = widget.id != null && _open.contains(widget.id);
  bool animate = false;
  late final Map<String, int> _uses = Map.of(tileUses);

  int _use(Widget t) => t is Tile ? (_uses[tileKey(t.label)] ?? 0) : 0;
  static const _cardGap = S.sm + 2;
  bool get _panel => widget.panel ?? widget.tiles.every((t) => t is Tile);
  double get gap => _panel ? 2 : _cardGap;
  double get _rowGap => _panel ? S.xs : _cardGap;

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() {
      open = !open;
      animate = open;
      if (widget.id case final id?) open ? _open.add(id) : _open.remove(id);
    });
    // Folding a long grid away must not leave the reader stranded further down the page.
    if (!open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final box = context.findRenderObject();
        if (box != null) Scrollable.maybeOf(context)?.position.ensureVisible(box, alignment: 0.1, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
      });
    }
  }

  Widget _rows(List<Widget> tiles, double w, {bool reveal = false}) {
    final columns = widget.columns;
    return Column(children: [
      for (var r = 0; r < tiles.length; r += columns) ...[
        if (r > 0) SizedBox(height: _rowGap),
        IntrinsicHeight(
          child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var k = 0; k < columns && r + k < tiles.length; k++) ...[
              if (k > 0) SizedBox(width: gap),
              // Tiles arrive one after another, like a little wave across the grid.
              SizedBox(width: w, child: FadeIn(index: r + k, always: reveal, child: tiles[r + k])),
            ],
          ]),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final columns = widget.columns;
    var tiles = widget.tiles;
    if (widget.byUse && _uses.isNotEmpty) {
      final order = [for (var i = 0; i < tiles.length; i++) i]..sort((a, b) {
          final d = _use(tiles[b]).compareTo(_use(tiles[a]));
          return d != 0 ? d : a.compareTo(b);
        });
      tiles = [for (final i in order) tiles[i]];
    }
    final limit = widget.limit;
    // Fold only when it hides at least a whole row; hiding one tile would just be a chore.
    final fold = limit != null && tiles.length - limit >= columns;
    final grid = LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - gap * (columns - 1)) / columns;
      if (!fold) return _rows(tiles, w);
      final rest = tiles.length - limit;
      return Column(children: [
        _rows(tiles.sublist(0, limit), w),
        AnimatedSize(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open ? Padding(padding: EdgeInsets.only(top: _rowGap), child: _rows(tiles.sublist(limit), w, reveal: animate)) : const SizedBox(width: double.infinity),
        ),
        SizedBox(height: _panel ? S.xs : S.sm + 2),
        Semantics(
          button: true,
          child: PressScale(
            onTap: _toggle,
            scale: 0.95,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 8),
              decoration: BoxDecoration(
                color: open ? C.card : C.primarySoft,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: open ? C.hairline : C.primary.withValues(alpha: 0.18)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(open ? 'عرض أقل' : 'عرض المزيد (${toAr(rest)})', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(width: 4),
                AnimatedRotation(turns: open ? 0.5 : 0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutBack, child: Icon(Icons.keyboard_arrow_down_rounded, color: C.primary, size: 22)),
              ]),
            ),
          ),
        ),
      ]);
    });
    if (!_panel) return grid;
    return Container(
      padding: const EdgeInsets.fromLTRB(S.sm, S.md, S.sm, S.sm),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(R.card),
        border: Border.all(color: C.hairline),
        boxShadow: C.dark ? null : cardShadow,
      ),
      child: _TilePanel(columns: columns, child: grid),
    );
  }
}

/// Pills on one line that scrolls sideways (never wraps), like the RN ChipBar.
class ChipBar<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T? value;
  final ValueChanged<T> onChanged;
  final Color? fill;
  const ChipBar({super.key, required this.items, required this.value, required this.onChanged, this.fill});

  /// «لوالديك · ١٥», «الكل (٣٠)», «المحفوظات ٤» → label and count: the count is drawn as a small badge,
  /// since an Arabic-Indic number beside «·» reads as one more digit («١٥ ·» looks like «١٥٠»).
  static final _count = RegExp(r'^(.*?\S)\s*(?:[·،]\s*|\(\s*)?([٠-٩]+)\)?$');
  static final _digits = RegExp(r'^[٠-٩\s]+$');

  @override
  Widget build(BuildContext context) {
    // Taller with a larger system / app text size, so the labels are never clipped.
    final h = math.max(38.0, MediaQuery.textScalerOf(context).scale(13) + 22);
    return SizedBox(
      height: h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final (v, label) = items[i];
          final on = v == value;
          final m = _count.firstMatch(label);
          final counted = m != null && !_digits.hasMatch(m[1]!);
          return _KeepVisible(
            on: on,
            child: PressScale(
              scale: 0.94,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(v);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                padding: EdgeInsetsDirectional.only(start: 14, end: counted ? 8 : 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: on ? LinearGradient(colors: G.primary) : null,
                  color: on ? null : (fill ?? C.card),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: on ? C.primary : C.border),
                  boxShadow: on ? const [BoxShadow(color: Color(0x1F2A3514), blurRadius: 8, offset: Offset(0, 3))] : null,
                ),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(fontFamily: F.ui, fontWeight: on ? FontWeight.w700 : FontWeight.w600, fontSize: 13, color: on ? Colors.white : C.text),
                  child: counted
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(m[1]!),
                          const SizedBox(width: 6),
                          Container(
                            constraints: const BoxConstraints(minWidth: 22),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: on ? Colors.black.withValues(alpha: 0.2) : C.primarySoft, borderRadius: BorderRadius.circular(99)),
                            child: Text(m[2]!, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: on ? Colors.white : C.primary, height: 1.7)),
                          ),
                        ])
                      : Text(label),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Glides the selected chip into view (centre of the bar) when it becomes selected.
class _KeepVisible extends StatefulWidget {
  final bool on;
  final Widget child;
  const _KeepVisible({required this.on, required this.child});
  @override
  State<_KeepVisible> createState() => _KeepVisibleState();
}

class _KeepVisibleState extends State<_KeepVisible> {
  void _show(Duration d) => WidgetsBinding.instance.addPostFrameCallback((_) {
        // Only the chip bar's own sideways list moves — never the page around it.
        final ro = mounted ? context.findRenderObject() : null;
        final pos = mounted ? Scrollable.maybeOf(context)?.position : null;
        if (ro != null && pos != null && ro.attached) pos.ensureVisible(ro, alignment: 0.5, duration: d, curve: Curves.easeOutCubic);
      });

  @override
  void initState() {
    super.initState();
    if (widget.on) _show(Duration.zero);
  }

  @override
  void didUpdateWidget(_KeepVisible old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) _show(const Duration(milliseconds: 380));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A row in a settings card: label + optional subtitle + switch.
class SwitchRow extends StatelessWidget {
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SwitchRow({super.key, required this.label, this.sub, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          if (sub != null) Text(sub!, style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.6)),
        ]),
      ),
      Switch(value: value, onChanged: onChanged),
    ]);
  }
}

/// Primary / outline buttons.
class AppButton extends StatelessWidget {
  final String title;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outline;
  final Color? color;
  /// Puts the icon after the label, e.g. «التالي ←» so a «next» arrow leads the way (RTL: to the left).
  final bool iconEnd;
  const AppButton(this.title, {super.key, this.onPressed, this.icon, this.outline = false, this.color, this.iconEnd = false});
  @override
  Widget build(BuildContext context) {
    // Filled buttons always use a deep fill, so the white label reads on both themes.
    final color = outline ? (this.color ?? C.primary) : C.fill(this.color ?? C.primary);
    final style = outline
        ? OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: C.hairline, width: 1.2),
            backgroundColor: C.card,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.button)),
            textStyle: const TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 15),
          )
        : FilledButton.styleFrom(
            backgroundColor: color,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.button)),
            textStyle: const TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 15),
          );
    // One line always (the user asked that no button name wraps): a long name is cut with …
    final child = icon == null
        ? Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (!iconEnd) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
            Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (iconEnd) ...[const SizedBox(width: 8), Icon(icon, size: 18)],
          ]);
    final tap = onPressed == null
        ? null
        : () {
            HapticFeedback.lightImpact();
            onPressed!();
          };
    return PressScale(
      scale: 0.97,
      child: outline ? OutlinedButton(onPressed: tap, style: style, child: child) : FilledButton(onPressed: tap, style: style, child: child),
    );
  }
}

/// «السابق / التالي» under a page that has neighbours. Each side shows a small «السابق» or «التالي» over the
/// name of the page it opens, on one line (cut with … when long), so both sides keep one height whatever the
/// names. A side with nothing to open ([onPrev] or [onNext] null) is left empty.
class PrevNextBar extends StatelessWidget {
  final String? prevTitle, nextTitle;
  final VoidCallback? onPrev, onNext;
  final String prevLabel, nextLabel;
  const PrevNextBar({super.key, this.prevTitle, this.onPrev, this.nextTitle, this.onNext, this.prevLabel = 'السابق', this.nextLabel = 'التالي'});

  Widget _side({required bool next, required String label, String? title, required VoidCallback onTap}) {
    final fg = next ? Colors.white : C.primary;
    final arrow = Icon(next ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded, size: 19, color: fg);
    final t = (title ?? '').trim();
    return PressScale(
      scale: 0.97,
      child: Material(
        color: next ? C.fill(C.primary) : C.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(R.button),
          side: next ? BorderSide.none : BorderSide(color: C.hairline, width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              if (!next) ...[arrow, const SizedBox(width: 8)],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: next ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontFamily: F.ui, fontSize: 12, fontWeight: FontWeight.w600, color: next ? Colors.white70 : C.muted)),
                    if (t.isNotEmpty)
                      Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: F.ui, fontSize: 14.5, fontWeight: FontWeight.w800, color: fg)),
                  ],
                ),
              ),
              if (next) ...[const SizedBox(width: 8), arrow],
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: onPrev == null ? const SizedBox() : _side(next: false, label: prevLabel, title: prevTitle, onTap: onPrev!)),
          const SizedBox(width: S.sm),
          Expanded(child: onNext == null ? const SizedBox() : _side(next: true, label: nextLabel, title: nextTitle, onTap: onNext!)),
        ]),
      );
}

TextStyle get mutedStyle => TextStyle(color: C.muted, fontSize: 13, height: 1.6);
const bodyStyle = TextStyle(fontSize: 15.5, height: 1.8);
TextStyle get serifStyle => TextStyle(fontFamily: F.serif, fontSize: 21, height: 1.9, color: C.text);
TextStyle get quranStyle => TextStyle(fontFamily: F.quran, fontSize: 23, height: 2.1, color: C.dark ? const Color(0xFFEDEFEA) : const Color(0xFF1B1B1B));

/// Ionicons names used in the data → Material icons.
IconData iconFor(String? name) => switch (name) {
      'sunny' || 'sunny-outline' => Icons.wb_sunny_rounded,
      'moon' || 'moon-outline' => Icons.nightlight_round,
      'bed' => Icons.bed_rounded,
      'book' || 'book-outline' => Icons.menu_book_rounded,
      'water' => Icons.water_drop_rounded,
      'heart' => Icons.favorite_rounded,
      'people' => Icons.people_alt_rounded,
      'home' => Icons.home_rounded,
      'star' => Icons.star_rounded,
      'shield-checkmark' || 'shield' => Icons.shield_rounded,
      'time' => Icons.schedule_rounded,
      'restaurant' => Icons.restaurant_rounded,
      'airplane' => Icons.flight_rounded,
      'medkit' => Icons.medical_services_rounded,
      'leaf' => Icons.eco_rounded,
      'cash' || 'wallet' => Icons.payments_rounded,
      'school' => Icons.school_rounded,
      'library' => Icons.local_library_rounded,
      'sparkles' => Icons.auto_awesome_rounded,
      'hand-left' => Icons.back_hand_rounded,
      'globe' => Icons.public_rounded,
      'calendar' => Icons.calendar_month_rounded,
      'paw' => Icons.pets_rounded,
      'rainy' || 'thunderstorm' || 'cloud' => Icons.cloud_rounded,
      'car' => Icons.directions_car_rounded,
      'chatbubbles' => Icons.forum_rounded,
      'person' => Icons.person_rounded,
      'flower' => Icons.local_florist_rounded,
      'compass' => Icons.explore_rounded,
      'refresh' || 'repeat' => Icons.refresh_rounded,
      'bulb' => Icons.lightbulb_rounded,
      'ribbon' => Icons.workspace_premium_rounded,
      'scale' => Icons.balance_rounded,
      'key' => Icons.key_rounded,
      'reader' => Icons.chrome_reader_mode_rounded,
      'trophy' => Icons.emoji_events_rounded,
      'flame' => Icons.local_fire_department_rounded,
      'partly-sunny' => Icons.wb_twilight_rounded,
      _ => Icons.auto_stories_rounded,
    };

/// Shown while a screen's data loads: the outline of a page (a banner, a row of chips, cards) with a
/// soft band of light sweeping across it in the reading direction, instead of a bare spinner.
class LoadingPage extends StatelessWidget {
  final String? title;
  const LoadingPage({super.key, this.title});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: title == null ? null : Text(title!)),
      body: const LoadingOutline(),
    );
  }
}

/// The body of [LoadingPage], for screens that keep their own header. v1.57: it waits 150 ms before
/// it shows (a quick load never flashes it), fades in, and one animation drives the whole outline
/// (it was one per block, each rebuilding on every frame).
class LoadingOutline extends StatefulWidget {
  const LoadingOutline({super.key});
  @override
  State<LoadingOutline> createState() => _LoadingOutlineState();
}

class _LoadingOutlineState extends State<LoadingOutline> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final Animation<double> sweep = CurvedAnimation(parent: c, curve: Curves.easeInOutSine);
  bool shown = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _wait = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() => shown = true);
      if (!(MediaQuery.maybeOf(context)?.disableAnimations ?? false)) c.repeat();
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final light = C.dark ? Colors.white.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.6);
    return AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: const Duration(milliseconds: 220),
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: sweep,
          child: const RepaintBoundary(child: _Outline()),
          // The band is painted only where the outline's blocks are (srcATop).
          builder: (_, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(
              begin: const Alignment(-1, -0.35),
              end: const Alignment(1, 0.35),
              colors: [light.withValues(alpha: 0), light, light.withValues(alpha: 0)],
              stops: const [0.38, 0.5, 0.62],
              transform: _Sweep(sweep.value, rtl),
            ).createShader(r),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Moves the band from beyond one edge to beyond the other, starting on the reading side.
class _Sweep extends GradientTransform {
  final double t;
  final bool rtl;
  const _Sweep(this.t, this.rtl);
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * (t * 2.4 - 1.2) * (rtl ? -1 : 1), 0, 0);
}

class _Outline extends StatelessWidget {
  const _Outline();
  @override
  Widget build(BuildContext context) {
    final banner = Color.lerp(C.card, C.primary, C.dark ? 0.08 : 0.09)!;
    final inBanner = Color.lerp(C.card, C.primary, C.dark ? 0.18 : 0.2)!;
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.lg),
      children: [
        // The banner most pages open with.
        Container(
          height: 156,
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(color: banner, borderRadius: BorderRadius.circular(R.xl)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Skeleton(height: 11, width: 86, radius: 99, color: inBanner),
                const SizedBox(height: 10),
                Skeleton(height: 24, width: 168, radius: 8, color: inBanner),
                const SizedBox(height: 12),
                Skeleton(height: 11, width: 224, radius: 99, color: inBanner),
                const SizedBox(height: 7),
                Skeleton(height: 11, width: 180, radius: 99, color: inBanner),
              ]),
            ),
            Skeleton(height: 60, width: 60, radius: 99, color: inBanner),
          ]),
        ),
        const SizedBox(height: S.md),
        Row(children: [
          for (final w in const [76.0, 98.0, 68.0]) Padding(padding: const EdgeInsetsDirectional.only(end: S.sm), child: Skeleton(height: 36, width: w, radius: 99)),
        ]),
        const SizedBox(height: S.md),
        for (final (a, b) in const [(150.0, 228.0), (118.0, 196.0), (170.0, 240.0), (134.0, 206.0)])
          Padding(
            padding: const EdgeInsets.only(bottom: S.md),
            child: Container(
              padding: const EdgeInsets.all(S.lg),
              decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.card), border: Border.all(color: C.hairline)),
              child: Row(children: [
                const Skeleton(height: 44, width: 44, radius: 14),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Skeleton(height: 15, width: a, radius: 6),
                    const SizedBox(height: 9),
                    Skeleton(height: 11, width: b, radius: 99),
                  ]),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

/// A rounded placeholder block (the band of light comes from [LoadingOutline]).
class Skeleton extends StatelessWidget {
  final double height;
  final double? width;
  final double radius;
  final Color? color;
  const Skeleton({super.key, required this.height, this.width, this.radius = R.lg, this.color});
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: color ?? (C.dark ? Color.lerp(C.card, C.border, 0.9)! : C.border), borderRadius: BorderRadius.circular(radius)),
      ),
    );
  }
}
