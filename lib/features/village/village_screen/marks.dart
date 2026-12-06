part of '../village_screen.dart';

class _AskMark extends StatelessWidget {
  const _AskMark({required this.kind});

  final AskKind kind;

  @override
  Widget build(BuildContext context) {
    final look = askLook(kind);
    return Container(
      key: Key('askKind_${kind.name}'),
      width: 15,
      height: 15,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: look.fill,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter),
        shape: BoxShape.circle,
        border: Border.all(color: look.edge, width: 1.2),
        boxShadow: [BoxShadow(color: look.glow, blurRadius: 6)],
      ),
      child: kind == AskKind.special
          ? Icon(Icons.star_rounded, size: 11, color: look.ink)
          : Text('!',
              style: TextStyle(
                  color: look.ink,
                  fontSize: 11,
                  height: 1.0,
                  fontWeight: FontWeight.w900)),
    );
  }
}

/// 은은한 금빛 점 (묶음 43: 오늘 할 일이 남았을 때, 빨간 점보다 약하게)
class SoftDot extends StatelessWidget {
  const SoftDot({super.key, this.size = 9});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Color(0xCCF3D27A),
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x88F3D27A), blurRadius: 5)],
        ),
      );
}

class _RedDot extends StatelessWidget {
  const _RedDot();

  @override
  Widget build(BuildContext context) => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: const Color(0xFFFF4D4D),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
      );
}

/// 오른쪽 아래 「전체 ○」 (시설 12곳부터)
class _AllButton extends StatelessWidget {
  const _AllButton(
      {required this.count, required this.news, required this.onTap});

  final int count;
  final bool news;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('villageAllButton'),
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            height: 36,
            margin: const EdgeInsets.only(top: 2, right: 2),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFFE8C46A), Color(0xFFB8862E)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text('전체 $count',
                style: AppText.title(14, color: AppColors.night)),
          ),
          if (news) const Positioned(right: 0, top: 0, child: _RedDot()),
        ]),
      );
}

/// 마을 탭 처음 소개 (탑을 비추며 3줄, 건너뛰기 가능)
class _IntroOverlay extends StatelessWidget {
  const _IntroOverlay({
    required this.line,
    required this.last,
    required this.onNext,
    required this.onSkip,
  });

  final String line;
  final bool last;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('villageIntro'),
        behavior: HitTestBehavior.opaque,
        onTap: onNext,
        child: ColoredBox(
          color: const Color(0x66000000),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 70),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BulssiBubble(
                      key: const Key('villageIntroLine'), line: line, size: 52),
                  const SizedBox(height: 10),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (!last)
                      TextButton(
                        key: const Key('villageIntroSkip'),
                        onPressed: onSkip,
                        child: const Text('건너뛰기'),
                      ),
                    const SizedBox(width: 8),
                    GoldButtonLiteBox(
                      label: last ? '알겠어' : '다음',
                      onTap: onNext,
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );
}

/// 작은 금빛 버튼
class GoldButtonLiteBox extends StatelessWidget {
  const GoldButtonLiteBox({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('villageIntroNext'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFFE8C46A), Color(0xFFB8862E)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(label, style: AppText.title(15, color: AppColors.night)),
        ),
      );
}

/// 묶음 54: 건물 단계 표시 (작은 금빛 별을 단계 수만큼)
class StarMark extends StatelessWidget {
  const StarMark({super.key, required this.star, this.size = 10});

  final int star;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < star; i++)
          Icon(Icons.star_rounded, size: size, color: AppColors.goldBright),
      ]);
}
