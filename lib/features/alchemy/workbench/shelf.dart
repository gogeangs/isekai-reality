part of '../workbench.dart';

/// 재료 선반 (묶음 75 #318): 갈래 탭 + 4칸 격자 (그림 · 이름 · ×개수), 2줄 반 보이고 내림.
/// 지금 레시피에 쓰는 재료는 금테, 남은 게 0이면 흐리게. 누르면 하나 더 들어감
class _Shelf extends StatefulWidget {
  const _Shelf(
      {required this.controller, required this.left, required this.canAdd, required this.uses, required this.onTap});

  final AppController controller;
  final int Function(MaterialId) left;
  final bool Function(MaterialId) canAdd;
  final Set<MaterialId> uses;
  final ValueChanged<MaterialId> onTap;

  @override
  State<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<_Shelf> {
  ShelfGroup _group = ShelfGroup.all;

  @override
  Widget build(BuildContext context) {
    final have = widget.controller.player.materials;
    // 지금 레시피에 쓰는 재료가 앞으로
    final mats = [
      for (final used in [true, false])
        for (final m in Materials.displayOrder)
          if ((have[m] ?? 0) > 0 &&
              (_group == ShelfGroup.all || ShelfGroup.of(m) == _group) &&
              widget.uses.contains(m) == used)
            m,
    ];
    final groups = [
      ShelfGroup.all,
      for (final g in ShelfGroup.values.skip(1))
        if (have.entries.any((e) => e.value > 0 && ShelfGroup.of(e.key) == g)) g,
    ];
    return Container(
      key: const Key('brewShelf'),
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xAA1E140C),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF8C6A42)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 32,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final g in groups)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: Key('shelfGroup_${g.name}'),
                  label: Text(g.label),
                  selected: _group == g,
                  onSelected: (_) => setState(() => _group = g),
                  selectedColor: AppColors.gold,
                  backgroundColor: AppColors.chipBg,
                  labelStyle: TextStyle(
                      color: _group == g ? AppColors.night : AppColors.text, fontWeight: FontWeight.w700, fontSize: 12),
                  visualDensity: VisualDensity.compact,
                  showCheckmark: false,
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        if (mats.isEmpty)
          const Padding(
            padding: EdgeInsets.all(14),
            child: KText('가방에 재료가 없어요.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)),
          )
        else
          LayoutBuilder(builder: (context, box) {
            final tileW = (box.maxWidth - 3 * 6) / 4;
            final tileH = tileW + 22;
            return SizedBox(
              height: tileH * 2.5 + 6 * 2,
              child: GridView.builder(
                key: const Key('shelfGrid'),
                padding: EdgeInsets.zero,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: tileW / tileH,
                ),
                itemCount: mats.length,
                itemBuilder: (context, i) {
                  final m = mats[i];
                  final left = widget.left(m);
                  final ok = widget.canAdd(m);
                  final used = widget.uses.contains(m);
                  return GestureDetector(
                    key: Key('shelf_${m.name}'),
                    onTap: ok ? () => widget.onTap(m) : null,
                    child: Opacity(
                      opacity: left <= 0
                          ? 0.35
                          : ok
                              ? 1
                              : 0.6,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF3A2A1A), Color(0xFF24180E)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: used ? AppColors.goldBright : const Color(0xFF8C6A42), width: used ? 2 : 1),
                          boxShadow: used ? const [BoxShadow(color: Color(0x66FFD86B), blurRadius: 6)] : null,
                        ),
                        padding: const EdgeInsets.fromLTRB(2, 4, 2, 3),
                        child: Column(children: [
                          Expanded(child: Center(child: MaterialIcon(m, size: tileW * 0.6))),
                          Text(Materials.info(m).name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(color: AppColors.text, fontSize: 10.5, fontWeight: FontWeight.w700)),
                          Text('×$left',
                              key: Key('shelfCount_${m.name}'),
                              style: const TextStyle(
                                  color: AppColors.textMuted, fontSize: 10.5, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            );
          }),
      ]),
    );
  }
}

/// 가마솥 아래 불
class _FirePainter extends CustomPainter {
  _FirePainter({required this.t, required this.big, required this.ready});

