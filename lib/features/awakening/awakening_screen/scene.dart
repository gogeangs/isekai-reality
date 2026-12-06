part of '../awakening_screen.dart';

/// 여러 내용 중 [selected] 하나만 보이되, 가장 큰 것만큼 자리를 잡는다
class _SameHeight extends StatelessWidget {
  const _SameHeight({required this.selected, required this.children});

  final int selected;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.topCenter, children: [
      for (var i = 0; i < children.length; i++)
        Visibility(
          visible: i == selected,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: children[i],
        ),
    ]);
  }
}

class _LookCard extends StatelessWidget {
  const _LookCard({
    required this.label,
    required this.image,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String image;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: OrnatePanel(
            highlight: selected,
            radius: 14,
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF3A3F86), Color(0xFF1B1E4C)],
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Opacity(
                    opacity: selected ? 1 : 0.6,
                    child: Image.asset(image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.person_rounded,
                            size: 80,
                            color: AppColors.textMuted)),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(label,
                  style: AppText.title(19,
                      color: selected ? AppColors.goldBright : AppColors.text)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 일러스트 한 장 + 대사창. 화면 어디를 눌러도 다음 대사로 넘어간다.
/// 글자는 한 글자씩 찍히고, 그림은 아주 천천히 다가온다.
class IllustratedScene extends StatelessWidget {
  const IllustratedScene({
    super.key,
    required this.image,
    required this.line,
    required this.lineKey,
    required this.onNext,
    this.speaker,
    this.dialogTop = false,
    this.onSkip,
    this.decoration,
    this.nextLabel,
    this.who,
    this.zoom = true,
  });

  /// 묶음 81 #376: 말하는 이 (얼굴 동그라미 · 이름 칩). null 이고 [speaker] 도 없으면 나레이션
  final SceneWho? who;

  /// 그림을 천천히 당겨 보이기 (각성 장면처럼 그림 위에 사람을 올릴 때는 끈다)
  final bool zoom;

  final String image;
  final String line;

  /// 대사가 바뀔 때마다 달라지는 키 (한 글자씩 찍기를 다시 시작)
  final String lineKey;
  final String? speaker;
  final bool dialogTop;
  final VoidCallback onNext;
  final VoidCallback? onSkip;

  /// 그림 위에 더 올릴 것 (예: 각성 장면의 정령)
  final Widget? decoration;

  /// 있으면 대사창 아래에 버튼으로 보여 준다 (없으면 화면을 눌러 넘김)
  final String? nextLabel;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final dialog = _DialogBox(
      speaker: speaker,
      who: who,
      line: line,
      lineKey: lineKey,
      showTapHint: nextLabel == null,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: nextLabel == null ? onNext : null,
      child: Stack(fit: StackFit.expand, children: [
        ClipRect(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(image),
            tween: Tween(begin: 1.0, end: zoom ? 1.06 : 1.0),
            duration: const Duration(seconds: 8),
            curve: Curves.easeOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              child: Image.asset(image,
                  key: ValueKey(image),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Color(0xFF1B1840))),
            ),
          ),
        ),
        if (decoration != null) Positioned.fill(child: decoration!),
        Positioned(
          left: 14,
          right: 14,
          top: dialogTop ? pad.top + 56 : null,
          bottom: dialogTop ? null : pad.bottom + 18,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dialog,
              if (nextLabel != null) ...[
                const SizedBox(height: 12),
                GoldButton(label: nextLabel!, onPressed: onNext),
              ],
            ],
          ),
        ),
        if (onSkip != null)
          Positioned(
            top: pad.top + 8,
            right: 12,
            child: TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                backgroundColor: const Color(0x990B0D26),
                shape: const StadiumBorder(),
              ),
              child: const Text('건너뛰기 ›',
                  style: TextStyle(
                      color: AppColors.text, fontWeight: FontWeight.w700)),
            ),
          ),
      ]),
    );
  }
}

/// 묶음 81 #376: 이야기 장면에서 말하는 이 — 얼굴 그림(주인공 · 펫 · 마을 사람 · 동료) 또는 이름만
class SceneWho {
  /// 주인공 (얼굴은 오른쪽)
  const SceneWho.hero(HeroLook this.look)
      : pet = null,
        face = null;

