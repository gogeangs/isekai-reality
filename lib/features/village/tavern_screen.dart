import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../act3/ally_screens.dart' show AllyTab;
import '../awakening/awakening_screen.dart' show IllustratedScene, SceneWho;
import '../tutorial/feature_tour.dart' show TourScreenMark;
import '../party/party_tab.dart';
import 'scene_header.dart';
import '../town/material_view.dart';

export 'market_screen.dart';

/// 마을 새 건물 「주점」: 리안 · 파티 창구(서버 전엔 준비 중) · 소문판 · 한 끼 식사
class TavernScreen extends StatefulWidget {
  const TavernScreen(
      {super.key,
      required this.controller,
      this.allyTab = false,
      this.partyTab = false,
      this.inviteCode});

  /// 초대 링크로 왔을 때 코드 칸에 미리 넣어 둠
  final String? inviteCode;

  final AppController controller;

  /// 처음부터 「동료」 탭 (3막 화면에서 동료 얼굴을 눌러 올 때)
  final bool allyTab;

  /// 처음부터 「파티」 탭
  final bool partyTab;

  @override
  State<TavernScreen> createState() => _TavernScreenState();
}

class _TavernScreenState extends State<TavernScreen> {
  AppController get c => widget.controller;

  /// 방금 들은 소문 (오늘 이미 들었으면 처음부터 보임)
  late String? _rumor = c.rumorHeardToday ? c.todayRumor : null;

  /// 탭: 0 주점 · 1 파티(서버 묶음) · 2 동료(3막이 열리면)
  late int _tab = widget.allyTab && c.act3Open ? 2 : widget.partyTab ? 1 : 0;

  /// 얇은 탭 「주점 · 동료(3막) · 파티」 (예전 열쇠 그대로)
  List<(int, String, String, bool)> get _tabs => [
        (0, 'tavernTab_0', '주점', c.todayMeal == null || !c.rumorHeardToday),
        if (c.act3Open) (2, 'tavernTab_1', '동료', c.hasNewAllies),
        (1, 'tavernTab_party', '파티', _partyDot),
      ];

  /// 파티 보상을 받을 수 있으면 빨간 점 (보스 · 지난 보스 · 함께 걷기 단계)
  bool get _partyDot {
    final v = c.party;
    if (v == null || !v.inParty) return false;
    final b = v.boss;
    if (b != null && b.defeated && !b.claimed && b.myDamage > 0) return true;
    if (v.lastBoss != null) return true;
    for (var i = 0; i < v.walkGoals.length; i++) {
      if (v.walkTotal >= v.walkGoals[i] && !v.walkClaimed.contains(i)) return true;
    }
    return false;
  }

  Future<void> _hear() async {
    if (_rumor != null) return;
    final r = await c.hearRumor();
    if (mounted) setState(() => _rumor = r);
  }

  Future<void> _eat(Meal m) async {
    final ok = await c.eatMeal(m);
    if (!mounted) return;
    if (!ok) {
      showTopNotice(context, '금화가 모자라요', icon: Icons.info_outline_rounded);
      return;
    }
    showTopNotice(context, '${josa(TavernRules.meal(m).name, '을/를')} 먹었어요 · ${TavernRules.meal(m).text}',
        icon: Icons.restaurant_rounded);
  }

  /// 식사 짧은 이름표
  static String _tag(Meal m) => switch (m) {
        Meal.stew => '기력',
        Meal.honeyBread => '채집 자리',
        Meal.skewer => '경험치',
        Meal.mushroomSoup => '채집',
        Meal.hunterStew => '체력',
        Meal.mushroomGrill => '밤 경험치',
        Meal.petalTea => '마력',
      };

  /// #589 요리 그림 (따로 그린 그림이 없어 주재료 그림)
  static MaterialId _dishArt(MealInfo m) =>
      m.anyPetal > 0 ? MaterialId.springPetal : m.recipe.keys.first;

  Future<void> _cook(Meal m) async {
    final ok = await c.cookMeal(m);
    if (!mounted) return;
    if (!ok) {
      showTopNotice(context, '재료가 모자라요', icon: Icons.info_outline_rounded);
      return;
    }
    showTopNotice(context, '리안이 ${josa(TavernRules.meal(m).name, '을/를')} 만들어 줬어요 · ${TavernRules.meal(m).text}',
        icon: Icons.restaurant_rounded);
  }

