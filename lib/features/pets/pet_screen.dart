import '../village/shelter_screen.dart';
import '../../theme/game_sheet.dart';
import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/models/pet_state.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../town/material_view.dart';
import 'pet_art.dart';
import 'pet_evolve.dart';
import '../battle/element_view.dart';
import '../../theme/top_notice.dart';

/// 펫 목록: 데리고 다니기, 먹이 주기, 이름 바꾸기, 자연으로 돌려보내기
class PetScreen extends StatefulWidget {
  const PetScreen({super.key, required this.controller, this.focus});

  final AppController controller;

  /// 이 펫 자세히 (그 카드로 굴리고 금테)
  final String? focus;

  @override
  State<PetScreen> createState() => _PetScreenState();
}

class _PetScreenState extends State<PetScreen> {
  AppController get controller => widget.controller;

  /// 무대에 보이는 펫 (처음엔 동행 중인 펫 · 알림에서 오면 그 펫)
  String? _sel;

  @override
  void initState() {
    super.initState();
    _sel = widget.focus;
    // 펫 화면을 열면 그날 「진화할 수 있어요」 점은 사라짐
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.seeEvoDot());
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        header: true,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final c = controller;
            // 데리고 다니는 펫이 맨 앞 (나머지는 지금 순서)
            final comp = c.pets.companion;
            final pets = [
              ...c.pets.pets.where((p) => p.uid == comp),
              ...c.pets.pets.where((p) => p.uid != comp),
            ];
            final pet = pets.where((p) => p.uid == _sel).firstOrNull ?? pets.firstOrNull;
            return ListView(
              key: const Key('petList'),
              padding: EdgeInsets.fromLTRB(14, top + 6, 14, 28),
              children: [
                OrnateTopBar(
                    title: '펫', onBack: () => Navigator.of(context).maybePop()),
                const SizedBox(height: 8),
                OrnatePanel(
                  child: KText(
                    '펫 ${pets.length} / ${PetRules.maxPets} · '
                    '기력 ${c.mpShown} / ${c.mpMax} (시간당 +${c.mpRegenPerHour.round()})'
                    '${c.bagEggs.isEmpty ? '' : ' · 가방에 알 ${c.bagEggs.length}개'}',
                    style: const TextStyle(color: AppColors.text, fontSize: 14),
                  ),
                ),
                // 알은 펫 쉼터 둥지에서도 (부화 규칙은 그대로)
                if (c.shelterOpen && c.bagEggs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  FrameButton(
                    key: const Key('petToShelter'),
                    label: '펫 쉼터에서 알 보기',
                    height: 42,
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => ShelterScreen(controller: c))),
                  ),
                ],
                const SizedBox(height: 10),
                if (pet == null)
                  const KText('Lv.11이 되면 첫 펫이 태어나요.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted))
                else ...[
                  _PetStage(controller: c, pet: pet),
                  if (pets.length > 1) ...[
                    const SizedBox(height: 10),
                    _PetChips(
                      controller: c,
                      pets: pets,
                      selected: pet.uid,
                      onPick: (uid) => setState(() => _sel = uid),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _PetCard(controller: c, pet: pet),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 펫 상태 한 마디 (동행 · 원정 중 6분 · 훈련 중 · 쉬는 중)
String petStatusLine(AppController c, Pet pet) {
  if (c.petTrainingLeft(pet.uid) != null) return '훈련 중';
  if (c.petAwayLeft(pet.uid) case final d?) {
    final m = d.inMinutes;
    return m >= 60 ? '원정 중 ${d.inHours}시간' : '원정 중 ${m + 1}분';
  }
  if (c.isAway(pet.uid)) return '원정 중';
  if (c.companionPet?.uid == pet.uid) return '동행';
  return '쉬는 중';
}

/// 무대 — 상태 화면 무대 그림 위에 펫을 크게 (큰 아이폰 무대 약 340 · 펫 약 236, SE 290 · 200)
class _PetStage extends StatelessWidget {
  const _PetStage({required this.controller, required this.pet});

  final AppController controller;
  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final small = MediaQuery.sizeOf(context).width < 400;
    final h = small ? 290.0 : 340.0;
    final art = small ? 200.0 : 236.0;
    final status = petStatusLine(c, pet);
    Widget chip(String text, {Key? key, bool gold = false}) => Container(
          key: key,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xCC0B0D26),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: gold ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.6)),
          ),
          child: Text(text,
              style: TextStyle(
                  color: gold ? AppColors.goldBright : AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
        );
    return ClipRRect(
      key: const Key('petStage'),
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: h,
        child: Stack(children: [
          Positioned.fill(
            child: Image.asset('assets/images/bg_status_stage.webp',
                key: const Key('petStageBg'),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF15183F))),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 1.2),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: h * 0.08,
            child: Center(child: PetArt.of(pet, key: Key('petStageArt_${pet.uid}'), size: art)),
          ),
          Positioned(
            left: 12,
            top: 12,
            right: 12,
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              chip(status == '동행' ? '동행 중' : status, key: const Key('petStageStatus'), gold: status == '동행'),
              if (pet.hero) chip('영웅', key: const Key('petStageHero'), gold: true),
              if (pet.evo case final e?) chip('진화 · ${evoTag(e)}', key: Key('petEvoTag_${pet.uid}'), gold: true),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// 펫 고르기 칸 (그림 56 · 이름 · 상태). 4마리 넘으면 옆으로 밀기
class _PetChips extends StatelessWidget {
  const _PetChips({required this.controller, required this.pets, required this.selected, required this.onPick});

  final AppController controller;
  final List<Pet> pets;
  final String selected;
  final ValueChanged<String> onPick;

  Widget _cell(Pet p) {
    final on = p.uid == selected;
    final status = petStatusLine(controller, p);
    return GestureDetector(
      key: Key('petChip_${p.uid}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onPick(p.uid),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
        decoration: BoxDecoration(
          color: on ? const Color(0x44F2C14E) : const Color(0x8812153A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.35), width: on ? 1.6 : 1),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PetArt.of(p, size: 56),
          const SizedBox(height: 3),
          Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: on ? AppColors.goldBright : AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
          Text(status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: status == '동행' ? const Color(0xFF7FD6A4) : AppColors.textMuted, fontSize: 11)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (pets.length <= 4) {
      return Row(key: const Key('petChips'), children: [
        for (final (i, p) in pets.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _cell(p)),
        ],
        for (var i = pets.length; i < 4; i++) ...[const SizedBox(width: 6), const Expanded(child: SizedBox())],
      ]);
    }
    return SizedBox(
      height: 112,
      child: ListView.separated(
        key: const Key('petChips'),
        scrollDirection: Axis.horizontal,
        itemCount: pets.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) => SizedBox(width: 84, child: _cell(pets[i])),
      ),
    );
  }
}

class _PetCard extends StatelessWidget {
  const _PetCard({required this.controller, required this.pet});

  final AppController controller;
  final Pet pet;

  Future<void> _rename(BuildContext context) async {
    final text = TextEditingController(text: pet.name);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => GameAlert(
        title: const Text('이름 바꾸기'),
        content: TextField(controller: text, maxLength: 8, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d), child: const Text('그만둘래요')),
          TextButton(
              onPressed: () => Navigator.pop(d, text.text),
              child: const Text('바꾸기')),
        ],
      ),
    );
    text.dispose();
    if (name == null) return;
    final ok = await controller.renamePet(pet.uid, name);
    // 마을 사람 이름은 펫 이름으로 쓸 수 없다
    if (!ok && name.trim().isNotEmpty && context.mounted) {
      showTopNotice(context, NameRules.banned(name) ? NameRules.bannedMessage : '마을 사람 이름은 쓸 수 없어요',
          icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _release(BuildContext context) async {
    final c = controller;
    Future<bool> ask(String title, String body, String yes) async =>
        await showDialog<bool>(
          context: context,
          builder: (d) => GameAlert(
            title: Text(title),
            content: KText(body),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('그만둘래요')),
              TextButton(
                  onPressed: () => Navigator.pop(d, true), child: Text(yes)),
            ],
          ),
        ) ==
        true;
    // 보낼 수 없으면 까닭만
    if (c.releaseBlock(pet.uid) case final why?) {
      showTopNotice(context, why, icon: Icons.info_outline_rounded);
      return;
    }
    final mana = PetRules.releaseMana(pet.level);
    final fav = Materials.info(pet.info.favorite).name;
    if (!await ask(
        '자연으로 돌려보내기',
        '${josa(pet.name, '을/를')} 자연으로 돌려보낼까요? '
            '마석 $mana개와 $fav ${PetRules.releaseMaterials}개를 남기고 떠나요.',
        '돌려보내기')) {
      return;
    }
    if (!context.mounted) return;
    if (!await ask(
        c.isFirstPet(pet.uid) ? '첫 친구와 헤어지기' : '정말 보낼까요?',
        c.isFirstPet(pet.uid)
            ? '${josa(pet.name, '은/는')} 정령이 남긴 첫 친구예요. 보내면 이야기에서 말하는 펫이 데리고 다니는 펫으로 바뀌어요. 정말 보낼까요?'
            : '돌려보낸 펫은 다시 돌아오지 않아요. 레벨과 친밀도도 사라져요.',
        '보내기')) {
      return;
    }
    final ok = await c.releasePet(pet.uid);
    if (!context.mounted) return;
    showTopNotice(context, ok
          ? '${josa(pet.name, '이/가')} 자연으로 돌아갔어요. 마석 +$mana, $fav +${PetRules.releaseMaterials}'
          : c.releaseBlock(pet.uid) ?? '지금은 보낼 수 없어요');
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final info = pet.info;
    final companion = c.companionPet?.uid == pet.uid;
    final train = c.petTrainingLeft(pet.uid);
    final away = c.isAway(pet.uid);
    final maxed = pet.level >= PetRules.maxLevel;
    final into = PetRules.expInto(pet.exp);
    final need = PetRules.expToNext(pet.level);
    final stage = pet.evolved ? '진화' : pet.adult ? '성체' : '아기';
    Widget row(String label, String value, {Key? key}) => Padding(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 82,
              child: Text(label,
                  style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
            Expanded(child: KText(value, style: const TextStyle(color: AppColors.text, fontSize: 12.5, height: 1.35))),
          ]),
        );
    return Column(
      key: Key('petCard_${pet.uid}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 이름 · 속성 · 연필
        Row(children: [
          ElementIcon(pet.element, size: 22),
          const SizedBox(width: 6),
          Flexible(
            child: Text(pet.name,
                key: Key('petName_${pet.uid}'),
                overflow: TextOverflow.ellipsis,
                style: AppText.title(22, color: AppColors.text)),
          ),
          IconButton(
            key: Key('petRename_${pet.uid}'),
            tooltip: '이름 바꾸기',
            visualDensity: VisualDensity.compact,
            onPressed: () => _rename(context),
            icon: const Icon(Icons.edit_rounded, size: 18, color: AppColors.goldBright),
          ),
        ]),
        Text('${pet.kindName}${petGradeTag(info.grade)} · Lv.${pet.level} · $stage',
            key: Key('petKind_${pet.uid}'),
            style: const TextStyle(color: AppColors.goldBright, fontSize: 13)),
        const SizedBox(height: 6),
        GlowBar(ratio: maxed ? 1 : (into / need).clamp(0.0, 1.0), colors: BarColors.exp, height: 7),
        const SizedBox(height: 3),
        Text(
            maxed
                ? '최고 레벨 · 친밀도 ${pet.bond}'
                : '경험치 $into / $need · 친밀도 ${pet.bond}${pet.bond >= PetRules.maxBond ? ' (단짝)' : ''}',
            key: Key('petExp_${pet.uid}'),
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        const SizedBox(height: 10),
        // 설명 상자: 원정 특기 · 던전 스킬 · 함께 걸을 때
        OrnatePanel(
          key: Key('petAbout_${pet.uid}'),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            row('원정 특기', pet.specialText),
            row('던전 스킬', '${pet.skillName} · ${pet.skillText}'),
            if (info.walk != null) row('함께 걸을 때', info.walk!),
            if (pet.hero && !pet.awake)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: KText('단짝이 되면 각성 모습을 보여 줘요.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ),
          ]),
        ),
        if (pet.canEvolve) ...[
          const SizedBox(height: 10),
          Builder(builder: (context) {
            final stone = c.player.materialExact(MaterialId.evoStone) >= PetRules.evoStones;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Opacity(
                opacity: stone ? 1 : 0.45,
                child: GoldButton(
                  key: Key('petEvolve_${pet.uid}'),
                  label: '진화하기',
                  height: 44,
                  onPressed: stone ? () => showPetEvolveSheet(context, c, pet) : null,
                ),
              ),
              if (!stone)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: KText('진화의 돌이 필요해요 · 3막 보스 · 하이랜드 수호자',
                      key: Key('petEvolveNeed'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ),
            ]);
          }),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: GoldButton(
              key: Key('petFeed_${pet.uid}'),
              label: '먹이 주기',
              height: 46,
              fontSize: 16,
              onPressed: () => _showFeed(context, c, pet),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: companion
                ? FrameButton(
                    key: Key('petStop_${pet.uid}'),
                    label: '동행 그만두기',
                    height: 46,
                    onPressed: () => c.stopCompanion(),
                  )
                : FrameButton(
                    key: Key('petCompanion_${pet.uid}'),
                    label: '데리고 다니기',
                    height: 46,
                    onPressed: train != null || away ? null : () => c.setCompanion(pet.uid),
                  ),
          ),
        ]),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            key: Key('petRelease_${pet.uid}'),
            onPressed: () => _release(context),
            child: const Text('자연으로 돌려보내기',
                style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12.5,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.textMuted)),
          ),
        ),
      ],
    );
  }
}

