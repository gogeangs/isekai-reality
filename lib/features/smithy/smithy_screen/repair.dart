part of '../smithy_screen.dart';

// ───────────────────────── 수리 (#593 5-1)

class _RepairBody extends StatelessWidget {
  const _RepairBody({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = c.player;
    final pad = MediaQuery.paddingOf(context);
    void snack(String t) => showTopNotice(context, t);
    final worn = [
      for (final w in c.armory.worn)
        if (c.masteryRepairCost(w) > 0) w,
    ];
    final bag = [
      for (final i in c.armory.items)
        if (!c.armory.isWorn(i) && c.masteryRepairCost(i) > 0) i,
    ];
    // 닳은 채집 도구도 함께 (재료가 모자란 도구는 「모두 수리」에서 빠짐)
    final tools = c.featureOpen(Feature.harvest) && c.harvestToolsReady && c.harvest.granted
        ? [
            for (final t in HarvestTool.values)
              if (c.toolDurability(t) < c.toolMaxOf(t)) t
          ]
        : const <HarvestTool>[];
    bool toolOk(HarvestTool t) => p.materialCount(HarvestRules.repairMaterial(t)) > 0;
    final toolsOk = [for (final t in tools) if (toolOk(t)) t];
    // 동료 장비도 같은 값으로 (금화가 모자라면 내 것부터)
    final allies = c.allyRepairs;
    final allyGear = [for (final r in allies) ...r.gear];
    // 지금 규칙: 「모두 수리」는 입은 장비 · 채집 도구 · 동료 장비
    final mine = worn.fold<int>(0, (s, w) => s + c.masteryRepairCost(w)) + toolsOk.length * HarvestRules.repairGold;
    final allyTotal = allyGear.fold<int>(0, (s, g) => s + c.masteryRepairCost(g));
    final total = mine + allyTotal;
    final any = worn.isNotEmpty || toolsOk.isNotEmpty || allyGear.isNotEmpty;
    final cheapestAlly = allyGear.isEmpty ? 0 : allyGear.map(c.masteryRepairCost).reduce(math.min);
    final canAll = any && p.gold >= (mine > 0 ? mine : cheapestAlly);
    final fine = c.armory.items.length - worn.length - bag.length;

    Widget card(EquipItem item, {String? allyId}) {
      final cost = c.masteryRepairCost(item);
      final broken = item.durability <= 0;
      return _LineCard(
        key: Key(allyId == null ? 'repairCard_${item.uid}' : 'allyRepairCard_${item.uid}'),
        child: Row(children: [
          Expanded(
            child: _GearHead(
              item: item,
              trail: broken
                  ? Text('능력 절반',
                      key: Key('halfPower_${item.uid}'),
                      style: const TextStyle(color: _short, fontSize: 13, fontWeight: FontWeight.w900))
                  : null,
              sub: DurabilityBar(value: item.durability, halfLabel: false),
            ),
          ),
          const SizedBox(width: 8),
          Column(mainAxisSize: MainAxisSize.min, children: [
            _SmButton(
              key: Key(allyId == null ? 'repair_${item.uid}' : 'allyRepair_${item.uid}'),
              label: '금화 ${comma(cost)}',
              onPressed: p.gold >= cost
                  ? () async {
                      final ok = allyId == null
                          ? await c.repair(item.uid)
                          : await c.repairAllyGear(allyId, item.uid);
                      if (ok) snack('다 고쳤어요!');
                    }
                  : null,
            ),
            if (p.gold < cost)
              Text('금화 ${comma(cost - p.gold)} 모자라요',
                  style: const TextStyle(color: _short, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ]),
      );
    }

    return ListView(
      key: const Key('smithyList'),
      padding: EdgeInsets.fromLTRB(14, 4, 14, 28 + pad.bottom),
      children: [
        _SmButton(
          key: const Key('repairAll'),
          label: !any ? '모두 멀쩡해요' : '모두 수리 · 금화 ${comma(total)}',
          height: 56,
          fontSize: 18,
          onPressed: canAll
              ? () async {
                  var ok = true;
                  for (final w in worn) {
                    ok = await c.repair(w.uid) && ok;
                  }
                  for (final t in toolsOk) {
                    ok = await c.repairTool(t) && ok;
                  }
                  final fixed = await c.repairAllAllies();
                  final left = allyGear.length - fixed;
                  if (ok && left <= 0) {
                    snack('모두 고쳤어요!');
                  } else if (left > 0) {
                    snack('금화가 모자라 동료 장비 $left개는 그대로예요');
                  }
                }
              : null,
        ),
        if (any && p.gold < total)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('금화 ${comma(total - p.gold)} 모자라요',
                key: const Key('repairAllShort'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: _short, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 14),
        if (worn.isNotEmpty) ...[
          const _GroupLabel('입는 중', key: Key('group_worn')),
          for (final i in worn) ...[card(i), const SizedBox(height: 8)],
        ],
        if (bag.isNotEmpty) ...[
          const _GroupLabel('가방', key: Key('group_bag')),
          for (final i in bag) ...[card(i), const SizedBox(height: 8)],
        ],
        for (final r in allies)
          if (r.gear.isNotEmpty) ...[
            _GroupLabel('동료 · ${r.ally.name}', key: Key('group_ally_${r.ally.id}')),
            for (final g in r.gear) ...[card(g, allyId: r.ally.id), const SizedBox(height: 8)],
          ],
        if (tools.isNotEmpty) ...[
          const _GroupLabel('채집 도구', key: Key('group_tools')),
          for (final t in tools) ...[
            _LineCard(
              key: Key('repairTool_${t.name}'),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(HarvestRules.toolName(t),
                        style: const TextStyle(color: AppColors.text, fontSize: 15.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text('${c.toolDurability(t)} / ${c.toolMaxOf(t)}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                    if (!toolOk(t))
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: _NeedChip(
                            icon: MaterialIcon(HarvestRules.repairMaterial(t), size: 18),
                            name: Materials.needName(HarvestRules.repairMaterial(t)),
                            have: 0,
                            need: 1),
                      ),
                  ]),
                ),
                _SmButton(
                  key: Key('repairToolBtn_${t.name}'),
                  label: '금화 ${HarvestRules.repairGold}',
                  onPressed: toolOk(t) && p.gold >= HarvestRules.repairGold
                      ? () async {
                          if (await c.repairTool(t)) snack('다 고쳤어요!');
                        }
                      : null,
                ),
              ]),
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (fine > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('나머지 장비 $fine개는 멀쩡해요',
                key: const Key('repairFineLine'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
          ),
        if (c.armory.items.isEmpty && tools.isEmpty) const _Empty('가진 장비가 없어요.'),
        const SizedBox(height: 6),
        // 채집 도구 다섯 가지 모두 여기서 (지금 그대로)
        ToolRepairPanel(controller: c),
      ],
    );
  }
}

// ───────────────────────── 분해 (#594 · 5-2)

/// 따로 고르게 하는 장비 (보스 · 몬스터 · 지역 · 마을 사람 장비 등 「이름 있는 장비」) — 한꺼번에 고르는 칩에서 빠짐
bool _namedGear(EquipItem i) =>
    EquipmentRules.isBossGear(i.base) ||
    !(EquipmentRules.all.any((x) => x.id == i.base) || TierGearRules.isTier(i.base));

/// 분해 전에 한 번 더 물을 장비 (파랑 이상 · 강화 · 보스 · 이름 있는 장비)
bool _precious(EquipItem i) => i.grade.index >= EquipGrade.blue.index || i.enhance > 0 || _namedGear(i);

class _SalvageBody extends StatefulWidget {
  const _SalvageBody({required this.controller});

  final AppController controller;

  @override
  State<_SalvageBody> createState() => _SalvageBodyState();
}

class _SalvageBodyState extends State<_SalvageBody> {
  AppController get c => widget.controller;
  final _picked = <String>{};
  bool _busy = false;

  List<EquipItem> get _bag => [
        for (final i in c.armory.items)
          if (!c.armory.isWorn(i)) i,
      ];

  /// 고른 장비 모두의 돌려받는 것 (확정분만)
  ({int mana, Map<MaterialId, int> mats}) _sum(Iterable<EquipItem> items) {
    var mana = 0;
    final mats = <MaterialId, int>{};
    for (final i in items) {
      final b = EquipmentRules.salvage(i);
      mana += b.manaStones;
      b.materials.forEach((m, v) => mats[m] = (mats[m] ?? 0) + v);
    }
    return (mana: mana, mats: mats);
  }

  void _pickAll(EquipGrade g) => setState(() {
        for (final i in _bag) {
          if (i.grade == g && i.enhance == 0 && !_namedGear(i)) _picked.add(i.uid);
        }
      });

  Widget _returns(int mana, Map<MaterialId, int> mats, {double icon = 18}) => Wrap(spacing: 5, runSpacing: 4, children: [
        if (mana > 0) _BackChip(icon: _ic('mana_stone', icon), text: '마석 $mana'),
        for (final e in mats.entries)
          _BackChip(icon: MaterialIcon(e.key, size: icon), text: '${Materials.info(e.key).name} ${e.value}'),
      ]);

  Future<void> _salvage() async {
    final items = [for (final i in _bag) if (_picked.contains(i.uid)) i];
    if (items.isEmpty || _busy) return;
    final back = _sum(items);
    final warn = [for (final i in items) if (_precious(i)) i.name];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        key: const Key('salvageConfirm'),
        title: Text('${items.length}개를 분해할까요?', style: AppText.title(19, color: AppColors.text)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('돌려받는 것', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          _returns(back.mana, back.mats),
          if (warn.isNotEmpty) ...[
            const SizedBox(height: 10),
            KText(warn.join(' · '),
                key: const Key('salvageWarn'),
                style: const TextStyle(color: _short, fontSize: 13.5, fontWeight: FontWeight.w800)),
          ],
          const SizedBox(height: 10),
          const KText('분해한 장비는 되돌릴 수 없어요.', style: TextStyle(color: AppColors.text, fontSize: 13)),
        ]),
        actions: [
          TextButton(key: const Key('salvageNo'), onPressed: () => Navigator.of(d).pop(false), child: const Text('그만두기')),
          TextButton(key: const Key('salvageYes'), onPressed: () => Navigator.of(d).pop(true), child: const Text('분해하기')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final r = await c.salvageMany([for (final i in items) i.uid]);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _picked.removeWhere((u) => c.armory.byUid(u) == null);
    });
    if (r.count == 0) {
      showTopNotice(context, '분해하지 못했어요 · 잠시 뒤 다시');
      return;
    }
    await showSalvageResult(context, r, stopped: r.count < items.length);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final bag = _bag;
    _picked.removeWhere((u) => !bag.any((i) => i.uid == u));
    final picked = [for (final i in bag) if (_picked.contains(i.uid)) i];
    final back = _sum(picked);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: ListView(
          key: const Key('smithyList'),
          padding: EdgeInsets.fromLTRB(14, 4, 14, 20 + (picked.isEmpty ? pad.bottom : 0)),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _Chip(
                    key: const Key('salvageAllWhite'),
                    label: '흰색 모두',
                    selected: false,
                    enabled: bag.isNotEmpty,
                    onTap: () => _pickAll(EquipGrade.white)),
                const SizedBox(width: 6),
                _Chip(
                    key: const Key('salvageAllGreen'),
                    label: '초록 모두',
                    selected: false,
                    enabled: bag.isNotEmpty,
                    onTap: () => _pickAll(EquipGrade.green)),
                const SizedBox(width: 6),
                _Chip(
                    key: const Key('salvageClear'),
                    label: '고르기 풀기',
                    selected: false,
                    enabled: _picked.isNotEmpty,
                    onTap: () => setState(_picked.clear)),
              ]),
            ),
            const SizedBox(height: 20),
            if (bag.isEmpty)
              const _Empty('분해할 장비가 없어요.', key: Key('salvageEmpty'))
            else
              for (final i in bag) ...[
                () {
                  final b = EquipmentRules.salvage(i);
                  final on = _picked.contains(i.uid);
                  return _LineCard(
                    key: Key('salvageCard_${i.uid}'),
                    picked: on,
                    onTap: () => setState(() => on ? _picked.remove(i.uid) : _picked.add(i.uid)),
                    child: Row(children: [
                      Expanded(child: _GearHead(item: i, sub: _returns(b.manaStones, b.materials, icon: 16))),
                      const SizedBox(width: 8),
                      Container(
                        key: Key('salvageBox_${i.uid}'),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: on ? AppColors.gold : Colors.transparent,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: on ? AppColors.goldBright : AppColors.textMuted, width: 2),
                        ),
                        child: on ? const Icon(Icons.check_rounded, color: _ink, size: 22) : null,
                      ),
                    ]),
                  );
                }(),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
      // 하나 이상 고르면 아래에서 올라오는 칸: 돌려받는 것 + 「N개 분해」
      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        child: picked.isEmpty
            ? const SizedBox(width: double.infinity)
            : Container(
                key: const Key('salvageSheet'),
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + pad.bottom),
                decoration: BoxDecoration(
                  color: const Color(0xF2101333),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                  border: Border(top: BorderSide(color: AppColors.gold.withValues(alpha: 0.8), width: 1.4)),
                  boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10, offset: Offset(0, -2))],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('돌려받는 것',
                      style: TextStyle(color: AppColors.goldBright, fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 76),
                    child: SingleChildScrollView(child: _returns(back.mana, back.mats)),
                  ),
                  const SizedBox(height: 10),
                  _SmButton(
                    key: const Key('salvageGo'),
                    label: '${picked.length}개 분해',
                    height: 56,
                    fontSize: 18,
                    onPressed: _busy ? null : _salvage,
                  ),
                ]),
              ),
      ),
    ]);
  }
}

