import 'dart:async';

import '../../theme/bench_feedback.dart';
import '../village/npc_header.dart';
import '../../theme/game_sheet.dart';
import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../battle/element_view.dart' show elementColor;
import '../town/material_view.dart';
import 'convert_panel.dart';
import 'craft_grid.dart';
import 'workbench.dart';
import '../../theme/top_notice.dart';
import '../tutorial/feature_tour.dart'
    show TourScreenMark, firstPotionPicked, firstPotionMadeTick;
import '../jobs/job_skill_bar.dart';
import '../../data/sound/bgm.dart';

/// 연금술 공방 . · 「작업대 · 레시피」 두 탭
class AlchemyScreen extends StatefulWidget {
  const AlchemyScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<AlchemyScreen> createState() => _AlchemyScreenState();
}

/// 레시피 갈래
enum RecipeGroup {
  all('전체'),
  heal('회복'),
  buff('강화'),
  resist('저항'),
  weapon('공격'),
  etc('기타');

  const RecipeGroup(this.label);
  final String label;

  static RecipeGroup of(PotionId id) => switch (AlchemyRules.info(id).kind) {
        PotionKind.heal || PotionKind.mana || PotionKind.care => heal,
        PotionKind.buff => buff,
        PotionKind.resist => resist,
        PotionKind.weapon => weapon,
        PotionKind.special => etc,
      };
}

class _AlchemyScreenState extends State<AlchemyScreen> {
  @override
  void initState() {
    super.initState();
    Bgm.instance.push(this, BgmTrack.town);
  }

  RecipeGroup _group = RecipeGroup.all;
  final WorkbenchBus _bus = WorkbenchBus();

  /// 마을 사람 말풍선 (안내)
  String? _tabLine;

  AppController get c => widget.controller;