/// 먹이 주기: 펫 간식, 가방의 재료 (일반 +3, 귀한 +15)
Future<void> _showFeed(BuildContext context, AppController c, Pet pet) =>
    showGameSheet<void>(
      context: context,
      scroll: false,
      builder: (sheet) => ListenableBuilder(
        listenable: c,
        builder: (sheet, _) {
          final mats = c.player.materials.entries.toList()
            ..sort((a, b) => a.key.index.compareTo(b.key.index));
          final snacks = c.petSnackCount;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheet).height * 0.75),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                children: [
                  Text('${pet.name}에게 먹이 주기', style: AppText.title(19)),
                  const SizedBox(height: 4),
                  const KText(
                      '펫 간식 경험치 +40(좋은 품질일수록 더)·친밀도 +5, 귀한 재료 +15, 보통 재료 +3 (친밀도 +1)',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  const SizedBox(height: 8),
                  // 줄마다 아이콘 칸 44 고정 · 「주기」는 금빛 알약 버튼 (0개면 흐린 회색)
                  _FeedRow(
                    key: const Key('feedSnack'),
                    // 가방과 같은 그림
                    icon: Image.asset('assets/images/item_pet_snack.webp',
                        key: const Key('feedSnackArt'),
                        width: 40,
                        height: 40,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.cookie_rounded, color: AppColors.goldBright, size: 30)),
                    title: '펫 간식 × $snacks',
                    onFeed: snacks > 0 ? () => c.feedSnack(pet.uid) : null,
                  ),
                  // #591 고기 간식 · 뿔 껌 (가방에 있을 때만)
                  for (final id in const [PotionId.meatSnack, PotionId.hornGum])
                    if (c.treatCount(id) > 0)
                      _FeedRow(
                        key: Key('feedTreat_${id.name}'),
                        icon: Image.asset(AlchemyRules.info(id).asset,
                            width: 40,
                            height: 40,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.cookie_rounded, color: AppColors.goldBright, size: 30)),
                        title: '${AlchemyRules.info(id).name} × ${c.treatCount(id)}',
                        sub: id == PotionId.hornGum
                            ? (c.petTired(pet.uid) ? '지친 펫이 바로 기운을 차려요' : '지친 펫에게만 줄 수 있어요')
                            : '경험치와 친밀도가 올라요',
                        onFeed: id == PotionId.hornGum && !c.petTired(pet.uid)
                            ? null
                            : () => c.feedCraftedSnack(pet.uid, c.treatKeys(id).first),
                      ),
                  for (final e in mats)
                    _FeedRow(
                      key: Key('feed_${e.key.name}'),
                      icon: MaterialIcon(e.key, size: 34),
                      title: '${Materials.info(e.key).name} × ${e.value}',
                      sub: Materials.info(e.key).rare
                          ? '경험치 +${PetRules.expRareFood}'
                          : '경험치 +${PetRules.expCommonFood}',
                      onFeed: e.value > 0 ? () => c.feedMaterial(pet.uid, e.key) : null,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );

/// 먹이 한 줄: 아이콘 칸(44) · 이름 · 「주기」 금빛 알약 버튼
class _FeedRow extends StatelessWidget {
  const _FeedRow({super.key, required this.icon, required this.title, this.sub, this.onFeed});

  final Widget icon;
  final String title;
  final String? sub;
  final VoidCallback? onFeed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(width: 44, height: 44, child: Center(child: icon)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(color: AppColors.text, fontSize: 15)),
              if (sub != null)
                Text(sub!, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 76,
            child: GoldButton(
              key: const Key('feedGive'),
              label: '주기',
              height: 40,
              fontSize: 15,
              onPressed: onFeed,
            ),
          ),
        ]),
      );
}
