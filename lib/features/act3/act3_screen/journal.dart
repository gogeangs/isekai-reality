part of '../act3_screen.dart';

/// 일지 (메인 · 서브 · 끝낸 것)
class _Journal extends StatelessWidget {
  const _Journal({required this.controller, required this.onGo});

  final AppController controller;
  final ValueChanged<String> onGo;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c.regionNow case final r?) return _RegionJournal(controller: c, region: r, onGo: onGo);
    final main = c.journalMain;
    final open = [
      for (final q in main)
        if (!q.done) q
    ];
    final done = [
      for (final q in main)
        if (q.done) q
    ];
    final sides = c.journalSides;
    Widget card({
      required Key key,
      required String title,
      required String text,
      required bool done,
      String? place,
      String? extra,
      String? reward,
    }) =>
        OrnatePanel(
          key: key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(done ? Icons.check_circle_rounded : Icons.flag_rounded, size: 18, color: AppColors.goldBright),
                const SizedBox(width: 6),
                Expanded(child: Text(title, style: AppText.title(16))),
                Text(c.currentRegion.name, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
              ]),
              const SizedBox(height: 4),
              KText(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              if (extra != null) Text(extra, style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
              if (reward != null)
                Text('보상 · $reward', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              if (!done && place != null) ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: Key('questGo_$title'),
                    onPressed: () => onGo(place),
                    child: const Text('그 장소로 가기'),
                  ),
                ),
              ],
            ],
          ),
        );
    const sideReward = '모집권 ${BaldrinRules.sideTickets} · 금화 ${BaldrinRules.sideGold}';
    return ListView(children: [
      Text('메인', style: AppText.group(size: 15, color: AppColors.goldBright)),
      const SizedBox(height: 6),
      for (final q in open) ...[
        card(key: Key('quest_${q.title}'), title: q.title, text: q.text, done: false, place: q.place),
        const SizedBox(height: 8),
      ],
      if (open.isEmpty)
        const KText('관문의 등불이 켜졌어요. 다음 이야기는 셀레니아 대장터에서 이어져요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      const SizedBox(height: 14),
      Text('서브', style: AppText.group(size: 15, color: AppColors.goldBright)),
      const SizedBox(height: 6),
      for (final s in sides.where((x) => !x.done)) ...[
        card(
          key: Key('side_${s.q.id.name}'),
          title: s.q.title,
          text: s.q.task,
          done: false,
          place: s.q.place,
          extra: s.ready
              ? '다 했어요 · ${s.q.garen ? '초소장의 의뢰판에서' : '${BaldrinRules.resident(s.q.giver!).name}에게'} 알려 주세요'
              : s.q.id == SideQuest.stall
                  ? null
                  : '${s.prog} / ${s.q.target}',
          reward: s.q.garen ? '가렌 스킬 ④ · $sideReward' : sideReward,
        ),
        const SizedBox(height: 8),
      ],
      if (sides.where((x) => !x.done).isEmpty)
        const KText('피난민 야영지 사람들이 부탁할 일이 있을지도 몰라요.', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      if (done.isNotEmpty || sides.any((x) => x.done) || c.act3.choice != null) ...[
        const SizedBox(height: 14),
        Text('끝낸 것', style: AppText.group(size: 15, color: AppColors.goldBright)),
        const SizedBox(height: 6),
        if (c.act3.choice case final ch?) ...[
          card(
            key: const Key('doneChoice'),
            title: BaldrinRules.choiceTitle,
            text: ch == 'marta' ? BaldrinRules.choiceMarta.title : BaldrinRules.choiceGaren.title,
            done: true,
          ),
          const SizedBox(height: 8),
        ],
        for (final q in done) ...[
          card(key: Key('quest_${q.title}'), title: q.title, text: q.text, done: true),
          const SizedBox(height: 8),
        ],
        for (final s in sides.where((x) => x.done)) ...[
          card(key: Key('side_${s.q.id.name}'), title: s.q.title, text: s.q.task, done: true),
          const SizedBox(height: 8),
        ],
      ],
    ]);
  }
}

/// 지역 2~5 일지
class _RegionJournal extends StatelessWidget {
  const _RegionJournal({required this.controller, required this.region, required this.onGo});

