part of '../village_screen.dart';

/// 마을 그림: 바탕 위에 건물을 한 채씩. 높이에 맞추고 처음부터 좌우로 끌어서 둘러본다
/// (양쪽 끝에서 멈춤, 아래 작은 위치 막대). 처음엔 건물 3×3 묶음 가운데.
class _VillageArt extends StatefulWidget {
  const _VillageArt({
    super.key,
    required this.act,
    this.topBand,
    required this.all,
    required this.open,
    required this.news,
    required this.ask,
    required this.soft,
    this.focusX,
    required this.stage,
    required this.built,
    this.star = _one,
    this.fixing = _no,
    this.starred = const {},
    required this.lockLabel,
    required this.lighting,
    this.lightRun = 0,
    required this.towerGlow,
    required this.bottomPad,
    required this.onTap,
    this.onBridge,
  });

  final int act;
  final List<FacilityInfo> all;
  final bool Function(Facility) open;
  final bool Function(Facility) news;
  final AskKind? Function(Facility) ask;

  /// 묶음 43 #228: 은은한 점 (빨간 점과 따로) · 처음 맞출 가로 자리 (그림 픽셀)
  final bool Function(Facility) soft;
  final double? focusX;

  /// 묶음 44 #225: 안 열린 건물의 공사 단계 · 이번에 완공 연출을 볼 건물
  final int? Function(Facility) stage;
  final Set<Facility> built;
  final String Function(Facility) lockLabel;

  /// 묶음 54: 건물 단계 · 고치는 중 · 이번에 레벨업 연출을 볼 건물
  final int Function(Facility) star;
  final bool Function(Facility) fixing;
  final Set<Facility> starred;
  static int _one(Facility _) => 1;
  static bool _no(Facility _) => false;

  /// 결말 뒤 처음: 탑 불꽃이 켜지는 연출
  final bool lighting;

  /// 묶음 51: 방문마다 탑 불꽃 연출을 다시 시작하는 번호
  final int lightRun;

  /// 소개 중: 탑을 금빛 테두리로
  final bool towerGlow;

  /// 아래 탭 막대 높이 (그림이 그 아래까지 깔린다)
  final double bottomPad;
  final ValueChanged<FacilityInfo> onTap;

  /// 묶음 52 #243: 빛의 다리 이름표 (3막으로)
  final VoidCallback? onBridge;

  /// 묶음 73 #312: 위쪽 띠 아래 끝 (화면 y)
  final ValueListenable<double>? topBand;

  @override
  State<_VillageArt> createState() => _VillageArtState();
}

