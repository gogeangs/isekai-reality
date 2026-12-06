part of '../act3_screen.dart';

/// 3막 싸움 하나를 한다 (끝나면 결과). 지면 야영지로
Future<Act3FightResult?> runEncounter(BuildContext context, AppController c, A3Enc e,
    {Duration tick = const Duration(milliseconds: 900)}) async {
  final r = await Navigator.of(context).push<Act3FightResult>(
      MaterialPageRoute(builder: (_) => Act3BattleScreen(controller: c, encounter: e, tickInterval: tick)));
  if (r != null &&
      !r.won &&
      context.mounted &&
      e.kind != A3Kind.floor &&
      e.kind != A3Kind.mid &&
      e.kind != A3Kind.lamp) {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => townFor(c)));
  }
  return r;
}

/// 장소 이름 (바람의 굴은 열리기 전엔 ???)
String placeName(AppController c, PlaceInfo p) {
  if (p.kind != SpotKind.hidden) return p.name;
  if (RegionRules.byPlace(p.id) case final r?) {
    return c.regionHiddenOpen(r) ? r.hidden.name : p.name;
  }
  return c.denOpen ? '바람의 굴' : p.name;
}

/// 장소를 눌렀을 때: 마을 · 요새는 그 화면으로, 필드는 싸우기 + 이야기 · 퀘스트, 숨은 장소는 ???
Future<void> showPlaceSheet(BuildContext context, AppController c, String id) async {
  final p = Act3Rules.place(id);
  if (p == null) return;
  final reg = RegionRules.byPlace(id);
  if (p.kind == SpotKind.town) {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => townFor(c)));
    return;
  }
  if (p.kind == SpotKind.dungeon && (reg == null ? c.dungeonOpen : c.regionDungeonOpen(reg))) {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FortScreen(controller: c, region: reg)));
    return;
  }
  if (!context.mounted) return;
  final go = await showGameSheet<A3Enc>(
    context: context,
      scroll: false,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        key: Key('placeSheet_$id'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _placeBody(sheet, c, p),
        ),
      ),
    ),);
  if (go == null || !context.mounted) return;
  final r = await runEncounter(context, c, go);
  if (!context.mounted || r == null || !r.won) return;
  if (go.kind == A3Kind.wall && c.choicePending) {
    await openLetterChoice(context, c);
  }
  if (!context.mounted) return;
  if (go.kind == A3Kind.event && reg != null && c.regionChoicePending(reg)) {
    await openRegionChoice(context, c, reg);
  }
}

String _energyLabel(AppController c, int cost, String what) => c.journeyEnergy < cost
    ? '여정 기력이 모자라요 · 걸으면 차요'
    : c.hp <= 0
        ? 'HP가 없어요 · 물약을 마시거나 걸으면 차요'
        : '$what · 여정 기력 $cost';