  @override
  void dispose() {
    _bus.dispose();
    Bgm.instance.pop(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return TourScreenMark(name: 'alchemy', child: Scaffold(
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        header: true,
        interior: 'alchemy',
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => Padding(
            padding: EdgeInsets.fromLTRB(14, top + 6, 14, bottom + 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // B안: 위 「작업대」 + 오른쪽 위 둥근 「레시피」 버튼 (탭은 없앰)
                OrnateTopBar(
                  title: '작업대',
                  onBack: () => Navigator.of(context).maybePop(),
                  trailing: _RecipeButton(onTap: () => _openBook(context)),
                ),
                const SizedBox(height: 6),
                NpcHeader(
                  controller: c,
                  npc: Npc.eliel,
                  guide: VillageRules.alchemyGuide(0),
                  tabLine: _tabLine,
                ),
                const SizedBox(height: 6),
                JobSkillBar(
                    controller: widget.controller,
                    places: const [SkillPlace.alchemy]),
                // 첫 물약 안내 중이면 회복 물약 판이 맨 위에
                if (c.firstPotionGuide) ...[
                  _FirstPotionPanel(controller: c),
                  const SizedBox(height: 8),
                ],
                Expanded(child: AlchemyWorkbench(controller: c, bus: _bus)),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  /// 「아는 레시피」 창 (아래에서)
  Future<void> _openBook(BuildContext context) => showGameSheet<void>(
        context: context,
      scroll: false,
        builder: (sheet) => SizedBox(
          key: const Key('recipeSheet'),
          height: MediaQuery.sizeOf(sheet).height * 0.76,
          child: StatefulBuilder(
            builder: (sheet, set) => ListenableBuilder(
              listenable: c,
              builder: (sheet, _) => Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('아는 레시피', style: AppText.title(19)),
                  const SizedBox(height: 6),
                  Expanded(child: _book(sheet, set)),
                ]),
              ),
            ),
          ),
        ),
      );

  // ───────────── 레시피 (3칸 격자)

  Widget _book(BuildContext context, [StateSetter? set]) {
    final known = c.knownRecipes;
    final locked = c.lockedRecipes;
    final groups = [
      RecipeGroup.all,
      for (final g in RecipeGroup.values.skip(1))
        if (known.any((id) => RecipeGroup.of(id) == g)) g,
    ];
    if (!groups.contains(_group)) _group = RecipeGroup.all;
    final shown = [
      for (final id in known)
        if (_group == RecipeGroup.all || RecipeGroup.of(id) == _group) id,
    ];
    return ListView(
      key: const Key('recipeList'),
      padding: EdgeInsets.zero,
      children: [
        if (c.recipeNotes > 0) ...[
          GoldButton(
            label: '레시피 쪽지 읽기 (${c.recipeNotes}장)',
            height: 44,
            fontSize: 16,
            onPressed: () async {
              final id = await c.readNote();
              if (!context.mounted) return;
              showTopNotice(context, id == null
                      ? '더 알아낼 레시피가 없어요.'
                      : '「${AlchemyRules.displayName(id)}」의 재료를 알아냈어요!');
            },
          ),
          const SizedBox(height: 8),
        ],
        Text('알아낸 레시피 ${known.length}',
            key: const Key('recipeCount'), style: AppText.name(size: 16)),
        const SizedBox(height: 6),
        // 탭은 한 줄 옆으로 밀기 + 개수 · 만들 수 있는 것 먼저 · 표시 뜻 한 줄
        if (groups.length > 1)
          SizedBox(
            height: 36,
            child: ListView(
              key: const Key('recipeTabs'),
              scrollDirection: Axis.horizontal,
              children: [
                for (final g in groups)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: Key('recipeGroup_${g.name}'),
                      label: Text(
                          '${g.label} ${g == RecipeGroup.all ? known.length : known.where((id) => RecipeGroup.of(id) == g).length}',
                          maxLines: 1),
                      selected: _group == g,
                      onSelected: (_) {
                        setState(() => _group = g);
                        set?.call(() {});
                      },
                      selectedColor: AppColors.gold,
                      backgroundColor: AppColors.chipBg,
                      labelStyle: TextStyle(
                          color: _group == g ? AppColors.night : AppColors.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5),
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        const KText('초록 테 = 바로 만들 수 있어요 · 보라 「쪽지」 = 쪽지로 배운 레시피 · 빨간 점 = 모자란 재료',
            key: Key('recipeLegend'), style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        const SizedBox(height: 8),
        if (shown.isEmpty && locked.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: KText('아직 아는 레시피가 없어요. 가마솥에 재료를 넣어 보거나 쪽지를 읽어 보세요.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          )
        else
        GridView(
          key: const Key('recipeGrid'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 166,
          ),
          children: [
            for (final id in [
              ...shown.where(c.hasRecipeMats),
              ...shown.where((x) => !c.hasRecipeMats(x)),
            ])
              _RecipeTile(
                controller: c,
                id: id,
                onTap: () => _showRecipe(context, id),
              ),
            // #563 알아낸 연금술사 물약: 흐리게 「연금술사만」
            for (final id in locked)
              if (_group == RecipeGroup.all || RecipeGroup.of(id) == _group)
                _RecipeTile(
                  controller: c,
                  id: id,
                  locked: true,
                  onTap: () => showTopNotice(context, '연금술사만 만들 수 있어요 · 연금술사가 되면 다시 써요',
                      icon: Icons.lock_rounded),
                ),
          ],
        ),
        const SizedBox(height: 12),
        AlchemistPanel(controller: c),
        const SizedBox(height: 8),
        // 연금술사가 아니면 숨긴 물약이 몇 가지인지 한 줄
        if (c.alchemistOnlyCount > 0) ...[
          const SizedBox(height: 10),
          KText('연금술사는 물약 ${c.alchemistOnlyCount}가지를 더 만들 수 있어요',
              key: const Key('recipeAlchemistMore'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        ],
      ],
    );
  }

  Future<void> _showRecipe(BuildContext context, PotionId id) => showGameSheet<void>(
        context: context,
        builder: (sheet) => _RecipeDetail(
          controller: c,
          id: id,
          onFill: (put) {
            // 지금 보고 있는 가마솥이 비어 있으면 거기, 아니면 빈 가마솥 (넣어 둔 재료도 없는 칸 먼저)
            int? slot;
            final cur = _bus.current;
            if (cur < c.cauldronCount && c.alchemy.brews[cur] == null) slot = cur;
            for (var i = 0; i < c.cauldronCount; i++) {
              if (c.alchemy.brews[i] == null && (_bus.drafts[i]?.isEmpty ?? true)) {
                slot = i;
                break;
              }
            }
            if (slot == null) {
              for (var i = 0; i < c.cauldronCount; i++) {
                if (c.alchemy.brews[i] == null) {
                  slot = i;
                  break;
                }
              }
            }
            if (slot == null) return false;
            // 상세 창 · 레시피 창을 닫고 ①~⑤ 칸이 순서대로 참
            Navigator.of(sheet).pop();
            Navigator.of(context).maybePop();
            _bus.fill(slot, put);
            return true;
          },
        ),
      );
}

/// 레시피 한 칸 (A안): 그림 · 이름 · 「⏱ 10분 · ×3」 · 재료 그림 줄(모자란 것은 흐리게 + 빨간 점).
/// 바로 만들 수 있으면 초록 테 + 「만들 수 있어요」 리본, 쪽지로 배웠으면 보라 「쪽지」 리본
class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.controller, required this.id, required this.onTap, this.locked = false});

  final AppController controller;
  final PotionId id;
  final VoidCallback onTap;

  /// #563 연금술사만 — 흐리게
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final info = AlchemyRules.info(id);
    final best = c.madeBest(id);
    final noted = !c.recipeDiscovered(id);
    final ready = !locked && c.hasRecipeMats(id);
    final need = <MaterialId, int>{};
    for (final m in info.recipe) {
      need[m] = (need[m] ?? 0) + 1;
    }
    int have(MaterialId m) => m == MaterialId.herb
        ? Materials.herbGroup.fold(0, (t, h) => t + c.player.materialCount(h))
        : c.player.materialCount(m);
    final mats = need.keys.toList();
    final herb = AlchemyRules.bestHerb(id);
    const green = Color(0xFF6BD97A);
    Widget ribbon(String text, Color bg, Color fg, Key key, {required bool left}) => Positioned(
          left: left ? -1 : null,
          right: left ? null : -1,
          top: -1,
          child: Container(
            key: key,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(left ? 11 : 0),
                topRight: Radius.circular(left ? 0 : 11),
                bottomLeft: Radius.circular(left ? 0 : 8),
                bottomRight: Radius.circular(left ? 8 : 0),
              ),
            ),
            child: Text(text, style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w900)),
          ),
        );
    return GestureDetector(
      key: Key('recipeTile_${id.name}'),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.slotBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: ready
                  ? green
                  : best
                      ? AppColors.goldBright
                      : AppColors.gold.withValues(alpha: 0.35),
              width: ready || best ? 2 : 1),
          boxShadow: ready
              ? [BoxShadow(color: green.withValues(alpha: 0.3), blurRadius: 6)]
              : best
                  ? const [BoxShadow(color: Color(0x66FFD86B), blurRadius: 6)]
                  : null,
        ),
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
          Opacity(
           opacity: locked ? 0.4 : 1,
           child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
              PotionIcon(potion: id, size: 48),
              const SizedBox(height: 3),
              Text(keepAll(c.recipeName(id)),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2)),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(8)),
                child: Text('⏱ ${info.minutes}분 · ×${info.yields}',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
              ),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final m in mats.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Opacity(
                        opacity: have(m) >= need[m]! ? 1 : 0.4,
                        child: MaterialIcon(m == MaterialId.herb ? (herb ?? m) : m, size: 18),
                      ),
                      if (have(m) < need[m]!)
                        Positioned(
                          right: -1,
                          top: -1,
                          child: Container(
                            key: Key('recipeShortDot_${id.name}_${m.name}'),
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                          ),
                        ),
                    ]),
                  ),
                if (mats.length > 5)
                  const Text('…', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
              ]),
            ]),
          )),
          if (ready) ribbon('만들 수 있어요', green, const Color(0xFF0D2412), const Key('recipeReadyDot'), left: true),
          if (noted && !locked) ribbon('쪽지', const Color(0xFF9B7CF0), Colors.white, const Key('recipeNoteMark'), left: false),
          if (locked) ribbon('연금술사만', AppColors.chipBg, AppColors.textMuted, Key('recipeLocked_${id.name}'), left: true),
        ]),
      ),
    );
  }
}

