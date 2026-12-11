import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';

/// #597 · #598 얼굴이 보이는 고르기 칸 (호위 보낼 동료 · 심부름 보낼 펫이 같은 모양).
/// 칸 전체를 눌러 고르고, 고른 칸은 금테 + 금빛 바탕 + 오른쪽 위 체크
class FacePickCell extends StatelessWidget {
  const FacePickCell({
    super.key,
    required this.face,
    required this.name,
    required this.sub,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.subColor,
  });

  final Widget face;
  final String name;
  final String sub;
  final bool selected;
  final bool enabled;
  final Color? subColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: enabled || selected ? 1 : 0.42,
        child: GestureDetector(
          onTap: enabled || selected ? onTap : null,
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF4A3A14) : const Color(0xF0161A44),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: selected ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.45),
                  width: selected ? 2.4 : 1.2),
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              Column(mainAxisSize: MainAxisSize.min, children: [
                AspectRatio(aspectRatio: 1.15, child: face),
                const SizedBox(height: 4),
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: selected ? AppColors.goldBright : AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: subColor ?? (selected ? const Color(0xFFF5D98A) : AppColors.textMuted),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700)),
              ]),
              if (selected)
                const Positioned(
                  right: -2,
                  top: -2,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: AppColors.goldBright,
                    child: Icon(Icons.check_rounded, size: 16, color: Color(0xFF2A1D05)),
                  ),
                ),
            ]),
          ),
        ),
      );
}

/// 설명 칩 (「한두 명」 · 「60분」 …)
class InfoChip extends StatelessWidget {
  const InfoChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xCC1A1D4A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
        ),
        child: Text(text, style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );
}

/// 세 칸씩 놓는 고르기 격자 (아홉 칸까지 스크롤 없이 · 더 많으면 아래로)
class FacePickGrid extends StatelessWidget {
  const FacePickGrid({super.key, required this.children, this.maxHeight});

  final List<Widget> children;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final grid = GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.82,
      padding: EdgeInsets.zero,
      children: children,
    );
    return maxHeight == null ? grid : ConstrainedBox(constraints: BoxConstraints(maxHeight: maxHeight!), child: grid);
  }
}

/// 큰 보내기 단추 (고르기 전에는 회색 「○○를 골라요」 — 눌리지 않는 것이 보이게)
class SendButton extends StatelessWidget {
  const SendButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => GoldButton(label: label, height: 56, fontSize: 18, onPressed: onPressed);
}
