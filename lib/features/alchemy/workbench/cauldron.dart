part of '../workbench.dart';

/// 넣는 중인 재료 하나 (포물선으로 떨어짐)
class _Drop {
  _Drop(this.m, this.from);
  final MaterialId m;
  final Offset from;
  double t = 0;
}

/// 가마솥 한 칸 (묶음 75 #318 B안: 가마솥 크게)
class _CauldronPage extends StatefulWidget {
  const _CauldronPage(
      {super.key, required this.controller, required this.slot, required this.bus, required this.art});

  final AppController controller;
  final int slot;
  final WorkbenchBus bus;

  /// 솥 그림 상자 (다른 판과 같은 크기, #508)
  final double art;

  @override
  State<_CauldronPage> createState() => _CauldronPageState();
}

class _CauldronPageState extends State<_CauldronPage> with TickerProviderStateMixin {
  AppController get c => widget.controller;
  List<MaterialId> get _put => widget.bus.drafts[widget.slot] ??= [];

  /// 거품 · 불 · 반짝임 · 떠 있는 재료 흔들림
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  /// 묶음 101 #528: 끓이기 시작하면 솥이 반짝 (재료는 이미 솥 안)
  final _pot = GlobalKey<BenchPulseState>();

  /// 시험(pumpAndSettle)에서는 늘 도는 움직임을 멈춘다
  static bool disabledForTests = const bool.fromEnvironment('FLUTTER_TEST') ||
      (() {
        try {
          return Platform.environment.containsKey('FLUTTER_TEST');
        } catch (_) {
          return false;
        }
      })();

  void _syncLoop(bool on) {
    on = on && !disabledForTests && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (on && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!on && _loop.isAnimating) {
      _loop.stop();
    }
  }

  final List<_Drop> _drops = [];

  /// 첨벙 (재료 색, 시작 시각)
  final List<(Color, double)> _splashes = [];
  late final AnimationController _fx = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..addListener(_tick);
  double _fxLast = 0;

  /// 물 색 (바뀔 때 부드럽게)
  Color _liquid = _empty;
  Color _liquidFrom = _empty;
  double _liquidT = 1;

  /// 빈 가마솥: 물 없이 어둡게
  static const Color _empty = Color(0xFF1C1626);

  bool _busy = false;
  bool _filling = false;
  int _fillRun = 0;

  @override
  void initState() {
    super.initState();
    _liquid = _liquidFrom = _waterOf(_put);
    widget.bus.addListener(_onBus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onBus());
  }

  @override
  void dispose() {
    widget.bus.removeListener(_onBus);
    _loop.dispose();
    _fx.dispose();
    super.dispose();
  }

  /// 「채우기」: ① → ⑤ 순서대로 하나씩 떨어짐
  void _onBus() {
    final q = widget.bus.queue.remove(widget.slot);
    if (q == null || !mounted) return;
    final run = ++_fillRun;
    setState(() {
      _put.clear();
      _filling = true;
      _liquidFrom = _liquid = _waterOf(_put);
    });
    () async {
      for (final m in q) {
        await Future<void>.delayed(const Duration(milliseconds: 160));
        if (!mounted || run != _fillRun) return;
        _add(m);
      }
      if (mounted && run == _fillRun) setState(() => _filling = false);
    }();
  }

  /// 물 색: 비면 어둡게, 맞는 레시피면 그 물약 색, 아니면 재료 색을 섞은 색
  Color _waterOf(List<MaterialId> put) {
    if (put.isEmpty) return _empty;
    final f = BrewForecast.of(c, put);
    if (f.id != null) return Color.lerp(PotionIcon.colorOf(f.id), Colors.white, 0.12)!;
    return brewTint(put);
  }

  void _tick() {
    final v = _fx.value;
    final dt = (v - _fxLast).clamp(0.0, 1.0) * 1.4; // 초
    _fxLast = v;
    setState(() {
      for (final d in _drops) {
        d.t += dt / 0.45;
      }
      final landed = _drops.where((d) => d.t >= 1).toList();
      for (final d in landed) {
        _drops.remove(d);
        _land(d.m);
      }
      for (var i = 0; i < _splashes.length; i++) {
        _splashes[i] = (_splashes[i].$1, _splashes[i].$2 + dt / 0.5);
      }
      _splashes.removeWhere((s) => s.$2 >= 1);
      if (_liquidT < 1) _liquidT = math.min(1, _liquidT + dt / 0.5);
    });
    if (_drops.isEmpty && _splashes.isEmpty && _liquidT >= 1) {
      _fx.stop();
    }
  }