/// 돌려받는 것 칩
class _BackChip extends StatelessWidget {
  const _BackChip({required this.icon, required this.text});

  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(3, 2, 8, 2),
        decoration: BoxDecoration(
          color: const Color(0x33101333),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0x55F2C14E)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          icon,
          const SizedBox(width: 3),
          Text(text, style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// 분해 결과 창 — 「N개를 분해했어요」 + 재료 칸 (한 줄에 넷) + 덤이 있으면 「덤으로 더 받았어요!」
Future<void> showSalvageResult(BuildContext context, SalvageResult r, {bool stopped = false}) {
  Widget tile(Widget art, String name, int n, {bool glow = false}) => SizedBox(
        width: 64,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: glow ? 62 : 56,
              height: glow ? 62 : 56,
              alignment: Alignment.center,
              decoration: glow
                  ? const BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0xAAF2C14E), blurRadius: 18, spreadRadius: 2)],
                    )
                  : BoxDecoration(
                      color: const Color(0x33101333),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0x66F2C14E)),
                    ),
              child: art,
            ),
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xEE0B0D26), borderRadius: BorderRadius.circular(8)),
                child: Text('$n', style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w900)),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(name,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.text, fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w700)),
        ]),
      );
  Widget grid(List<Widget> tiles, {bool center = false}) =>
      Wrap(alignment: center ? WrapAlignment.center : WrapAlignment.start, spacing: 8, runSpacing: 10, children: tiles);
  return showDialog<void>(
    context: context,
    builder: (d) => GameAlert(
      key: const Key('salvageResult'),
      title: Text('${r.count}개를 분해했어요', textAlign: TextAlign.center, style: AppText.title(20, color: AppColors.text)),
      content: SizedBox(
        width: 4 * 64 + 3 * 8,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          grid([
            if (r.manaStones > 0) tile(_ic('mana_stone', 36), '마석', r.manaStones),
            for (final e in r.materials.entries) tile(MaterialIcon(e.key, size: 40), Materials.info(e.key).name, e.value),
          ]),
          if (r.hasBonus) ...[
            const SizedBox(height: 16),
            Text('덤으로 더 받았어요!',
                key: const Key('salvageBonus'),
                textAlign: TextAlign.center,
                style: AppText.title(17, color: AppColors.goldBright)),
            const SizedBox(height: 10),
            grid(center: true, [
              if (r.bonusManaStones > 0) tile(_ic('mana_stone', 46), '마석', r.bonusManaStones, glow: true),
              for (final e in r.bonus.entries)
                tile(MaterialIcon(e.key, size: 50), Materials.info(e.key).name, e.value, glow: true),
            ]),
          ],
          if (stopped) ...[
            const SizedBox(height: 12),
            const KText('나머지 장비는 분해하지 못했어요. 그대로 가방에 있어요.',
                style: TextStyle(color: _short, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ],
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('확인'))],
    ),
  );
}
