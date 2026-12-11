part of '../smithy_screen.dart';

/// 제작 목록 한 줄 (보통 장비 · 단계 장비 · 지역 무기 · 보스 세트 부위)
class _CraftEntry {
  const _CraftEntry({
    required this.base,
    required this.mats,
    required this.mana,
    required this.gold,
    required this.ready,
    required this.canPress,
    required this.missing,
    required this.power,
    this.up = false,
    this.fresh = false,
    this.set = false,
    this.region,
    this.isRegion = false,
  });

  final EquipBase base;
  final Map<MaterialId, int> mats;
  final int mana;
  final int gold;

  /// 재료 · 마석 · 금화가 다 있음 (가방이 가득한 것은 따로)
  final bool ready;

  /// 지금 「제작」을 누를 수 있음
  final bool canPress;

  /// 모자란 가짓수
  final int missing;

  /// 높은 단계 순서 (장비 세기 배수)
  final double power;

  /// 지금 입은 것보다 좋음 · 새 부위 · 보스 세트 부위
  final bool up;
  final bool fresh;
  final bool set;

  /// 지역 무기 (발드린 창이면 region 이 null)
  final RegionContent? region;
  final bool isRegion;

  EquipBaseInfo get info => EquipmentRules.info(base);
}

/// 제작 목록 — 만들 수 있는 조건이 된 장비 모두 (#593 한 목록 · 거르개는 부위 칩만)
List<_CraftEntry> _craftEntries(AppController c, {EquipSlot? slot}) {
  final p = c.player;
  final lv = p.level.level;
  int missOf(Map<MaterialId, int> mats, int mana, int gold) =>
      mats.entries.where((e) => p.materialCount(e.key) < e.value).length +
      (p.manaStones < mana ? 1 : 0) +
      (p.gold < gold ? 1 : 0);
  bool upOf(EquipBase b) {
    final worn = c.armory.wornIn(EquipmentRules.info(b).slot);
    return worn != null && EquipmentRules.markOf(EquipmentRules.compareWith(b, worn)) == CompareMark.up;
  }

  bool freshOf(EquipBase b) => c.armory.wornIn(EquipmentRules.info(b).slot) == null;
  final out = <_CraftEntry>[];
  void addNormal(EquipBaseInfo info) {
    final check = c.canCraft(info.id);
    final ready = check == CraftCheck.ok || check == CraftCheck.bagFull;
    out.add(_CraftEntry(
      base: info.id,
      mats: info.recipe,
      mana: info.manaStones,
      gold: info.gold,
      ready: ready,
      canPress: check == CraftCheck.ok,
      missing: missOf(info.recipe, info.manaStones, info.gold),
      power: BagRules.powerMult(info.id),
      up: upOf(info.id),
      fresh: freshOf(info.id),
    ));
  }

  for (final info in EquipmentRules.all) {
    if (EquipmentRules.shownAt(info.id, lv)) addNormal(info);
  }
  for (final t in GearTier.values) {
    if (t == GearTier.iron || !c.tierOpen(t)) continue;
    for (final info in TierGearRules.listOf(t)) {
      addNormal(info);
    }
  }
  // 사냥 장비 (그 전리품을 한 번이라도 얻은 것만)
  for (final info in HuntGearRules.infos) {
    if (c.huntGearShown(info.id)) addNormal(info);
  }
  // 지역 무기 (등불을 켠 지역)
  for (final r in <RegionContent?>[if (c.baldrinLit) null, ...c.litRegionWeapons]) {
    final base = r?.weapon ?? EquipBase.baldrinSpear;
    final info = EquipmentRules.info(base);
    final gold = r == null ? BaldrinRules.spearGold : RegionRules.weaponGold;
    final ok = r == null ? c.spearCraftable : c.regionWeaponCraftable(r);
    out.add(_CraftEntry(
      base: base,
      mats: info.recipe,
      mana: info.manaStones,
      gold: gold,
      ready: ok,
      canPress: ok,
      missing: ok ? 0 : math.max(1, missOf(info.recipe, info.manaStones, gold)),
      power: BagRules.powerMult(base),
      up: upOf(base),
      fresh: freshOf(base),
      region: r,
      isRegion: true,
    ));
  }
  // 보스 세트 부위 (만난 보스 · 대장장이만)
  if (c.bossSmith) {
    for (final s in _bossSets(c)) {
      if (!c.bossSetOpen(s.id)) continue;
      for (final part in s.parts) {
        final cost = BossGearRules.partCost(part.$1);
        final check = c.canCraftBoss(part.$1);
        out.add(_CraftEntry(
          base: part.$1,
          mats: cost.mats,
          mana: 0,
          gold: cost.gold,
          ready: check == CraftCheck.ok || check == CraftCheck.bagFull,
          canPress: check == CraftCheck.ok,
          missing: missOf(cost.mats, 0, cost.gold),
          power: BagRules.powerMult(part.$1),
          up: upOf(part.$1),
          fresh: freshOf(part.$1),
          set: true,
        ));
      }
    }
  }
  final shown = [for (final e in out) if (slot == null || e.info.slot == slot) e];
  // 만들 수 있는 것: ▲ 먼저 → 높은 단계 · 모자란 것: 모자란 가짓수 적은 것 → 높은 단계
  int byPower(_CraftEntry a, _CraftEntry b) => b.power.compareTo(a.power);
  final ready = [for (final e in shown) if (e.ready) e]
    ..sort((a, b) => a.up != b.up ? (a.up ? -1 : 1) : byPower(a, b));
  final short = [for (final e in shown) if (!e.ready) e]
    ..sort((a, b) => a.missing != b.missing ? a.missing.compareTo(b.missing) : byPower(a, b));
  return [...ready, ...short];
}

