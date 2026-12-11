import 'dart:math' as math;

import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import 'app_colors.dart';
import 'glyphs.dart';
export 'glyphs.dart';

part 'ornaments/bubbles.dart';
part 'ornaments/buttons.dart';
part 'ornaments/art.dart';
part 'ornaments/dialogs.dart';

/// 목업의 장식 요소: 금테 패널, 리본 제목, 금색 버튼, 빛나는 막대, 월계관 배지.
/// 그림 파일 없이 코드로 그린다.

class AppText {
  AppText._();

  /// 제목·숫자 (고운바탕 Bold, 금색, 은은한 빛)
  static TextStyle title(double size, {Color color = AppColors.goldBright}) =>
      TextStyle(
        fontFamily: 'Title',
        fontWeight: FontWeight.w700,
        fontSize: size,
        color: color,
        height: 1.15,
        shadows: [
          Shadow(color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 10),
        ],
      );

  // ── #605 글자 규칙 (규칙서 1장): 역할마다 여기 한 곳에서 정해 쓴다 ──
  // 제목용 글꼴(금빛 · 은은한 빛)은 화면 제목 · 창 제목 · 큰 금색 단추에만. 그 밖은 본문 글꼴.

  /// 화면 제목 (「대장간」 · 「마을」 …)
  static TextStyle screenTitle([double size = 20, Color color = AppColors.goldBright]) => title(size, color: color);

  /// 창 제목 (알림 · 확인 · 아래에서 올라오는 창 · 결과 창 맨 위 한 줄)
  static TextStyle dialogTitle([double size = 19, Color color = AppColors.goldBright]) => title(size, color: color);

  /// 칸 · 카드 · 목록의 이름: 본문 글꼴 굵게, 흰 글자 (고른 것 · 강조만 금빛)
  static TextStyle name({double size = 15.5, bool selected = false, Color? color}) => TextStyle(
      color: color ?? (selected ? AppColors.goldBright : AppColors.text),
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: 1.2);

  /// 묶음 이름 (「입는 중」 · 「가방」 · 「채집 도구」 …): 본문 글꼴 굵게, 금빛 글자
  static TextStyle group({double size = 14, Color color = AppColors.goldBright}) =>
      TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w800, height: 1.2);

  /// 설명 · 한 줄 안내: 보통 굵기 · 흐린 색
  static TextStyle desc({double size = 12.5, Color color = AppColors.textMuted}) =>
      TextStyle(color: color, fontSize: size, height: 1.35);

  /// 본문 (설명보다 또렷한 글): 보통 굵기 · 밝은 색
  static TextStyle body({double size = 13.5, Color color = AppColors.text}) =>
      TextStyle(color: color, fontSize: size, height: 1.4);

  /// 값 · 칩: 보통 굵기
  static TextStyle chip({double size = 12, Color color = AppColors.text}) =>
      TextStyle(color: color, fontSize: size);

  /// 본문 글꼴 이름. 앱은 기기 기본 글꼴(null). 단추 글자는 테마 글꼴을 물려받지 않아 여기서 정한다
  /// (화면 캡처 시험만 한글 글꼴 이름을 넣음)
  static String? bodyFamily;

  /// 작은 단추 · 글자 단추: 본문 글꼴 굵게
  static TextStyle smallButton({double size = 14, Color color = AppColors.text}) =>
      TextStyle(fontFamily: bodyFamily, color: color, fontSize: size, fontWeight: FontWeight.w800);

  /// 알림 표시 (숫자 · 「!」)와 작은 표지에만 아주 굵게
  static TextStyle badge({double size = 11, Color color = Colors.white}) =>
      TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w900, height: 1.1);

  /// 레벨 숫자 ('Lv.3'): 다른 UI와 같은 기본 글꼴, 굵게 (.
  /// 제목 글꼴은 영문이 세리프라 'Lv.' 만 튀었다)
  static TextStyle level(double size, {Color color = AppColors.goldBright}) =>
      TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: size,
        color: color,
        height: 1.15,
        shadows: [
          Shadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 8),
        ],
      );
}

/// 금색 그라데이션 (테두리·버튼)
const LinearGradient kGoldGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFFBE7A6), Color(0xFFE8BE5C), Color(0xFFB98330)],
);

const LinearGradient _frameGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    Color(0xFFF5DC94),
    Color(0xFF9C7334),
    Color(0xFFE8C66A),
    Color(0xFF8A6428),
  ],
  stops: [0, 0.35, 0.65, 1],
);

/// 9조각 그림 (모서리는 그대로, 가운데만 늘림). [scale] 은 그림 픽셀 ÷ 화면 크기.
class _NineSlice extends StatelessWidget {
  const _NineSlice({
    required this.asset,
    required this.slice,
    required this.scale,
    required this.child,
  });

  final String asset;
  final Rect slice;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 그림을 원래 픽셀 크기(화면 크기 × scale)로 9조각 그린 뒤 화면 크기로 줄인다.
    // (DecorationImage 의 scale 을 쓰면 소수 계산 오차로 디버그 검사에 걸린다)
    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(builder: (context, c) {
            if (!c.maxWidth.isFinite || !c.maxHeight.isFinite) {
              return const SizedBox();
            }
            return FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: c.maxWidth * scale,
                height: c.maxHeight * scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage(asset),
                      centerSlice: slice,
                      fit: BoxFit.fill,
                      onError: (_, __) {},
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        child,
      ],
    );
  }
}