class _VillageArtState extends State<_VillageArt> {
  final _scroll = ScrollController();
  /// 마지막으로 가운데 맞춘 화면 크기 (탭을 옮겨 높이가 바뀌면 다시 맞춤)
  Size? _placedFor;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 끝까지 끌 수 있는 거리 (아직 그리기 전이면 0)
  double get _max => _scroll.hasClients &&
          _scroll.position.hasContentDimensions
      ? _scroll.position.maxScrollExtent
      : 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      const art = VillageScreen.art;
      const cl = VillageScreen.cluster;
      // 높이에 맞춘다 (아주 넓은 화면이면 폭에 맞추고 위아래를 조금 자름)
      final s = math.max(h / art.height, w / art.width);
      final fullW = art.width * s;
      final fullH = art.height * s;
      // 위아래가 남으면 3×3 묶음이 가운데 오게
      final oy = (h / 2 - cl.center.dy * s).clamp(h - fullH, 0.0);
      if (_placedFor != Size(w, h)) {
        _placedFor = Size(w, h);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(
                ((widget.focusX ?? cl.center.dx) * s - w / 2).clamp(0.0, _max));
          }
        });
      }
      return Stack(children: [
        SingleChildScrollView(
          key: const Key('villageScroll'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: SizedBox(
              width: fullW, height: h, child: _scene(s, Offset(0, oy), w)),
        ),
        // 아래 작은 위치 막대
        if (fullW > w + 1)
          Positioned(
            left: w * 0.32,
            right: w * 0.32,
            bottom: widget.bottomPad + 8,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _scroll,
                builder: (context, _) {
                  final max = _max;
                  final at = max <= 0
                      ? 0.5
                      : (_scroll.offset / max).clamp(0.0, 1.0);
                  final frac = (w / fullW).clamp(0.1, 1.0);
                  return LayoutBuilder(builder: (context, bar) {
                    final bw = bar.maxWidth;
                    return Container(
                      key: const Key('villageBar'),
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0x88000000),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Stack(children: [
                        Positioned(
                          left: (bw - bw * frac) * at,
                          width: bw * frac,
                          top: 0,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.goldBright,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ]),
                    );
                  });
                },
              ),
            ),
          ),
      ]);
    });
  }

  /// 바탕 + 건물 (그림 픽셀 → 화면: ×[s], [o] 만큼 옮김)
  Widget _scene(double s, Offset o, double viewW) {
    const art = VillageScreen.art;
    final bg = widget.act == 3
        ? 'assets/images/village_bg_end.webp'
        : 'assets/images/village_bg.webp';
    Rect r(double x, double y, double w, double h) =>
        Rect.fromLTWH(o.dx + x * s, o.dy + y * s, w * s, h * s);
    const t = VillageScreen.tower;
    return Stack(clipBehavior: Clip.hardEdge, children: [
      Positioned.fromRect(
        rect: r(0, 0, art.width, art.height),
        child: Image.asset(bg,
            fit: BoxFit.fill,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFF1A1D4A))),
      ),
      // 결말 뒤 처음: 탑 불꽃이 켜진다 (1초쯤)
      if (widget.lighting)
        Positioned.fromRect(
          key: const Key('towerLight'),
          rect: r(t.left - 120, t.top - 60, t.width + 240, t.height + 120),
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(widget.lightRun),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1100),
              builder: (context, k, _) => Opacity(
                opacity: math.sin(k * math.pi) * 0.9,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(colors: [
                      Color(0xFFFFE9A0),
                      Color(0x88FFB347),
                      Color(0x00FFB347),
                    ], stops: [0, 0.35, 1]),
                  ),
                ),
              ),
            ),
          ),
        ),
      // 묶음 69 #283: 2막 잿빛 안개 겹침은 없앰 (2막 내내 1막처럼 맑게)
      for (final f in widget.all) _building(f, r),
      // 건물 이름표 (#212): 건물 아래쪽 가운데, 건물보다 위에
      for (final f in widget.all) _tag(f, r),
      if (widget.onBridge != null && widget.act == 3) _bridgeTag(r, viewW),
      // 소개 중: 탑을 금빛 테두리로 비춤
      if (widget.towerGlow)
        Positioned.fromRect(
          key: const Key('towerGlow'),
          rect: r(t.left - 14, t.top + 4, t.width + 28, t.height + 10),
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.goldBright, width: 2.5),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.6),
                      blurRadius: 16),
                ],
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _building(
      FacilityInfo f, Rect Function(double, double, double, double) r) {
    final open = widget.open(f.facility);
    // 묶음 80 #368: 열리기 전 주점은 빈 공터 (그림 없이 이름표만)
    if (f.facility == Facility.tavern && !open) return const SizedBox.shrink();
    final sp = f.spot;
    // 건물 그림은 정사각형, 아래 3% 는 여백
    final rect = r(sp.x - sp.w / 2, sp.y - sp.w * 0.97, sp.w, sp.w);
    final stage = open ? null : widget.stage(f.facility);
    final dim = !open && f.facility != Facility.market && stage == null;
    Widget pic = Image.asset(
        stage != null
            ? f.buildAsset(stage)
            : f.facility == Facility.market && !open
                ? FacilityInfo.marketBuild
                : f.assetAt(open ? widget.star(f.facility) : 1),
        key: stage != null ? Key('build${stage}_${f.facility.name}') : null,
        fit: BoxFit.contain,
        // 묶음 67: ★ 그림이 아직 없으면 ★1 그림
        errorBuilder: (_, __, ___) => stage == null && open
            ? Image.asset(f.asset, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())
            : const SizedBox());
    // 묶음 44 #225: 열린 뒤 처음 → 공사 그림이 완공 그림으로 바뀌며 금빛으로 반짝 (1초쯤)
    if (open && widget.built.contains(f.facility)) {
      pic = _BuiltReveal(
          key: Key('builtReveal_${f.facility.name}'),
          from: f.buildAsset(3),
          to: pic,
          name: f.name);
    } else if (open && widget.starred.contains(f.facility)) {
      // 묶음 54: 레벨업 → 앞 단계 그림이 새 그림으로 바뀌며 금빛 + 「여관 ★2!」
      final s = widget.star(f.facility);
      pic = _BuiltReveal(
          key: Key('starReveal_${f.facility.name}'),
          from: f.assetAt(s - 1),
          to: pic,
          name: f.name,
          label: '${f.name} ★$s!');
    }
    if (dim) {
      pic = ColorFiltered(
        colorFilter: const ColorFilter.mode(Color(0xFF3A3A55), BlendMode.modulate),
        child: pic,
      );
    }
    // 누르는 곳은 건물 가운데 부분만 (이웃 건물과 겹친 투명한 둘레는 빼고)
    return Positioned.fromRect(
      key: Key('building_${f.facility.name}'),
      rect: rect,
      child: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: pic)),
        Positioned.fromRect(
          rect: Rect.fromLTWH(rect.width * 0.1, rect.height * 0.12,
              rect.width * 0.8, rect.height * 0.88),
          child: Semantics(
            button: true,
            // 묶음 75 #321: 건설 중 건물 이름은 감춤
            label: widget.open(f.facility) ? f.name : '건설 중인 건물',
            child: GestureDetector(
              // 열린 시설만 안내·시험이 찾는 이름 (facility_○○)
              key: open ? Key('facility_${f.facility.name}') : null,
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onTap(f),
            ),
          ),
        ),
      ]),
    );
  }

  /// 건물 이름표 (#212): 열린 건물 「여관」 · 안 열린 건물 「🔒 연금술 공방 · Lv.7」 ·
  /// 거래소 「거래소 · 준비 중」. 빨간 점은 이름표 오른쪽 위
  /// 빛의 다리 (탑 오른쪽 뒤 그림 자리)
  Widget _bridgeTag(Rect Function(double, double, double, double) r, double viewW) {
    final at = r(VillageScreen.bridge.dx, VillageScreen.bridge.dy, 0, 0);
    const half = 70.0;
    // 묶음 73 #312: 위쪽 띠와 겹치면 그 아래로 내려 붙이고, 다리 그림이 화면 밖이면 숨김 (누르는 칸도 같이)
    final band = widget.topBand?.value ?? 0;
    final top = math.max(at.top, band + 6);
    return Positioned(
      left: at.left - half,
      width: half * 2,
      top: top,
      child: AnimatedBuilder(
        animation: Listenable.merge([_scroll, if (widget.topBand case final b?) b]),
        builder: (context, child) {
          final x = at.left - (_scroll.hasClients ? _scroll.offset : 0);
          final shown = x >= 0 && x <= viewW;
          return Visibility(
            visible: shown,
            maintainState: true,
            child: Transform.translate(
              offset: Offset(0, math.max(at.top, (widget.topBand?.value ?? 0) + 6) - top),
              child: child,
            ),
          );
        },
      child: Center(
        child: GestureDetector(
          key: const Key('tag_bridge'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onBridge,
          child: Container(
            padding: const EdgeInsets.fromLTRB(7, 3, 7, 3),
            decoration: BoxDecoration(
              color: const Color(0xE61A1636),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.goldBright, width: 1.2),
              boxShadow: [
                BoxShadow(color: AppColors.gold.withValues(alpha: 0.6), blurRadius: 8),
              ],
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.auto_awesome_rounded, size: 11, color: AppColors.goldBright),
              SizedBox(width: 3),
              Text('빛의 다리',
                  style: TextStyle(
                      color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      ),
      ),
    );
  }

  Widget _tag(FacilityInfo f, Rect Function(double, double, double, double) r) {
    final open = widget.open(f.facility);
    // 묶음 51: 거래소는 완공되면 다른 건물과 같은 이름표
    final market = f.facility == Facility.market && !open;
    final sp = f.spot;
    final bottom = r(sp.x, sp.y, 0, 0);
    // 묶음 44 #225: 짓는 중인 건물은 🔨 + 「Lv.7 완공」 (펫 쉼터 「첫 펫과 함께 완공」)
    final building = !open && !market && widget.stage(f.facility) != null;
    // 안 열린 건물·거래소는 두 줄 (이름 / 열리는 때) — 작은 화면에서도 옆 이름표와 겹치지 않게
    final star = open ? widget.star(f.facility) : 1;
    final fixing = open && widget.fixing(f.facility);
    final sub = market
        ? '준비 중'
        : open
            ? (fixing ? '고치는 중' : null)
            : building
                ? f.facility == Facility.shelter
                    ? '첫 펫과 함께\n완공'
                    : '${widget.lockLabel(f.facility)} 완공'
                : widget.lockLabel(f.facility);
    const half = 80.0;
    // 묶음 75 #321: 완성되지 않은 건물(공사 중 · 준비 중 · 잠김)은 망치 + 「건설 중」 (무슨 건물인지 감춤) — 누르면 위쪽 띠
    if (!open) {
      return Positioned(
        left: bottom.left - half,
        width: half * 2,
        top: bottom.top - 14,
        child: Center(
          child: GestureDetector(
            key: Key(market ? 'tag_market' : 'locked_${f.facility.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onTap(f),
            child: Semantics(
              label: '건설 중인 건물',
              button: true,
              excludeSemantics: true,
              child: Container(
                key: Key('building_tag_${f.facility.name}'),
                padding: const EdgeInsets.fromLTRB(6, 2, 7, 2),
                decoration: BoxDecoration(
                  color: const Color(0xD9101024),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.5), width: 1),
                  boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 4)],
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.construction_rounded, size: 11, color: AppColors.gold),
                  SizedBox(width: 3),
                  Text('건설 중',
                      style: TextStyle(
                          color: Color(0xFFCFC6E0), fontSize: 11, height: 1.2, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        ),
      );
    }
    return Positioned(
      left: bottom.left - half,
      width: half * 2,
      top: bottom.top - 14,
      child: Center(
        child: GestureDetector(
          key: Key(market
              ? 'tag_market'
              : open
                  ? 'tag_${f.facility.name}'
                  : 'locked_${f.facility.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onTap(f),
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              padding: EdgeInsets.fromLTRB(building ? 5 : 7, 2, building ? 5 : 7, 2),
              decoration: BoxDecoration(
                color: open
                    ? const Color(0xE61A1636)
                    : const Color(0xD9101024),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                    color: open
                        ? AppColors.goldBright
                        : AppColors.gold.withValues(alpha: 0.5),
                    width: 1),
                boxShadow: const [
                  BoxShadow(color: Color(0x88000000), blurRadius: 4),
                ],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!open && !market) ...[
                    Icon(
                        building
                            ? Icons.construction_rounded
                            : Icons.lock_rounded,
                        size: 10,
                        color: building
                            ? AppColors.gold
                            : AppColors.textMuted),
                    const SizedBox(width: 2),
                  ],
                  Text(f.name,
                      maxLines: 1,
                      style: TextStyle(
                          color:
                              open ? AppColors.goldBright : const Color(0xFFCFC6E0),
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: FontWeight.w800)),
                  // 묶음 54: 건물 단계 ★
                  if (star >= 2) ...[
                    const SizedBox(width: 2),
                    StarMark(key: Key('tagStar_${f.facility.name}'), star: star),
                  ],
                ]),
                if (sub != null)
                  Text(sub,
                      key: Key(fixing
                          ? 'tagFixing_${f.facility.name}'
                          : 'tagSub_${f.facility.name}'),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: building ? 9 : 9.5,
                          height: 1.15,
                          fontWeight: FontWeight.w700)),
              ]),
            ),
            // 묶음 43 #228: 오늘 하루 훈련 전이면 은은한 금빛 점 (왼쪽 위)
            if (open && widget.soft(f.facility) && !widget.news(f.facility))
              Positioned(
                  key: Key('soft_${f.facility.name}'),
                  left: -5,
                  top: -5,
                  child: const SoftDot()),
            if (open && widget.news(f.facility))
              Positioned(
                  left: widget.ask(f.facility) != null ? -5 : null,
                  right: widget.ask(f.facility) != null ? null : -5,
                  top: -6,
                  child: const _RedDot()),
            // 묶음 42 #226: 부탁 「!」 (오른쪽 위, 빨간 점은 왼쪽으로)
            if (widget.ask(f.facility) case final k? when open)
              Positioned(
                  key: Key('ask_${f.facility.name}'),
                  right: -7,
                  top: -8,
                  child: _AskMark(kind: k)),
          ]),
        ),
      ),
    );
  }
}