  final double t;
  final bool big;
  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cy = size.height * 0.93;
    final n = big ? 7 : 4;
    final h = w * (big ? 0.2 : 0.08);
    for (var i = 0; i < n; i++) {
      final f = (i + 0.5) / n;
      final x = w * (0.32 + f * 0.36);
      final ph = t * 2 * math.pi * 2 + i * 1.3;
      final hh = h * (0.7 + 0.3 * math.sin(ph));
      final path = Path()
        ..moveTo(x - w * 0.035, cy)
        ..quadraticBezierTo(x - w * 0.03, cy - hh * 0.5, x + math.sin(ph) * w * 0.01, cy - hh)
        ..quadraticBezierTo(x + w * 0.03, cy - hh * 0.5, x + w * 0.035, cy)
        ..close();
      canvas.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: big
                  ? const [Color(0xFFFFE07A), Color(0xFFFF7A2A), Color(0x00FF3D00)]
                  : const [Color(0xCCFFC46B), Color(0x88FF7A2A), Color(0x00FF3D00)],
            ).createShader(Rect.fromLTWH(x - w * 0.04, cy - hh, w * 0.08, hh))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    }
  }

  @override
  bool shouldRepaint(_FirePainter old) => old.t != t || old.big != big || old.ready != ready;
}

/// 거품 · 첨벙 · 맞는 순서 반짝임
class _BrewFx extends CustomPainter {
  _BrewFx({
    required this.t,
    required this.liquid,
    required this.boiling,
    required this.splashes,
    required this.glow,
    required this.hover,
    this.empty = false,
  });

  /// 빈 가마솥 (거품 없음)
  final bool empty;

  final double t;
  final Color liquid;
  final bool boiling;
  final List<(Color, double)> splashes;
  final bool glow;
  final bool hover;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final mouth = Offset(w * 0.5, w * _mouthY);
    // 끓는 동안 김 (위로 피어오름)
    if (boiling) {
      for (var i = 0; i < 5; i++) {
        final ph = (t * 0.8 + i / 5) % 1;
        final x = mouth.dx + w * 0.16 * math.sin(i * 1.9 + ph * 3);
        final y = mouth.dy - w * 0.08 - ph * w * 0.32;
        canvas.drawCircle(
            Offset(x, y),
            w * (0.04 + ph * 0.05),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.22 * (1 - ph))
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      }
    }
    // 거품 (끓는 중이면 많이 · 높이, 빈 가마솥은 없음)
    final bubbles = empty
        ? 0
        : boiling
            ? 9
            : 3;
    for (var i = 0; i < bubbles; i++) {
      final ph = (t * (boiling ? 2 : 1) + i / bubbles) % 1;
      final x = mouth.dx + w * 0.18 * math.sin(i * 2.7);
      final y = mouth.dy - ph * w * (boiling ? 0.16 : 0.05);
      final r = w * (boiling ? 0.022 : 0.014) * (1 - ph * 0.4);
      final a = (1 - ph);
      canvas.drawCircle(
          Offset(x, y), r, Paint()..color = Color.lerp(liquid, Colors.white, 0.45)!.withValues(alpha: a * 0.85));
      canvas.drawCircle(
          Offset(x - r * 0.3, y - r * 0.3), r * 0.3, Paint()..color = Colors.white.withValues(alpha: a * 0.7));
    }
    // 첨벙: 재료 색 방울이 위로 튀었다 떨어짐
    for (final (color, p) in splashes) {
      for (var i = 0; i < 10; i++) {
        final ang = -math.pi / 2 + (i - 4.5) * 0.28;
        final sp = w * (0.13 + (i % 3) * 0.04);
        final x = mouth.dx + math.cos(ang) * sp * p;
        final y = mouth.dy + math.sin(ang) * sp * p * 1.4 + p * p * w * 0.18;
        canvas.drawCircle(Offset(x, y), w * 0.016 * (1 - p * 0.6), Paint()..color = color.withValues(alpha: 1 - p));
      }
      canvas.drawOval(
          Rect.fromCenter(center: mouth, width: w * 0.3 * (0.6 + p), height: w * 0.06 * (0.6 + p)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: 0.6 * (1 - p)));
    }
    // 만들어 본 레시피 순서 그대로면 금빛 반짝임
    if (glow) {
      for (var i = 0; i < 6; i++) {
        final ph = (t + i / 6) % 1;
        final x = mouth.dx + w * 0.3 * math.cos(i * 1.05 + t * 2);
        final y = mouth.dy - w * 0.05 - ph * w * 0.2;
        _star(canvas, Offset(x, y), w * 0.03 * (1 - ph), const Color(0xFFFFE38A).withValues(alpha: 1 - ph));
      }
    }
    if (hover) {
      canvas.drawOval(
          Rect.fromCenter(center: mouth, width: w * 0.55, height: w * 0.14),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xAAFFE38A));
    }
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.35;
      final a = i * math.pi / 4;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BrewFx old) => true;
}
