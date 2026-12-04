import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../alchemy/craft_grid.dart';
import '../battle/element_view.dart';
import '../town/material_view.dart';
import 'equipment_view.dart';
import 'equip_now_button.dart';

/// 대장간 「보스 장비」 탭 (11-11 #82): 세트마다 만든 부위 / 못 만든 부위.
/// 아직 못 잡은 보스의 세트는 그림자로 숨긴다.
/// 묶음 97 #493: 위에 작은 탭 「지역 무기 · 유품 · 보스 세트」 — 보스 세트는 대장장이만, 유품은 하나라도 얻었을 때만.
/// 대장장이가 아니면 보스 세트 카드 · 잠금 칸을 빼고 맨 위 한 줄만
class BossGearTab extends StatefulWidget {
  const BossGearTab({super.key, required this.controller});

  final AppController controller;

  /// 마지막에 본 탭 (앱을 켜 둔 동안)
  static String lastTab = 'region';

  @override
  State<BossGearTab> createState() => _BossGearTabState();
}

class _BossGearTabState extends State<BossGearTab> {
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = c.player;
    final regions = <RegionContent?>[
      if (c.baldrinLit) null,
      ...c.litRegionWeapons,
    ];
    final relic = BossGearRules.relicSet.parts.any((x) => c.hasBossPart(x.$1));
    final tabs = <(String, String)>[
      if (regions.isNotEmpty) ('region', '지역 무기'),
      if (relic) ('relic', '유품'),
      if (c.bossSmith) ('boss', '보스 세트'),
    ];
    var tab = BossGearTab.lastTab;
    if (!tabs.any((t) => t.$1 == tab)) tab = tabs.isEmpty ? '' : tabs.first.$1;
    final List<Widget> body = switch (tab) {
      'region' => [
          CraftGrid(columns: 2, cells: [
            for (final r in [
              ...regions.where((r) => r == null ? c.spearCraftable : c.regionWeaponCraftable(r)),
              ...regions.where((r) => !(r == null ? c.spearCraftable : c.regionWeaponCraftable(r))),
            ])
              _RegionWeapon(controller: c, region: r),
          ]),
        ],
      'relic' => [_RelicCard(controller: c)],
      'boss' => [
          OrnatePanel(
            child: Row(children: [
              const MaterialIcon(MaterialId.bossShard, size: 30),
              const SizedBox(width: 8),
              Expanded(
                child: KText('보스 장비 조각 ${p.materialCount(MaterialId.bossShard)}개 · 던전 보스가 가끔 떨어뜨려요',
                    style: const TextStyle(color: AppColors.text, fontSize: 14)),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          for (final s in BossGearRules.sets) ...[
            c.bossSetOpen(s.id) ? _SetCard(controller: c, set: s) : _HiddenSet(set: s),
            const SizedBox(height: 10),
          ],
          // 묶음 50 #146: 하이랜드 수호 기사 (수호자를 하나라도 쓰러뜨리면 보인다)
          c.bossSetOpen(BossSet.sky)
              ? _SetCard(controller: c, set: BossGearRules.skySet)
              : const _HiddenSet(set: BossGearRules.skySet),
          // 묶음 56 #236: 파티 보스 세트 「동행」
          if (c.partyOpen) ...[
            const SizedBox(height: 10),
            c.bossSetOpen(BossSet.party)
                ? _SetCard(controller: c, set: BossGearRules.partySet)
                : const _HiddenSet(set: BossGearRules.partySet),
          ],
        ],
      _ => const [],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!c.bossSmith)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: KText('보스 세트는 대장장이가 만들어요',
                key: Key('bossSmithLine'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
        if (tabs.length > 1) ...[
          Row(key: const Key('bossGearTabs'), children: [
            for (var i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  key: Key('bossGearTab_${tabs[i].$1}'),
                  onTap: () => setState(() => BossGearTab.lastTab = tabs[i].$1),
                  child: Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tab == tabs[i].$1 ? AppColors.gold : const Color(0xE61A1D44),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
                    ),
                    child: Text(tabs[i].$2,
                        style: TextStyle(
                            color: tab == tabs[i].$1 ? const Color(0xFF2A1D05) : AppColors.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 10),
        ],
        ...body,
      ],
    );
  }
}

class _HiddenSet extends StatelessWidget {
  const _HiddenSet({required this.set});

  final BossSetInfo set;

  @override
  Widget build(BuildContext context) => OrnatePanel(
        key: Key('bossSetHidden_${set.id.name}'),
        child: Row(children: [
          const Icon(Icons.lock_rounded, color: AppColors.textMuted, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('??? 세트', style: AppText.title(16, color: AppColors.textMuted)),
                const KText('아직 만나지 못한 보스의 장비예요.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppColors.abyss,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF2C3360)),
                    ),
                  ),
                ),
            ],
          ),
        ]),
      );
}

class _SetCard extends StatelessWidget {
  const _SetCard({required this.controller, required this.set});

  final AppController controller;
  final BossSetInfo set;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final made = set.parts.where((x) => c.hasBossPart(x.$1)).length;
    final color = Color(set.aura);
    return OrnatePanel(
      key: Key('bossSet_${set.id.name}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            ElementIcon(set.element, size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(set.name, style: AppText.title(19, color: color)),
            ),
            Text('$made / 6', style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
          ]),
          const SizedBox(height: 4),
          _Effects(set: set),
          const SizedBox(height: 8),
          // 묶음 97 #493: 부위 6칸 3열 격자
          CraftGrid(cells: [
            for (final part in set.parts) _PartRow(controller: c, set: set, base: part.$1),
          ]),
        ],
      ),
    );
  }
}