  final AppController controller;
  final RegionContent region;
  final ValueChanged<String> onGo;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final r = region;
    final main = c.regionJournal(r);
    final open = [
      for (final q in main)
        if (!q.done) q
    ];
    final done = [
      for (final q in main)
        if (q.done) q
    ];
    final sides = [
      for (final q in r.quests)
        if (c.questState(q) > 0) q
    ];
    final choice = c.regionChoice(r);
    Widget card(Key key, String title, String text, bool isDone, {String? place, String? extra, String? reward}) =>
        OrnatePanel(
          key: key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(isDone ? Icons.check_circle_rounded : Icons.flag_rounded, size: 18, color: AppColors.goldBright),
                const SizedBox(width: 6),
                Expanded(child: Text(title, style: AppText.title(16))),
                Text(c.currentRegion.name, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
              ]),
              const SizedBox(height: 4),
              KText(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              if (extra != null) Text(extra, style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
              if (reward != null)
                Text('보상 · $reward', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              if (!isDone && place != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: Key('questGo_$title'),
                    onPressed: () => onGo(place),
                    child: const Text('그 장소로 가기'),
                  ),
                ),
            ],
          ),
        );
    const reward = '모집권 ${RegionRules.sideTickets} · 금화 ${RegionRules.sideGold}';
    String who(RQuest q) =>
        q.ally != null ? '의뢰판에서 ${Act3Rules.story(q.ally!).name}에게' : '${r.resident(q.giver!).name}에게';
    return ListView(children: [
      Text('메인', style: AppText.group(size: 15, color: AppColors.goldBright)),
      const SizedBox(height: 6),
      for (final q in open) ...[
        card(Key('quest_${q.title}'), q.title, q.text, false, place: q.place),
        const SizedBox(height: 8),
      ],
      if (open.isEmpty)
        KText(
            r.region == Region.aurel
                ? '다섯 등불이 모두 켜졌어요.'
                : '${Act3Rules.region(r.region).name}의 등불이 켜졌어요. 다음 지역 길을 걸어요.',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      const SizedBox(height: 14),
      Text('서브', style: AppText.group(size: 15, color: AppColors.goldBright)),
      const SizedBox(height: 6),
      for (final q in sides.where((x) => c.questState(x) == 1)) ...[
        card(Key('side_${q.id}'), q.title, q.task, false,
            place: q.place,
            extra: c.questReady(q) ? '다 했어요 · ${who(q)} 알려 주세요' : questProgText(c, q),
            reward: q.ally != null ? '${Act3Rules.story(q.ally!).name} 스킬 ④ · $reward' : reward),
        const SizedBox(height: 8),
      ],
      if (sides.where((x) => c.questState(x) == 1).isEmpty)
        KText('${r.townName} 사람들이 부탁할 일이 있을지도 몰라요.',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      if (done.isNotEmpty || sides.any((x) => c.questState(x) == 2) || choice != null) ...[
        const SizedBox(height: 14),
        Text('끝낸 것', style: AppText.group(size: 15, color: AppColors.goldBright)),
        const SizedBox(height: 6),
        if (choice != null) ...[
          card(const Key('doneChoice'), r.choice.title, choice == r.choice.a.key ? r.choice.a.title : r.choice.b.title,
              true),
          const SizedBox(height: 8),
        ],
        for (final q in done) ...[
          card(Key('quest_${q.title}'), q.title, q.text, true),
          const SizedBox(height: 8),
        ],
        for (final q in sides.where((x) => c.questState(x) == 2)) ...[
          card(Key('side_${q.id}'), q.title, q.task, true),
          const SizedBox(height: 8),
        ],
      ],
    ]);
  }
}

/// 세계 지도: 지역 다섯 (지금 지역 밝게 · 앞으로 갈 곳은 안개 + 필요 레벨) · 이름 있는 장비 모음
class _WorldMap extends StatelessWidget {
  const _WorldMap({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final cur = c.act3.region;
    return ListView(children: [
      for (final (i, r) in Act3Rules.regions.indexed) ...[
        Opacity(
          opacity: c.regionReached(r.id) ? 1 : 0.5,
          child: OrnatePanel(
            key: Key('region_${r.id.name}'),
            highlight: i == cur,
            child: InkWell(
              onTap: c.canTravelTo(r.id)
                  ? () async {
                      // #554 지난 지역으로 갈 때는 한 번 묻고, 지금 지역으로 돌아갈 때는 바로
                      final back = c.canReturnFront && i == c.act3.farIndex;
                      if (!c.act3Done && !back) {
                        final ok = await showDialog<bool>(
                              context: context,
                              builder: (d) => GameAlert(
                                title: Text('${josa(r.name, '으로/로')} 갈까요?'),
                                content: const KText('지난 지역에서는 여정 기력이 차지 않아요'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만둘래요')),
                                  TextButton(
                                      key: const Key('travelYes'), onPressed: () => Navigator.pop(d, true), child: const Text('가기')),
                                ],
                              ),
                            ) ??
                            false;
                        if (!ok || !context.mounted) return;
                      }
                      if (await c.travelTo(r.id) && context.mounted) {
                        showTopNotice(context, back ? '「${r.name}」으로 돌아왔어요' : '「${r.name}」으로 왔어요');
                      }
                    }
                  : null,
              child: Row(children: [
                Icon(c.regionReached(r.id) ? Icons.local_fire_department_rounded : Icons.cloud_rounded,
                    color: c.regionLit(r.id)
                        ? AppColors.goldBright
                        : c.regionReached(r.id)
                            ? AppColors.text
                            : AppColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.regionReached(r.id) ? r.name : '안개 너머', style: AppText.title(16, color: AppColors.text)),
                      Text(
                          c.regionReached(r.id)
                              ? (c.regionLit(r.id) ? '등불을 켰어요 · ${r.blurb}' : r.blurb)
                              : 'Lv.${r.level}',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
                if (i == cur)
                  const Text('지금 여기', style: TextStyle(color: AppColors.goldBright, fontSize: 12))
                else if (c.canTravelTo(r.id))
                  Text(c.canReturnFront && i == c.act3.farIndex ? '돌아가기' : '가기',
                      key: Key('travel_${r.id.name}'),
                      style: const TextStyle(color: AppColors.goldBright, fontSize: 12)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      FrameButton(
        key: const Key('uniqueBook'),
        label: '이름 있는 장비 모음',
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => UniqueBookScreen(controller: controller))),
      ),
      const SizedBox(height: 10),
      const KText('파티 · 준비 중 — 같은 지역을 걷는 각성자는 서버가 열리면 보여요.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
    ]);
  }
}