  @override
  Widget build(BuildContext context) {
    return TourScreenMark(
      name: 'tavern',
      child: Scaffold(
        key: const Key('tavernScreen'),
        backgroundColor: AppColors.deepNight,
        body: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final tabs = _tabs;
            final sel = tabs.indexWhere((t) => t.$1 == _tab);
            final eaten = c.todayMeal;
            return ListView(
              padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
              children: [
                SceneHeader(
                  key: const Key('tavernScene'),
                  background: 'assets/images/bg_tavern_counter.webp',
                  npcArt: _rumor == null ? 'assets/images/npc_lian_counter.webp' : 'assets/images/npc_lian_rumor.webp',
                  npcName: '리안 · 먼저 온 각성자',
                  npcKey: const Key('tavernHear'),
                  bubbleKey: Key(_rumor == null ? 'tavernBubble' : 'tavernRumorText'),
                  title: '주점',
                  gold: c.player.gold,
                  onBack: () => Navigator.of(context).maybePop(),
                  onNpcTap: _hear,
                  standLine: 0.7,
                  bubble: _rumor == null ? '어서 와요! 오늘 들은 소문이 있는데…' : '「$_rumor」',
                  bubbleNote: _rumor == null ? '▶ 리안을 눌러 소문 듣기' : TavernRules.rumorAgain,
                  badge: eaten == null
                      ? null
                      : Container(
                          key: const Key('tavernMealBadge'),
                          padding: const EdgeInsets.fromLTRB(4, 2, 9, 2),
                          decoration: BoxDecoration(
                            color: const Color(0xE6123A2A),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFF7FD6A4)),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (TavernRules.meal(eaten).cooked)
                              MaterialIcon(_dishArt(TavernRules.meal(eaten)), size: 22)
                            else
                              Image.asset(TavernRules.meal(eaten).asset,
                                  width: 22, height: 22, errorBuilder: (_, __, ___) => const SizedBox(width: 4)),
                            const SizedBox(width: 3),
                            Text('오늘 ${_tag(eaten)} +',
                                style: const TextStyle(
                                    color: Color(0xFF7FD6A4), fontSize: 11.5, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                ),
                ThinTabs(
                  tabs: [for (final t in tabs) (t.$2, t.$3, t.$4)],
                  selected: sel < 0 ? 0 : sel,
                  onTap: (i) => setState(() => _tab = tabs[i].$1),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  child: _tab == 2
                      ? AllyTab(controller: c)
                      : _tab == 1
                          ? PartyTab(controller: c, inviteCode: widget.inviteCode)
                          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              _meals(eaten),
                              const SizedBox(height: 14),
                              _dishes(eaten),
                              const SizedBox(height: 14),
                              _rumors(),
                            ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 이번 주 들은 소문 (오늘 것 맨 위)
  Widget _rumors() {
    final week = c.weekRumors;
    return Column(
      key: const Key('tavernRumor'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('이번 주 들은 소문', style: AppText.title(15, color: AppColors.goldBright))),
          const Text('리안에게 하루 한 번', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        ]),
        const SizedBox(height: 6),
        if (week.isEmpty)
          const KText('아직 들은 소문이 없어요. 리안을 눌러 보세요.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        for (final (i, r) in week.indexed)
          Container(
            key: Key('weekRumor_$i'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            decoration: const BoxDecoration(
              color: Color(0x14FFFFFF),
              borderRadius: BorderRadius.all(Radius.circular(6)),
              border: Border(left: BorderSide(color: Color(0xFFFFB85C), width: 3)),
            ),
            child: KText('「$r」${i == 0 && c.rumorHeardToday ? ' · 오늘' : ''}',
                style: const TextStyle(color: AppColors.text, fontSize: 12.5, height: 1.45)),
          ),
      ],
    );
  }

  /// 메뉴판 (deco_tavern_menu 위 식사 줄)
  Widget _meals(Meal? eaten) {
    return Column(
      key: const Key('tavernMeals'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('한 끼 식사', style: AppText.title(15, color: AppColors.goldBright))),
          const Text('하루 한 번 · 자정까지 걸을 때만', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        ]),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF3A2A1E),
            image: const DecorationImage(
              image: AssetImage('assets/images/deco_tavern_menu.webp'),
              fit: BoxFit.fill,
            ),
          ),
          child: Column(children: [
            for (final m in c.mealMenu) _mealRow(m, eaten),
          ]),
        ),
        const SizedBox(height: 4),
        Text(eaten == null ? '${c.mealMenu.length == 4 ? '넷' : '셋'} 중 하나를 골라요' : '내일 또 와요',
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
      ],
    );
  }

  /// #589 리안의 요리 (재료를 내면 · 금화 없음 · 하루 한 끼와 합쳐 하나)
  Widget _dishes(Meal? eaten) {
    return Column(
      key: const Key('tavernDishes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('리안의 요리', style: AppText.title(15, color: AppColors.goldBright))),
          const Text('재료를 내면 · 한 끼와 합쳐 하루 하나', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        ]),
        const SizedBox(height: 6),
        for (final d in TavernRules.dishes) _dishRow(d, eaten),
      ],
    );
  }

  Widget _dishRow(MealInfo d, Meal? eaten) {
    final mine = eaten == d.id;
    final can = c.canCook(d.id);
    final p = c.player;
    final petals = TavernRules.petals.fold(0, (a, m) => a + p.materialExact(m));
    Widget chip(MaterialId m, String name, int have, int need) {
      final short = have < need;
      return Row(mainAxisSize: MainAxisSize.min, children: [
        MaterialIcon(m, size: 18),
        const SizedBox(width: 2),
        Text(short ? '$name $have/$need' : '$name $need',
            style: TextStyle(
                color: short ? const Color(0xFFFF8A80) : const Color(0xFFF4ECDF),
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: eaten == null || mine ? 1 : 0.45,
        child: Container(
          key: Key('dishRow_${d.id.name}'),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: mine ? const Color(0x99123A2A) : const Color(0x8C1E140C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: mine ? const Color(0xFF7FD6A4) : const Color(0x33FFFFFF)),
          ),
          child: Row(children: [
            MaterialIcon(_dishArt(d), size: 50),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.name,
                    style: const TextStyle(color: Color(0xFFF4ECDF), fontSize: 14.5, fontWeight: FontWeight.w800)),
                KText(d.text, style: const TextStyle(color: Color(0xFFD2C3B3), fontSize: 12)),
                const SizedBox(height: 3),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  if (d.anyPetal > 0)
                    chip(MaterialId.springPetal, '계절 꽃잎', petals, d.anyPetal)
                  else
                    for (final e in d.recipe.entries)
                      chip(e.key, Materials.info(e.key).name, p.materialExact(e.key), e.value),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            mine
                ? Container(
                    key: Key('ate_${d.id.name}'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(color: const Color(0xFF7FD6A4), borderRadius: BorderRadius.circular(10)),
                    child: const Text('먹음',
                        style: TextStyle(color: Color(0xFF0D2A1C), fontSize: 13, fontWeight: FontWeight.w900)),
                  )
                : TextButton(
                    key: Key('cook_${d.id.name}'),
                    style: gameButtonStyle(gold: can),
                    onPressed: can ? () => _cook(d.id) : null,
                    child: const Text('요리'),
                  ),
          ]),
        ),
      ),
    );
  }

  Widget _mealRow(MealInfo m, Meal? eaten) {
    final price = c.mealPrice(m.id);
    final mine = eaten == m.id;
    final can = eaten == null && c.player.gold >= price;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: eaten == null || mine ? 1 : 0.45,
        child: Container(
          key: Key('mealRow_${m.id.name}'),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: mine ? const Color(0x99123A2A) : const Color(0x8C1E140C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: mine ? const Color(0xFF7FD6A4) : const Color(0x33FFFFFF)),
          ),
          child: Row(children: [
            Image.asset(m.asset,
                key: Key('food_${m.id.name}'),
                width: 50,
                height: 50,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.restaurant_rounded, size: 40, color: AppColors.gold)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.name,
                      style: const TextStyle(color: Color(0xFFF4ECDF), fontSize: 14.5, fontWeight: FontWeight.w800)),
                  KText(m.text, style: const TextStyle(color: Color(0xFFD2C3B3), fontSize: 12)),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0xFF3D2C50), borderRadius: BorderRadius.circular(8)),
                    child: Text(_tag(m.id),
                        style: const TextStyle(color: Color(0xFFD9C4FF), fontSize: 10.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            mine
                ? Container(
                    key: Key('ate_${m.id.name}'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(color: const Color(0xFF7FD6A4), borderRadius: BorderRadius.circular(10)),
                    child: const Text('먹음',
                        style: TextStyle(color: Color(0xFF0D2A1C), fontSize: 13, fontWeight: FontWeight.w900)),
                  )
                : TextButton(
                    key: Key('eat_${m.id.name}'),
                    style: gameButtonStyle(gold: can),
                    onPressed: can ? () => _eat(m.id) : null,
                    child: Text('금화 $price'),
                  ),
          ]),
        ),
      ),
    );
  }
}

/// 결말 뒤 처음 마을에 올 때 만남 장면 . 낯선 불빛들 → 리안이 손을 내밂.
/// 도중에 앱을 끄면 다음에 처음부터, 마지막 줄을 넘기면 본 것으로.
class MeetScreen extends StatefulWidget {
  const MeetScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<MeetScreen> createState() => _MeetScreenState();
}

class _MeetScreenState extends State<MeetScreen> {
  AppController get c => widget.controller;
  int _line = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    c.holdNoticesWhile(true);
  }

  @override
  void dispose() {
    c.holdNoticesWhile(false);
    super.dispose();
  }

  Future<void> _next() async {
    if (_line < TavernRules.meet.length - 1) {
      setState(() => _line++);
      return;
    }
    if (_done) return;
    _done = true;
    await c.markMeetSeen();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final (lian, line) = TavernRules.meet[_line];
    final lianArt = _line >= TavernRules.lianFrom;
    return PopScope(
      canPop: _done,
      child: Scaffold(
        key: const Key('meetScreen'),
        backgroundColor: AppColors.deepNight,
        body: IllustratedScene(
          key: ValueKey('meet$_line'),
          image: lianArt ? TavernRules.sceneLian : TavernRules.sceneLights,
          speaker: lian
              ? VillageRules.npc(Npc.lian).name
              : c.firstPet?.name ?? c.voicePet?.name ?? '펫',
          // 리안이 손을 내민 그림은 손이 아래쪽이라 대사창을 위에
          dialogTop: lianArt,
          // 리안 얼굴 · 펫 얼굴
          who: lian ? const SceneWho.face('assets/images/npc_lian.webp') : SceneWho.petOr(c.firstPet ?? c.voicePet),
          line: line,
          lineKey: 'meet-$_line',
          onNext: _next,
        ),
      ),
    );
  }
}
