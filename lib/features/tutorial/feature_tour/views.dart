part of '../feature_tour.dart';

class _TourView extends StatefulWidget {
  const _TourView({required this.step, required this.onSkip});

  final TourStep step;
  final VoidCallback onSkip;

  @override
  State<_TourView> createState() => _TourViewState();
}

class _TourViewState extends State<_TourView> {
  // 묶음 77 #352: 안내가 떠 있는 동안 정령 얼굴 · 말풍선 줄은 숨김
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => tourShowing.value++);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (tourShowing.value > 0) tourShowing.value--;
    });
    super.dispose();
  }

  TourStep get step => widget.step;
  VoidCallback get onSkip => widget.onSkip;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final h = step.hole;
    // 묶음 77 #352: 말풍선은 밝힌 곳 바로 위(밝힌 곳이 위쪽이면 바로 아래)에 16 띄워, 밝힌 곳 쪽으로 정렬
    final above = h != null && h.center.dy > size.height * 0.45;
    final bubble = Column(mainAxisSize: MainAxisSize.min, children: [
      // 말풍선은 아래 버튼을 막지 않는다 (말풍선 버튼만 눌린다)
      IgnorePointer(
          child: BulssiBubble(
              key: const Key('tourLine'), line: step.line, size: 52)),
      if (step.button != null) ...[
        const SizedBox(height: 8),
        GoldButtonLite(
          key: const Key('tourButton'),
          label: step.button!.$1,
          onPressed: step.button!.$2,
        ),
      ],
    ]);
    final opened = step.opened;
    return Stack(fit: StackFit.expand, children: [
      if (opened != null) ...[
        const Spotlight(hole: null, onTap: null, dim: 0.72),
        Center(child: _OpenedCard(name: opened.$1, icon: opened.$2)),
      ],
      if (h != null)
        step.onTap == null
            ? HoleSpotlight(hole: h, round: step.round, label: step.label)
            : DragThrough(
                child: Spotlight(
                    hole: h,
                    onTap: step.onTap,
                    round: step.round,
                    label: step.label,
                    dim: 0.6),
              ),
      if (h == null)
        Positioned(left: 14, right: 14, bottom: pad.bottom + 96, child: bubble)
      else
        Positioned(
          left: 14,
          right: 14,
          top: above ? null : math.min(h.bottom + 16, size.height - pad.bottom - 140),
          bottom: above ? math.min(size.height - h.top + 16, size.height - pad.top - 140) : null,
          child: Align(
            key: const Key('tourBubbleAlign'),
            alignment: h.center.dx > size.width * 0.6
                ? Alignment.centerRight
                : h.center.dx < size.width * 0.4
                    ? Alignment.centerLeft
                    : Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.min(size.width - 28, 340)),
              child: bubble,
            ),
          ),
        ),
      Positioned(
        right: 10,
        top: pad.top + 56,
        child: TextButton(
          key: const Key('tourSkip'),
          onPressed: onSkip,
          child: const Text('건너뛰기',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ),
      ),
    ]);
  }
}

/// 말풍선 아래 작은 금빛 버튼
class GoldButtonLite extends StatelessWidget {
  const GoldButtonLite({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: const Color(0xFF1A1405),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10)),
        onPressed: onPressed,
        child: Text(label,
            maxLines: 1,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      );
}

/// 밝힌 곳은 아래 실제 버튼을 그대로 누르게 두고, 나머지만 막는 어두운 막
class HoleSpotlight extends StatelessWidget {
  const HoleSpotlight(
      {super.key,
      required this.hole,
      this.round = false,
      this.label = '눌러 보세요'});

  final Rect hole;
  final bool round;
  final String label;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Stack(fit: StackFit.expand, children: [
      // 묶음 26 #173: 어둠막 위 위아래 끌기는 아래 화면 스크롤로 넘긴다 (누르기는 구멍만)
      DragThrough(
        child: _HoleBlocker(
          hole: hole,
          round: round,
          child: Spotlight(hole: hole, onTap: null, round: round, dim: 0.6,
              showFinger: false),
        ),
      ),
      // 묶음 26 #179: 둥근 곳(지도 몬스터)은 손가락이 몬스터를 가리지 않게 원 아래 옆에서
      Positioned(
        left: (round ? hole.center.dx + hole.width * 0.22 : hole.center.dx - 10)
            .clamp(8.0, w - 150),
        top: round ? hole.bottom - hole.height * 0.12 : hole.bottom - 6,
        child: IgnorePointer(
            child: FingerHint(key: const Key('tourFinger'), label: label)),
      ),
    ]);
  }
}

class _HoleBlocker extends SingleChildRenderObjectWidget {
  const _HoleBlocker({required this.hole, required this.round, super.child});

  final Rect hole;
  final bool round;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHoleBlocker(hole, round);

  @override
  void updateRenderObject(BuildContext context, _RenderHoleBlocker r) {
    r
      ..hole = hole
      ..round = round;
  }
}

