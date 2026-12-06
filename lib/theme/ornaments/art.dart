part of '../ornaments.dart';

/// 레벨 배지: 월계관 판(ui_level_plaque) + 'Lv.12' + 아래 칭호 리본(ui_ribbon)
class LaurelBadge extends StatelessWidget {
  const LaurelBadge({super.key, required this.level, required this.title});

  final int level;
  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 172,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 0,
            child: SizedBox(
              width: 250,
              height: 116,
              child: Stack(alignment: Alignment.center, children: [
                Image.asset('assets/images/ui_level_plaque.webp',
                    width: 250, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox()),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text('Lv.$level', style: AppText.level(34)),
                ),
              ]),
            ),
          ),
          Positioned(
            top: 104,
            child: SizedBox(
              width: 190,
              height: 68,
              child: Stack(alignment: Alignment.center, children: [
                Image.asset('assets/images/ui_ribbon.webp',
                    width: 190, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox()),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(title,
                      style: const TextStyle(
                        fontFamily: 'Title',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.goldInk,
                      )),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// 글자를 얹는 그림 배너 (레벨업·던전 클리어·입구 보너스)
class ArtBanner extends StatelessWidget {
  const ArtBanner({
    super.key,
    required this.asset,
    required this.width,
    required this.aspect,
    required this.text,
    this.textOffset = 0,
    this.fontSize = 26,
  });

  final String asset;
  final double width;

  /// 그림의 가로 ÷ 세로
  final double aspect;
  final String text;

  /// 글자를 세로로 옮기는 정도 (-1 위 ~ 1 아래)
  final double textOffset;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width / aspect,
      child: Stack(fit: StackFit.expand, children: [
        Image.asset(asset,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox()),
        Align(
          alignment: Alignment(0, textOffset),
          child: Text(text,
              style: AppText.title(fontSize, color: const Color(0xFFFFF3C8))),
        ),
      ]),
    );
  }
}

/// 탑의 눈 문장 (동그란 금테 안의 눈)
class EyeEmblem extends StatelessWidget {
  const EyeEmblem({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1A1D4A),
        border: Border.all(color: AppColors.goldBright, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 12),
        ],
      ),
      child: Icon(Icons.remove_red_eye_rounded,
          color: AppColors.goldBright,
          size: size * 0.55,
          semanticLabel: '탑의 문장'),
    );
  }
}

/// 화면 위쪽 막대: 문장(또는 뒤로) · 제목 · 오른쪽 칩
class OrnateTopBar extends StatelessWidget {
  const OrnateTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          if (onBack != null)
            // 밝은 하늘 그림 위에서도 보이게 어두운 동그라미를 깐다
            DecoratedBox(
              decoration: const BoxDecoration(
                color: Color(0x990B0D26),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: AppColors.goldBright),
                tooltip: '뒤로',
              ),
            )
          else
            // 눈 문장은 누를 기능이 없어 뺐다 (11-10 A4). 제목이 가운데 오게 빈칸
            const SizedBox(width: 40),
          const SizedBox(width: 6),
          // 11-11 #71: 제목 뒤 어두운 띠를 없애고 글자 그림자·테두리로 읽히게
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: RibbonHeading(title, size: 21),
            ),
          ),
          const SizedBox(width: 6),
          trailing ?? const SizedBox(width: 40),
        ],
      ),
    );
  }
}

/// 둥근 칩 (날씨, AUTO 등)
class ChipBadge extends StatelessWidget {
  const ChipBadge({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC1A1D4A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: AppColors.goldBright),
          const SizedBox(width: 5),
        ],
        Text(text,
            style: const TextStyle(color: AppColors.text, fontSize: 14)),
      ]),
    );
  }
}

/// 화면 전체 배경 (남색 + 보랏빛)
/// 묶음 67 #272: 건물 안 바탕 — 위쪽 기준으로 화면을 덮고(그림 위 40%에 그 건물다운 벽 · 물건),
/// 위는 옅게 · 아래로 갈수록 밤빛에 가까운 그라데이션을 한 겹. 그림이 없으면 아무것도 그리지 않음
class InteriorArt extends StatelessWidget {
  const InteriorArt({super.key, required this.name});
  final String name;

  static String asset(String name) => 'assets/images/bg_in_$name.webp';

  @override
  Widget build(BuildContext context) => Image.asset(
        asset(name),
        key: Key('interior_$name'),
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        frameBuilder: (context, child, frame, sync) => Stack(fit: StackFit.expand, children: [
          child,
          if (frame != null || sync)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.3, 0.6, 1],
                  colors: [Color(0x660B0D26), Color(0x990B0D26), Color(0xDD0B0D26), Color(0xF50B0D26)],
                ),
              ),
            ),
        ]),
      );
}

class NightBackground extends StatelessWidget {
  const NightBackground({
    super.key,
    required this.child,
    this.header = false,
    this.statusScrim = true,
    this.interior,
  });

  final Widget child;

  /// 묶음 67 #272: 건물 안 바탕 그림 (bg_in_<이름>). 그림이 없으면 지금처럼 밤하늘
  final String? interior;

  /// 휴대폰 상태 표시줄(시계·배터리) 뒤에 어두운 띠를 깐다.
  /// 스크롤하는 내용이 표시줄 글자와 겹치지 않게 (11-10 A2).
  final bool statusScrim;

  /// 위쪽에 노을 속 탑 그림 띠(bg_header)를 깐다
  final bool header;

  @override
  Widget build(BuildContext context) {
    if (interior != null) {
      final base = _base(Stack(children: [
        Positioned.fill(child: InteriorArt(name: interior!)),
        Positioned.fill(child: child),
      ]));
      if (!statusScrim) return base;
      return Stack(children: [
        Positioned.fill(child: base),
        const Positioned(top: 0, left: 0, right: 0, child: StatusBarScrim()),
      ]);
    }
    final base = _base(header
        ? Stack(children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 230,
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0, 0.45, 1],
                ).createShader(r),
                blendMode: BlendMode.dstIn,
                child: Opacity(
                  opacity: 0.85,
                  child: Image.asset('assets/images/bg_header.webp',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0.4, -0.2),
                      errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
            ),
            Positioned.fill(child: child),
          ])
        : child);
    if (!statusScrim) return base;
    return Stack(children: [
      Positioned.fill(child: base),
      const Positioned(top: 0, left: 0, right: 0, child: StatusBarScrim()),
    ]);
  }

  Widget _base(Widget child) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.6),
          radius: 1.3,
          colors: [Color(0xFF2E2A6A), Color(0xFF181B45), AppColors.deepNight],
          stops: [0, 0.55, 1],
        ),
      ),
      child: child,
    );
  }
}

/// 상태 표시줄 높이만큼의 어두운 띠 (아래로 살짝 번진다)
class StatusBarScrim extends StatelessWidget {
  const StatusBarScrim({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    if (top <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: Container(
        height: top + 10,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF50B0D26), Color(0xF50B0D26), Color(0x000B0D26)],
            stops: [0, 0.8, 1],
          ),
        ),
      ),
    );
  }
}

/// 그림 위에 얹는 아래쪽 어둠 (그림과 화면이 자연스럽게 이어지게)
class FadeToNight extends StatelessWidget {
  const FadeToNight({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        height: height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00181B45), Color(0xFF181B45)],
          ),
        ),
      ),
    );
  }
}


/// 한글 단어 단위로 줄을 바꾸는 글자 (11-11 #47). Text 와 같이 쓰되
/// '시 / 작해요'처럼 단어 가운데서 끊기지 않는다.
class KText extends StatelessWidget {
  const KText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) => Text(keepAll(data),
      style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
}