  void _kickFx() {
    if (!_fx.isAnimating || _fx.value > 0.6) {
      _fxLast = 0;
      _fx.forward(from: 0);
    }
  }

  void _recolor() {
    _liquidFrom = Color.lerp(_liquidFrom, _liquid, _liquidT)!;
    _liquid = _waterOf(_put);
    _liquidT = 0;
  }

  void _land(MaterialId m) {
    _splashes.add((materialTint(m), 0));
    _recolor();
    if (c.sound) Sfx.play(SfxKind.pong, volume: 0.7);
    if (c.vibrate) HapticFeedback.lightImpact();
  }

  int _left(MaterialId m) => c.player.materialCount(m) - _put.where((x) => x == m).length;

  bool _canAdd(MaterialId m) {
    if (_left(m) <= 0) return false;
    if (AlchemyRules.isAdditive(m)) return !_put.any(AlchemyRules.isAdditive);
    return _put.where((x) => !AlchemyRules.isAdditive(x)).length < AlchemyRules.maxIngredients;
  }

  /// 재료를 넣는다 (선반 아래에서 솥으로 떨어짐)
  void _add(MaterialId m) {
    if (!_canAdd(m)) return;
    setState(() {
      _put.add(m);
      _drops.add(_Drop(m, const Offset(0.5, 1.3)));
    });
    widget.bus.changed();
    _kickFx();
  }

  /// [i] 번째 재료를 뺀다 (뒤 재료가 한 칸씩 당겨짐)
  void _removeAt(int i) {
    if (i < 0 || i >= _put.length) return;
    setState(() {
      _put.removeAt(i);
      _recolor();
    });
    widget.bus.changed();
    _kickFx();
  }

  void _removeLast() => _removeAt(_put.length - 1);

  Future<void> _boil({bool unknown = false}) async {
    if (_put.isEmpty || _busy) return;
    if (unknown) {
      final go = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: AppColors.night,
          title: Text('모르는 조합이에요', style: AppText.title(18)),
          content: const KText('어떤 물약이 나올지 몰라요. 그래도 끓일까요?', style: TextStyle(color: AppColors.text, fontSize: 14)),
          actions: [
            TextButton(
                key: const Key('unknownBrewNo'), onPressed: () => Navigator.pop(d, false), child: const Text('그만두기')),
            TextButton(
                key: const Key('unknownBrewYes'),
                onPressed: () => Navigator.pop(d, true),
                child: const Text('그래도 끓이기')),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    setState(() => _busy = true);
    final ok = await c.startBrew(widget.slot, [..._put]);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _put.clear();
    });
    widget.bus.changed();
    if (!ok) {
      showTopNotice(context, '끓이지 못했어요.');
    } else {
      unawaited(benchStarted(context, card: _pot));
    }
  }