List<Widget> _placeBody(BuildContext sheet, AppController c, PlaceInfo p) {
  Widget fight(Key key, String label, A3Enc e) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: GoldButton(
          key: key,
          height: 50,
          fontSize: 18,
          label: _energyLabel(c, e.energy, label),
          onPressed: c.journeyEnergy >= e.energy && c.hp > 0 ? () => Navigator.of(sheet).pop(e) : null,
        ),
      );
  final out = <Widget>[
    Text(placeName(c, p), style: AppText.title(19)),
    const SizedBox(height: 8),
  ];
  final reg = RegionRules.byPlace(p.id);
  if (reg != null) return out..addAll(_regionPlaceBody(sheet, c, p, reg, fight));
  if (p.monster case final m?) {
    out.addAll([
      Row(children: [
        MonsterPicture(monster: m, size: 76),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Monsters.info(m).name,
                  style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
              KText(Monsters.info(m).description, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            ],
          ),
        ),
      ]),
      const SizedBox(height: 4),
      GoldButton(
        key: const Key('placeFight'),
        height: 50,
        fontSize: 18,
        label: _energyLabel(c, Act3Rules.energyField, '싸우기'),
        onPressed: c.canFieldFight(p.id)
            ? () => Navigator.of(sheet).pop(A3Enc(
                  kind: A3Kind.field,
                  place: p.id,
                  foes: [m, if (m == MonsterId.goblinRaider) m],
                  energy: Act3Rules.energyField,
                  background: p.background,
                ))
            : null,
      ),
    ]);
    // 메인 ③ 성벽길 · 한나 퀘스트 하피 둥지
    if (p.id == 'baldrin_wallroad' && c.wallPending && !c.choicePending) {
      out.add(fight(const Key('wallSearch'), '성벽길 안쪽 살피기', c.wallFight));
    }
    if (p.id == 'baldrin_wallroad' && c.choicePending) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: FrameButton(
          key: const Key('letterAgain'),
          label: '테오의 편지',
          onPressed: () {
            Navigator.of(sheet).pop();
            openLetterChoice(sheet, c);
          },
        ),
      ));
    }
    if (p.id == 'baldrin_wolfhill' && c.nestPending) {
      out.add(fight(const Key('nestFight'), '하피 둥지로', c.nestFight));
    }
    if (p.id == 'baldrin_wolfhill' && !c.hasSilverFur && !c.denOpen) {
      out.add(const Padding(
        padding: EdgeInsets.only(top: 8),
        child: KText('언덕 어딘가에 은빛 털이 반짝인다는 소문이 있어요.', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      ));
    }
  } else if (p.kind == SpotKind.hidden) {
    if (c.denOpen) {
      out.addAll([
        for (final l in BaldrinRules.denLines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: KText(l, style: const TextStyle(color: AppColors.text, fontSize: 14, height: 1.45)),
          ),
        if (c.hasWindPet)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: KText(BaldrinRules.denWolfLine,
                key: Key('denWolfLine'), style: TextStyle(color: AppColors.goldBright, fontSize: 14, height: 1.45)),
          ),
        fight(const Key('denFight'), c.denCleared ? '다시 싸우기' : '잿빛 늑대 우두머리와 싸우기', c.denFight),
      ]);
    } else {
      out.add(KText(c.hasSilverFur ? '은빛 털에서 바람 냄새가 나요. 아르카 마을 펫 쉼터의 루미에게 보여 주면 길을 알지도 몰라요.' : '아직 길을 찾지 못한 곳이에요.',
          style: const TextStyle(color: AppColors.text, fontSize: 14, height: 1.45)));
    }
  } else {
    out.add(const KText('잿빛이 기어 나오는 요새예요. 성벽길에서 테오의 흔적을 찾은 뒤에 들어갈 수 있어요.',
        style: TextStyle(color: AppColors.text, fontSize: 14, height: 1.45)));
  }
  return out;
}

/// 묶음 57: 지역 2~5 장소 (필드 · 숨은 장소 · 던전)
List<Widget> _regionPlaceBody(
    BuildContext sheet, AppController c, PlaceInfo p, RegionContent r, Widget Function(Key, String, A3Enc) fight) {
  const style = TextStyle(color: AppColors.text, fontSize: 14, height: 1.45);
  final out = <Widget>[];
  if (p.monster case final m?) {
    out.addAll([
      Row(children: [
        MonsterPicture(monster: m, size: 76),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Monsters.info(m).name,
                  style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
              KText(Monsters.info(m).description, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            ],
          ),
        ),
      ]),
      fight(const Key('placeFight'), '싸우기',
          A3Enc(kind: A3Kind.field, place: p.id, foes: [m], energy: Act3Rules.energyField, background: p.background)),
    ]);
    if (p.id == r.eventPlace && c.regionEventPending(r)) {
      out.add(fight(const Key('eventFight'), r.eventLabel, c.regionEventFight(r)));
    }
    if (p.id == r.eventPlace && c.regionChoicePending(r) && !r.choice.afterLamp) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: FrameButton(
          key: const Key('regionChoiceAgain'),
          label: r.choice.title,
          onPressed: () {
            Navigator.of(sheet).pop();
            openRegionChoice(sheet, c, r);
          },
        ),
      ));
    }
    for (final q in r.quests) {
      if (q.place == p.id && q.kind == RQKind.hunt && c.questState(q) == 1 && !c.questReady(q)) {
        out.add(Padding(
          padding: const EdgeInsets.only(top: 6),
          child: KText('「${q.title}」 ${questProgText(c, q)} · 여기서 이기면 나아가요',
              style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
        ));
      }
    }
  } else if (p.kind == SpotKind.hidden) {
    if (c.regionHiddenOpen(r)) {
      out.addAll([
        for (final l in r.hidden.lines)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: KText(l, style: style)),
        if (c.regionHasPet(r) && r.hidden.petLine != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: KText(r.hidden.petLine!,
                key: const Key('hiddenPetLine'),
                style: const TextStyle(color: AppColors.goldBright, fontSize: 14, height: 1.45)),
          ),
        fight(
            const Key('hiddenFight'),
            c.regionHiddenCleared(r) ? '다시 싸우기' : '${Monsters.info(r.hidden.boss).name}와(과) 싸우기',
            c.regionHiddenFight(r)),
      ]);
    } else {
      out.add(KText(r.hidden.locked, style: style));
    }
  } else {
    out.add(KText(r.choice.afterLamp ? '「${r.eventLabel}」을 끝낸 뒤에 들어갈 수 있어요.' : '「${r.choice.title}」을 고른 뒤에 들어갈 수 있어요.',
        style: style));
  }
  return out;
}