/// 묶음 44 #225: 완공 연출 — 공사 그림이 완공 그림으로 바뀌며 금빛으로 반짝 + 「○○ 완공!」
class _BuiltReveal extends StatelessWidget {
  const _BuiltReveal(
      {super.key, required this.from, required this.to, required this.name, this.label});

  final String from;
  final Widget to;
  final String name;

  /// 띄울 글 (없으면 「○○ 완공!」)
  final String? label;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1600),
        builder: (context, k, _) {
          // 0~0.6 공사 → 완공, 반짝임은 가운데에서 가장 밝게, 글자는 끝까지 남다가 사라짐
          final swap = (k / 0.6).clamp(0.0, 1.0);
          final glow = math.sin(k * math.pi);
          final label = k < 0.85 ? 1.0 : (1 - (k - 0.85) / 0.15);
          return Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: glow * 0.9,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(colors: [
                        Color(0xFFFFF1B8),
                        Color(0x88FFC94A),
                        Color(0x00FFC94A),
                      ], stops: [0, 0.4, 1]),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 1 - swap,
                child: Image.asset(from,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox()),
              ),
            ),
            Positioned.fill(child: Opacity(opacity: swap, child: to)),
            Positioned(
              left: -40,
              right: -40,
              top: -6 - 10 * k,
              child: Opacity(
                opacity: label.clamp(0.0, 1.0),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 3),
                    decoration: BoxDecoration(
                      color: const Color(0xE61A1636),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.goldBright),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.gold.withValues(alpha: 0.7),
                            blurRadius: 10),
                      ],
                    ),
                    child: Text(this.label ?? '$name 완공!',
                        maxLines: 1,
                        style: const TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 12,
                            fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
            ),
          ]);
        },
      );
}
