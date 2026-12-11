part of '../ally_screens.dart';

/// 동료 자세히: 능력치 · 특성 · 레벨 · 장비 6칸 · 스킬 4칸 · 이름 바꾸기 · 내보내기
class AllyDetailScreen extends StatefulWidget {
  const AllyDetailScreen({super.key, required this.controller, required this.allyId, this.order});

  final AppController controller;
  final String allyId;

  /// 동료 탭에서 보던 목록 순서 (‹ › · 밀어서 넘기기). 없으면 넘기기 없음
  final List<String>? order;

  @override
  State<AllyDetailScreen> createState() => _AllyDetailScreenState();
}

class _AllyDetailScreenState extends State<AllyDetailScreen> {
  AppController get controller => widget.controller;
  late String allyId = widget.allyId;
  late final List<String> _order = [...?widget.order];
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 지금 있는 동료만 (내보낸 동료는 빠짐)
  List<String> get _ids => [
        for (final id in _order)
          if (controller.act3.ally(id) != null) id
      ];

  /// [d] 칸 옆 동료로 (끝에서 처음으로)
  void _go(int d) {
    final ids = _ids;
    if (ids.length < 2) return;
    final i = ids.indexOf(allyId);
    final next = ids[((i < 0 ? 0 : i) + d) % ids.length];
    setState(() => allyId = next);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _rename(BuildContext context, AllyData a) async {
    final text = TextEditingController(text: a.name);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => GameAlert(
        title: const Text('이름 바꾸기'),
        content: TextField(controller: text, maxLength: 8, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('그만둘래요')),
          TextButton(onPressed: () => Navigator.pop(d, text.text), child: const Text('바꾸기')),
        ],
      ),
    );
    text.dispose();
    if (name == null) return;
    final ok = await controller.renameAlly(a.id, name);
    if (!ok && name.trim().isNotEmpty && context.mounted) {
      showTopNotice(context, NameRules.banned(name) ? NameRules.bannedMessage : '마을 사람 이름은 쓸 수 없어요',
          icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _release(BuildContext context, AllyData a) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (d) => GameAlert(
            title: Text('${a.name} 내보내기'),
            content: KText('${josa(a.name, '은/는')} 떠나요. '
                '금화 ${Act3Rules.releaseGold}을 받고, 입던 장비는 가방으로 돌아와요.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만둘래요')),
              TextButton(
                  key: const Key('releaseYes'), onPressed: () => Navigator.pop(d, true), child: const Text('내보내기')),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    final ids = _ids;
    final i = ids.indexOf(a.id);
    await controller.releaseAlly(a.id);
    if (!context.mounted) return;
    // 다음 동료로 (없으면 목록으로)
    final left = _ids;
    if (left.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => allyId = left[(i < 0 ? 0 : i) % left.length]);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _pickGear(BuildContext context, AllyData a, EquipSlot slot) async {
    final c = controller;
    final worn = [
      for (final g in a.gear)
        if (g.slot == slot) g
    ].firstOrNull;
    // 좋은 것부터 (▲ 먼저)
    final choices = [...c.allyGearChoices(slot)]
      ..sort((x, y) => (c.allyGearBetter(a, y) ? 1 : 0) - (c.allyGearBetter(a, x) ? 1 : 0));
    await showGameSheet<void>(
      context: context,
      scroll: false,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: ListView(
            key: Key('allyGearSheet_${slot.name}'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            children: [
              Text(EquipmentRules.slotLabel(slot), style: AppText.title(19)),
              const SizedBox(height: 4),
              const KText('가방에 있는 장비를 건네요. 동료가 입은 장비는 내가 입을 수 없어요.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              const SizedBox(height: 10),
              // 맨 위 「지금 입은 것」 한 줄 + 「벗겨서 가방으로」
              if (worn != null) ...[
                Container(
                  key: const Key('allyGearWorn'),
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15133A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.goldBright.withValues(alpha: 0.7)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    EquipIcon(base: worn.base, grade: worn.grade, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const Text('지금 입은 것 ',
                              style: TextStyle(color: AppColors.goldBright, fontSize: 12, fontWeight: FontWeight.w800)),
                          Flexible(child: EquipName(worn, size: 14)),
                        ]),
                        ItemStats(worn, fontSize: 11.5),
                        const SizedBox(height: 4),
                        DurabilityBar(value: worn.durability),
                      ]),
                    ),
                  ]),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('allyUnequip'),
                    onPressed: () async {
                      Navigator.pop(sheet);
                      await c.unequipAlly(a.id, slot);
                    },
                    child: const Text('벗겨서 가방으로'),
                  ),
                ),
              ],
              if (choices.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: KText('가방에 이 칸 장비가 없어요.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                ),
              for (final it in choices)
                AllyGearChoice(
                  key: Key('allyGear_${it.uid}'),
                  item: it,
                  lines: c.allyGearLines(a, it),
                  better: c.allyGearBetter(a, it),
                  fits: slot == EquipSlot.weapon && c.allyWeaponFitsBase(a, it.base),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await c.equipAlly(a.id, it.uid);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final c = controller;
    return Scaffold(
      key: const Key('allyDetail'),
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final a = c.act3.ally(allyId);
            if (a == null) return const SizedBox();
            final skills = c.allySkills(a);
            final points = c.allyPoints(a);
            final inParty = c.act3.party.contains(a.id);
            final paging = _ids.length > 1;
            Widget arrow(String key, IconData icon, int d) => SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    key: Key(key),
                    onPressed: () => _go(d),
                    icon: Icon(icon, color: AppColors.goldBright, size: 30),
                  ),
                );
            return GestureDetector(
              // 좌우로 밀어 옆 동료로
              onHorizontalDragEnd: paging
                  ? (e) {
                      final v = e.primaryVelocity ?? 0;
                      if (v.abs() < 250) return;
                      _go(v < 0 ? 1 : -1);
                    }
                  : null,
              child: ListView(
                key: const Key('allyDetailList'),
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(14, top + 6, 14, 28),
                children: [
                  SizedBox(
                    height: 52,
                    child: Row(children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(color: Color(0x990B0D26), shape: BoxShape.circle),
                        child: IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.goldBright),
                          tooltip: '뒤로',
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (paging) arrow('allyPrev', Icons.chevron_left_rounded, -1) else const SizedBox(width: 44),
                      Expanded(child: RibbonHeading(a.name, size: 21)),
                      if (paging) arrow('allyNext', Icons.chevron_right_rounded, 1) else const SizedBox(width: 44),
                      const SizedBox(width: 44),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  OrnatePanel(
                    ornament: true,
                    child: Column(children: [
                      Row(children: [
                        a.isStory && c.allyLook(a).art != null
                            ? Image.asset(c.allyLook(a).art!,
                                width: 96,
                                height: 120,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => AllyFace(look: c.allyLook(a), size: 80))
                            : AllyFace(look: c.allyLook(a), size: 80),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.name, style: AppText.title(20)),
                              AllyStars(star: c.allyStar(a), size: 15),
                              Text(c.allyJobName(a), style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                              if (c.allyElement(a) case final e?)
                                Text('${e.label} 속성 마법',
                                    style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
                              const SizedBox(height: 4),
                              Text('Lv.${a.level} · 경험치 ${a.exp} / ${c.allyExpToNext(a)}',
                                  key: const Key('allyLevel'),
                                  style: const TextStyle(color: AppColors.text, fontSize: 13)),
                              const SizedBox(height: 3),
                              GlowBar(ratio: a.exp / c.allyExpToNext(a), colors: BarColors.exp, height: 6),
                            ],
                          ),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      _Stats(ally: a),
                      const SizedBox(height: 6),
                      _Traits(ally: a),
                      const SizedBox(height: 4),
                      const KText('동료 레벨은 함께 싸우면 오르고, 내 레벨을 넘지 않아요.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  GoldButton(
                    key: const Key('allyPartyToggle'),
                    label: inParty ? '데려가는 동료에서 빼기' : '데려가기',
                    height: 44,
                    onPressed: () async {
                      if (c.allyTrainingLeft(a.id) case final left?) {
                        showTopNotice(context, '훈련장에서 훈련 중이에요 · ${trainLeftLabel(left)} 남음',
                            icon: Icons.info_outline_rounded);
                        return;
                      }
                      final p = [...c.act3.party];
                      if (inParty) {
                        p.remove(a.id);
                      } else if (p.length >= 2) {
                        showTopNotice(context, '두 명까지 데려갈 수 있어요 · 한 명을 먼저 빼 주세요', icon: Icons.info_outline_rounded);
                        return;
                      } else {
                        p.add(a.id);
                      }
                      await c.setParty(p);
                    },
                  ),
                  const SizedBox(height: 10),
                  OrnatePanel(
                    key: const Key('allyGear'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('장비', style: AppText.group(size: 15)),
                        const SizedBox(height: 8),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          // 내구도 줄이 들어가도 넘치지 않게
                          childAspectRatio: 0.8,
                          children: [
                            for (final s in EquipSlot.values)
                              _GearSlot(
                                slot: s,
                                item: [
                                  for (final g in a.gear)
                                    if (g.slot == s) g
                                ].firstOrNull,
                                fits: s == EquipSlot.weapon && c.allyWeaponFits(a),
                                onTap: () => _pickGear(context, a, s),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  OrnatePanel(
                    key: const Key('allySkills'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(child: Text('스킬', style: AppText.group(size: 15))),
                          Text('동료 포인트 $points',
                              key: const Key('allyPoints'),
                              style: const TextStyle(color: AppColors.goldBright, fontSize: 13)),
                        ]),
                        const SizedBox(height: 2),
                        const KText(
                            '동료 레벨 ${Act3Rules.levelsPerPoint}마다 동료 포인트 1. 1번 → 2·3번 → 4번 순서로 열어요. 싸움 버튼에는 하나를 끼워요.',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                        for (final (i, s) in skills.indexed)
                          _SkillRow(
                            index: i,
                            info: s,
                            open: a.skills.contains(i),
                            equipped: a.slot == i,
                            quest: a.isStory &&
                                Act3Rules.lockedByQuest(StoryAlly.values.byName(a.story!), i) &&
                                !c.allyQuestDone(StoryAlly.values.byName(a.story!)),
                            canUnlock: c.canUnlockSkill(a, i),
                            cost: Act3Rules.skillCost(i),
                            onUnlock: () => c.unlockAllySkill(a.id, i),
                            onEquip: () => c.setAllySkill(a.id, i),
                          ),
                      ],
                    ),
                  ),
                  if (!a.isStory) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: TextButton(
                          key: const Key('allyRename'),
                          style: gameButtonStyle(gold: false),
                          onPressed: () => _rename(context, a),
                          child: const Text('이름 바꾸기'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextButton(
                          key: const Key('allyRelease'),
                          style: gameButtonStyle(gold: false),
                          onPressed: () => _release(context, a),
                          child: const Text('내보내기'),
                        ),
                      ),
                    ]),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GearSlot extends StatelessWidget {
  const _GearSlot({required this.slot, required this.item, required this.onTap, this.fits = false});

  final EquipSlot slot;
  final EquipItem? item;
  final VoidCallback onTap;

  /// 직업에 잘 맞는 무기
  final bool fits;

  @override
  Widget build(BuildContext context) => InkWell(
        key: Key('allySlot_${slot.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              item == null
                  ? const Icon(Icons.add_rounded, color: AppColors.textMuted, size: 30)
                  : EquipIcon(base: item!.base, grade: item!.grade, size: 44),
              const SizedBox(height: 4),
              Text(item == null ? EquipmentRules.slotLabel(slot) : EquipmentRules.info(item!.base).name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 11)),
              if (fits)
                const Text('잘 맞아요',
                    key: Key('weaponFits'), style: TextStyle(color: AppColors.goldBright, fontSize: 10.5)),
              // 내 장비와 같은 내구도 (낮으면 빨강)
              if (item case final it?) ...[
                const SizedBox(height: 3),
                AllyDurability(key: Key('allyDur_${slot.name}'), value: it.durability),
              ],
            ],
          ),
        ),
      );
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({
    required this.index,
    required this.info,
    required this.open,
    required this.equipped,
    required this.quest,
    required this.canUnlock,
    required this.cost,
    required this.onUnlock,
    required this.onEquip,
  });

  final int index;
  final AllySkillInfo info;
  final bool open, equipped, quest, canUnlock;
  final int cost;
  final VoidCallback onUnlock, onEquip;

  @override
  Widget build(BuildContext context) => Padding(
        key: Key('allySkill_$index'),
        padding: const EdgeInsets.only(top: 8),
        child: Opacity(
          opacity: open ? 1 : 0.6,
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: equipped ? AppColors.goldBright : const Color(0x33E8C77A),
              ),
              child: Text('${index + 1}',
                  style:
                      TextStyle(color: equipped ? AppColors.deepNight : AppColors.text, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(info.name,
                      style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w800)),
                  KText(quest && !open ? '가렌의 부탁을 끝내면 열려요.' : info.text,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (!open)
              TextButton(
                key: Key('unlockSkill_$index'),
                style: gameButtonStyle(gold: canUnlock),
                onPressed: canUnlock ? onUnlock : null,
                child: Text(quest ? '잠김' : '열기 · $cost'),
              )
            else if (equipped)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text('끼움', style: TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
              )
            else
              TextButton(
                key: Key('equipSkill_$index'),
                style: gameButtonStyle(gold: false),
                onPressed: onEquip,
                child: const Text('끼우기'),
              ),
          ]),
        ),
      );
}