/// 보이는 보스 세트 (던전 여섯 · 하이랜드 수호 기사 · 파티가 열렸으면 동행)
List<BossSetInfo> _bossSets(AppController c) => [
      ...BossGearRules.sets,
      BossGearRules.skySet,
      if (c.partyOpen) BossGearRules.partySet,
    ];

/// 「세트 ›」 칩이 보이는지 (대장장이 · 또는 유품을 하나라도 얻음)
bool _setChipShown(AppController c) =>
    c.bossSmith || BossGearRules.relicSet.parts.any((x) => c.hasBossPart(x.$1));

class _CraftBody extends StatefulWidget {
  const _CraftBody({required this.controller});

  final AppController controller;

  @override
  State<_CraftBody> createState() => _CraftBodyState();
}

class _CraftBodyState extends State<_CraftBody> {
  AppController get c => widget.controller;

  /// 부위 칩 (null = 전체)
  EquipSlot? _slot;

  void _snack(String t) => showTopNotice(context, t);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final list = _craftEntries(c, slot: _slot);
    return ListView(
      key: const Key('smithyList'),
      padding: EdgeInsets.fromLTRB(14, 4, 14, 28 + pad.bottom),
      children: [
        SingleChildScrollView(
          key: const Key('slotChips'),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            if (_setChipShown(c)) ...[
              _Chip(
                key: const Key('setChip'),
                label: '세트 ›',
                selected: false,
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => BossSetScreen(controller: c))),
              ),
              const SizedBox(width: 6),
            ],
            for (final s in <EquipSlot?>[null, ...EquipSlot.values]) ...[
              _Chip(
                key: Key('slotChip_${s?.name ?? 'all'}'),
                label: s == null ? '전체' : EquipmentRules.slotLabel(s),
                selected: _slot == s,
                onTap: () => setState(() => _slot = s),
              ),
              const SizedBox(width: 6),
            ],
          ]),
        ),
        // 칩 줄과 첫 카드 사이는 카드끼리보다 넓게
        const SizedBox(height: 20),
        // 채집이 열리면 첫 채집 도구는 무료
        if (c.featureOpen(Feature.harvest) && !c.harvestToolsReady) ...[
          _FirstToolPanel(onMake: () async {
            if (await c.makeFirstTools() && mounted) {
              _snack('채집 도구를 만들었어요! 지도에서 꽃과 버섯을 딸 수 있어요.');
            }
          }),
          const SizedBox(height: 10),
        ],
        if (c.firstWeaponFree) ...[
          FirstWeaponPicker(
            controller: c,
            onCraft: (base) async {
              final item = await c.craft(base);
              if (!mounted || item == null) return;
              await showEquipMade(context, c, item);
            },
          ),
          const SizedBox(height: 10),
        ],
        for (final e in list) ...[
          _RecipeCard(
            key: Key('recipe_${e.base.name}'),
            entry: e,
            controller: c,
            onOpen: () => _open(e),
            onCraft: e.canPress ? () => _open(e) : null,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Future<void> _open(_CraftEntry e) async {
    if (e.set) return showBossPartSheet(context, c, e.base);
    if (e.isRegion) return _regionSheet(e);
    return _craftSheet(e.info);
  }

  /// 지역 무기 확인 창
  Future<void> _regionSheet(_CraftEntry e) async {
    final info = e.info;
    final r = e.region;
    final go = await _partSheet(
      context,
      c,
      base: e.base,
      sub: '${r == null ? '발드린 관문' : Act3Rules.region(r.region).name} · ${(r?.weaponElement ?? Element.light).label} 속성',
      mats: e.mats,
      mana: e.mana,
      gold: e.gold,
      canCraft: e.canPress,
    );
    if (go != true || !mounted) return;
    final it = r == null ? await c.craftSpear() : await c.craftRegionWeapon(r);
    if (it != null && mounted) await showEquipMade(context, c, it);
    if (it == null && mounted) _snack('${info.name}을 만들지 못했어요');
  }

  /// 제작 확인 창 (귀한 재료 넣기 · 나올 수 있는 등급)
  Future<void> _craftSheet(EquipBaseInfo info) async {
    final p = c.player;
    final rares = [
      for (final m in Materials.rares)
        if (p.materialCount(m) >= (info.recipe[m] ?? 0) + 1) m,
    ];
    final worn = c.armory.wornIn(info.slot);
    MaterialId? rare;
    final go = await showGameSheet<bool>(
      context: context,
      scroll: false,
      builder: (sheet) => SafeArea(
        child: StatefulBuilder(builder: (sheet, setSheet) {
          // 등급 확률은 숨긴다. 나올 수 있는 등급 색 점만
          final chances = EquipmentRules.gradeChances(rare: rare != null, crafts: c.armory.crafts);
          final lines = worn == null ? const <(bool, String)>[] : EquipmentRules.compareWith(info.id, worn);
          return SingleChildScrollView(
            key: const Key('craftSheet'),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  EquipIcon(base: info.id, size: 60),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(info.name, style: AppText.title(18, color: AppColors.text)),
                        KText(
                            '${EquipmentRules.slotLabel(info.slot)} · ${info.statLabel}'
                            '${info.job == null || !LockedJobPanel.jobsVisible ? '' : ' · 어울리는 직업 ${info.job}'}',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        if (info.trait?.isNotEmpty ?? false)
                          KText(info.trait!, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                // 지금 입은 것과 견준 말 (카드에서 이 창으로 옮김)
                if (worn == null)
                  const Text('새 부위',
                      key: Key('craftCompare'),
                      style: TextStyle(color: Color(0xFF7FB8FF), fontSize: 13, fontWeight: FontWeight.w800))
                else if (lines.isEmpty)
                  const Text('지금 입은 것과 같아요',
                      key: Key('craftCompare'), style: TextStyle(color: AppColors.textMuted, fontSize: 13))
                else
                  Wrap(key: const Key('craftCompare'), spacing: 10, runSpacing: 2, children: [
                    for (final (good, text) in lines)
                      Text('${good ? '▲' : '▼'} $text',
                          style: TextStyle(
                              color: good ? const Color(0xFF7BE08A) : AppColors.danger,
                              fontSize: 13,
                              fontWeight: FontWeight.w800)),
                  ]),
                const SizedBox(height: 10),
                const Text('드는 재료',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                _NeedWrap(info: info, controller: c, rare: rare),
                if (rares.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('귀한 재료 넣기', style: AppText.group(size: 15)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    ChoiceChip(
                      key: const Key('rare_none'),
                      label: const Text('넣지 않기'),
                      selected: rare == null,
                      onSelected: (_) => setSheet(() => rare = null),
                    ),
                    for (final m in rares)
                      ChoiceChip(
                        key: Key('rare_${m.name}'),
                        label: Text('${Materials.info(m).name} ${p.materialCount(m)}'),
                        avatar: MaterialIcon(m, size: 20),
                        selected: rare == m,
                        onSelected: (on) => setSheet(() => rare = on ? m : null),
                      ),
                  ]),
                ],
                const SizedBox(height: 12),
                Row(key: const Key('gradeDots'), children: [
                  const Text('나올 수 있는 등급', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  const SizedBox(width: 8),
                  for (var i = 0; i < EquipGrade.values.length; i++)
                    if (chances[i] > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Tooltip(
                          message: EquipmentRules.gradeLabel(EquipGrade.values[i]),
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: equipGradeColor(EquipGrade.values[i]),
                              border: Border.all(color: const Color(0x66000000), width: 1),
                            ),
                          ),
                        ),
                      ),
                ]),
                if (rare != null) ...[
                  const SizedBox(height: 4),
                  const KText('좋은 등급이 나오기 쉬워져요',
                      key: Key('rareHint'),
                      style: TextStyle(color: AppColors.goldBright, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
                if (c.canCraft(info.id, rare: rare) == CraftCheck.bagFull) ...[
                  const SizedBox(height: 6),
                  const KText('가방이 가득 찼어요. 가방을 비우거나 늘려 주세요.',
                      style: TextStyle(color: _short, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ],
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('craftCancel'),
                      onPressed: () => Navigator.of(sheet).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        side: BorderSide(color: AppColors.gold.withValues(alpha: 0.7)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('그만두기',
                          style: TextStyle(color: AppColors.text, fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SmButton(
                      key: const Key('craftConfirm'),
                      label: '제작',
                      height: 56,
                      fontSize: 18,
                      onPressed:
                          c.canCraft(info.id, rare: rare) == CraftCheck.ok ? () => Navigator.of(sheet).pop(true) : null,
                    ),
                  ),
                ]),
              ],
            ),
          );
        }),
      ),
    );
    if (go != true || !mounted) return;
    final item = await c.craft(info.id, rare: rare);
    if (!mounted || item == null) return;
    await showEquipMade(context, c, item);
  }
}

/// 한 줄 카드: 그림 · 이름(▲ · 새 부위 · 세트) · 재료 · 「제작」
class _RecipeCard extends StatelessWidget {
  const _RecipeCard({super.key, required this.entry, required this.controller, required this.onOpen, this.onCraft});

  final _CraftEntry entry;
  final AppController controller;
  final VoidCallback onOpen;
  final VoidCallback? onCraft;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final p = controller.player;
    Widget tag(String t, Color color, Key key) => Container(
          key: key,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.8)),
          ),
          child: Text(t, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
        );
    return _LineCard(
      dim: !e.ready,
      onTap: onOpen,
      child: Row(children: [
        Opacity(opacity: e.ready ? 1 : 0.55, child: EquipIcon(base: e.base, size: 52)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(e.info.name,
                  style: AppText.name(size: 16, color: e.ready ? AppColors.text : AppColors.textMuted)),
              if (e.up)
                const Text('▲',
                    key: Key('craftUp'),
                    style: TextStyle(color: Color(0xFF7BE08A), fontSize: 15, fontWeight: FontWeight.w800)),
              if (e.fresh) tag('새 부위', const Color(0xFF7FB8FF), Key('craftNew_${e.base.name}')),
              if (e.set) tag('세트', const Color(0xFFE0A0FF), Key('craftSet_${e.base.name}')),
            ]),
            const SizedBox(height: 4),
            Wrap(spacing: 5, runSpacing: 4, children: [
              for (final m in e.mats.entries)
                _NeedChip(
                    icon: MaterialIcon(m.key, size: 18),
                    name: Materials.needName(m.key),
                    have: p.materialCount(m.key),
                    need: m.value),
              if (e.mana > 0) _NeedChip(icon: _ic('mana_stone', 18), name: '마석', have: p.manaStones, need: e.mana),
              if (e.gold > 0) _NeedChip(icon: _ic('gold', 18), name: '금화', have: p.gold, need: e.gold),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        _SmButton(
          key: Key('craft_${e.base.name}'),
          label: '제작',
          // 모자란 장비는 글자 그대로 회색 (누르면 지금처럼 아무 일 없음)
          onPressed: onCraft,
        ),
      ]),
    );
  }
}

/// 지역 무기 · 보스 세트 부위 확인 창 (재료 · 금화 · 큰 「제작」)
Future<bool?> _partSheet(
  BuildContext context,
  AppController c, {
  required EquipBase base,
  required String sub,
  required Map<MaterialId, int> mats,
  int mana = 0,
  required int gold,
  required bool canCraft,
  bool mayFail = false,
  List<Widget> notes = const [],
}) {
  final p = c.player;
  final info = EquipmentRules.info(base);
  return showGameSheet<bool>(
    context: context,
    scroll: false,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        key: const Key('partSheet'),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            EquipIcon(base: base, size: 60),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(info.name, style: AppText.title(18, color: AppColors.text)),
                KText(sub, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          const Text('드는 재료', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in mats.entries)
              _NeedChip(
                  icon: MaterialIcon(e.key, size: 18),
                  name: Materials.needName(e.key),
                  have: p.materialCount(e.key),
                  need: e.value),
            if (mana > 0) _NeedChip(icon: _ic('mana_stone', 18), name: '마석', have: p.manaStones, need: mana),
            if (gold > 0) _NeedChip(icon: _ic('gold', 18), name: '금화', have: p.gold, need: gold),
          ]),
          if (notes.isNotEmpty) ...[const SizedBox(height: 10), ...notes],
          const SizedBox(height: 14),
          _SmButton(
            key: const Key('partCraft'),
            label: c.hasBossPart(base) && mayFail ? '또 제작' : '제작',
            sub: mayFail ? '제작 실패할 수 있어요' : null,
            height: 56,
            fontSize: 18,
            onPressed: canCraft ? () => Navigator.of(sheet).pop(true) : null,
          ),
        ]),
      ),
    ),
  );
}

