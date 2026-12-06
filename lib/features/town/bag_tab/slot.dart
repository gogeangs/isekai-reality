part of '../bag_tab.dart';

/// 가방을 따로 연다 (던전 입구 등, 11-11 #99): 탭의 20칸 가방과 같은 화면
Future<void> openBag(BuildContext context, AppController c,
        {BagFilter filter = BagFilter.all}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (route) => Scaffold(
        backgroundColor: AppColors.night,
        body: NightBackground(
          header: true,
          child: BagTab(
            controller: c,
            initialFilter: filter,
            onBack: () => Navigator.of(route).maybePop(),
          ),
        ),
      ),
    ));

/// 가방 한 칸
class BagSlot extends StatelessWidget {
  const BagSlot(
      {super.key,
      this.entry,
      this.controller,
      this.onTap,
      this.locked = false,
      this.nextLock = false,
      this.mark,
      this.isNew = false,
      this.picked = false,
      this.dim = false,
      this.dotted = false});

  /// 묶음 81 #377: 장비 비교 표시 (▲ ▼ ⇄ 새)
  final CompareMark? mark;

  /// 묶음 81 #378: 새로 얻은 것 (주황 점)
  final bool isNew;

  /// 「골라서 버리기」로 고름
  final bool picked;

  /// 「골라서 버리기」 중 고를 수 없는 칸
  final bool dim;

  /// 남은 빈 칸 (점선)
  final bool dotted;

  /// 금화로 늘릴 수 있는 칸 (자물쇠)
  final bool locked;

  /// 바로 다음에 열 칸 (자물쇠를 조금 밝게)
  final bool nextLock;

  final BagEntry? entry;
  final AppController? controller;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final border = switch (e) {
      EquipEntry(:final item) => equipGradeColor(item.grade),
      MaterialEntry(:final id) when Materials.info(id).rare =>
        AppColors.goldBright,
      null => AppColors.gold.withValues(alpha: 0.18),
      _ => AppColors.gold.withValues(alpha: 0.5),
    };
    final count = switch (e) {
      MaterialEntry(:final count) ||
      ItemEntry(:final count) ||
      PotionEntry(:final count) ||
      PouchEntry(:final count) =>
        count,
      _ => 0,
    };
    if (dotted && e == null) {
      return CustomPaint(
        painter: _DashedBox(color: const Color(0xFF3A3468)),
        child: const SizedBox.expand(),
      );
    }
    if (locked) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF10132F),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: AppColors.gold
                    .withValues(alpha: nextLock ? 0.35 : 0.12)),
          ),
          child: Center(
            child: GameGlyph(Glyph.lock, size: 22, dim: !nextLock),
          ),
        ),
      );
    }
    final cell = GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.slotBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border, width: e is EquipEntry ? 2 : 1),
        ),
        child: Stack(children: [
          // 11-11 #70: 그림이 칸의 85% 쯤
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
              width: 64,
              height: 64,
              child: switch (e) {
                null => const SizedBox(),
                MaterialEntry(:final id) => MaterialIcon(id, size: 64),
                ItemEntry(:final item) => Image.asset(
                    bagIconAsset(controller!, item),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        const GameIcon('bag', size: 56)),
                EquipEntry(:final item) =>
                  EquipIcon(base: item.base, grade: item.grade, size: 64),
                PotionEntry(:final key) => PotionIcon(
                    potion: AlchemyRules.parseKey(key)?.id,
                    suspicious: key.startsWith('?:'),
                    size: 64),
                KeepsakeEntry() => Image.asset(ChronicleRules.ledgerImage,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_rounded, size: 54, color: AppColors.goldBright)),
                PouchEntry() => Image.asset('assets/images/item_pouch.webp',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.shopping_bag_rounded,
                        size: 54,
                        color: AppColors.goldBright)),
                EggEntry(:final egg) => EggArt(
                    size: 64,
                    grade: controller != null && controller!.farewellDone ? egg.grade : EggGrade.common,
                    glowing: controller != null && controller!.eggReady(egg)),
              },
              ),
              ),
            ),
          ),
          // 개수는 오른쪽 아래 작은 뱃지 (그림을 가리지 않게)
          if (count > 1)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                decoration: BoxDecoration(
                  color: const Color(0xE60B0D26),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 0.8),
                ),
                child: Text('$count',
                    style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          // 물약 품질 (11-11 #74): 좋음·최상만 왼쪽 위에 작게
          if (e case PotionEntry(:final key)
              when (AlchemyRules.parseKey(key)?.quality ?? PotionQuality.normal) !=
                  PotionQuality.normal)
            Positioned(
              left: 3,
              top: 2,
              child: Container(
                key: const Key('potionQuality'),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  gradient: kGoldGradient,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(AlchemyRules.parseKey(key)!.quality.label,
                    style: const TextStyle(
                        color: AppColors.goldInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          if (e case EggEntry(:final egg) when egg.incubatedAt != null)
            const Positioned(
              right: 3,
              bottom: 2,
              child: Icon(Icons.hourglass_bottom_rounded,
                  size: 14, color: AppColors.goldBright),
            ),
          if (e case EquipEntry(:final item) when item.enhance > 0)
            Positioned(
              left: 4,
              bottom: 2,
              child: Text('+${item.enhance}',
                  style: const TextStyle(
                      color: AppColors.goldBright,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 3)])),
            ),
          // 묶음 81 #377: 장비 비교 표시 (오른쪽 위)
          if (mark != null)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                key: Key('cmp_${mark!.name}'),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: switch (mark!) {
                    CompareMark.up || CompareMark.fresh => kMarkUp,
                    CompareMark.down => kMarkDown,
                    CompareMark.mix => kMarkMix,
                  },
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                    switch (mark!) {
                      CompareMark.up => '▲',
                      CompareMark.down => '▼',
                      CompareMark.mix => '⇄',
                      CompareMark.fresh => '새',
                    },
                    style: TextStyle(
                        color: mark == CompareMark.down ? Colors.white : AppColors.night,
                        fontSize: 9.5,
                        height: 1.4,
                        fontWeight: FontWeight.w900)),
              ),
            ),
          // 묶음 81 #378: 새로 얻은 것 (주황 점, 왼쪽 위)
          if (isNew)
            Positioned(
              left: 3,
              top: 3,
              child: Container(
                  key: const Key('bagNewDot'),
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: kNewDot)),
            ),
          if (picked)
            Positioned.fill(
              child: Container(
                key: const Key('bagPicked'),
                decoration: BoxDecoration(
                  color: const Color(0x59EF6B62),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Center(
                    child: Icon(Icons.check_rounded, color: Colors.white, size: 24)),
              ),
            ),
        ]),
      ),
    );
    return dim ? Opacity(opacity: 0.35, child: cell) : cell;
  }
}

/// 남은 빈 칸 점선 테
class _DashedBox extends CustomPainter {
  _DashedBox({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)).deflate(0.7);
    final path = Path()..addRRect(r);
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color;
}