  /// 펫
  const SceneWho.pet(Pet this.pet)
      : look = null,
        face = null;

  /// 마을 사람 · 동료 얼굴 그림
  const SceneWho.face(String this.face)
      : look = null,
        pet = null;

  /// 얼굴 그림이 없는 이 (정령 · 왕 등) — 이름 칩만
  const SceneWho.name()
      : look = null,
        pet = null,
        face = null;

  final HeroLook? look;
  final Pet? pet;
  final String? face;

  bool get hero => look != null;
  bool get hasFace => look != null || pet != null || face != null;

  /// 바뀔 때 얼굴을 바꾸는 열쇠
  String get id => look != null ? 'hero' : pet != null ? 'pet:${pet!.uid}' : face ?? 'name';

  /// 펫 · 사람 이름으로 (펫이 없으면 이름만)
  static SceneWho petOr(Pet? p) => p == null ? const SceneWho.name() : SceneWho.pet(p);
}

class _DialogBox extends StatelessWidget {
  const _DialogBox({
    required this.speaker,
    required this.line,
    required this.lineKey,
    required this.showTapHint,
    this.who,
  });

  final String? speaker;
  final SceneWho? who;
  final String line;
  final String lineKey;
  final bool showTapHint;

  static const _fill = Color(0xF0121541);
  static const double faceSize = 56;

  Widget _faceOf(SceneWho w) {
    final Widget pic;
    if (w.look != null) {
      pic = PortraitFace(look: w.look!, fallback: const Icon(Icons.person_rounded, color: AppColors.textMuted));
    } else if (w.pet != null) {
      pic = Padding(padding: const EdgeInsets.all(5), child: PetArt.of(w.pet!, size: faceSize - 10));
    } else {
      pic = Image.asset(w.face!,
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.5),
          errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: AppColors.goldBright));
    }
    return Container(
      key: Key('dialogFace_${w.id}'),
      width: faceSize,
      height: faceSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1A1D4A),
        border: Border.all(color: AppColors.goldBright, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 8)],
      ),
      clipBehavior: Clip.antiAlias,
      child: pic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final monologue = speaker == null;
    final w = monologue ? null : (who ?? const SceneWho.name());
    final right = w?.hero ?? false;
    final box = Container(
      key: const Key('dialogBox'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: _fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldBright, width: 1.6),
        boxShadow: const [
          BoxShadow(color: Color(0x99000000), blurRadius: 14),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 한 글자씩
          SizedBox(
            width: double.infinity,
            child: TweenAnimationBuilder<int>(
              key: ValueKey(lineKey),
              tween: IntTween(begin: 0, end: line.characters.length),
              duration: Duration(milliseconds: 35 * line.characters.length),
              builder: (context, n, _) => Text(
                line.characters.take(n).toString(),
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: monologue ? 16 : 17,
                  fontStyle: monologue ? FontStyle.italic : FontStyle.normal,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (showTapHint)
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.arrow_drop_down_rounded,
                  color: AppColors.goldBright, size: 22),
            ),
        ],
      ),
    );
    if (w == null) return box;
    // 묶음 81 #376: 대사창 위에 말하는 이 얼굴 + 이름 칩 (주인공은 오른쪽, 다른 이는 왼쪽) · 꼬리 없음
    final chip = Container(
      padding: const EdgeInsets.fromLTRB(10, 3, 10, 3),
      decoration: BoxDecoration(
        color: _fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.8), width: 1.2),
      ),
      child: Text(speaker!,
          key: const Key('dialogSpeaker'),
          style: AppText.title(14, color: AppColors.goldBright)),
    );
    final head = Row(
      key: Key('dialogHead_${right ? 'right' : 'left'}'),
      mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!right && w.hasFace) ...[_faceOf(w), const SizedBox(width: 6)],
        Padding(padding: const EdgeInsets.only(bottom: 4), child: chip),
        if (right && w.hasFace) ...[const SizedBox(width: 6), _faceOf(w)],
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: child),
          ),
          child: KeyedSubtree(key: ValueKey('${w.id}:$speaker'), child: head),
        ),
        const SizedBox(height: 6),
        box,
      ],
    );
  }
}