/// 보스 세트 부위 — 아래에서 올라오는 창 (세트 효과 · 조각 수 · 대장장이 안내 · 실패 안내)
Future<void> showBossPartSheet(BuildContext context, AppController c, EquipBase base) async {
  final set = BossGearRules.info(BossGearRules.setOf(base) ?? BossSet.warden);
  final cost = BossGearRules.partCost(base);
  final check = c.canCraftBoss(base);
  final shard = BossGearRules.shardOf(base);
  const style = TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4);
  final go = await _partSheet(
    context,
    c,
    base: base,
    sub: '${set.name} · ${EquipmentRules.slotLabel(EquipmentRules.info(base).slot)}',
    mats: cost.mats,
    gold: cost.gold,
    canCraft: check == CraftCheck.ok,
    mayFail: true,
    notes: [
      _SetEffects(set: set),
      const SizedBox(height: 6),
      KText('${Materials.info(shard).name} ${c.player.materialCount(shard)}개 가짐'
          '${shard == MaterialId.bossShard ? ' · 던전 보스가 가끔 떨어뜨려요' : ''}',
          key: const Key('bossShardLine'), style: style),
      if (!c.bossSmith)
        const KText('보스 세트는 대장장이가 만들어요',
            key: Key('bossSmithLine'),
            style: TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w700)),
      const KText('실패하면 금화 절반과 조각 일부를 잃어요',
          key: Key('bossFailLine'), style: TextStyle(color: _short, fontSize: 12.5, fontWeight: FontWeight.w700)),
    ],
  );
  if (go != true || !context.mounted) return;
  final r = await c.craftBoss(base);
  if (r == null || !context.mounted) return;
  await showBossMade(context, c, base, r);
}