  Future<void> _collect() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await c.collectBrew(widget.slot);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _liquid = _liquidFrom = _empty;
    });
    if (r != null) await showBrewResult(context, c, r);
  }

  /// 다음 빈 가마솥 (없으면 null)
  int? get _nextEmpty {
    final n = c.cauldronCount;
    for (var k = 1; k < n; k++) {
      final i = (widget.slot + k) % n;
      if (c.alchemy.brews[i] == null) return i;
    }
    return null;
  }

  static String _min(int m) => m >= 60 ? '${m ~/ 60}시간${m % 60 > 0 ? ' ${m % 60}분' : ''}' : '$m분';

  @override
  Widget build(BuildContext context) {
    final brew = c.alchemy.brews[widget.slot];
    final ready = c.brewReady(widget.slot);
    final idle = brew == null;
    final n = c.cauldronCount;
    final forecast = idle ? BrewForecast.of(c, _put) : null;
    _syncLoop(brew != null || _put.isNotEmpty || (forecast?.exact ?? false));
    final brewPut = brew == null
        ? const <MaterialId>[]
        : [
            for (final n in brew.put)
              if (Materials.byName(n) case final m?) m
          ];
    return LayoutBuilder(builder: (context, box) {
      final pot = widget.art;
      final liquid = brew == null
          ? Color.lerp(_liquidFrom, _liquid, Curves.easeOut.transform(_liquidT))!
          : (BrewForecast.of(c, brewPut).id != null
              ? Color.lerp(PotionIcon.colorOf(BrewForecast.of(c, brewPut).id), Colors.white, 0.12)!
              : brewTint(brewPut));
      final pct = brew == null
          ? 0.0
          : () {
              final total = brew.readyAt.difference(brew.startedAt).inSeconds;
              final done = c.now.difference(brew.startedAt).inSeconds;
              return total <= 0 ? 1.0 : (done / total).clamp(0.0, 1.0);
            }();
      final floating = idle ? _put : brewPut;
      final potArea = GestureDetector(
        onTap: ready ? _collect : null,
        child: SizedBox(
          key: const Key('cauldronPot'),
          width: pot,
          height: pot,
          child: AnimatedBuilder(
            animation: _loop,
            builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
              // 끓는 동안 아래 불빛
              if (brew != null && !ready)
                Positioned.fill(
                  child: CustomPaint(painter: _FirePainter(t: _loop.value, big: true, ready: ready)),
                ),
              Positioned.fill(
                  child: Image.asset('assets/images/alchemy_cauldron.webp',
                      key: const Key('cauldronArt'),
                      errorBuilder: (_, __, ___) => Image.asset('assets/images/alchemy_cauldron_base.webp'))),
              Positioned.fill(
                child: ColorFiltered(
                  key: Key(floating.isEmpty && idle ? 'cauldronEmpty' : 'cauldronWater'),
                  colorFilter: ColorFilter.mode(liquid, BlendMode.modulate),
                  child: Image.asset('assets/images/alchemy_brew.webp',
                      key: const Key('cauldronLiquid'), errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ),
              for (final (color, p) in _splashes)
                Positioned(
                  left: pot * (0.5 - 0.22 * (0.7 + p * 0.5)),
                  top: pot * (_mouthY - 0.3 * (0.7 + p * 0.5)),
                  width: pot * 0.44 * (0.7 + p * 0.5),
                  height: pot * 0.44 * (0.7 + p * 0.5),
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1 - p).clamp(0.0, 1.0),
                      child: ColorFiltered(
                        colorFilter: ColorFilter.mode(color, BlendMode.modulate),
                        child: Image.asset('assets/images/fx_splash.webp',
                            key: const Key('fxSplash'), errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BrewFx(
                      t: _loop.value,
                      liquid: liquid,
                      boiling: brew != null && !ready,
                      splashes: [..._splashes],
                      glow: idle && (forecast?.exact ?? false),
                      hover: false,
                      empty: idle && _put.isEmpty,
                    ),
                  ),
                ),
              ),
              // 넣은 재료가 물 위에 순서대로 둥둥 (누르면 빠짐)
              for (final (i, m) in floating.indexed)
                () {
                  final k = floating.length;
                  final s = pot * 0.13;
                  final span = pot * 0.46;
                  final x = pot * 0.5 + (k == 1 ? 0 : (i / (k - 1) - 0.5) * span) - s / 2;
                  final bob = math.sin((_loop.value + i * 0.23) * math.pi * 2);
                  final y = pot * _mouthY - s * 0.62 + bob * pot * 0.008 + ((i % 2) * pot * 0.018);
                  final special = AlchemyRules.isAdditive(m);
                  return Positioned(
                    key: Key('float_$i'),
                    left: x,
                    top: y,
                    width: s,
                    height: s,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: idle && !_filling ? () => _removeAt(i) : null,
                      child: Transform.rotate(
                        angle: bob * 0.08,
                        child: Container(
                          decoration: special
                              ? BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.goldBright, width: 2),
                                  boxShadow: const [BoxShadow(color: Color(0x99FFD86B), blurRadius: 6)],
                                )
                              : null,
                          child: MaterialIcon(m, size: s),
                        ),
                      ),
                    ),
                  );
                }(),
              for (final d in _drops)
                () {
                  final t = Curves.easeIn.transform(d.t.clamp(0.0, 1.0));
                  final x = d.from.dx + (0.5 - d.from.dx) * t;
                  final y0 = d.from.dy, y1 = _mouthY;
                  final y = y0 + (y1 - y0) * t - math.sin(t * math.pi) * 0.35;
                  final s = pot * 0.16 * (1 - t * 0.3);
                  return Positioned(
                    left: x * pot - s / 2,
                    top: y * pot - s / 2,
                    child: IgnorePointer(child: Transform.rotate(angle: t * 2.4, child: MaterialIcon(d.m, size: s))),
                  );
                }(),
              if (ready)
                Positioned(
                  left: pot * 0.5 - pot * 0.14,
                  top: pot * (_mouthY - 0.16 - 0.04 * math.sin(_loop.value * 2 * math.pi)),
                  child: Container(
                    key: const Key('brewRise'),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0xAAFFE38A), blurRadius: 18, spreadRadius: 2)],
                    ),
                    // 묶음 86 #430: 다 끓으면 그 물약 그림 (그림이 없는 물약만 아이콘)
                    child: switch (BrewForecast.of(c, brewPut)) {
                      final f when f.exact && f.id != null => PotionIcon(potion: f.id, size: pot * 0.3),
                      _ => Icon(Icons.science_rounded, size: pot * 0.26, color: Color.lerp(liquid, Colors.white, 0.25)),
                    },
                  ),
                ),
              if (brew != null && !ready)
                Positioned(
                  right: 0,
                  top: pot * 0.04,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(alignment: Alignment.center, children: [
                      CircularProgressIndicator(
                        key: const Key('brewRing'),
                        value: pct,
                        strokeWidth: 4,
                        backgroundColor: Colors.white12,
                        valueColor: const AlwaysStoppedAnimation(AppColors.goldBright),
                      ),
                      Text(() {
                        final left = brew.readyAt.difference(c.now);
                        return left.inMinutes >= 60 ? '${left.inHours}h' : '${left.inMinutes + 1}분';
                      }(), style: const TextStyle(color: AppColors.text, fontSize: 11, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      );
      final next = _nextEmpty;
      return ListView(
        key: Key('cauldronScroll_${widget.slot}'),
        padding: EdgeInsets.zero,
        children: [
          // 묶음 99 #508: 솥 그림이 맨 위 (머리 「‹ 가마솥 1 / 3 ›」는 판 밖에 붙어 있음)
          Center(child: BenchPulse(key: _pot, radius: 200, child: potArea)),
          const SizedBox(height: 8),
          // 「만들어질 물약」 띠
          _ForecastBand(
            controller: c,
            forecast: idle ? forecast! : BrewForecast.of(c, brewPut),
            empty: idle && _put.isEmpty,
            boiling: !idle,
          ),
          const SizedBox(height: 6),
          // ①~⑤ + ✦ (누르면 빠짐) · 묶음 94 #469: 좌우 여백 16
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _Slots(
                put: idle ? _put : brewPut,
                glow: idle && (forecast?.exact ?? false),
                onRemove: idle ? _removeAt : null),
          ),
          // 묶음 94 #469: 큰 버튼은 넣을 때 · 끓는 중 · 다 끓음 모두 칸 아래 같은 자리 (칸과 12)
          if (ready)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: GoldButton(
                key: Key('brewCollect_${widget.slot}'),
                label: '눌러서 받기',
                height: 44,
                fontSize: 16,
                onPressed: _busy ? null : _collect,
              ),
            ),
          if (idle) ...[
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: KText('① → ⑤ 순서대로 · 칸이나 솥 위 재료를 누르면 빠져요',
                  key: Key('brewGuide'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                SizedBox(
                  width: 92,
                  child: FrameButton(
                    key: Key('brewUndo_${widget.slot}'),
                    label: '빼기',
                    height: 44,
                    onPressed: _put.isEmpty || _filling ? null : _removeLast,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: forecast!.unknown && _put.isNotEmpty
                      ? FrameButton(
                          key: Key('brewBoil_${widget.slot}'),
                          label: '모르는 조합이에요 · 그래도 끓이기',
                          height: 44,
                          onPressed: _busy || _filling ? null : () => _boil(unknown: true),
                        )
                      : GoldButton(
                          key: Key('brewBoil_${widget.slot}'),
                          label: forecast.exact ? '끓이기 · ${_min(forecast.minutes!)}' : '끓이기',
                          height: 44,
                          fontSize: 16,
                          onPressed: forecast.exact && !_busy && !_filling ? () => _boil() : null,
                        ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            _Shelf(
              controller: c,
              left: _left,
              canAdd: _canAdd,
              uses: forecast.uses,
              onTap: _filling ? (_) {} : _add,
            ),
          ] else if (!ready && next != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FrameButton(
                key: const Key('brewNextEmpty'),
                label: '빈 가마솥으로 (${next + 1} / $n) ›',
                height: 44,
                onPressed: () => widget.bus.go(next),
              ),
            ),
          // 버튼 아래 화면 끝(홈 막대 위)까지 16 이상
          SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
        ],
      );
    });
  }
}

/// 가마솥 위 띠 「만들어질 물약」: 그림 · 이름 · 품질 · 시간 / 「○개 더 · 다음에 넣을 것」 / 「? 모르는 조합」
class _ForecastBand extends StatelessWidget {
  const _ForecastBand({required this.controller, required this.forecast, required this.empty, required this.boiling});

  final AppController controller;
  final BrewForecast forecast;
  final bool empty;
  final bool boiling;

  @override
  Widget build(BuildContext context) {
    final f = forecast;
    Widget icon;
    String title;
    String sub;
    if (empty) {
      icon = const Icon(Icons.science_outlined, color: AppColors.textMuted, size: 30);
      title = '빈 가마솥';
      sub = '재료를 넣거나 오른쪽 위 「레시피」에서 채워 보세요';
    } else if (f.exact) {
      icon = PotionIcon(potion: f.id, size: 40);
      title = AlchemyRules.info(f.id!).name;
      sub = '품질 ${f.quality!.label == '좋음' ? '상' : f.quality!.label} · ${_CauldronPageState._min(f.minutes!)}';
    } else if (f.partial) {
      icon = Stack(alignment: Alignment.center, children: [
        const Opacity(opacity: 0.35, child: PotionIcon(size: 40, suspicious: true)),
        Text('${f.more}', style: AppText.title(16, color: AppColors.goldBright)),
      ]);
      title = '${f.more}개 더';
      sub = f.next == null ? '레시피 중간이에요' : '다음에 넣을 것: ${Materials.needName(f.next!)}';
    } else {
      icon = Text('?', style: AppText.title(28, color: AppColors.textMuted));
      title = '?';
      sub = '모르는 조합';
    }
    return Container(
      key: Key(empty
          ? 'forecastEmpty'
          : f.exact
              ? 'forecast_${f.id!.name}'
              : f.partial
                  ? 'forecastPartial'
                  : 'forecastUnknown'),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: const Color(0xCC12142E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: f.exact ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        SizedBox(width: 44, height: 44, child: Center(child: icon)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(boiling ? '끓이는 물약' : '만들어질 물약',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700)),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: f.exact ? AppColors.goldBright : AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
            KText(sub, maxLines: 2, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          ]),
        ),
      ]),
    );
  }
}