/// 레시피 상세: 큰 그림 · 효과 · 재료(가진 수 / 필요) · 시간 · 개수 · 잘 맞는 약초 · 「가마솥에 넣기」
class _RecipeDetail extends StatelessWidget {
  const _RecipeDetail({required this.controller, required this.id, required this.onFill});

  final AppController controller;
  final PotionId id;

  /// 넣을 재료 → 빈 가마솥이 없으면 false
  final bool Function(List<MaterialId>) onFill;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final info = AlchemyRules.info(id);
    final made = c.recipeDiscovered(id);
    // 만들어 본 레시피만 넣는 순서대로, 쪽지로만 알면 재료 순서로 (순서는 숨김)
    final order = made
        ? info.recipe
        : ([...info.recipe]..sort((a, b) => a.index.compareTo(b.index)));
    final need = <MaterialId, int>{};
    for (final m in order) {
      need[m] = (need[m] ?? 0) + 1;
    }
    int have(MaterialId m) => m == MaterialId.herb
        ? Materials.herbGroup.fold(0, (t, h) => t + c.player.materialCount(h))
        : c.player.materialCount(m);
    final fill = c.recipeFill(id);
    final empty = [for (var i = 0; i < c.cauldronCount; i++) if (c.alchemy.brews[i] == null) i];
    final herb = AlchemyRules.bestHerb(id);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: PotionIcon(potion: id, size: 110)),
            const SizedBox(height: 6),
            Text(c.recipeName(id), textAlign: TextAlign.center, style: AppText.title(20)),
            const SizedBox(height: 4),
            KText(c.recipeDescription(id),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.text, fontSize: 13, height: 1.4)),
            const SizedBox(height: 10),
            Text(made ? '넣는 순서' : '재료', style: AppText.name(size: 14, color: AppColors.goldBright)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (i, m) in (made ? order : need.keys.toList()).indexed)
                Container(
                  key: Key('recipeNeed_$i'),
                  padding: const EdgeInsets.fromLTRB(4, 3, 8, 3),
                  decoration: BoxDecoration(
                    color: AppColors.slotBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: have(m) >= need[m]! ? AppColors.gold.withValues(alpha: 0.4) : AppColors.danger),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (made)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w800)),
                      ),
                    MaterialIcon(m == MaterialId.herb ? (herb ?? m) : m, size: 26),
                    const SizedBox(width: 3),
                    Text('${Materials.needName(m)} ${have(m)}/${need[m]}',
                        style: TextStyle(
                            color: have(m) >= need[m]! ? AppColors.text : AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
            ]),
            const SizedBox(height: 8),
            Text('${info.minutes}분 · ${info.yields}개',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            // 「약초」 칸에 잘 맞는 약초
            if (info.counts.containsKey(MaterialId.herb) && herb != null)
              Text('잘 맞는 약초: ${Materials.info(herb).name}',
                  key: Key('bestHerb_${id.name}'),
                  style: const TextStyle(color: Color(0xFF9FE3A8), fontSize: 12)),
            const SizedBox(height: 12),
            if (fill == null)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: KText('재료가 모자라요',
                    key: Key('recipeShort'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger, fontSize: 13, fontWeight: FontWeight.w700)),
              )
            else if (empty.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: KText('가마솥이 모두 끓고 있어요',
                    key: Key('recipeBusy'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
              ),
            GoldButton(
              key: const Key('recipeFill'),
              label: fill == null ? '재료 부족' : '채우기',
              height: 46,
              fontSize: 17,
              onPressed: fill == null || empty.isEmpty ? null : () => onFill(fill),
            ),
          ],
        ),
      ),
    );
  }
}

