part of '../guild_screen.dart';

/// 점선 테 (아직 없는 직업 칸)
class _DashBorder extends CustomPainter {
  _DashBorder({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashBorder old) => old.color != color;
}

/// 특별 짝 미리보기의 반짝임
class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1400),
        builder: (_, t, c) => DecoratedBox(
          decoration: BoxDecoration(boxShadow: [
            BoxShadow(color: AppColors.goldBright.withValues(alpha: 0.55 * (1 - (t - 0.5).abs() * 2)), blurRadius: 16),
          ]),
          child: c,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.auto_awesome_rounded, color: AppColors.goldBright, size: 18),
          const SizedBox(width: 4),
          child,
          const SizedBox(width: 4),
          const Icon(Icons.auto_awesome_rounded, color: AppColors.goldBright, size: 18),
        ]),
      );
}

/// Lv.15 직업 각성 (묶음 30 #55): 첫 펫 한마디 → 직업 고르기(묶음 76 #340 한 화면) → MP
class JobAwakenScreen extends StatefulWidget {
  const JobAwakenScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<JobAwakenScreen> createState() => _JobAwakenScreenState();
}

class _JobAwakenScreenState extends State<JobAwakenScreen> {
  AppController get c => widget.controller;
  int _step = 0;
  JobId? _main;
  late final bool _repick = c.jobRepick;

  /// 직업을 고른 순간 금빛 터짐 (묶음 35, 고를 때마다 1씩)
  int _burst = 0;

  /// 묶음 76 #340: 보조 직업 단계는 뺌 — 보조는 조합에서만 더한다
  Future<void> _finish() async {
    await c.awakenJob(_main!, subs: const []);
    if (mounted) {
      setState(() {
        _step = 3;
        _burst++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = c.voicePet;
    final Widget body = switch (_step) {
      0 => Column(mainAxisSize: MainAxisSize.min, children: [
          if (pet != null) PetArt.of(pet, size: 140),
          const SizedBox(height: 14),
          // 묶음 57: 개편 전 각성 계정은 다시 고르기 (한 번)
          if (_repick) ...[
            Text('직업이 새로 정리됐어요',
                key: const Key('jobRepickTitle'),
                textAlign: TextAlign.center,
                style: AppText.title(21, color: AppColors.goldBright)),
            const SizedBox(height: 10),
          ],
          _Bubble(
              name: c.companionName,
              line: _repick
                  ? '조합의 직업이 전투 · 생산 · 히든으로 다시 나뉘었어. 주 직업 하나를 대가 없이 새로 골라 봐! 쓴 스킬 포인트도 모두 돌려받았어.'
                  : JobRules.awakenLine),
          const SizedBox(height: 22),
          GoldButton(
              key: const Key('jobAwakenGo'),
              label: '조합에 가기',
              onPressed: () => setState(() => _step = 1)),
        ]),
      1 => JobPicker(
          controller: c,
          onPick: (j) {
            _main = j;
            _finish();
          }),
      _ => Column(mainAxisSize: MainAxisSize.min, children: [
          if (pet != null) PetArt.of(pet, size: 120),
          const SizedBox(height: 12),
          Text('${c.pairName ?? c.mainJobLabel ?? ''}의 길이 열렸어요!',
              textAlign: TextAlign.center,
              style: AppText.title(21, color: AppColors.goldBright)),
          const SizedBox(height: 10),
          const KText('직업 스킬에 쓰는 MP가 생겼어요. 걸으면 차고, 여관에서 쉬거나 레벨이 오르면 가득 차요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
          const SizedBox(height: 10),
          JobMpBar(controller: c),
          const SizedBox(height: 22),
          GoldButton(
              key: const Key('jobAwakenDone'),
              label: '좋아요',
              onPressed: () => Navigator.of(context).pop()),
        ]),
    };
    return PopScope(
      canPop: _step == 3,
      child: Scaffold(
        key: const Key('jobAwakenScreen'),
        backgroundColor: AppColors.deepNight,
        // 묶음 35: 각성 배경 (가운데가 밝아 카드가 잘 읽히게 살짝 어둡게) + 고를 때 금빛 터짐
        body: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/images/bg_job_awaken.webp',
              key: const Key('jobAwakenBg'),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: AppColors.deepNight)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.9,
                colors: [Color(0x99060818), Color(0x66060818)],
              ),
            ),
          ),
          SafeArea(
            child: _step == 1
                // 묶음 76 #340: 한 화면 (가운데만 내려감, 아래 버튼 고정)
                ? Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), child: body)
                : Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                      child: body,
                    ),
                  ),
          ),
          if (_burst > 0)
            IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('burst$_burst'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1000),
                builder: (context, k, _) => k >= 1
                    ? const SizedBox.shrink()
                    : Center(
                        child: Opacity(
                          opacity: (1 - k) * (k < 0.15 ? k / 0.15 : 1),
                          child: Transform.scale(
                            scale: 0.6 + 0.8 * Curves.easeOut.transform(k),
                            child: Image.asset('assets/images/fx_job_awaken.webp',
                                key: const Key('jobAwakenFx'),
                                width: 360,
                                errorBuilder: (_, __, ___) => const SizedBox()),
                          ),
                        ),
                      ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.name, required this.line});

  final String name;
  final String line;

  @override
  Widget build(BuildContext context) => OrnatePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name,
                style: const TextStyle(
                    color: AppColors.goldBright,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            KText(line,
                style: const TextStyle(
                    color: AppColors.text, fontSize: 16, height: 1.45)),
          ],
        ),
      );
}