/// 묶음 75 #322: 대장장이가 아닌 사람이 보스 장비 만들기를 눌렀을 때
const String bossSmithOnly = '보스 장비는 대장장이만 만들 수 있어요 · 조합에서 대장장이를 두면 돼요';

/// 「잿빛 왕의 유품」 (묶음 34): 만들기 버튼 없이 얻은 부위만 밝게
class _RelicCard extends StatelessWidget {
  const _RelicCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    const set = BossGearRules.relicSet;
    final got = set.parts.where((x) => c.hasBossPart(x.$1)).length;
    const style = TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4);
    return OrnatePanel(
      key: const Key('bossSet_ash'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.auto_awesome, color: Color(0xFFB9B2C9), size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(set.name, style: AppText.title(19, color: Color(set.aura))),
            ),
            Text('$got / 6', style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
          ]),
          const SizedBox(height: 4),
          const KText('2개 · 잿빛 몬스터에게 받는 피해가 줄어요', style: style),
          const KText('4개 · 잿빛 몬스터에게 주는 피해가 늘어요', style: style),
          KText('6개 · ${set.abilityName}: ${set.abilityText} · 「${set.look}」 모습', style: style),
          const SizedBox(height: 8),
          // 묶음 97 #493: 부위 6칸 3열 격자 (얻는 곳)
          CraftGrid(cells: [
            for (final part in set.parts)
              _PartCell(
                key: Key('relicPart_${part.$1.name}'),
                base: part.$1,
                has: c.hasBossPart(part.$1),
                name: c.hasBossPart(part.$1) ? part.$2 : '???',
                sub: c.hasBossPart(part.$1) ? part.$3 : '잿빛 군주에게서 얻어요',
              ),
          ]),
        ],
      ),
    );
  }
}

class _Effects extends StatelessWidget {
  const _Effects({required this.set});

  final BossSetInfo set;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4);
    final el = set.element.label;
    if (set.id == BossSet.party) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KText('2개 · 파티 보스에게 주는 피해가 조금 커져요', style: style),
          const KText('4개 · 파티원과 함께 있을 때 사냥 경험치가 조금 더', style: style),
          KText('6개 · 「${set.look}」 모습 · ${set.abilityText}', style: style),
        ],
      );
    }
    if (set.id == BossSet.sky) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KText('2개 · 걸을 때 하늘 깃털이 조금 더 잘 모여요', style: style),
          const KText('4개 · 바람·번개·빛·얼음·물 속성 공격에 받는 피해가 줄어요', style: style),
          KText('6개 · 「${set.look}」 모습 · ${set.abilityText}', style: style),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KText('2개 · $el 속성 공격에 강해져요', style: style),
        KText('4개 · $el 속성 공격이 세져요', style: style),
        KText('6개 · ${set.abilityName}: ${set.abilityText} · 「${set.look}」 모습', style: style),
      ],
    );
  }
}

class _PartRow extends StatelessWidget {
  const _PartRow({required this.controller, required this.set, required this.base});

  final AppController controller;
  final BossSetInfo set;
  final EquipBase base;

  Future<void> _craft(BuildContext context) async {
    final r = await controller.craftBoss(base);
    if (r == null || !context.mounted) return;
    await showBossMade(context, controller, base, r);
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = c.player;
    final has = c.hasBossPart(base);
    final cost = BossGearRules.partCost(base, blacksmith: c.blacksmith);
    final check = c.canCraftBoss(base);
    return _PartCell(
      key: Key('bossPart_${base.name}'),
      base: base,
      has: has,
      name: EquipmentRules.info(base).name,
      needs: [
        for (final e in cost.mats.entries) (e.key, p.materialCount(e.key), e.value),
      ],
      gold: cost.gold,
      button: TextButton(
        key: Key('bossCraft_${base.name}'),
        style: gameButtonStyle(gold: check == CraftCheck.ok)
            .copyWith(minimumSize: const WidgetStatePropertyAll(Size(64, 32))),
        onPressed: check == CraftCheck.ok ? () => _craft(context) : null,
        child: Text(has ? '또 만들기' : '만들기', style: const TextStyle(fontSize: 13)),
      ),
    );
  }
}