/// 물약 그림 (potion_<이름>.png, 없으면 아이콘)
class PotionIcon extends StatelessWidget {
  const PotionIcon({super.key, this.potion, this.size = 40, this.suspicious = false});

  final PotionId? potion;
  final double size;
  final bool suspicious;

  static Color colorOf(PotionId? p) => switch (p == null ? null : AlchemyRules.info(p).kind) {
        PotionKind.heal => AppColors.danger,
        PotionKind.mana => const Color(0xFF5FA8F0),
        PotionKind.care => const Color(0xFF7FD0A0),
        PotionKind.buff => const Color(0xFFF0A93B),
        // 저항 물약도 속성 색 (11-11: 그림이 오기 전 아이콘)
        PotionKind.resist => elementColor(AlchemyRules.info(p!).element),
        PotionKind.special => AppColors.goldBright,
        PotionKind.weapon => elementColor(AlchemyRules.info(p!).element),
        null => const Color(0xFF9AA6D8),
      };

  @override
  Widget build(BuildContext context) {
    final asset = suspicious || potion == null
        ? 'assets/images/potion_suspicious.webp'
        : AlchemyRules.displayAsset(potion!);
    final image = Image.asset(asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
            suspicious ? Icons.help_center_rounded : Icons.science_rounded,
            size: size * 0.8,
            color: colorOf(suspicious ? null : potion)));
    // 저항 물약 병을 속성 색으로 (3: 새 그림이 오기 전 임시로 색만 입힌다, 독은 그대로)
    final p = potion;
    if (!suspicious && p != null) {
      final info = AlchemyRules.info(p);
      if (info.kind == PotionKind.resist && info.element != Element.poison) {
        return ColorFiltered(
            colorFilter: _tint(elementColor(info.element)), child: image);
      }
    }
    return image;
  }

  /// 명암은 두고 색만 바꾼다
  static ColorFilter _tint(Color c) {
    final r = c.r * 1.35, g = c.g * 1.35, b = c.b * 1.35;
    return ColorFilter.matrix([
      0.30 * r, 0.59 * r, 0.11 * r, 0, 0,
      0.30 * g, 0.59 * g, 0.11 * g, 0, 0,
      0.30 * b, 0.59 * b, 0.11 * b, 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }
}

/// 첫 물약 안내 판: 회복 물약 고르기 → 만들기 (바로 완성)
class _FirstPotionPanel extends StatefulWidget {
  const _FirstPotionPanel({required this.controller});

  final AppController controller;

  @override
  State<_FirstPotionPanel> createState() => _FirstPotionPanelState();
}

class _FirstPotionPanelState extends State<_FirstPotionPanel> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final info = AlchemyRules.info(TutorialOps.firstPotion);
    return ValueListenableBuilder<bool>(
      valueListenable: firstPotionPicked,
      builder: (context, picked, _) => OrnatePanel(
        key: const Key('firstPotionPanel'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('첫 물약 제작', style: AppText.title(17)),
            const SizedBox(height: 8),
            GestureDetector(
              key: const Key('firstPotionPick'),
              onTap: () => firstPotionPicked.value = true,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.slotBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: picked
                          ? AppColors.goldBright
                          : AppColors.gold.withValues(alpha: 0.4),
                      width: picked ? 2 : 1),
                ),
                child: Row(children: [
                  PotionIcon(potion: info.id, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.recipeName(info.id), style: AppText.name(size: 16)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 4, children: [
                          for (final m in info.recipe) MaterialIcon(m, size: 24),
                        ]),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            GoldButton(
              key: const Key('firstPotionMake'),
              label: '제작',
              height: 44,
              onPressed: !picked || _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await c.brewFirstPotion();
                      if (!mounted || !context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) {
                        firstPotionPicked.value = false;
                        firstPotionMadeTick.value++;
                      } else {
                        showTopNotice(context, '재료가 모자라요.');
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}

/// 다 끓은 물약을 받았을 때 (품질 보여 줌)
Future<void> showBrewResult(BuildContext context, AppController c, BrewResult r) {
  final String title;
  final String line;
  if (r.suspicious != null) {
    title = '수상한 물약';
    line = '맞는 조합이 아니었나 봐요. 무슨 효과일지는 마셔 봐야 알아요.';
  } else {
    final info = AlchemyRules.info(r.potion!);
    // 품질: 등급만 보여 주고 판정은 숨긴다
    title = switch (r.quality) {
      PotionQuality.best => '최상 품질!',
      PotionQuality.good => '좋은 품질!',
      PotionQuality.normal => AlchemyRules.displayName(info.id),
    };
    line = '${AlchemyRules.displayName(info.id)} ${r.count}개를 만들었어요. 품질: ${r.quality.label}'
        '${r.quality == PotionQuality.normal ? '' : '\n효과가 더 크고 오래가요.'}'
        '${r.discovered ? '\n새 레시피를 레시피 책에 적었어요.' : ''}';
  }
  return showDialog<void>(
    context: context,
    builder: (d) => GameAlert(
      title: Row(children: [
        PotionIcon(
            potion: r.potion, suspicious: r.suspicious != null, size: 40),
        const SizedBox(width: 8),
        Expanded(
            child: Text(title,
                style: AppText.title(19, color: AppColors.goldBright))),
      ]),
      content: KText(line,
          style: const TextStyle(color: AppColors.text, height: 1.45)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('좋아요')),
      ],
    ),
  );
}

/// 재료 가공: 대장간 · 공방.
/// 3열 격자 — 지금 만들 수 있는 칸(금테) 먼저 · 모자란 칸은 흐리게 뒤로
class ProcessPanel extends StatefulWidget {
  const ProcessPanel({super.key, required this.controller, this.smithy = false, this.focus});

  final AppController controller;

  /// 강화 탭 「재료 가공에서 만들기」로 왔을 때 그 재료 칸을 금테로 (그 칸으로 스크롤)
  final MaterialId? focus;

  /// 대장간 가공(광석·나무·가죽)인지, 공방 가공(젤리·약초·코어)인지
  final bool smithy;

  @override
  State<ProcessPanel> createState() => _ProcessPanelState();
}

class _ProcessPanelState extends State<ProcessPanel> {
  final _focusKey = GlobalKey();

  /// 진행 카드 (시작하면 반짝)
  final _card = GlobalKey<BenchPulseState>();

  @override
  void initState() {
    super.initState();
    if (widget.focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _focusKey.currentContext;
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(ctx, alignment: 0.3, duration: const Duration(milliseconds: 250));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = c.player;
    final list = [
      for (final r in ProcessRules.all)
        if (r.smithy == widget.smithy) r,
    ];
    // 되는 것 먼저 (원래 순서는 그대로)
    final sorted = [
      ...list.where(c.canProcess),
      ...list.where((r) => !c.canProcess(r)),
    ];
    var focusUsed = false;
    final job = c.processJob(widget.smithy);
    final busyText = widget.smithy ? '대장간이 가공하는 중이에요' : '증류기가 돌아가는 중이에요';
    return OrnatePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.smithy ? '대장간 가공' : '공방 가공', style: AppText.title(19)),
          // 진행 카드 (이름 · 막대 · 남은 시간 / 다 되면 「꺼내기」 · 30분 넘는 것은 「바로」)
          if (job != null) ...[
            const SizedBox(height: 8),
            BenchPulse(key: _card, child: ProcessJobCard(controller: c, smithy: widget.smithy)),
          ],
          const SizedBox(height: 8),
          CraftGrid(cells: [
            for (final r in sorted)
              () {
                final focused = !focusUsed && widget.focus == r.output;
                if (focused) focusUsed = true;
                final ok = c.canProcess(r);
                return KeyedSubtree(
                  key: focused ? _focusKey : null,
                  child: CraftCell(
                    key: Key('processRow_${r.id}'),
                    icon: MaterialIcon(r.output, size: 44),
                    name: r.count > 1
                        ? '${Materials.info(r.output).name} ×${r.count}'
                        : Materials.info(r.output).name,
                    have: p.materialCount(r.output),
                    needs: [
                      for (final e in r.inputs.entries) CraftNeed(MaterialIcon(e.key, size: 18), p.materialCount(e.key), e.value),
                      if (r.anyOf.isNotEmpty)
                        CraftNeed(MaterialIcon(r.anyOf.first, size: 18),
                            r.anyOf.fold<int>(0, (t, m) => t + p.materialCount(m)), r.anyCount),
                    ],
                    gold: r.gold,
                    time: processTimeLabel(c.processMinutes(r)),
                    ready: ok,
                    focused: focused,
                    button: '가공',
                    // 시작 알림 대신 칸에서 재료가 날아가고 진행 카드가 반짝
                    onTapAt: (cell) async {
                      final from = r.inputs.keys.isNotEmpty
                          ? r.inputs.keys.first
                          : r.anyOf.isNotEmpty
                              ? r.anyOf.first
                              : r.output;
                      final done = await c.process(r);
                      if (!cell.mounted) return;
                      if (!done) {
                        showNearNotice(cell, '재료나 금화가 모자라요.');
                        return;
                      }
                      await benchStarted(cell,
                          card: _card, stage: BenchStage.artOf(context), icon: MaterialIcon(from, size: 40));
                    },
                    // 도는 동안은 흐린 버튼 — 누르면 칸 근처에 한 줄
                    onDisabledTapAt: job == null ? null : (cell) => showNearNotice(cell, busyText),
                  ),
                );
              }(),
          ]),
        ],
      ),
    );
  }
}

/// 가공 시간 「5분 · 1시간」
String processTimeLabel(int minutes) =>
    minutes >= 60 ? (minutes % 60 == 0 ? '${minutes ~/ 60}시간' : '${minutes ~/ 60}시간 ${minutes % 60}분') : '$minutes분';

/// 가공 진행 카드 — 변환대 카드와 같은 모양 + 30분 넘는 가공은 오른쪽 「바로」
class ProcessJobCard extends StatefulWidget {
  const ProcessJobCard({super.key, required this.controller, required this.smithy});

  final AppController controller;
  final bool smithy;

  @override
  State<ProcessJobCard> createState() => _ProcessJobCardState();
}

class _ProcessJobCardState extends State<ProcessJobCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // 남은 시간 · 막대가 앱을 다시 그리지 않아도 줄어들게 (다 되면 꺼내기로)
    _tick = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
    widget.controller.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final smithy = widget.smithy;
    final job = c.processJob(smithy);
    if (job == null) return const SizedBox.shrink();
    final ready = c.processReady(smithy);
    final out = Materials.byName(job.output);
    final name = out == null ? job.output : Materials.info(out).name;
    final left = job.readyAt.difference(c.now);
    return Container(
      key: Key('processCard_${smithy ? 'smithy' : 'workshop'}'),
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xE61A1636),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ready ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.6), width: 1.3),
      ),
      child: Row(children: [
        if (out != null) MaterialIcon(out, size: 32) else const SizedBox(width: 32),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(job.count > 1 ? '$name ×${job.count}' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            GlowBar(
              ratio: () {
                final total = job.readyAt.difference(job.startedAt).inSeconds;
                final done = c.now.difference(job.startedAt).inSeconds;
                return total <= 0 ? 1.0 : (done / total).clamp(0.0, 1.0);
              }(),
              colors: BarColors.exp,
              height: 6,
            ),
          ]),
        ),
        const SizedBox(width: 8),
        if (ready)
          SizedBox(
            width: 92,
            child: GoldButton(
              key: Key('collectProcess_${smithy ? 'smithy' : 'workshop'}'),
              label: '꺼내기',
              height: 40,
              onPressed: () async {
                final j = await c.collectProcess(smithy);
                if (j == null || !context.mounted) return;
                showTopNotice(context, '$name${j.count > 1 ? ' ${j.count}개' : ''}를 가방에 넣었어요.');
              },
            ),
          )
        else ...[
          Text(processTimeLabel((left.inSeconds + 59) ~/ 60),
              key: Key('processLeft_${smithy ? 'smithy' : 'workshop'}'),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
          if (c.canRushProcess(smithy)) _ProcessRushChip(controller: c, smithy: smithy),
        ],
      ]),
    );
  }
}

