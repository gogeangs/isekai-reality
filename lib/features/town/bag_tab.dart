import 'dart:async';
import '../../theme/game_sheet.dart';

import 'package:flutter/material.dart';

import '../village/shelter_screen.dart';
import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/models/armory.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../smithy/equipment_view.dart';
import '../../core/models/pet_state.dart';
import '../alchemy/alchemy_screen.dart' show PotionIcon;
import '../battle/auto_use_window.dart';
import '../pets/farewell_screen.dart';
import '../pets/pet_art.dart';
import 'bag_sheet.dart';
import 'sell_sheet.dart' show SellGroup;
import 'shop_screen.dart' show ShopScreen;
import '../village/market_screen.dart' show MarketScreen;
import 'material_view.dart';
import '../awakening/scene_reader.dart';
import '../../theme/top_notice.dart';

part 'bag_tab/widgets.dart';
part 'bag_tab/slot.dart';
part 'bag_tab/entry_sheet.dart';
part 'bag_tab/merchant.dart';

/// 가방 칸 거르기
enum BagFilter {
  all('전체'),
  equip('장비'),
  material('재료'),
  consumable('소비'),
  other('기타');

  const BagFilter(this.label);
  final String label;
}

/// 가방 한 칸에 든 것
sealed class BagEntry {
  const BagEntry();
  BagFilter get kind;
}

class MaterialEntry extends BagEntry {
  const MaterialEntry(this.id, this.count);
  final MaterialId id;
  final int count;
  @override
  BagFilter get kind => BagFilter.material;
}

class ItemEntry extends BagEntry {
  const ItemEntry(this.item, this.count);
  final ShopItem item;
  final int count;

  /// 물약은 소비, 나침반·향은 기타
  @override
  BagFilter get kind => switch (item) {
        ShopItem.expeditionCompass ||
        ShopItem.purifyIncense =>
          BagFilter.other,
        _ => BagFilter.consumable,
      };
}

/// 공방 물약 ('healBig', 'healBig*', '?:…' 수상한 물약)
class PotionEntry extends BagEntry {
  const PotionEntry(this.key, this.count);
  final String key;
  final int count;
  @override
  BagFilter get kind =>
      key.startsWith('?:') ? BagFilter.other : BagFilter.consumable;
}

/// 걸음 주머니 (열어 보기 전엔 내용물을 모른다)
class PouchEntry extends BagEntry {
  const PouchEntry(this.count);
  final int count;
  @override
  BagFilter get kind => BagFilter.other;
}

/// 묶음 102 #531: 이야기 물건 「흑등의 장부」 (가방 기타 · 읽으면 대사 · 버리거나 팔 수 없음)
class KeepsakeEntry extends BagEntry {
  const KeepsakeEntry();
  @override
  BagFilter get kind => BagFilter.other;
}

/// 알 (등급 이름, 정령이 떠나기 전에는 「신비한 알」)
class EggEntry extends BagEntry {
  const EggEntry(this.egg);
  final PetEgg egg;
  @override
  BagFilter get kind => BagFilter.other;
}

class EquipEntry extends BagEntry {
  const EquipEntry(this.item);
  final EquipItem item;
  @override
  BagFilter get kind => BagFilter.equip;
}

/// 가방에 든 것을 칸으로 나눈다 (99개마다 한 칸, 장비는 하나씩)
List<BagEntry> bagEntries(AppController c) {
  List<int> split(int n) => [
        for (var left = n; left > 0; left -= BagRules.stackMax)
          left > BagRules.stackMax ? BagRules.stackMax : left,
      ];
  return [
    for (final e in c.armory.items)
      if (!c.armory.isWorn(e)) EquipEntry(e),
    // 묶음 69 #282: 품는 중인 알은 가방이 아니라 펫 쉼터 「알 부화장」에
    // 묶음 84 #397: 이별 전 숨은 알은 가방에 안 보임
    for (final e in c.bagEggs)
      if (e.incubatedAt == null) EggEntry(e),
    for (final n in split(c.gather.pouches)) PouchEntry(n),
    if (c.chronicle.ledger) const KeepsakeEntry(),
    for (final e in c.alchemy.potions.entries)
      for (final n in split(e.value)) PotionEntry(e.key, n),
    for (final i in TownRules.bagItems)
      for (final n in split(c.bagCount(i))) ItemEntry(i, n),
    for (final m in Materials.displayOrder)
      for (final n in split(c.player.materialExact(m))) MaterialEntry(m, n),
  ];
}