class _RenderHoleBlocker extends RenderProxyBox {
  _RenderHoleBlocker(this.hole, this.round);

  Rect hole;
  bool round;

  bool _inHole(Offset global) {
    if (round) {
      final r = hole.longestSide / 2;
      return (global - hole.center).distanceSquared <= r * r;
    }
    return hole.contains(global);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final global = localToGlobal(position);
    if (_inHole(global)) return false; // 아래 버튼으로 그대로
    result.add(BoxHitTestEntry(this, position));
    return true; // 나머지는 막는다
  }
}

/// 맨 위 화면에서 [global] 자리를 덮는 세로 스크롤 (가장 안쪽)
ScrollableState? scrollableAt(Offset global) {
  ScrollableState? found;
  void visit(Element e) {
    if (e is StatefulElement && e.state is ScrollableState) {
      final s = e.state as ScrollableState;
      final route = ModalRoute.of(e);
      final box = e.renderObject;
      if ((route == null || route.isCurrent) &&
          axisDirectionToAxis(s.axisDirection) == Axis.vertical &&
          box is RenderBox &&
          box.attached &&
          box.hasSize &&
          (box.localToGlobal(Offset.zero) & box.size).contains(global)) {
        found = s; // 더 안쪽이 나오면 바꾼다
      }
    }
    e.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return found;
}

/// 안내 어둠막 위에서 위아래로 끌면 아래 화면을 굴린다 (묶음 26 #173)
class DragThrough extends StatefulWidget {
  const DragThrough({super.key, required this.child});

  final Widget child;

  @override
  State<DragThrough> createState() => _DragThroughState();
}

class _DragThroughState extends State<DragThrough> {
  Drag? _drag;

  void _start(DragStartDetails d) {
    final s = scrollableAt(d.globalPosition);
    if (s == null) return;
    _drag = s.position.drag(d, () => _drag = null);
  }

  @override
  void dispose() {
    _drag?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('tourDrag'),
        onVerticalDragStart: _start,
        onVerticalDragUpdate: (d) => _drag?.update(d),
        onVerticalDragEnd: (d) => _drag?.end(d),
        onVerticalDragCancel: () => _drag?.cancel(),
        child: widget.child,
      );
}

/// 「새로 열렸어요」 (묶음 20 #157)
class _OpenedCard extends StatefulWidget {
  const _OpenedCard({required this.name, required this.icon});

  final String name;
  final String icon;

  @override
  State<_OpenedCard> createState() => _OpenedCardState();
}

class _OpenedCardState extends State<_OpenedCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520))
    ..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: CurvedAnimation(parent: _a, curve: Curves.easeOutBack),
      child: Container(
        key: const Key('featureOpened'),
        width: 240,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2B2459), Color(0xFF141638)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.goldBright, width: 2),
          boxShadow: [
            BoxShadow(
                color: AppColors.gold.withValues(alpha: 0.5),
                blurRadius: 32,
                spreadRadius: 2),
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.icon.startsWith('sub_job:'))
            _SubJobArt(main: widget.icon.substring(8))
          else if (widget.icon.startsWith('job_skill:') &&
              JobSkill.values.where((x) => x.name == widget.icon.substring(10)).firstOrNull != null)
            SkillArt.jobIcon(JobSkill.values.firstWhere((x) => x.name == widget.icon.substring(10)), size: 84)
          else
            Image.asset('assets/images/${widget.icon}.webp',
                key: Key('openedIcon_${widget.icon}'),
                width: 84,
                height: 84,
                // 그림이 없으면 빈 칸 대신 메달
                errorBuilder: (_, __, ___) =>
                    Image.asset('assets/images/icon_medal.webp', width: 84, height: 84)),
          const SizedBox(height: 6),
          const Text('새로 열렸어요',
              style: TextStyle(
                  color: AppColors.goldBright,
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(widget.name,
              style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          // 묶음 77 #357: 보조 직업 카드는 세라 한마디
          if (widget.icon.startsWith('sub_job:')) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipOval(
                child: Image.asset('assets/images/npc_sera.webp',
                    width: 40, height: 40, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 40)),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('이제 보조 직업을 하나 더할 수 있다. 이명에 따라 힘도 달라지지.',
                    key: Key('subJobSeraLine'),
                    style: TextStyle(color: AppColors.text, fontSize: 13, height: 1.35)),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// 묶음 77 #357: 주 직업 문장 + 「+」 + 다른 직업 문장
class _SubJobArt extends StatelessWidget {
  const _SubJobArt({required this.main});
  final String main;

  @override
  Widget build(BuildContext context) {
    final m = JobId.values.where((j) => j.name == main).firstOrNull ?? JobId.warrior;
    final other = m == JobId.mage ? JobId.knight : JobId.mage;
    return SizedBox(
      key: const Key('subJobArt'),
      height: 84,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        JobEmblem(m, size: 62),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.add_rounded, color: AppColors.goldBright, size: 26),
        ),
        Opacity(opacity: 0.7, child: JobEmblem(other, size: 50)),
      ]),
    );
  }
}
