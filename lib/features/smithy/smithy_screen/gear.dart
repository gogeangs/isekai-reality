part of '../smithy_screen.dart';

/// 가진 장비 목록 — 「입는 중」 · 「가방」 두 묶음 (접지 않음)
List<Widget> _groupedGear(AppController c, Widget Function(EquipItem item, bool worn) card,
    {bool Function(EquipItem)? where}) {
  bool ok(EquipItem i) => where == null || where(i);
  final worn = [
    for (final s in EquipSlot.values)
      if (c.armory.wornIn(s) case final w? when ok(w)) w,
  ];
  final bag = [
    for (final i in c.armory.items)
      if (!c.armory.isWorn(i) && ok(i)) i,
  ];
  return [
    if (worn.isNotEmpty) ...[
      const _GroupLabel('입는 중', key: Key('group_worn')),
      for (final i in worn) ...[card(i, true), const SizedBox(height: 8)],
    ],
    if (bag.isNotEmpty) ...[
      const _GroupLabel('가방', key: Key('group_bag')),
      for (final i in bag) ...[card(i, false), const SizedBox(height: 8)],
    ],
  ];
}

/// 장비 그림 · 이름 (입는 중 표시)
class _GearHead extends StatelessWidget {
  const _GearHead({required this.item, this.title, this.sub, this.trail});

  final EquipItem item;

  /// 이름 옆 (「능력 절반」)
  final Widget? trail;

  /// 이름 대신 쓸 줄 (「철 검 +3 → +4」)
  final String? title;
  final Widget? sub;

  @override
  Widget build(BuildContext context) => Row(children: [
        EquipIcon(base: item.base, grade: item.grade, size: 48),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              title == null
                  ? EquipName(item, size: 15.5)
                  : Text(title!,
                      style: TextStyle(
                          color: equipGradeColor(item.grade), fontSize: 15.5, fontWeight: FontWeight.w800)),
              if (trail != null) trail!,
            ]),
            if (sub != null) ...[const SizedBox(height: 3), sub!],
          ]),
        ),
      ]);
}

// ───────────────────────── 강화

class _EnhanceBody extends StatefulWidget {
  const _EnhanceBody({required this.controller});

  final AppController controller;

  @override
  State<_EnhanceBody> createState() => _EnhanceBodyState();
}

class _EnhanceBodyState extends State<_EnhanceBody> {
  AppController get c => widget.controller;

  /// 도르군의 숫돌 스위치 (화면을 나갔다 오면 꺼짐 · 한 번 쓰면 저절로 꺼짐)
  bool _whet = false;