/// 하단 메뉴 '가방' 탭 (11-11 #48).
/// 칸 20개에서 시작, 금화로 5칸씩 늘린다. 마석·금화는 칸을 차지하지 않는다.
class BagTab extends StatefulWidget {
  const BagTab(
      {super.key,
      required this.controller,
      this.initialFilter = BagFilter.all,
      this.onBack});

  final AppController controller;

  /// 처음 고른 필터 (던전 입구에서는 「소비」, 11-11 #99)
  final BagFilter initialFilter;

  /// 따로 연 가방 화면이면 뒤로 가기
  final VoidCallback? onBack;

  @override
  State<BagTab> createState() => _BagTabState();
}

class _BagTabState extends State<BagTab> {
  late BagFilter _filter = widget.initialFilter;

  AppController get c => widget.controller;

  /// 묶음 15 #106: 한 칸씩 열기. 첫째·둘째 칸은 금화 또는 광고 중 고르는 창
  Future<void> _expand() async {
    final cost = c.bagExpandCost;
    if (cost == null) return;
    final short = cost - c.player.gold;
    final byAd = c.bagSlotByAd && c.adsReady;
    // 묶음 16 #136: 세로 버튼. 금화 크게 · 광고 둘째 · 닫기 작게
    final choice = await showDialog<String>(
      context: context,
      builder: (d) => GameAlert(
        key: const Key('bagExpandAlert'),
        title: const Text('가방 한 칸 열기'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          GoldButton(
            key: const Key('bagExpandOk'),
            label: '${josa(comma(cost), '으로/로')} 열기',
            height: 54,
            fontSize: 19,
            leading: const GameIcon('gold', size: 22),
            onPressed: short > 0 ? null : () => Navigator.pop(d, 'gold'),
          ),
          if (short > 0) ...[
            const SizedBox(height: 4),
            const Text('금화가 모자라요',
                key: Key('bagGoldShort'),
                style: TextStyle(
                    color: AppColors.danger,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
          ],
          if (byAd) ...[
            const SizedBox(height: 8),
            AdButton(
                key: const Key('bagExpandAd'),
                label: '광고 보고 열기',
                onPressed: () => Navigator.pop(d, 'ad')),
          ],
          const SizedBox(height: 4),
          TextButton(
              key: const Key('bagExpandClose'),
              onPressed: () => Navigator.pop(d),
              child: const Text('닫기', style: TextStyle(fontSize: 14))),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    final done = await c.expandBag(byAd: choice == 'ad');
    if (!mounted) return;
    if (done) showTopNotice(context, '가방이 ${c.bagCapacity}칸이 됐어요!');
  }

  /// 묶음 81 #378: 위쪽 띠 펼침 ('tool' · 'treasure' · null)
  String? _open;

  /// 「골라서 버리기」 중 · 고른 칸
  bool _picking = false;
  final Set<int> _picked = {};

  Future<void> _discardPicked(List<BagEntry> shown) async {
    final chosen = [for (final i in _picked) if (i < shown.length) shown[i]];
    if (chosen.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        key: const Key('bagPickConfirm'),
        title: const Text('골라서 버리기'),
        content: KText('${chosen.length}칸을 버릴까요? 버리면 되찾을 수 없어요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만둘래요')),
          TextButton(key: const Key('bagPickYes'), onPressed: () => Navigator.pop(d, true), child: const Text('버리기')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    var n = 0;
    for (final e in chosen) {
      final done = switch (e) {
        MaterialEntry(:final id, :final count) => await c.discardMaterial(id, count),
        ItemEntry(:final item, :final count) => await c.discardItem(item, count),
        EquipEntry(:final item) => await c.discardEquip(item.uid),
        PotionEntry(:final key, :final count) => await c.discardPotion(key, count),
        _ => false,
      };
      if (done) n++;
    }
    if (!mounted) return;
    setState(() {
      _picking = false;
      _picked.clear();
    });
    showTopNotice(context, '$n칸을 비웠어요');
  }

  /// 골라서 버릴 수 있는 칸 (알 · 걸음 주머니는 못 버림)
  static bool _pickable(BagEntry e) =>
      e is! EggEntry && e is! PouchEntry && e is! KeepsakeEntry && !(e is MaterialEntry && !BagRules.discardable(e.id));

  /// 등급 (정렬 · 테 색)
  static int _gradeOf(BagEntry e, AppController c) => switch (e) {
        EquipEntry(:final item) => item.grade.index,
        MaterialEntry(:final id) => Materials.info(id).rare ? 2 : 0,
        EggEntry(:final egg) => c.farewellDone ? egg.grade.index : 0,
        PotionEntry(:final key) => AlchemyRules.parseKey(key)?.quality.index ?? 0,
        _ => 0,
      };

  static int _kindOrder(BagEntry e) => switch (e.kind) {
        BagFilter.equip => 0,
        BagFilter.consumable => 1,
        BagFilter.material => 2,
        BagFilter.other => 3,
        BagFilter.all => 4,
      };

  List<BagEntry> _sorted(List<BagEntry> list) {
    final idx = {for (final (i, e) in list.indexed) e: i};
    final out = [...list];
    switch (c.bagSort) {
      case BagSort.recent:
        out.sort((a, b) {
          final d = c.bagOrderOf(bagKey(b)) - c.bagOrderOf(bagKey(a));
          return d != 0 ? d : idx[a]! - idx[b]!;
        });
      case BagSort.grade:
        out.sort((a, b) {
          final d = _gradeOf(b, c) - _gradeOf(a, c);
          return d != 0 ? d : idx[a]! - idx[b]!;
        });
      case BagSort.kind:
        out.sort((a, b) {
          final d = _kindOrder(a) - _kindOrder(b);
          return d != 0 ? d : idx[a]! - idx[b]!;
        });
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final p = c.player;
        final all = bagEntries(c);
        // 묶음 81 #378: 새로 얻은 것 · 최근 차례
        c.noteBagContents(bagCounts(all));
        final shown = _sorted(_filter == BagFilter.all
            ? all
            : [for (final e in all) if (e.kind == _filter) e]);
        final cap = c.bagCapacity;
        final used = c.bagUsed;
        final cost = c.bagExpandCost;
        // 전체 보기에서는 남은 칸을 점선 빈 칸으로
        final empty = _filter == BagFilter.all && cap > all.length ? cap - all.length : 0;
        const cols = 5;
        final cells = (_filter == BagFilter.all ? all.length + empty : 0);
        final locks = _filter == BagFilter.all && cost != null
            ? (cells % cols == 0 ? 1 : cols - cells % cols)
            : 0;
        final tools = c.harvest.granted ? HarvestTool.values : const <HarvestTool>[];
        final relics = c.ownedRelics;
        return Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14, top + 6, 14, 0),
            child: Column(children: [
              // ① 마석 · 금화는 머리 줄 오른쪽 작은 칩 둘
              TutorialGlow(
                on: c.tutorialStep == TutorialStep.bag,
                child: OrnateTopBar(
                  title: '가방',
                  onBack: widget.onBack,
                ),
              ),
              // 묶음 82 #388: 마석 · 금화는 둥근 버튼 줄 바로 아래 오른쪽 한 줄 (가리지 않게)
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: _WalletChips(manaStones: p.manaStones, gold: p.gold),
              ),
              const SizedBox(height: 6),
            ]),
          ),
          Expanded(
            child: ClipRect(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                children: [
                  // ③ 도구 · 보물 — 한 줄 띠 두 칸 (누르면 아래 펼침)
                  if (tools.isNotEmpty || relics.isNotEmpty)
                    Row(children: [
                      if (tools.isNotEmpty)
                        Expanded(
                          child: _StripButton(
                            key: const Key('bagStrip_tool'),
                            on: _open == 'tool',
                            icon: 'assets/images/tool_${HarvestTool.values.first.name}_${c.toolTier(HarvestTool.values.first).name}.webp',
                            title: '도구 ${tools.length}',
                            dots: [
                              for (final t in tools)
                                c.toolMaxOf(t) <= 0 ? 0.0 : c.toolDurability(t) / c.toolMaxOf(t),
                            ],
                            onTap: () => setState(() => _open = _open == 'tool' ? null : 'tool'),
                          ),
                        ),
                      if (tools.isNotEmpty && relics.isNotEmpty) const SizedBox(width: 6),
                      if (relics.isNotEmpty)
                        Expanded(
                          child: _StripButton(
                            key: const Key('bagStrip_treasure'),
                            on: _open == 'treasure',
                            icon: 'assets/images/${relics.first.asset}.webp',
                            title: '보물 ${relics.length}',
                            onTap: () => setState(() => _open = _open == 'treasure' ? null : 'treasure'),
                          ),
                        ),
                    ]),
                  if (_open == 'tool' && tools.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _ToolList(controller: c),
                  ],
                  if (_open == 'treasure' && relics.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    PreciousPanel(controller: c),
                  ],
                  // 묶음 69 #282: 품는 중인 알은 펫 쉼터에서
                  if (c.bagEggs.any((e) => e.incubatedAt != null))
                    Padding(
                      key: const Key('bagIncubating'),
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                          '품는 중인 알 ${c.bagEggs.where((e) => e.incubatedAt != null).length}개 · 펫 쉼터에서 볼 수 있어요',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                    ),
                  const SizedBox(height: 8),
                  OrnatePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ⑤ 가방 35 / 35칸 + 칸 막대 + 골라서 버리기
                        Row(children: [
                          // 작은 화면에서는 왼쪽 묶음만 살짝 줄여 한 줄에 둔다
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const GameIcon('bag', size: 26),
                                const SizedBox(width: 5),
                                Text('가방', style: AppText.title(17)),
                                const SizedBox(width: 6),
                                Text('$used / $cap칸',
                                    key: const Key('bagCap'),
                                    style: const TextStyle(
                                        color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w800)),
                              ]),
                            ),
                          ),
                          // 전투 자동 마시기 (11-11 #93): 작은 물약 아이콘
                          IconButton(
                            key: const Key('bagAutoUse'),
                            tooltip: '전투에서 자동으로 마시기',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => showAutoUseSheet(context, c),
                            icon: Icon(Icons.local_drink_rounded,
                                size: 20,
                                color: c.alchemy.autoHp > 0 || c.alchemy.autoCure
                                    ? AppColors.goldBright
                                    : AppColors.textMuted),
                          ),
                          _MiniButton(
                            key: const Key('bagPickToggle'),
                            label: '골라서 버리기',
                            on: _picking,
                            onTap: () => setState(() {
                              _picking = !_picking;
                              _picked.clear();
                            }),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        // ⑥ 탭 한 줄 + 개수 · 정렬
                        // 묶음 82 #388: 처음엔 「전체」부터 · 양끝 여백 · 고른 탭이 밖이면 보이게 밀기
                        SingleChildScrollView(
                          key: const Key('bagTabs'),
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(children: [
                            for (final f in BagFilter.values)
                              Padding(
                                padding: EdgeInsets.only(right: f == BagFilter.values.last ? 0 : 5),
                                child: Builder(builder: (tabContext) => _MiniButton(
                                  key: Key('bagTab_${f.name}'),
                                  label: '${f.label} ${f == BagFilter.all ? all.length : all.where((e) => e.kind == f).length}',
                                  on: _filter == f,
                                  tab: true,
                                  onTap: () {
                                    setState(() {
                                      _filter = f;
                                      _picked.clear();
                                    });
                                    Scrollable.ensureVisible(tabContext,
                                        alignment: 0.5, duration: const Duration(milliseconds: 200));
                                  },
                                )),
                              ),
                          ]),
                        ),
                        const SizedBox(height: 4),
                        Row(children: [
                          Expanded(
                            child: Text(_picking ? '버릴 칸을 골라요' : '칸을 누르면 아래에 자세히',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                          ),
                          GestureDetector(
                            key: const Key('bagSort'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => c.setBagSort(BagSort.values[(c.bagSort.index + 1) % BagSort.values.length]),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text('${c.bagSort.label} ▾',
                                  style: const TextStyle(color: AppColors.goldBright, fontSize: 11.5, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ]),
                        if (_picking)
                          Container(
                            key: const Key('bagPickBar'),
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
                            decoration: BoxDecoration(
                              color: const Color(0x1FEF6B62),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0x80EF6B62)),
                            ),
                            child: Row(children: [
                              Expanded(
                                child: Text(_picked.isEmpty ? '버릴 것을 골라요' : '${_picked.length}칸 골랐어요',
                                    style: const TextStyle(color: AppColors.text, fontSize: 12.5)),
                              ),
                              _MiniButton(
                                key: const Key('bagPickGo'),
                                label: '버리기',
                                on: _picked.isNotEmpty,
                                onTap: _picked.isEmpty ? null : () => _discardPicked(shown),
                              ),
                            ]),
                          ),
                        const SizedBox(height: 4),
                        if (shown.isEmpty && empty == 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: KText('여기에 든 것이 없어요.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textMuted)),
                          )
                        else
                          // ⑦ 5칸 격자
                          GridView.count(
                            key: const Key('bagGrid'),
                            crossAxisCount: cols,
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 5,
                            crossAxisSpacing: 5,
                            children: [
                              for (final (i, e) in shown.indexed)
                                TutorialGlow(
                                  on: c.tutorialStep == TutorialStep.bag &&
                                      e is MaterialEntry &&
                                      (e.id == MaterialId.slimeJelly || e.id == MaterialId.slimeCore),
                                  child: BagSlot(
                                    key: Key('bagCell_$i'),
                                    entry: e,
                                    controller: c,
                                    mark: e is EquipEntry ? c.equipMark(e.item) : null,
                                    isNew: c.bagIsNew(bagKey(e)),
                                    picked: _picked.contains(i),
                                    dim: _picking && !_pickable(e),
                                    onTap: _picking
                                        ? (_pickable(e)
                                            ? () => setState(() => _picked.contains(i) ? _picked.remove(i) : _picked.add(i))
                                            : null)
                                        : () {
                                            unawaited(c.markBagSeen(bagKey(e)));
                                            showBagEntry(context, c, e);
                                          },
                                  ),
                                ),
                              for (var i = 0; i < empty; i++) const BagSlot(dotted: true),
                              for (var i = 0; i < locks; i++)
                                BagSlot(
                                    key: i == 0 ? const Key('bagExpandSlot') : null,
                                    locked: true,
                                    // 묶음 16 #118: 자물쇠만. 바로 다음 칸은 조금 밝게
                                    nextLock: i == 0,
                                    onTap: _expand),
                            ],
                          ),
                        const SizedBox(height: 6),
                        // 칸 아래 표시 뜻 한 줄
                        const _MarkLegend(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// 묶음 81 #378: 가방 칸 열쇠 (새로 얻음 · 최근 차례)
String bagKey(BagEntry e) => switch (e) {
      EquipEntry(:final item) => 'e:${item.uid}',
      MaterialEntry(:final id) => 'm:${id.name}',
      ItemEntry(:final item) => 'i:${item.name}',
      PotionEntry(:final key) => 'p:$key',
      EggEntry(:final egg) => 'g:${egg.id}',
      PouchEntry() => 'pouch',
      KeepsakeEntry() => 'k:ledger',
    };

/// 열쇠마다 개수 (99개로 나뉜 칸은 합침)
Map<String, int> bagCounts(List<BagEntry> all) {
  final out = <String, int>{};
  for (final e in all) {
    final n = switch (e) {
      MaterialEntry(:final count) || ItemEntry(:final count) || PotionEntry(:final count) || PouchEntry(:final count) =>
        count,
      _ => 1,
    };
    out[bagKey(e)] = (out[bagKey(e)] ?? 0) + n;
  }
  return out;
}