/// 원정처럼 작은 금색 「바로」 (#559 마석 · 광고 그림은 창에만). 둘 다 못 쓰면 흐리게(누르면 창에서 이유)
class _ProcessRushChip extends StatelessWidget {
  const _ProcessRushChip({required this.controller, required this.smithy});

  final AppController controller;
  final bool smithy;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final byAd = c.canRushProcessByAd(smithy);
    final dim = c.player.manaStones < ProcessRules.rushStones && !byAd;
    final chip = Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(gradient: kGoldGradient, borderRadius: BorderRadius.circular(12)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bolt_rounded, size: 15, color: AppColors.goldInk),
          SizedBox(width: 1),
          Text('바로', style: TextStyle(color: AppColors.goldInk, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ]),
      ),
    ]);
    return GestureDetector(
      key: Key('processRush_${smithy ? 'smithy' : 'workshop'}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => showProcessRushSheet(context, c, smithy),
      child: Container(
        constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
        padding: const EdgeInsets.only(left: 8),
        alignment: Alignment.center,
        child: dim ? Opacity(opacity: 0.4, child: chip) : chip,
      ),
    );
  }
}

/// 「서두를까?」 창 — [마석 1개로 바로 완료] [광고 보고 바로 완료] 기다릴게
Future<void> showProcessRushSheet(BuildContext context, AppController c, bool smithy) => showGameSheet<void>(
      context: context,
      builder: (d) => ListenableBuilder(
        listenable: c,
        builder: (d, _) {
          final short = c.player.manaStones < ProcessRules.rushStones;
          final byAd = c.canRushProcessByAd(smithy);
          Future<void> go({bool ad = false}) async {
            final ok = await c.rushProcess(smithy, byAd: ad);
            if (!d.mounted) return;
            if (ok) {
              Navigator.pop(d);
              // 위 알림 대신 진행 카드가 반짝 (카드가 「꺼내기」로 바뀜)
              if (context.mounted) context.findAncestorStateOfType<BenchPulseState>()?.pulse();
            } else if (ad) {
              showTopNotice(d, '광고를 끝까지 보지 못해 그대로예요.');
            }
          }

          return Padding(
            key: const Key('processRushSheet'),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(smithy ? '서두를까? 불을 더 세게 지펴 볼게!' : '서두를까? 증류기를 더 세게 돌려 볼게!',
                  textAlign: TextAlign.center, style: AppText.title(16, color: AppColors.text)),
              const SizedBox(height: 14),
              GoldButton(
                key: const Key('processRushMana'),
                label: '마석 ${ProcessRules.rushStones}개로 바로 완료',
                height: 52,
                fontSize: 17,
                leading: const GameIcon('mana_stone', size: 22),
                onPressed: short || !c.canRushProcess(smithy) ? null : () => go(),
              ),
              if (short) ...[
                const SizedBox(height: 4),
                const Text('마석이 모자라요',
                    key: Key('processRushShort'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger, fontSize: 14, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 8),
              // 광고는 하루 5번 — 다 쓰면 흐리게 + 한 줄
              if (c.adsReady) ...[
                AdButton(
                    key: const Key('processRushAd'),
                    label: '광고 보고 바로 완료',
                    onPressed: byAd ? () => go(ad: true) : null),
                if (c.processRushAdsLeft <= 0) ...[
                  const SizedBox(height: 4),
                  const Text('오늘 광고는 다 봤어요',
                      key: Key('processRushAdUsed'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                ],
              ],
              const SizedBox(height: 4),
              TextButton(
                key: const Key('processRushWait'),
                onPressed: () => Navigator.pop(d),
                child: const Text('기다릴게', style: TextStyle(fontSize: 14)),
              ),
            ]),
          );
        },
      ),
    );

/// 오른쪽 위 둥근 「레시피」 버튼
class _RecipeButton extends StatelessWidget {
  const _RecipeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('recipeOpen'),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xE61A1636),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.goldBright, width: 1.4),
            boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 8)],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/images/item_recipe_note.webp',
                width: 22,
                height: 22,
                errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_rounded, color: AppColors.goldBright, size: 20)),
            const SizedBox(width: 4),
            Text('레시피', style: AppText.group(size: 14, color: AppColors.goldBright)),
          ]),
        ),
      );
}