/// 넣은 재료 칸 ①~⑤ + ✦ (넣은 순서). 칸을 누르면 그 재료가 빠짐
class _Slots extends StatelessWidget {
  const _Slots({required this.put, required this.glow, this.onRemove});

  final List<MaterialId> put;
  final bool glow;

  /// put 의 몇 번째를 뺄지 (끓는 중이면 null)
  final ValueChanged<int>? onRemove;

  static const _nums = ['①', '②', '③', '④', '⑤'];

  @override
  Widget build(BuildContext context) {
    final base = [
      for (final (i, m) in put.indexed)
        if (!AlchemyRules.isAdditive(m)) (i, m)
    ];
    final add = [
      for (final (i, m) in put.indexed)
        if (AlchemyRules.isAdditive(m)) (i, m)
    ].firstOrNull;
    Widget cell((int, MaterialId)? at, String mark, int k, {bool special = false}) => Expanded(
          child: GestureDetector(
            key: Key(special ? 'brewSlotAdd' : 'brewSlot_$k'),
            onTap: at == null || onRemove == null ? null : () => onRemove!(at.$1),
            child: Container(
              height: 44,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: AppColors.slotBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: glow || (special && at != null)
                        ? AppColors.goldBright
                        : special
                            ? AppColors.gold.withValues(alpha: 0.6)
                            : AppColors.gold.withValues(alpha: 0.35),
                    width: glow ? 1.6 : 1),
                boxShadow: glow ? const [BoxShadow(color: Color(0x88FFD86B), blurRadius: 8)] : null,
              ),
              child: Stack(children: [
                if (at != null) Center(child: MaterialIcon(at.$2, size: 32)),
                Positioned(
                  left: 3,
                  top: 1,
                  child: Text(mark,
                      style: TextStyle(
                          color: special ? AppColors.goldBright : AppColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ),
        );
    return Row(key: const Key('brewSlots'), children: [
      for (var i = 0; i < AlchemyRules.maxIngredients; i++) cell(i < base.length ? base[i] : null, _nums[i], i),
      cell(add, '✦', 5, special: true),
    ]);
  }
}