/// 세트 효과 세 줄 (숫자 없이)
class _SetEffects extends StatelessWidget {
  const _SetEffects({required this.set});

  final BossSetInfo set;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4);
    final el = set.element.label;
    final lines = switch (set.id) {
      BossSet.party => [
          '2개 · 파티 보스에게 주는 피해가 조금 커져요',
          '4개 · 파티원과 함께 있을 때 사냥 경험치가 조금 더',
          '6개 · 「${set.look}」 모습 · ${set.abilityText}',
        ],
      BossSet.sky => [
          '2개 · 걸을 때 하늘 깃털이 조금 더 잘 모여요',
          '4개 · 바람·번개·빛·얼음·물 속성 공격에 받는 피해가 줄어요',
          '6개 · 「${set.look}」 모습 · ${set.abilityText}',
        ],
      _ => [
          '2개 · $el 속성 공격에 강해져요',
          '4개 · $el 속성 공격이 세져요',
          '6개 · ${set.abilityName}: ${set.abilityText} · 「${set.look}」 모습',
        ],
    };
    return Column(key: const Key('setEffects'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final l in lines) KText(l, style: style),
    ]);
  }
}

/// 보스 세트 모아 보기 (「세트 ›」): 세트 카드마다 이름 · 가진 수 · 부위 여섯 칸
class BossSetScreen extends StatelessWidget {
  const BossSetScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      key: const Key('bossSetScreen'),
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        header: true,
        interior: 'smithy',
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final relic = BossGearRules.relicSet.parts.any((x) => c.hasBossPart(x.$1));
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: EdgeInsets.fromLTRB(10, pad.top + 4, 14, 0),
                child: OrnateTopBar(
                  title: '보스 세트',
                  onBack: () => Navigator.of(context).maybePop(),
                  trailing: _WalletLine(manaStones: c.player.manaStones, gold: c.player.gold),
                ),
              ),
              Expanded(
                child: ListView(
                  key: const Key('bossSetList'),
                  padding: EdgeInsets.fromLTRB(14, 8, 14, 28 + pad.bottom),
                  children: [
                    if (!c.bossSmith)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: KText('보스 세트는 대장장이가 만들어요',
                            key: Key('bossSmithLine'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                    if (c.bossSmith)
                      for (final s in _bossSets(c)) ...[
                        _SetCard(controller: c, set: s, open: c.bossSetOpen(s.id)),
                        const SizedBox(height: 10),
                      ],
                    if (relic) _SetCard(controller: c, set: BossGearRules.relicSet, open: true, relic: true),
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

class _SetCard extends StatelessWidget {
  const _SetCard({required this.controller, required this.set, required this.open, this.relic = false});

  final AppController controller;
  final BossSetInfo set;
  final bool open;

  /// 「잿빛 왕의 유품」: 만들지 못하고 얻은 부위만 밝게
  final bool relic;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final made = set.parts.where((x) => c.hasBossPart(x.$1)).length;
    return _LineCard(
      key: Key(open ? 'bossSet_${set.id.name}' : 'bossSetHidden_${set.id.name}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (open && !relic) ...[ElementIcon(set.element, size: 22), const SizedBox(width: 6)],
          Expanded(
            child: Text(open ? set.name : '??? 세트',
                style: AppText.name(size: 16, color: open ? Color(set.aura) : AppColors.textMuted)),
          ),
          Text('$made / 6',
              key: Key('bossSetCount_${set.id.name}'),
              style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 5 * 6) / 6;
          return Row(children: [
            for (final (i, part) in set.parts.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              _PartCell(
                key: Key('bossPart_${part.$1.name}'),
                base: part.$1,
                size: w,
                open: open,
                has: c.hasBossPart(part.$1),
                ready: !relic && open && c.canCraftBoss(part.$1) == CraftCheck.ok,
                onTap: !open
                    ? null
                    : relic
                        ? () => showTopNotice(
                            context, c.hasBossPart(part.$1) ? '${part.$2} · ${part.$3}' : '잿빛 군주에게서 얻어요')
                        : () => showBossPartSheet(context, c, part.$1),
              ),
            ],
          ]);
        }),
      ]),
    );
  }
}

/// 세트 부위 한 칸 — 가진 부위 초록 테 · ✓, 지금 만들 수 있는 부위 금테
class _PartCell extends StatelessWidget {
  const _PartCell({
    super.key,
    required this.base,
    required this.size,
    required this.open,
    required this.has,
    required this.ready,
    this.onTap,
  });

  final EquipBase base;
  final double size;
  final bool open;
  final bool has;
  final bool ready;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF7BE08A);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: math.max(size, 48),
        decoration: BoxDecoration(
          color: const Color(0xE61A1D44),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: has
                  ? green
                  : ready
                      ? AppColors.goldBright
                      : const Color(0xFF3E4475),
              width: has || ready ? 2 : 1),
        ),
        child: Stack(children: [
          Center(
            child: open
                ? Opacity(opacity: has || ready ? 1 : 0.45, child: EquipIcon(base: base, size: size * 0.78))
                : const Icon(Icons.lock_rounded, color: AppColors.textMuted, size: 20),
          ),
          if (has)
            const Positioned(
              right: 2,
              top: 2,
              child: Icon(Icons.check_circle_rounded, size: 15, color: green),
            ),
        ]),
      ),
    );
  }
}