/// 금테 패널. 목업의 모든 상자 모양.
///
/// 폭이 120 이상이면 그림 테두리(ui_panel_wide / ui_panel)를,
/// 그보다 작으면 코드로 그린 테두리를 쓴다.
class OrnatePanel extends StatelessWidget {
  const OrnatePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 16,
    this.highlight = false,
    this.ornament = false,
    this.art = true,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  /// 고른 상태처럼 더 밝게 빛난다
  final bool highlight;

  /// (코드 테두리일 때) 위쪽 가운데 작은 마름모 장식
  final bool ornament;

  /// false 면 항상 코드 테두리 (작은 막대 등)
  final bool art;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      if (!art || !w.isFinite || w < 120) return _codePanel();
      final wide = w >= 260;
      final imgW = wide ? 947.0 : 422.0;
      final s = imgW / w;
      final slice = wide
          ? const Rect.fromLTRB(70, 72, 947 - 70, 394 - 64)
          : const Rect.fromLTRB(60, 66, 422 - 60, 410 - 58);
      final framed = _NineSlice(
        asset: wide
            ? 'assets/images/ui_panel_wide.webp'
            : 'assets/images/ui_panel.webp',
        slice: slice,
        scale: s,
        child: Padding(
          // 모든 금테 박스의 안쪽 여백 기준 (11-10 A1):
          // 그림 테두리 두께 + 좌우 14, 위아래 10.
          // 안쪽 모서리 장식 조각은 그림에서 지웠다.
          padding: EdgeInsets.fromLTRB(
            (wide ? 24 : 26) / s + kPanelGapH,
            (wide ? 60 : 56) / s + kPanelGapV,
            (wide ? 24 : 26) / s + kPanelGapH,
            (wide ? 50 : 48) / s + kPanelGapV,
          ),
          child: child,
        ),
      );
      if (!highlight) return framed;
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
                color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 18),
          ],
        ),
        child: framed,
      );
    });
  }

  Widget _codePanel() {
    final panel = Container(
      padding: EdgeInsets.all(highlight ? 2 : 1.3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: _frameGradient,
        boxShadow: [
          BoxShadow(
            color: AppColors.gold.withValues(alpha: highlight ? 0.5 : 0.18),
            blurRadius: highlight ? 18 : 10,
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius - 1),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF2282C66), Color(0xF5181B48)],
          ),
        ),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius - 3),
            border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.22), width: 0.8),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
    if (!ornament) return panel;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        panel,
        const Positioned(
          top: -5,
          left: 0,
          right: 0,
          child: Center(child: Diamond(size: 10)),
        ),
      ],
    );
  }
}

/// 게임 아이콘 그림 (assets/images/icon_<name>.png). 없으면 [fallback] 아이콘.
class GameIcon extends StatelessWidget {
  const GameIcon(this.name,
      {super.key, this.size = 22, this.fallback = Icons.circle_outlined});

  final String name;
  final double size;
  final IconData fallback;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/icon_$name.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          Icon(fallback, size: size, color: AppColors.goldBright),
    );
  }
}

/// 작은 금색 마름모
class Diamond extends StatelessWidget {
  const Diamond({super.key, this.size = 8, this.color = AppColors.goldBright});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 6),
          ],
        ),
      ),
    );
  }
}

/// ─◆ 제목 ◆─ 모양의 리본 제목 (ui_divider 그림의 왼쪽·오른쪽 반)
class RibbonHeading extends StatelessWidget {
  const RibbonHeading(this.text, {super.key, this.size = 22});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget half(bool left) => Expanded(
          child: SizedBox(
            height: size * 0.75,
            child: Image.asset(
              left
                  ? 'assets/images/ui_divider_left.webp'
                  : 'assets/images/ui_divider_right.webp',
              fit: BoxFit.fitHeight,
              alignment: left ? Alignment.centerRight : Alignment.centerLeft,
              errorBuilder: (_, __, ___) => Center(
                child: Container(height: 1.2, color: AppColors.gold),
              ),
            ),
          ),
        );
    return Row(
      children: [
        half(true),
        const SizedBox(width: 8),
        Flexible(
          flex: 8,
          child: Text(text,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // 밝은 그림 위에서도 읽히게 짙은 그림자 (11-10 A5)
              style: AppText.title(size).copyWith(shadows: const [
                Shadow(color: Color(0xE6000000), blurRadius: 6),
                // 은은한 테두리 (사방 1px 그림자)
                Shadow(color: Color(0xCC0B0D26), offset: Offset(1, 0)),
                Shadow(color: Color(0xCC0B0D26), offset: Offset(-1, 0)),
                Shadow(color: Color(0xCC0B0D26), offset: Offset(0, 1)),
                Shadow(color: Color(0xCC0B0D26), offset: Offset(0, -1)),
                Shadow(
                    color: Color(0xCC0B0D26),
                    blurRadius: 2,
                    offset: Offset(0, 1.5)),
              ])),
        ),
        const SizedBox(width: 8),
        half(false),
      ],
    );
  }
}