/// 묶음 97 #493: 부위 한 칸 — 아이콘 · 이름 · 부위 · (얻는 곳 또는 재료 · 금화 · 만들기)
class _PartCell extends StatelessWidget {
  const _PartCell({
    super.key,
    required this.base,
    required this.has,
    required this.name,
    this.sub,
    this.needs = const [],
    this.gold = 0,
    this.button,
  });

  final EquipBase base;
  final bool has;
  final String name;
  final String? sub;
  final List<(MaterialId, int, int)> needs;
  final int gold;
  final Widget? button;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(5, 7, 5, 6),
        decoration: BoxDecoration(
          color: const Color(0xE61A1D44),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: has ? AppColors.gold : const Color(0xFF3E4475), width: has ? 1.4 : 1),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Center(child: Opacity(opacity: has ? 1 : 0.45, child: EquipIcon(base: base, size: 40))),
                const SizedBox(height: 3),
                Text(name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: has ? AppColors.text : AppColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        height: 1.2)),
                Text(EquipmentRules.slotLabel(EquipmentRules.info(base).slot),
                    textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                if (sub != null)
                  Text(sub!,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 10, height: 1.2)),
                for (final (m, have, want) in needs)
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    MaterialIcon(m, size: 16),
                    const SizedBox(width: 2),
                    Text('$have / $want',
                        style: TextStyle(
                            color: have < want ? CraftCell.short : AppColors.text,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700)),
                  ]),
                if (gold > 0)
                  Text('금화 $gold',
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
              ]),
              if (button != null) Padding(padding: const EdgeInsets.only(top: 4), child: Center(child: button!)),
            ]),
      );
}

/// 지역 무기 「관문의 빛 창」 (빈 갑주 조각 + 철 주괴 + 마석 + 금화)
class _RegionWeapon extends StatelessWidget {
  const _RegionWeapon({required this.controller, this.region});

  final AppController controller;
  final RegionContent? region;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final r = region;
    final base = r?.weapon ?? EquipBase.baldrinSpear;
    final info = EquipmentRules.info(base);
    final elName = (r?.weaponElement ?? Element.light).label;
    final ok = r == null ? c.spearCraftable : c.regionWeaponCraftable(r);
    // 묶음 97 #493: 2열 격자 칸 (아이콘 · 이름 · 지역 · 속성 · 재료 가진 / 필요 · 마석 · 금화 · 만들기)
    return CraftCell(
      key: Key(r == null ? 'regionWeapon' : 'regionWeapon_${r.prefix}'),
      icon: EquipIcon(base: base, size: 44),
      name: info.name,
      extra: '${r == null ? '발드린 관문' : Act3Rules.region(r.region).name} · $elName 속성',
      needs: [
        for (final e in info.recipe.entries)
          CraftNeed(MaterialIcon(e.key, size: 18), c.player.materialCount(e.key), e.value),
        CraftNeed(const GameIcon('mana_stone', size: 18, fallback: Icons.diamond_rounded), c.player.manaStones,
            info.manaStones),
      ],
      gold: r == null ? BaldrinRules.spearGold : RegionRules.weaponGold,
      button: '만들기',
      ready: ok,
      onTap: () async {
        final it = r == null ? await c.craftSpear() : await c.craftRegionWeapon(r);
        if (it != null && context.mounted) {
          await showDialog<void>(
            context: context,
            builder: (d) => GameAlert(
              title: Text(info.name),
              content: Row(children: [
                EquipIcon(base: it.base, grade: it.grade, size: 56),
                const SizedBox(width: 10),
                Expanded(child: EquipName(it, size: 15)),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d), child: const Text('좋아요')),
              ],
            ),
          );
        }
      },
    );
  }
}

/// 왕의 장비 · 보스 장비 만든 결과 창 (묶음 82: 캡처에서도 씀)
Future<void> showBossMade(BuildContext context, AppController controller, EquipBase base, BossCraftResult r) async {
  await showDialog<void>(
    context: context,
    builder: (d) => GameAlert(
      title: KText(r.ok ? '${EquipmentRules.gradeLabel(r.item!.grade)} 등급!' : '만들지 못했어요',
          textAlign: TextAlign.center,
          style: AppText.title(19, color: r.ok ? equipGradeColor(r.item!.grade) : AppColors.text)),
      content: r.ok
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              EquipIcon(base: base, grade: r.item!.grade, size: 88),
              const SizedBox(height: 8),
              EquipName(r.item!, size: 17),
              const SizedBox(height: 4),
              ItemStats(r.item!, fontSize: 14),
            ])
          : KText(r.line ?? '', style: const TextStyle(color: AppColors.text)),
      actions: [
        if (r.ok) EquipNowButton(key: const Key('bossEquipNow'), controller: controller, item: r.item!),
        TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('확인')),
      ],
    ),
  );
}