  void _snack(String t) => showTopNotice(context, t);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final whets = c.whetstones;
    if (whets <= 0) _whet = false;
    return ListView(
      key: const Key('smithyList'),
      padding: EdgeInsets.fromLTRB(14, 4, 14, 28 + pad.bottom),
      children: [
        if (whets > 0) ...[
          _LineCard(
            key: const Key('whetSwitch'),
            picked: _whet,
            onTap: () => setState(() => _whet = !_whet),
            child: Row(children: [
              const MaterialIconFallback(asset: 'assets/images/item_dorgunWhetstone.webp', size: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Text('도르군의 숫돌 $whets개 · 꼭 성공',
                    style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              Switch(
                key: const Key('whetToggle'),
                value: _whet,
                activeTrackColor: AppColors.gold,
                onChanged: (v) => setState(() => _whet = v),
              ),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        if (c.armory.items.isEmpty)
          const _Empty('강화할 장비가 없어요. 먼저 제작해 보세요.')
        else
          ..._groupedGear(c, (item, worn) => _enhanceCard(item, worn)),
      ],
    );
  }

  Widget _enhanceCard(EquipItem item, bool worn) {
    final check = c.canEnhance(item);
    final p = c.player;
    if (check == CraftCheck.maxed) {
      return _LineCard(
        key: Key('enhanceCard_${item.uid}'),
        picked: worn,
        child: Row(children: [
          Expanded(child: _GearHead(item: item)),
          Container(
            key: Key('enhanceMax_${item.uid}'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.goldBright),
            ),
            child: const Text('최고 단계',
                style: TextStyle(color: AppColors.goldBright, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
        ]),
      );
    }
    final to = item.enhance + 1;
    final need = EquipmentRules.enhanceNeeds(item, to, act: c.oreAct);
    final chance = (c.enhanceChanceShown(to) * 100).round();
    return _LineCard(
      key: Key('enhanceCard_${item.uid}'),
      picked: worn,
      child: Row(children: [
        Expanded(
          child: _GearHead(
            item: item,
            title: '${item.info.name} +${item.enhance} → +$to',
            sub: Wrap(key: Key('enhanceCost_${item.uid}'), spacing: 5, runSpacing: 4, children: [
              _NeedChip(
                  key: const Key('costMana'),
                  icon: _ic('mana_stone', 18),
                  name: '마석',
                  have: p.manaStones,
                  need: need.manaStones),
              _NeedChip(key: const Key('costGold'), icon: _ic('gold', 18), name: '금화', have: p.gold, need: need.gold),
              for (final e in need.materials.entries)
                _NeedChip(
                  key: Key('costMat_${e.key.name}'),
                  icon: MaterialIcon(e.key, size: 18),
                  name: Materials.info(e.key).name,
                  have: p.materialExact(e.key),
                  need: e.value,
                  onTap: () => _shortTap(e.key),
                ),
            ]),
          ),
        ),
        const SizedBox(width: 6),
        Column(mainAxisSize: MainAxisSize.min, children: [
          _SmButton(
            key: Key('enhance_${item.uid}'),
            label: '강화',
            onPressed: check == CraftCheck.ok ? () => _enhance(item, to) : null,
          ),
          const SizedBox(height: 3),
          Text('성공 ${_whet ? 100 : chance}%',
              key: Key('enhanceChance_${item.uid}'),
              style: const TextStyle(color: AppColors.goldBright, fontSize: 13, fontWeight: FontWeight.w800)),
        ]),
      ]),
    );
  }

  /// 모자란 재료 칩: 대장간 가공으로 만들 수 있으면 가공 화면 그 줄로, 아니면 얻는 곳 알림
  void _shortTap(MaterialId m) {
    if (ProcessRules.all.any((r) => r.smithy && r.output == m)) {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SmithyFnScreen(controller: c, fn: SmithyFn.process, focus: m)));
      return;
    }
    final line = EquipmentRules.enhanceSourceLine(m);
    _snack('${Materials.info(m).name} · ${line ?? '모자라요'}');
  }

  Future<void> _enhance(EquipItem item, int to) async {
    final whet = _whet && c.whetstones > 0;
    final ok = await c.enhance(item.uid, whetstone: whet);
    if (!mounted || ok == null) return;
    if (whet) setState(() => _whet = false);
    _snack(whet && ok
        ? '숫돌이 반짝! 강화 성공! ${item.info.name} +$to'
        : ok
            ? '강화 성공! ${item.info.name} +$to'
            : c.lastEnhanceSafe
                ? '강화 실패… 그래도 무사해요! 쓴 재료를 돌려받았어요.'
                : '강화 실패… 장비는 그대로예요.');
  }
}

/// 그림이 없으면 아이콘
class MaterialIconFallback extends StatelessWidget {
  const MaterialIconFallback({super.key, required this.asset, this.size = 32});

  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(asset,
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => Icon(Icons.hardware_rounded, size: size * 0.8, color: AppColors.goldBright));
}

// ───────────────────────── 속성

class _ElementBody extends StatefulWidget {
  const _ElementBody({required this.controller});

  final AppController controller;

  @override
  State<_ElementBody> createState() => _ElementBodyState();
}

class _ElementBodyState extends State<_ElementBody> {
  AppController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return ListView(
      key: const Key('smithyList'),
      padding: EdgeInsets.fromLTRB(14, 4, 14, 28 + pad.bottom),
      children: [
        if (c.armory.items.isEmpty)
          const _Empty('가진 장비가 없어요.')
        else
          ..._groupedGear(
              c,
              (item, worn) => _LineCard(
                    key: Key('elementCard_${item.uid}'),
                    picked: worn,
                    onTap: () => _openSheet(item),
                    child: Row(children: [
                      Expanded(child: _GearHead(item: item)),
                      const SizedBox(width: 6),
                      item.element == null
                          ? SizedBox(
                              key: Key('elementNone_${item.uid}'),
                              width: 30,
                              height: 30,
                              child: CustomPaint(painter: _DashedCircle()),
                            )
                          : ElementIcon(item.element,
                              key: Key('elementOf_${item.uid}'), size: 30, level: item.elementLevel),
                      const SizedBox(width: 8),
                      _SmButton(
                        key: Key('elementBtn_${item.uid}'),
                        label: item.element == null ? '입히기' : '바꾸기',
                        onPressed: () => _openSheet(item),
                      ),
                    ]),
                  )),
        const SizedBox(height: 6),
        const LockedJobPanel(
          title: '대장장이',
          lines: ['속성 작업이 더 싸고 잘 돼요', '속성 강화의 힘이 더 커요'],
        ),
      ],
    );
  }

  Future<void> _openSheet(EquipItem item) => showGameSheet<void>(
        context: context,
        scroll: false,
        builder: (sheet) => SafeArea(
          child: _ElementSheet(controller: c, uid: item.uid),
        ),
      );
}

/// 빈 점선 동그라미 (속성 없음)
class _DashedCircle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final r = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    const n = 12;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(r, i * 2 * math.pi / n, math.pi / n, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 속성 창 — 속성이 없으면 「입히기」(속성 고르기), 있으면 세 큰 단추 (속성 강화 · 바꾸기 · 추출)
class _ElementSheet extends StatefulWidget {
  const _ElementSheet({required this.controller, required this.uid});

  final AppController controller;
  final String uid;

  @override
  State<_ElementSheet> createState() => _ElementSheetState();
}

class _ElementSheetState extends State<_ElementSheet> {
  AppController get c => widget.controller;
  Element? _picked;
  bool _changing = false;
  bool _extra = false;

  bool _can(SmithAction a, Element? e) =>
      c.player.gold >= SmithRules.gold(a) &&
      (SmithRules.cores(a) == 0 ||
          (e != null && c.player.materialCount(EquipmentRules.imbueCore(e)) >= SmithRules.cores(a)));

  String _cost(SmithAction a, Element? e) => [
        '금화 ${SmithRules.gold(a)}',
        if (SmithRules.cores(a) > 0)
          e == null
              ? '빛나는 속성 코어 ${SmithRules.cores(a)}'
              : '${Materials.info(EquipmentRules.imbueCore(e)).name} ${SmithRules.cores(a)}',
      ].join(' + ');

  Future<void> _run(EquipItem it, SmithAction a, {Element? to}) async {
    final r = await c.smith(it.uid, a, to: to, special: a == SmithAction.upgrade && _extra);
    if (!mounted) return;
    showTopNotice(
        context,
        switch (r) {
          SmithResult.ok => switch (a) {
              SmithAction.apply => '${to!.label} 속성을 입혔어요!',
              SmithAction.change => '${to!.label} 속성으로 바꿨어요!',
              SmithAction.extract => '속성을 뽑아 빛나는 코어를 돌려받았어요.',
              SmithAction.upgrade => '속성이 더 진하게 빛나요!',
            },
          SmithResult.failed => SmithRules.failLine,
          SmithResult.cannot => '금화나 빛나는 속성 코어가 모자라요.',
        });
    if (r == SmithResult.ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final it = c.armory.byUid(widget.uid);
          if (it == null) return const SizedBox.shrink();
          const intro = [
            KText('무기는 그 속성으로 공격해요. 방어구·장신구는 그 속성 몬스터에게 덜 다쳐요.',
                key: Key('elementIntro'), style: TextStyle(color: AppColors.text, fontSize: 13)),
            SizedBox(height: 2),
            KText('도르군의 망치질은 가끔 빗나가요. 그때는 금화만 들고, 코어는 돌려받아요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ];
          final picking = it.element == null || _changing;
          final a = it.element == null ? SmithAction.apply : SmithAction.change;
          return SingleChildScrollView(
            key: const Key('elementSheet'),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              _GearHead(item: it),
              const SizedBox(height: 10),
              ...intro,
              const SizedBox(height: 12),
              if (picking) ...[
                _ElementGrid(
                  controller: c,
                  except: it.element,
                  picked: _picked,
                  onPick: (e) => setState(() => _picked = e),
                  keyPrefix: 'pick_${a.name}_${it.uid}',
                ),
                const SizedBox(height: 10),
                Text('드는 것 · ${_cost(a, _picked)}',
                    key: const Key('elementCost'),
                    style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                _SmButton(
                  key: Key('smith_${a.name}_${it.uid}'),
                  label: a == SmithAction.apply ? '입히기' : '바꾸기',
                  sub: '빗나갈 수 있어요',
                  height: 56,
                  fontSize: 18,
                  onPressed: _picked != null && _can(a, _picked) ? () => _run(it, a, to: _picked) : null,
                ),
              ] else ...[
                _bigOption(
                  key: Key('smith_upgrade_${it.uid}'),
                  label: it.elementLevel >= SmithRules.maxLevel ? '가장 진하게 빛나요' : '속성 강화',
                  cost: it.elementLevel >= SmithRules.maxLevel ? null : _cost(SmithAction.upgrade, it.element),
                  onTap: it.elementLevel < SmithRules.maxLevel && _can(SmithAction.upgrade, it.element)
                      ? () => _run(it, SmithAction.upgrade)
                      : null,
                ),
                // 특산물 하나를 더 넣으면 망치질이 안정됨 (숫자는 숨김)
                if (it.elementLevel < SmithRules.maxLevel && c.extraSpecialty != null)
                  InkWell(
                    key: Key('smith_extra_${it.uid}'),
                    onTap: () => setState(() => _extra = !_extra),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        Icon(_extra ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                            color: AppColors.goldBright, size: 24),
                        const SizedBox(width: 4),
                        MaterialIcon(c.extraSpecialty!, size: 22),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                              '특산물 더 넣기 (${Materials.info(c.extraSpecialty!).name} 1)${_extra ? ' — 망치질이 한결 안정돼요' : ''}',
                              style: const TextStyle(color: AppColors.text, fontSize: 13)),
                        ),
                      ]),
                    ),
                  ),
                const SizedBox(height: 8),
                _bigOption(
                  key: Key('smith_change_${it.uid}'),
                  label: '바꾸기',
                  cost: _cost(SmithAction.change, null),
                  onTap: () => setState(() => _changing = true),
                ),
                const SizedBox(height: 8),
                _bigOption(
                  key: Key('smith_extract_${it.uid}'),
                  label: '추출',
                  cost: '금화 ${SmithRules.gold(SmithAction.extract)}',
                  onTap: _can(SmithAction.extract, it.element) ? () => _run(it, SmithAction.extract) : null,
                ),
              ],
            ]),
          );
        },
      );

  Widget _bigOption({required Key key, required String label, String? cost, VoidCallback? onTap}) =>
      _SmButton(key: key, label: label, sub: cost, height: 56, fontSize: 18, onPressed: onTap);
}

/// 속성 열 가지 — 다섯 칸 두 줄. 코어를 가진 것만 밝게, 가진 수를 귀퉁이에
class _ElementGrid extends StatelessWidget {
  const _ElementGrid({
    required this.controller,
    required this.picked,
    required this.onPick,
    required this.keyPrefix,
    this.except,
  });