/// 각성 장면에서 어깨 옆에 둥실 떠 있는 정령
class _FloatingSpirit extends StatelessWidget {
  const _FloatingSpirit({required this.kind, required this.size});

  final SpiritKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - t) * 30), child: child),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
                color: spiritColor(kind).withValues(alpha: 0.6),
                blurRadius: 30,
                spreadRadius: 4),
          ],
        ),
        child: SpiritArt(kind: kind, size: size),
      ),
    );
  }
}


/// 만 14세 미만 (11-11 #86): 이용할 수 없다는 안내만 보여 준다.
class AgeBlockedView extends StatelessWidget {
  const AgeBlockedView({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: OrnatePanel(
            key: const Key('ageBlocked'),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_clock_rounded,
                  size: 48, color: AppColors.goldBright),
              const SizedBox(height: 10),
              Text(AgeRules.blockedLine,
                  textAlign: TextAlign.center, style: AppText.title(19)),
              const SizedBox(height: 8),
              const Text('「이세계가 현실이라면?」은 만 14세 이상만 이용할 수 있어요.\n'
                  '조금 더 자란 뒤에 다시 만나요!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.text, fontSize: 14, height: 1.5)),
            ]),
          ),
        ),
      );
}

/// 묶음 25 #163: 각성 장면 자리 계산. 무대 그림은 화면을 꽉 채우게(cover)
/// 놓이므로, 그림 속 마법진 가운데가 화면 어디에 오는지 구해 그 위에 세운다.
/// 크기도 그림 배율을 따라가서 어느 화면에서나 같은 자리·같은 비율.
class FinaleLayout {
  const FinaleLayout(this.circle, this.hero, this.spirit);

  /// 마법진 가운데 (화면 좌표)
  final Offset circle;

  /// 각성자 그림 칸 (아래쪽 가운데가 마법진 가운데)
  final Rect hero;

  /// 정령 칸 (각성자 오른쪽 어깨 높이)
  final Rect spirit;

  static FinaleLayout of(Size screen) {
    const w = _AwakeningScreenState._stageW, h = _AwakeningScreenState._stageH;
    final scale =
        screen.width / w > screen.height / h ? screen.width / w : screen.height / h;
    final rw = w * scale, rh = h * scale;
    final left = (screen.width - rw) / 2, top = (screen.height - rh) / 2;
    final c = Offset(left + rw * _AwakeningScreenState._circleX,
        top + rh * _AwakeningScreenState._circleY);
    // 각성자 키: 그림 높이의 0.44 (그림 비율 460×705)
    final heroH = rh * 0.44;
    final heroW = heroH * 460 / 705;
    final hero = Rect.fromLTWH(c.dx - heroW / 2, c.dy - heroH, heroW, heroH);
    final size = heroH * 0.26;
    final shoulderY = c.dy - heroH * 0.80;
    // 오른쪽 어깨 옆 (좁은 화면에서도 화면 밖으로 나가지 않게)
    final sx = (c.dx + heroW * 0.58).clamp(0.0, screen.width - size / 2 - 6);
    final spirit = Rect.fromCenter(
        center: Offset(sx, shoulderY),
        width: size,
        height: size);
    return FinaleLayout(c, hero, spirit);
  }
}

/// 각성 장면의 각성자 (묶음 18 #147): 남·여를 바꾸면 짧게 빛나며 바뀐다
class _AwakenHero extends StatelessWidget {
  const _AwakenHero({required this.look});

  final HeroLook look;

  @override
  Widget build(BuildContext context) {
    final asset = heroBaseAsset(look);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: AnimatedBuilder(
          animation: anim,
          child: child,
          builder: (context, child) {
            // 바뀌는 순간 하얗게 빛났다가 원래 색으로
            final glow = (1 - (anim.value - 0.5).abs() * 2).clamp(0.0, 1.0);
            return ColorFiltered(
              colorFilter: ColorFilter.mode(
                  Colors.white.withValues(alpha: 0.55 * glow),
                  BlendMode.srcATop),
              child: child,
            );
          },
        ),
      ),
      child: Image.asset(
        asset,
        key: ValueKey(asset),
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        errorBuilder: (_, __, ___) => const SizedBox(),
      ),
    );
  }
}
