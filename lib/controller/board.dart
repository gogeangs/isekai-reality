part of '../app_controller.dart';

/// 의뢰 게시판 ([AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension BoardOps on AppController {

  /// 지금 시각의 게시판 (날짜가 바뀌었거나 기다리던 의뢰가 올라왔으면 반영)
  BoardState get board =>
      BoardRules.refresh(_board, _clock(),
          npcs: _openNpcNames,
          regions: _boardRegions,
          extra: boardExtraSlots,
          escort: act3Open && _act3.allies.isNotEmpty,
          deliver: _deliverPool);

  /// #588 납품 의뢰 재료 후보 (내 레벨 단계 · 열린 채집 자리 · 그 막 광석)
  ({List<MaterialId> common, List<MaterialId> rare}) get _deliverPool {
    final lv = player.level.level;
    return DeliverRules.pool(
      level: lv,
      openKinds: {
        if (lv >= 5)
          for (final k in HarvestKind.values)
            if (_legacyGates || _harvestAll || lv >= HarvestRules.openLevel(k)) k,
      },
      oreAct: oreAct,
    );
  }

  /// #588 납품 의뢰: 가방에 가진 수
  int deliverHave(ErrandTemplate t) => switch (DeliverRules.materialOf(t.id)) {
        final m? => player.materialExact(m),
        null => 0,
      };

  /// #588 납품 의뢰 금화 (기본 보상 + 건넨 재료 값의 1.5배) — 화면 보상 띠에 씀
  int deliverGold(ErrandTemplate t, int level) => switch (DeliverRules.materialOf(t.id)) {
        final m? => QuestRules.goldAt(t.gold, level) + DeliverRules.bonusGold(m, t.target),
        null => QuestRules.goldAt(t.gold, level),
      };

  // ───────────── #575 호위 의뢰 (조합 의뢰 한 종류 · 동료를 보냄)

  /// 호위에 나가 있는 동료 → 돌아오는 시각 (받기 전까지)
  Map<String, DateTime> get escortAllies => {
        for (final s in _board.slots)
          if (s.accepted && s.templateId == BoardRules.escortErrand.id && s.until != null)
            for (final a in s.allies) a: s.until!,
      };

  /// 호위로 보낼 수 있는 동료 (마차 · 훈련 · 다른 호위에 나가 있지 않은)
  List<AllyData> get escortChoices => [
        for (final a in _act3.allies)
          if (!cartAllies.contains(a.id) && !allyInTraining(a.id)) a,
      ];

  /// 호위 의뢰를 수락 — 동료 1~2명을 보냄 (60분)
  Future<bool> acceptEscort(int slot, List<String> allies) => _serial(() async {
        final b = board;
        if (slot < 0 || slot >= b.slots.length) return false;
        final s = b.slots[slot];
        if (s.templateId != BoardRules.escortErrand.id || s.accepted) return false;
        final free = {for (final a in escortChoices) a.id};
        if (allies.isEmpty || allies.length > BoardRules.escortAlliesMax || !allies.every(free.contains)) return false;
        // 자정이 지나면 게시판이 새로 바뀌므로 자정 전에 돌아올 수 있을 때만
        if (!escortFitsToday) return false;
        final slots = [...b.slots];
        slots[slot] = ErrandSlot(
          templateId: s.templateId,
          accepted: true,
          level: player.level.level,
          allies: allies,
          until: _clock().add(BoardRules.escortTime),
        );
        await _saveBoard(b.copyWith(slots: slots));
        final names = [for (final id in allies) _act3.ally(id)?.name ?? ''].where((n) => n.isNotEmpty).toList();
        unawaited(notifier?.schedule(NotifyId.escort, _clock().add(BoardRules.escortTime), '호위 의뢰',
            '${josa(names.join(' · '), '이/가')} 상인 수레를 지켜 이웃 마을에 닿았어요 · 게시판에서 받아요'));
        await _npcUse(Npc.hart);
        return true;
      });

  /// 지금 보내면 자정 전에 돌아오는지
  bool get escortFitsToday {
    final now = _clock();
    return DailyRecord.dayKeyOf(now.add(BoardRules.escortTime)) == DailyRecord.dayKeyOf(now);
  }

  /// 호위에서 돌아오기까지 남은 시간 (수락 전 · 다 끝났으면 null)
  Duration? escortLeft(int slot) {
    final s = board.slots[slot];
    final u = s.until;
    if (!s.accepted || u == null) return null;
    final left = u.difference(_clock());
    return left.isNegative ? null : left;
  }

  /// 방금 받은 호위 의뢰 결과 줄 (화면에서 한 번 보여 줌)
  List<String> get lastEscortLines => _lastEscortLines;

  /// 호위 의뢰 보상 — 금화(레벨 배수 · 동료 둘이면 ×1.3) · 단계 재료 1~2 · 50% 장비 · 동료 경험치 (#578).
  /// #580 25% 돌아오는 길 「습격!」: 게시판에 남겨 두고 주인공 + 호위 동료가 직접 싸움 (이기면 금화 더 · 동료 경험치 +10%).
  /// 돌려주는 값: 결과 줄 · 습격이면 이기면 받는 금화 (0 = 없음)
  Future<(List<String>, int)> _escortReward(ErrandSlot s) async {
    final lines = <String>[];
    final ri = _act3.farIndex;
    final n = s.allies.length;
    final gold = errandGold(Act3Rules.cartEscortGold(ri, n));
    final mats = LootRules.questTier(player.level.level, _random);
    final ambush = _random.nextDouble() < Act3Rules.cartAmbushChance;
    await _grant(gold, 0, mats, title: '호위 의뢰');
    lines.add('금화 $gold · ${[for (final e in mats.entries) '${Materials.info(e.key).name} ${e.value}'].join(' · ')}');
    if (_random.nextDouble() < Act3Rules.cartEscortGear) {
      final g = await _a3Normal(RegionRules.of(Act3Rules.regions[ri].id));
      lines.add('${josa(g.name, '을/를')} 얻었어요');
    }
    lines.addAll(_cartAllyExp(s.allies, Act3Rules.cartEscortExp));
    await _saveAct3();
    return (lines, ambush ? errandGold(Act3Rules.cartAmbushGold(ri)) : 0);
  }

  // ───────────── #580 호위 습격 (직접 싸우기)

  /// 게시판에 남은 「습격!」이 있는지 (자정에 사라짐)
  bool get escortAmbush => act3Open && board.ambush && escortAmbushAllies.isNotEmpty;

  /// 습격에 함께 싸울 호위 동료 (지금도 있는 동료만)
  List<AllyData> get escortAmbushAllies => [
        for (final id in board.ambushAllies)
          if (_act3.ally(id) case final a?) a,
      ];

  /// 습격 싸움 — 그 레벨 단계 지도 몬스터 (동료 수만큼, 1~2마리). 없으면 null
  A3Enc? escortAmbushEncounter() {
    if (!escortAmbush) return null;
    final tier = FieldMonsterRules.tierOf(player.level.level);
    final pool = FieldMonsterRules.tierLand(tier, null);
    final list = pool.isEmpty ? const [MonsterId.goblinRaider] : pool;
    final n = escortAmbushAllies.length.clamp(1, 2);
    return A3Enc(
        kind: A3Kind.escort,
        foes: [for (var i = 0; i < n; i++) list[_random.nextInt(list.length)]],
        // 들판 길 그림 (수레가 지나는 길)
        background: Act3Rules.place('baldrin_ashplain')?.background);
  }

  /// 습격을 접음 (지거나 그만두면 그 몫만 없음)
  Future<void> dropEscortAmbush() async {
    if (!_board.ambush) return;
    await _saveBoard(_board.copyWith(ambushGold: 0, ambushAllies: const []));
  }

  /// 지역 의뢰가 붙는 곳 — 3막이 열리면 발드린, 그 밖은 등불을 켠 지역
  List<String> get _boardRegions => [
        if (act3Open) 'baldrin',
        if (act3Open)
          for (final r in RegionRules.all)
            if (regionLit(r.region)) r.prefix,
      ];

  Future<void> _saveBoard(BoardState b) async {
    _board = b;
    await _saveJson(AppController._boardKey, b.toJson());
    _notify();
  }

  /// 조합 의뢰 칸의 의뢰 (#572 받은 뒤에는 받은 때 레벨로 목표 수 · 몬스터가 정해져 바뀌지 않음)
  ErrandTemplate? errandAt(int slot) {
    final b = board;
    if (slot < 0 || slot >= b.slots.length) return null;
    return _errandOf(b.slots[slot]);
  }

  ErrandTemplate? _errandOf(ErrandSlot s) =>
      BoardRules.template(s.templateId, level: s.accepted && s.level > 0 ? s.level : player.level.level);

  /// 수시 의뢰 진행 (수락한 뒤로 센 수)
  int errandProgress(int slot) {
    final s = board.slots[slot];
    final t = _errandOf(s);
    // 호위: 돌아오면 끝
    if (t?.id == BoardRules.escortErrand.id) {
      return s.accepted && s.until != null && !_clock().isBefore(s.until!) ? 1 : 0;
    }
    // #588 납품: 가방에 가진 수 (받기 전부터 가진 것도)
    if (t != null && DeliverRules.isDeliver(t.id)) return s.accepted ? deliverHave(t).clamp(0, t.target) : 0;
    final today = player.today;
    if (t == null || !s.accepted || today == null) return 0;
    return BoardRules.progress(t, today, s.baseline);
  }

  Future<void> acceptErrand(int slot) =>
      _serial(() async {
    final b = board;
    final s = b.slots[slot];
    final t = _errandOf(s);
    if (t == null || s.accepted || t.id == BoardRules.escortErrand.id) return;
    final today = await _todayRecord();
    final slots = [...b.slots];
    slots[slot] = ErrandSlot(
      templateId: t.id,
      accepted: true,
      baseline: BoardRules.counterValue(today, t.counter),
      level: player.level.level,
    );
    await _saveBoard(b.copyWith(slots: slots));
    await _npcUse(Npc.hart);
  });

  /// 받을 수 있는 의뢰 보상 수 (마을 탭 빨간 점)
  int get questRewardsReady {
    var n = 0;
    final b = board;
    for (var i = 0; i < b.slots.length; i++) {
      final s = b.slots[i];
      final t = _errandOf(s);
      if (t != null && s.accepted && errandProgress(i) >= t.target) n++;
    }
    final u = urgent;
    if (u != null &&
        b.urgentAccepted &&
        !b.urgentDone &&
        urgentProgress >= u.quest.target) {
      n++;
    }
    return n;
  }

  /// 다 한 수시 의뢰의 보상을 받는다. 2시간 뒤 새 의뢰가 올라온다.
  Future<bool> claimErrand(int slot) =>
      _serial(() async {
    final b = board;
    final s = b.slots[slot];
    final t = _errandOf(s);
    if (t == null || !s.accepted || errandProgress(slot) < t.target) {
      return false;
    }
    final slots = [...b.slots];
    slots[slot] =
        ErrandSlot(readyAt: _clock().add(_errandCooldown));
    // #575 호위 의뢰
    if (t.id == BoardRules.escortErrand.id) {
      final (lines, ambushGold) = await _escortReward(s);
      _lastEscortLines = lines;
      await _count('errandDone');
      await _saveBoard(b.copyWith(
        slots: slots,
        doneToday: b.doneToday + 1,
        ambushGold: ambushGold > 0 ? ambushGold : null,
        ambushAllies: ambushGold > 0 ? s.allies : null,
      ));
      await _npcUse(Npc.hart);
      return true;
    }
    // 마을 사람 쪽지 → 그 사람 친밀도 + 경험치 조금 (금화 없음)
    if (t.npc != null) {
      await _count('errandDone');
      await _saveBoard(b.copyWith(slots: slots, doneToday: b.doneToday + 1));
      await _boardNoteDone(t);
      return true;
    }
    // #588 납품: 재료를 건넴 (모자라면 못 받음) → 건넨 재료 값의 1.5배 금화를 더
    var deliverBonus = 0;
    if (DeliverRules.materialOf(t.id) case final m?) {
      if (player.materialExact(m) < t.target) return false;
      final today = await _todayRecord();
      await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, {m.name: t.target})));
      deliverBonus = DeliverRules.bonusGold(m, t.target);
    }
    // 의뢰 보상에 가끔 낡은 책장 · #572 그 레벨 단계 재료 1~2
    final reward = {...t.materials};
    LootRules.questTier(player.level.level, _random).forEach((m, v) => reward[m] = (reward[m] ?? 0) + v);
    _addDrop(reward, MaterialId.oldPage, BookDropRules.questPage);
    await _grant(await _knackGold(errandGold(t.gold)) + deliverBonus, t.manaStones, reward,
        title: '의뢰 보상: ${t.title}');
    // 3막 지역 의뢰 → 모집권
    if (t.tickets > 0) {
      _act3 = _act3.copyWith(tickets: _act3.tickets + t.tickets);
      await _saveAct3();
    }
    await _count('errandDone');
    await gainMastery(Mastery.trade, MasteryRules.errandDone);
    await _maybeNote(AlchemyRules.noteFromErrand);
    await _saveBoard(b.copyWith(slots: slots, doneToday: b.doneToday + 1));
    await _npcUse(Npc.hart);
    await _npcTally(NpcTally.guildErrand);
    return true;
  });

  /// 의뢰 협상: 아직 받지 않았거나 받은 길드 의뢰 하나를 다른 의뢰로
  Future<bool> _swapGuildErrand(int slot) async {
    final b = board;
    if (slot < 0 || slot >= b.slots.length) return false;
    final cur = b.slots[slot].templateId;
    if (cur == null) return false;
    final taken = {for (final s in b.slots) s.templateId};
    final choices = [
      for (final t in BoardRules.errands)
        if (!taken.contains(t.id)) t,
    ];
    if (choices.isEmpty) return false;
    final pick = choices[_random.nextInt(choices.length)];
    final slots = [...b.slots];
    slots[slot] = ErrandSlot(templateId: pick.id);
    await _saveBoard(b.copyWith(slots: slots));
    return true;
  }

  /// 수시 의뢰를 포기한다 (보상 없이, 2시간 뒤 새 의뢰)
  Future<void> abandonErrand(int slot) async {
    final b = board;
    final slots = [...b.slots];
    slots[slot] =
        ErrandSlot(readyAt: _clock().add(_errandCooldown));
    await _saveBoard(b.copyWith(slots: slots));
  }

  int get urgentProgress {
    final u = urgent;
    final today = player.today;
    if (u == null || !board.urgentAccepted || today == null) return 0;
    return BoardRules.progress(u.quest, today, board.urgentBaseline);
  }

  Future<void> acceptUrgent() =>
      _serial(() async {
    final u = urgent;
    if (u == null || board.urgentAccepted) return;
    final today = await _todayRecord();
    await _saveBoard(board.copyWith(
      urgentAccepted: true,
      urgentBaseline: BoardRules.counterValue(today, u.quest.counter),
      urgentLevel: player.level.level,
    ));
    await _npcUse(Npc.hart);
  });

  Future<bool> claimUrgent() =>
      _serial(() async {
    final u = urgent;
    final b = board;
    if (u == null || !b.urgentAccepted || b.urgentDone) return false;
    if (urgentProgress < u.quest.target) return false;
    if (u.prize == UrgentPrize.key) {
      final today = await _todayRecord();
      await _save(today.copyWith(
          counters: DailyRecord.addCounts(today.counters, {'bonusKeys': 1})));
      await _grant(await _knackGold(errandGold(u.quest.gold)), 0, const {});
    } else {
      await _grant(await _knackGold(errandGold(u.quest.gold)), 0, {u.rare: 1}, title: '긴급 의뢰 보상');
    }
    await _count('urgentDone');
    await gainMastery(Mastery.trade, MasteryRules.errandDone);
    await _maybeNote(AlchemyRules.noteFromErrand);
    await _saveBoard(b.copyWith(urgentDone: true));
    await _npcUse(Npc.hart);
    await _npcTally(NpcTally.urgent);
    return true;
  });

  /// #572 일일 · 주간 의뢰를 새로 마칠 때마다 그 레벨 단계 재료 1~2 (가방, 넘치면 우편)
  Future<void> _payQuestMats() async {
    final today = player.today;
    if (today == null) return;
    for (final r in [..._history.reversed.take(2)]) {
      final due = r.counters[QuestRules.matDueKey] ?? 0;
      final paid = r.counters[QuestRules.matPaidKey] ?? 0;
      if (due <= paid) continue;
      final mats = <MaterialId, int>{};
      final lv = QuestRules.boardLvOf(r) > 1 ? QuestRules.boardLvOf(r) : player.level.level;
      for (var i = paid; i < due; i++) {
        LootRules.questTier(lv, _random).forEach((m, v) => mats[m] = (mats[m] ?? 0) + v);
      }
      final cur = _find(r.date) ?? r;
      await store.upsert(cur.copyWith(counters: {...cur.counters, QuestRules.matPaidKey: due}));
      _history = await store.loadHistory();
      await _grant(0, 0, mats, title: '의뢰 보상 재료');
    }
  }

  /// 오늘 기록의 수 하나를 늘린다 (생활 보너스·의뢰용)
  Future<void> _count(String key, [int n = 1]) async {
    final today = await _todayRecord();
    await _save(today.copyWith(
        counters: DailyRecord.addCounts(today.counters, {key: n})));
  }

  /// 금화·마석은 늘 받고, 재료는 가방에 들어가는 만큼.
  /// 남는 재료는 [over] 대로 (의뢰 보상은 우편함)
  Future<void> _grant(int gold, int manaStones, Map<MaterialId, int> materials,
      {String? title}) async {
    final kept = await _fitBag(materials, title: title);
    final today = await _todayRecord();
    await _save(today.copyWith(
      gains: DailyRecord.addCounts(
          today.gains,
          HuntReward.ledger(
              extraManaStones: manaStones, gold: gold, materials: kept)),
    ));
  }
}