  final AppController controller;
  final Element? picked;
  final Element? except;
  final ValueChanged<Element> onPick;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final p = controller.player;
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 4 * 6) / 5;
      return Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in Element.values)
          () {
            final n = p.materialCount(EquipmentRules.imbueCore(e));
            final sel = picked == e;
            final off = e == except;
            return Opacity(
              opacity: off ? 0.25 : (n > 0 ? 1 : 0.4),
              child: GestureDetector(
                key: Key('${keyPrefix}_${e.name}'),
                onTap: off ? null : () => onPick(e),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: w,
                  height: 60,
                  decoration: BoxDecoration(
                    color: sel ? const Color(0x55F2C14E) : _navy,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: sel ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.35), width: sel ? 2 : 1),
                  ),
                  child: Stack(children: [
                    Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ElementIcon(e, size: 24),
                        const SizedBox(height: 2),
                        Text(e.label,
                            maxLines: 1,
                            style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    if (n > 0)
                      Positioned(
                        right: 3,
                        top: 2,
                        child: Text('$n',
                            style: const TextStyle(color: AppColors.goldBright, fontSize: 11, fontWeight: FontWeight.w900)),
                      ),
                  ]),
                ),
              ),
            );
          }(),
      ]);
    });
  }
}

// ───────────────────────── 세공 (#590)

