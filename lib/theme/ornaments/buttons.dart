part of '../ornaments.dart';

/// 빛나는 금색 버튼 (ui_button_gold 그림)
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 58,
    this.fontSize = 21,
    this.leading,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;

  /// 글자 앞 아이콘 (금화·광고 등)
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: 'Title',
        fontWeight: FontWeight.w700,
        fontSize: fontSize,
        letterSpacing: 0,
        color: enabled ? AppColors.goldInk : AppColors.textMuted,
      ),
    );
    return _ArtButton(
      asset: enabled
          ? 'assets/images/ui_button_gold.webp'
          : 'assets/images/ui_button_dark.webp',
      imgH: enabled ? 159 : 160,
      slice: enabled
          ? const Rect.fromLTRB(110, 48, 668 - 110, 159 - 48)
          : const Rect.fromLTRB(90, 48, 662 - 90, 160 - 48),
      height: height,
      onPressed: onPressed,
      glow: enabled,
      // 버튼 글자는 말줄임·줄바꿈 없이 다 보이게 (11-11 #87): 좁으면 글자만 줄인다
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: leading == null
            ? text
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Opacity(opacity: enabled ? 1 : 0.5, child: leading),
                SizedBox(width: fontSize * 0.3),
                text,
              ]),
      ),
    );
  }
}

/// 광고 보상 버튼 (묶음 16 #119): 금색 버튼과 같은 모양, 한 단계 작게
class AdButton extends StatelessWidget {
  const AdButton(
      {super.key, required this.label, required this.onPressed, this.height = 46});

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) => GoldButton(
        label: label,
        onPressed: onPressed,
        height: height,
        fontSize: 16,
        leading: GameGlyph(Glyph.ad, size: 18, dim: onPressed == null),
      );
}

/// 금테 두른 어두운 버튼 (ui_button_dark 그림)
class FrameButton extends StatelessWidget {
  const FrameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gameIcon,
    this.height = 50,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// 그림 아이콘 이름 (icon_<이름>.png). [icon] 보다 먼저 쓴다
  final String? gameIcon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color =
        onPressed == null ? AppColors.textMuted : AppColors.goldBright;
    return _ArtButton(
      asset: 'assets/images/ui_button_dark.webp',
      imgH: 160,
      slice: const Rect.fromLTRB(90, 48, 662 - 90, 160 - 48),
      height: height,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (gameIcon != null) ...[
            GameIcon(gameIcon!, size: 24),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: 'Title',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtButton extends StatelessWidget {
  const _ArtButton({
    required this.asset,
    required this.imgH,
    required this.slice,
    required this.height,
    required this.onPressed,
    required this.child,
    this.glow = false,
  });

  final String asset;
  final double imgH;
  final Rect slice;
  final double height;
  final VoidCallback? onPressed;
  final Widget child;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: glow
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              boxShadow: [
                BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.45),
                    blurRadius: 16),
              ],
            )
          : null,
      child: _NineSlice(
        asset: asset,
        slice: slice,
        scale: imgH / height,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(height / 2),
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: height * 0.7),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// 빛나는 막대 (경험치·체력·MP)
class GlowBar extends StatelessWidget {
  const GlowBar({
    super.key,
    required this.ratio,
    required this.colors,
    this.height = 10,
    this.glow = false,
  });

  final double ratio;
  final List<Color> colors;
  final double height;

  /// 차오르는 중: 조금 더 밝게 빛난다
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final r = ratio.isNaN ? 0.0 : ratio.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF0E1130),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth * r;
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: w < 2 && r > 0 ? 2 : w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: LinearGradient(colors: colors),
              boxShadow: [
                BoxShadow(
                    color: colors.last.withValues(alpha: glow ? 0.95 : 0.6),
                    blurRadius: glow ? 14 : 8,
                    spreadRadius: glow ? 1 : 0),
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// 막대 색 묶음
class BarColors {
  BarColors._();
  static const exp = [Color(0xFFE3A93B), Color(0xFFFBE38F)];
  static const gauge = [Color(0xFFD94A3A), Color(0xFFF08A4B)];
  static const mana = [Color(0xFF2F6FE0), Color(0xFF7FD0FF)];
  static const hp = [Color(0xFF2E9D57), Color(0xFF7BE08F)];
  static const foe = [Color(0xFFA8323C), Color(0xFFE86A6A)];
}
