part of '../bag_tab.dart';

String bagEntryName(BagEntry e, [AppController? c]) => switch (e) {
      MaterialEntry(:final id) => Materials.info(id).name,
      ItemEntry(:final item) =>
        c == null ? TownRules.info(item).name : c.itemName(item),
      EquipEntry(:final item) => item.name,
      EggEntry(:final egg) => c != null && c.farewellDone ? egg.grade.label : '신비한 알',
      PotionEntry(:final key) => c == null ? key : c.potionName(key),
      PouchEntry() => '걸음 주머니',
      KeepsakeEntry() => '흑등의 장부',
    };

/// 칸을 누르면: 설명, 쓰기·입기, 버리기
Future<void> showBagEntry(BuildContext context, AppController c, BagEntry e) =>
    showGameSheet<void>(
      context: context,
      builder: (sheet) => e is EggEntry
          ? EggSheet(controller: c, egg: e.egg)
          : _EntrySheet(controller: c, entry: e),
    );

class _EntrySheet extends StatelessWidget {
  const _EntrySheet({required this.controller, required this.entry});

  final AppController controller;
  final BagEntry entry;

  Future<void> _discard(BuildContext context, int n) async {
    final name = bagEntryName(entry, controller);
    final what = entry is EquipEntry ? name : '$name $n개';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        title: const Text('버리기'),
        content: KText('${josa(what, '을/를')} 버릴까요? 버리면 되찾을 수 없어요.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('그만둘래요')),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('버리기')),
        ],
      ),
    );
    if (ok != true) return;
    final c = controller;
    switch (entry) {
      case MaterialEntry(:final id):
        await c.discardMaterial(id, n);
      case ItemEntry(:final item):
        await c.discardItem(item, n);
      case EquipEntry(:final item):
        await c.discardEquip(item.uid);
      case EggEntry():
        break;
      case PotionEntry(:final key):
        await c.discardPotion(key, n);
      case PouchEntry() || KeepsakeEntry():
        break;
    }
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final e = entry;
    final count = switch (e) {
      MaterialEntry(:final count) ||
      ItemEntry(:final count) ||
      PotionEntry(:final count) ||
      PouchEntry(:final count) =>
        count,
      EquipEntry() || EggEntry() || KeepsakeEntry() => 1,
    };
    final (String desc, String sell) = switch (e) {
      MaterialEntry(:final id) => (
          Materials.info(id).description,
          !BagRules.sellable(id)
              ? '사고팔 수 없어요'
              : JobRules.isRareBookItem(id)
                  ? '잡화상에서 금화 ${BagRules.materialPrice(id)} · 거래소 기준 ${MarketRules.rareBookBase(id)}'
                  : '잡화상에서 1개 금화 ${BagRules.materialPrice(id)}'
        ),
      EggEntry() => ('', ''),
      PotionEntry(:final key) => (c.potionDescription(key), '잡화상에서는 팔지 않아요'),
      KeepsakeEntry() => ('카스파르의 흑등 연맹이 남긴 장부. 촛불 아래에서 다시 읽어 볼 수 있어요.', '이야기 물건이라 팔 수 없어요'),
      PouchEntry() => (
          '걷다가 길에서 주운 것들이 든 주머니. 열어 보기 전엔 무엇이 들었는지 몰라요.',
          '${GatherRules.pouchSteps}보마다 하나, 하루 ${GatherRules.pouchesPerDay}개까지'
        ),
      ItemEntry(:final item) => (
          c.itemDescription(item),
          '잡화상에서 1개 금화 ${BagRules.itemPrice(item)}'
        ),
      EquipEntry(:final item) => (
          EquipmentRules.itemStatLabel(item),
          '잡화상에서 금화 ${BagRules.equipPrice(item)}'
        ),
    };
    Widget? action;
    switch (e) {
      case ItemEntry(:final item):
        final check = c.canUse(item);
        action = GoldButton(
          label: check == UseCheck.ok
              ? useLabel(item, petSnack: c.farewellDone)
              : useReason(check),
          height: 44,
          onPressed: check == UseCheck.ok
              ? () async {
                  await c.useItem(item);
                  if (context.mounted) Navigator.of(context).pop();
                }
              : null,
        );
      case EquipEntry(:final item):
        action = GoldButton(
          label: '입기',
          height: 44,
          onPressed: () async {
            await c.equip(item.uid);
            if (context.mounted) Navigator.of(context).pop();
          },
        );
      case MaterialEntry(:final id) when JobRules.skillOfRareItem(id) != null:
        // 희귀 스킬북 — 읽기 (배움 · 단계 +1) · 잡화상 팔기 · 거래소 올리기
        final skill = JobRules.skillOfRareItem(id)!;
        final lv = c.hasBook(skill) ? c.skillLevel(skill) : 0;
        final top = lv >= JobRules.maxSkillLevel;
        action = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GoldButton(
            key: const Key('rareRead'),
            label: lv == 0
                ? '읽기 · 배우기'
                : top
                    ? '읽기 · 최고 단계예요'
                    : '읽기 · $lv단계 → ${lv + 1}단계',
            height: 44,
            onPressed: c.canReadRareBook(skill)
                ? () async {
                    final ok = await c.readRareBook(skill);
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    if (ok) {
                      final name = JobRules.skill(skill).name;
                      showTopNotice(
                          context,
                          lv == 0
                              ? '「$name」${josa(name, '을/를').substring(name.length)} 배웠어요'
                              : '「$name」 ${lv + 1}단계가 되었어요');
                    }
                  }
                : null,
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _DiscardButton(
                key: const Key('rareSell'),
                label: '잡화상에 팔기',
                icon: Icons.storefront_rounded,
                onPressed: () {
                  final nav = Navigator.of(context)..pop();
                  nav.push(MaterialPageRoute<void>(
                      builder: (_) => ShopScreen(controller: c, sellGroup: SellGroup.material)));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DiscardButton(
                key: const Key('rareMarket'),
                label: '거래소에 올리기',
                icon: Icons.gavel_rounded,
                onPressed: () {
                  final nav = Navigator.of(context)..pop();
                  nav.push(MaterialPageRoute<void>(builder: (_) => MarketScreen(controller: c, tab: 1)));
                },
              ),
            ),
          ]),
        ]);
      case MaterialEntry() || EggEntry():
        action = null;
      case KeepsakeEntry():
        action = GoldButton(
          key: const Key('ledgerRead'),
          label: '읽어 보기',
          height: 44,
          onPressed: () async {
            final nav = Navigator.of(context)..pop();
            await c.readLedger();
            await nav.push(MaterialPageRoute<void>(
                fullscreenDialog: true,
                builder: (_) => IllustratedLines(
                    controller: c, image: ChronicleRules.sceneLedger, place: '흑등의 장부', lines: ChronicleRules.ledgerLines)));
          },
        );
      case PouchEntry():
        // 걸음 주머니는 우편에서 열어요 (#567, 가방에는 더 들어오지 않음)
        action = null;
      case PotionEntry(:final key) when c.farewellDone && AlchemyRules.isPetFoodKey(key):
        // #565 가마솥 펫 간식 → 펫을 골라 준다
        action = GoldButton(
          key: const Key('giveSnackToPet'),
          label: '펫에게 주기',
          height: 44,
          onPressed: () async {
            final uid = await _pickPet(context, c);
            if (uid == null || !context.mounted) return;
            final name = c.pets.byUid(uid)?.name ?? '펫';
            final gum = AlchemyRules.parseKey(key)?.id == PotionId.hornGum;
            if (gum && !c.petTired(uid)) {
              showTopNotice(context, '뿔 껌은 지친 펫에게만 줄 수 있어요');
              return;
            }
            final ok = await c.feedCraftedSnack(uid, key);
            if (!context.mounted) return;
            if (!ok) {
              showTopNotice(context, '지금은 줄 수 없어요');
            } else {
              Navigator.of(context).pop();
              showTopNotice(
                  context,
                  gum
                      ? '${josa(name, '이/가')} 뿔 껌을 씹더니 기운을 차렸어요!'
                      : '${josa(name, '이/가')} ${c.potionName(key).split(' (').first}을 맛있게 먹었어요!');
            }
          },
        );
      case PotionEntry(:final key):
        action = GoldButton(
          label: '마시기',
          height: 44,
          onPressed: () async {
            final name = c.potionName(key);
            final why = await c.drinkPotion(key);
            if (!context.mounted) return;
            if (why != null) {
              showTopNotice(context, why);
            } else {
              Navigator.of(context).pop();
              showTopNotice(context, c.drinkNote ?? '${josa(name, '을/를')} 마셨어요.');
            }
          },
        );
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              SizedBox(
                  width: 64,
                  height: 64,
                  child: BagSlot(entry: e, controller: c)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    switch (e) {
                      EquipEntry(:final item) => EquipName(item),
                      _ => Text(bagEntryName(e, c),
                          style: AppText.title(19, color: AppColors.text)),
                    },
                    if (e is! EquipEntry)
                      Text('$count개',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 14)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 12),
            if (e is EquipEntry) ...[
              // A4: 스탯은 메달 + 숫자, 지금 입은 것과 비교
              ItemStats(e.item,
                  compare: c.armory.wornIn(e.item.slot), fontSize: 14),
              // 지금 입은 것과 비교 줄 (대장간과 같은 계산)
              const SizedBox(height: 6),
              EquipCompareBox(item: e.item, worn: c.armory.wornIn(e.item.slot)),
            ]
            else if (desc.isNotEmpty)
              KText(desc,
                  style: const TextStyle(color: AppColors.text, fontSize: 14)),
            const SizedBox(height: 6),
            KText(sell,
                style:
                    const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 14),
            if (action != null) ...[action, const SizedBox(height: 8)],
            // 버튼인 줄 알게 금테 테두리 버튼 + 휴지통, 「모두 버리기」만 붉은 테두리
            // 이야기 물건(흑등의 장부)은 버리지 않음
            if (!(e is MaterialEntry && !BagRules.discardable(e.id)) && e is! KeepsakeEntry)
            Row(children: [
              if (count > 1) ...[
                Expanded(
                  child: _DiscardButton(
                    key: const Key('discardOne'),
                    label: '1개 버리기',
                    onPressed: () => _discard(context, 1),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: _DiscardButton(
                  key: const Key('discardAll'),
                  label: count > 1 ? '모두 버리기' : '버리기',
                  danger: true,
                  onPressed: () => _discard(context, count),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// 알 칸을 누르면: 정령이 떠나기 전에는 설명만, 떠난 뒤에는 품기·바로 부화·깨우기
class EggSheet extends StatelessWidget {
  const EggSheet({super.key, required this.controller, required this.egg});

  final AppController controller;
  final PetEgg egg;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        // 최신 상태의 알 (품기·부화 뒤)
        PetEgg? cur;
        for (final e in c.pets.eggs) {
          if (e.id == egg.id) cur = e;
        }
        final e = cur;
        final children = <Widget>[];
        if (e == null) {
          children.add(const KText('알이 깨어났어요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.text)));
        } else if (!c.farewellDone) {
          children.add(const KText(
              '따뜻한 기운이 느껴지는 알이에요. 정령이 무언가 알고 있는 것 같아요.',
              style: TextStyle(color: AppColors.text, fontSize: 14)));
        } else if (e.incubatedAt == null) {
          // 알은 가방에서 품지 않고 펫 쉼터 알 부화장에서
          children.addAll([
            KText(
                '펫 쉼터 알 부화장에서 품을 수 있어요. '
                '품으면 ${PetRules.hatchTime.inHours}시간 뒤 깨어나요.',
                key: const Key('eggSheetHatchery'),
                style: const TextStyle(color: AppColors.text, fontSize: 14)),
            const SizedBox(height: 12),
            GoldButton(
              key: const Key('eggSheetGo'),
              label: '알 부화장으로',
              height: 46,
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShelterScreen(controller: c)));
              },
            ),
          ]);
        } else if (c.eggReady(e)) {
          children.addAll([
            const KText('알이 깨어나려 해요!',
                style: TextStyle(color: AppColors.text, fontSize: 14)),
            const SizedBox(height: 12),
            GoldButton(
              label: '깨우기',
              height: 46,
              onPressed: () async {
                Navigator.of(context).pop();
                await showHatchSheet(context, c, e);
              },
            ),
          ]);
        } else {
          final left = e.incubatedAt!
              .add(PetRules.hatchTime)
              .difference(c.now);
          final mana = c.hatchManaCost(e);
          final adLeft = c.eggAdLeft(e);
          children.addAll([
            KText(
                '깨어나기까지 ${left.inHours}시간 ${left.inMinutes % 60}분 남았어요.',
                style: const TextStyle(color: AppColors.text, fontSize: 14)),
            const SizedBox(height: 12),
            // #607 금화로 바로 깨우기는 없음 · 마석 단추가 한 줄
            FrameButton(
              key: const Key('hatchMana'),
              label: '마석 $mana로 바로',
              gameIcon: 'mana_stone',
              height: 44,
              onPressed: c.player.manaStones >= mana ? () => c.hatchNow(e.id) : null,
            ),
            // #607 광고 한 번에 1시간 · 알마다 3번
            if (c.adsReady) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: adLeft > 0
                      ? AdButton(
                          key: const Key('adCutEgg'),
                          label: '광고 보고 1시간 줄이기',
                          onPressed: () async {
                            final ok = await c.adCutEgg(e.id);
                            if (!ok && context.mounted) {
                              showTopNotice(context, '광고를 불러오지 못했어요.');
                            }
                          },
                        )
                      : const GoldButton(
                          key: Key('adCutEggDone'), label: '광고를 다 봤어요', onPressed: null, height: 46),
                ),
                if (adLeft > 0) ...[
                  const SizedBox(width: 8),
                  Text('$adLeft번 남음',
                      key: const Key('adCutEggLeft'),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ]),
            ],
          ]);
        }
        // 펫이 가득이면 깨울 수 없음 (그대로 두거나 팔 수 있음)
        if (e != null && c.farewellDone && c.petsFull) {
          children.addAll([
            const SizedBox(height: 10),
            const KText(PetsOps.petsFullLine,
                key: Key('eggSheetPetsFull'),
                style: TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]);
        }
        // 잡화상에서 팔기 (정령이 떠난 뒤 · 품지 않은 알만)
        if (e != null) {
          const muted = TextStyle(color: AppColors.textMuted, fontSize: 12);
          children.add(const SizedBox(height: 14));
          if (!c.farewellDone) {
            children.add(const KText('아직 팔 수 없어요', key: Key('eggSellNot'), style: muted));
          } else if (e.incubatedAt != null) {
            children.add(const KText('품는 중이라 팔 수 없어요', key: Key('eggSellHatching'), style: muted));
          } else {
            children.addAll([
              KText('잡화상에서 금화 ${comma(e.grade.price)}', key: const Key('eggSellPrice'), style: muted),
              const SizedBox(height: 8),
              FrameButton(
                key: const Key('eggSellGo'),
                label: '잡화상에서 팔기',
                gameIcon: 'gold',
                height: 44,
                onPressed: () {
                  final nav = Navigator.of(context)..pop();
                  nav.push(MaterialPageRoute<void>(
                      builder: (_) => ShopScreen(controller: c, sellGroup: SellGroup.egg)));
                },
              ),
            ]);
          }
        }
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                    child: EggArt(
                        size: 96,
                        grade: c.farewellDone ? egg.grade : EggGrade.common,
                        glowing: e != null && c.eggReady(e))),
                const SizedBox(height: 6),
                Text(c.farewellDone ? egg.grade.label : '신비한 알',
                    textAlign: TextAlign.center,
                    style: AppText.title(19, color: AppColors.goldBright)),
                const SizedBox(height: 10),
                ...children,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// #565 펫 간식을 줄 펫 고르기 (펫 그림 · 이름 · 레벨)
Future<String?> _pickPet(BuildContext context, AppController c) =>
    showGameSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            key: const Key('snackPetPicker'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('누구에게 줄까요?', style: AppText.title(19)),
              const SizedBox(height: 10),
              if (c.pets.pets.isEmpty)
                const KText('함께하는 펫이 없어요.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 14))
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(sheet).height * 0.55),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in c.pets.pets)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            key: Key('snackPet_${p.uid}'),
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(sheet).pop(p.uid),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                              decoration: BoxDecoration(
                                color: const Color(0x8812153A),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: AppColors.gold.withValues(alpha: 0.35)),
                              ),
                              child: Row(children: [
                                PetArt.of(p, size: 48),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          color: AppColors.text,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800)),
                                ),
                                Text('Lv.${p.level}',
                                    style: const TextStyle(
                                        color: AppColors.goldBright,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700)),
                              ]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
