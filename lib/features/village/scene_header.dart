import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';

/// 시설 위 장면 (주점 · 조합 같은 틀)
/// 바탕 그림(2:1)을 가로 가득, 높이는 폭의 약 1/2. 왼쪽에 마을 사람(허리선 잘린 768² 그림)을
/// 카운터 · 데스크 윗면([standLine], 위에서부터 비율)에 아랫선을 맞춰 얹고, 오른쪽에 말풍선.
/// 위 줄: 뒤로 · 제목 · 금화. 오른쪽 아래 [badge] (먹은 식사 효과 등).
class SceneHeader extends StatelessWidget {
  const SceneHeader({
    super.key,
    required this.background,
    required this.npcArt,
    required this.npcName,
    required this.title,
    required this.gold,
    required this.bubble,
    this.bubbleNote,
    this.onNpcTap,
    this.onBack,
    this.badge,
    this.standLine = 0.7,
    this.bubbleColor = const Color(0xFFF8EEDB),
    this.inkColor = const Color(0xFF3A2614),
    this.npcKey,
    this.bubbleKey,
    this.manaStones,
    this.height,
  });

  /// 마석도 함께 보일 때 (대장간)
  final int? manaStones;

  /// 무대 높이 (없으면 폭의 절반). 작은 화면에서 아래 칸이 다 보이게 줄일 때
  final double? height;

  final String background;
  final String npcArt;
  final String npcName;
  final String title;
  final int gold;
  final String bubble;

  /// 말풍선 아래 작은 글 (「▶ 리안을 눌러 소문 듣기」 등)
  final String? bubbleNote;
  final VoidCallback? onNpcTap;
  final VoidCallback? onBack;
  final Widget? badge;

  /// 카운터 · 데스크 윗면 (위에서부터 높이 비율)
  final double standLine;
  final Color bubbleColor;
  final Color inkColor;
  final Key? npcKey;
  final Key? bubbleKey;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final h = height ?? w / 2;
      final npcH = h * 0.56;
      final npcBottom = h * (1 - standLine);
      return SizedBox(
        height: h + top,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: h + top,
            child: Image.asset(background,
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF2A1F30))),
          ),
          // 위쪽은 글이 읽히게 살짝 어둡게, 아래는 탭과 이어지게
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0x660B0D26)],
                    stops: [0, 0.32, 0.8, 1],
                  ),
                ),
              ),
            ),
          ),
          // 마을 사람 (아랫선을 카운터 윗면에)
          Positioned(
            left: w * 0.02,
            bottom: npcBottom,
            width: npcH,
            height: npcH,
            child: GestureDetector(
              key: npcKey,
              onTap: onNpcTap,
              behavior: HitTestBehavior.opaque,
              child: Image.asset(npcArt,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: AppColors.goldBright, size: 64)),
            ),
          ),
          // 이름표 (카운터 위)
          Positioned(
            left: w * 0.03,
            bottom: npcBottom - 22,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xCC1A1424),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
                  ),
                  child: Text(npcName,
                      style: const TextStyle(color: AppColors.goldBright, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
          // 말풍선
          Positioned(
            left: w * 0.02 + npcH * 0.86,
            right: 12,
            bottom: npcBottom + 8,
            child: GestureDetector(
              onTap: onNpcTap,
              child: Container(
                key: bubbleKey,
                padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 3), blurRadius: 4)],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  KText(bubble,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: inkColor, fontSize: 13, height: 1.4, fontWeight: FontWeight.w600)),
                  if (bubbleNote != null) ...[
                    const SizedBox(height: 3),
                    KText(bubbleNote!,
                        maxLines: 2,
                        style: TextStyle(color: inkColor.withValues(alpha: 0.7), fontSize: 11.5)),
                  ],
                ]),
              ),
            ),
          ),
          if (badge != null) Positioned(right: 10, bottom: 8, child: badge!),
          // 위 줄: 뒤로 · 제목 · 금화
          Positioned(
            left: 10,
            right: 10,
            top: top + 4,
            child: Row(children: [
              if (onBack != null)
                DecoratedBox(
                  decoration: const BoxDecoration(color: Color(0x990B0D26), shape: BoxShape.circle),
                  child: IconButton(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.goldBright),
                    tooltip: '뒤로',
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(child: RibbonHeading(title, size: 21)),
              if (manaStones != null) ...[
                Container(
                  key: const Key('sceneMana'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xAA000000),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.gold),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const GameIcon('mana_stone', size: 16, fallback: Icons.diamond_rounded),
                    const SizedBox(width: 3),
                    Text(comma(manaStones!),
                        style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w800)),
                  ]),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                key: const Key('sceneGold'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xAA000000),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const GameIcon('gold', size: 16, fallback: Icons.monetization_on_rounded),
                  const SizedBox(width: 3),
                  Text(comma(gold),
                      style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w800)),
                ]),
              ),
            ]),
          ),
        ]),
      );
    });
  }
}

/// 얇은 탭 줄 (금색 밑줄 · 할 일 있으면 빨간 점)
class ThinTabs extends StatelessWidget {
  const ThinTabs({super.key, required this.tabs, required this.selected, required this.onTap});

  /// (열쇠 · 이름 · 빨간 점)
  final List<(String, String, bool)> tabs;
  final int selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: const Color(0xE6140F1C),
          border: Border(bottom: BorderSide(color: AppColors.gold.withValues(alpha: 0.35))),
        ),
        child: Row(children: [
          for (final (i, (key, label, dot)) in tabs.indexed)
            Expanded(
              child: GestureDetector(
                key: Key(key),
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                        bottom: BorderSide(color: i == selected ? AppColors.gold : Colors.transparent, width: 3)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(label,
                        style: TextStyle(
                            color: i == selected ? AppColors.goldBright : AppColors.textMuted,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800)),
                    if (dot) ...[
                      const SizedBox(width: 4),
                      Container(
                        key: Key('${key}_dot'),
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(color: Color(0xFFE0574F), shape: BoxShape.circle),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
        ]),
      );
}