class _RefineList extends StatelessWidget {
  const _RefineList({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pad = MediaQuery.paddingOf(context);
    final any = c.armory.items.any(RefineRules.canRefine);
    return ListView(
      key: const Key('smithyList'),
      padding: EdgeInsets.fromLTRB(14, 4, 14, 28 + pad.bottom),
      children: [
        if (!any)
          const _Empty('세공할 장비가 없어요.')
        else
          ..._groupedGear(
            c,
            where: RefineRules.canRefine,
            (item, worn) => _LineCard(
              key: Key('refineCard_${item.uid}'),
              picked: worn,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => RefineScreen(controller: c, uid: item.uid))),
              child: Row(children: [
                Expanded(
                  child: _GearHead(
                    item: item,
                    sub: Text('${EquipmentRules.gradeLabel(item.grade)} · 추가 능력 ${item.extras.length}줄',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.goldBright, size: 28),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        const KText('흰색 장비는 추가 능력이 없어 세공할 수 없어요',
            key: Key('refineWhiteLine'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      ],
    );
  }
}

/// 장비 하나의 세공 화면 (제목은 장비 이름): 장비 → 추가 능력 줄 (자물쇠) → 드는 것 → 「다시 굴리기」
class RefineScreen extends StatefulWidget {
  const RefineScreen({super.key, required this.controller, required this.uid});

  final AppController controller;
  final String uid;

  @override
  State<RefineScreen> createState() => _RefineScreenState();
}

class _RefineScreenState extends State<RefineScreen> {
  AppController get c => widget.controller;
  String? _lock;

  /// 방금 바뀐 줄 (잠시 빛남)
  Set<String> _fresh = const {};

  Map<MaterialId, int> _autoGems() {
    final p = c.player;
    final order = [...RefineRules.gemList]..sort((a, b) => p.materialExact(b).compareTo(p.materialExact(a)));
    final out = <MaterialId, int>{};
    var left = RefineRules.gems;
    for (final m in order) {
      final t = math.min(left, p.materialExact(m));
      if (t > 0) out[m] = t;
      left -= t;
      if (left <= 0) break;
    }
    return out;
  }

  Future<void> _roll(EquipItem it) async {
    final gems = await _confirm(it);
    if (gems == null || !mounted) return;
    final before = it.extras;
    final next = await c.refine(it.uid, gems: gems, lock: _lock);
    if (!mounted) return;
    if (next == null) {
      showTopNotice(context, '세공하지 못했어요 · 드는 것을 확인해 주세요');
      return;
    }
    setState(() => _fresh = {
          for (final e in next.extras.entries)
            if (before[e.key] != e.value) e.key,
        });
  }

  /// 확인 창: 어느 보석을 쓸지 고르기 + 되돌릴 수 없어요
  Future<Map<MaterialId, int>?> _confirm(EquipItem it) {
    final pick = _autoGems();
    return showDialog<Map<MaterialId, int>>(
      context: context,
      builder: (d) => StatefulBuilder(builder: (d, setD) {
        final p = c.player;
        final n = pick.values.fold(0, (a, b) => a + b);
        return GameAlert(
          key: const Key('refineConfirm'),
          title: Text('다시 굴릴까요?', style: AppText.title(19, color: AppColors.text)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            KText('보석 ${RefineRules.gems}개를 골라요 ($n/${RefineRules.gems})',
                style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in RefineRules.gemList)
                if (p.materialExact(m) > 0)
                  GestureDetector(
                    key: Key('gemPick_${m.name}'),
                    onTap: () => setD(() {
                      final cur = pick[m] ?? 0;
                      if (n < RefineRules.gems && cur < p.materialExact(m)) {
                        pick[m] = cur + 1;
                      } else if (cur > 0) {
                        cur == 1 ? pick.remove(m) : pick[m] = cur - 1;
                      }
                    }),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                      decoration: BoxDecoration(
                        color: (pick[m] ?? 0) > 0 ? const Color(0x55F2C14E) : _navy,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: (pick[m] ?? 0) > 0 ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.4)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        MaterialIcon(m, size: 26),
                        const SizedBox(width: 3),
                        Text('${p.materialExact(m)}${(pick[m] ?? 0) > 0 ? ' · ${pick[m]}개' : ''}',
                            style: const TextStyle(color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
            ]),
            const SizedBox(height: 10),
            const KText('되돌릴 수 없어요. 더 좋아질 수도, 나빠질 수도 있어요.',
                style: TextStyle(color: _short, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
          actions: [
            TextButton(
                key: const Key('refineNo'), onPressed: () => Navigator.of(d).pop(), child: const Text('그만두기')),
            TextButton(
                key: const Key('refineYes'),
                onPressed: n == RefineRules.gems ? () => Navigator.of(d).pop(Map.of(pick)) : null,
                child: const Text('다시 굴리기')),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      key: const Key('refineScreen'),
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        header: true,
        interior: 'smithy',
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final it = c.armory.byUid(widget.uid);
            if (it == null) {
              return Center(
                child: TextButton(
                    onPressed: () => Navigator.of(context).maybePop(), child: const Text('장비가 없어요 · 돌아가기')),
              );
            }
            final p = c.player;
            final canLock = RefineRules.canLock(it);
            if (_lock != null && !it.extras.containsKey(_lock)) _lock = null;
            final gold = RefineRules.gold(it.grade);
            final star = RefineRules.starIron(it.grade);
            final ok = c.gemsOwned >= RefineRules.gems &&
                p.gold >= gold &&
                p.materialExact(MaterialId.starIron) >= star &&
                (_lock == null || p.materialExact(MaterialId.goldOre) >= RefineRules.lockGoldOre);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: EdgeInsets.fromLTRB(10, pad.top + 4, 14, 0),
                child: OrnateTopBar(
                  title: it.name,
                  onBack: () => Navigator.of(context).maybePop(),
                  trailing: _WalletLine(manaStones: p.manaStones, gold: p.gold),
                ),
              ),
              Expanded(
                child: ListView(
                  key: const Key('refineList'),
                  padding: EdgeInsets.fromLTRB(14, 8, 14, 28 + pad.bottom),
                  children: [
                    _LineCard(
                      child: Row(children: [
                        EquipIcon(base: it.base, grade: it.grade, size: 72),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            EquipName(it, size: 17),
                            Text('${EquipmentRules.gradeLabel(it.grade)} · ${EquipmentRules.slotLabel(it.slot)}',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Text('추가 능력', style: AppText.group(size: 15, color: AppColors.goldBright)),
                    const SizedBox(height: 6),
                    for (final e in it.extras.entries) ...[
                      AnimatedContainer(
                        key: Key('refineLine_${e.key}'),
                        duration: const Duration(milliseconds: 400),
                        padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                        decoration: BoxDecoration(
                          color: _fresh.contains(e.key) ? const Color(0x44F2C14E) : _navy,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: _lock == e.key ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.4),
                              width: _lock == e.key ? 2 : 1),
                        ),
                        child: Row(children: [
                          Expanded(
                            child: Text(EquipmentRules.extraLine(e.key, e.value),
                                style: TextStyle(
                                    color: ExtraRules.isRare(e.key) ? const Color(0xFFD9A8FF) : AppColors.text,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                          ),
                          if (canLock)
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: IconButton(
                                key: Key('refineLock_${e.key}'),
                                onPressed: () => setState(() => _lock = _lock == e.key ? null : e.key),
                                icon: Icon(_lock == e.key ? Icons.lock_rounded : Icons.lock_open_rounded,
                                    color: _lock == e.key ? AppColors.goldBright : AppColors.textMuted, size: 26),
                                tooltip: _lock == e.key ? '잠금 풀기' : '이 줄 잠그기',
                              ),
                            )
                          else
                            const SizedBox(height: 48),
                        ]),
                      ),
                      const SizedBox(height: 6),
                    ],
                    const SizedBox(height: 8),
                    Text('드는 것', style: AppText.group(size: 15, color: AppColors.goldBright)),
                    const SizedBox(height: 6),
                    Wrap(key: const Key('refineCost'), spacing: 6, runSpacing: 6, children: [
                      _NeedChip(
                          icon: const Icon(Icons.diamond_rounded, color: Color(0xFF9FD8FF), size: 18),
                          name: '보석',
                          have: c.gemsOwned,
                          need: RefineRules.gems),
                      _NeedChip(icon: _ic('gold', 18), name: '금화', have: p.gold, need: gold),
                      if (star > 0)
                        _NeedChip(
                            icon: const MaterialIcon(MaterialId.starIron, size: 18),
                            name: Materials.info(MaterialId.starIron).name,
                            have: p.materialExact(MaterialId.starIron),
                            need: star),
                      if (_lock != null)
                        _NeedChip(
                            key: const Key('refineLockCost'),
                            icon: const MaterialIcon(MaterialId.goldOre, size: 18),
                            name: Materials.info(MaterialId.goldOre).name,
                            have: p.materialExact(MaterialId.goldOre),
                            need: RefineRules.lockGoldOre),
                    ]),
                    const SizedBox(height: 16),
                    _SmButton(
                      key: const Key('refineRoll'),
                      label: '다시 굴리기',
                      height: 56,
                      fontSize: 18,
                      onPressed: ok ? () => _roll(it) : null,
                    ),
                  ],
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
