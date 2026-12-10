part of '../app_controller.dart';

extension Act3AllyOps on AppController {
  List<AllyData> get allies => _act3.allies;
  List<AllyData> get nameless => [
        for (final a in _act3.allies)
          if (!a.isStory) a
      ];

  /// 데려가는 동료 (2명까지)
  List<AllyData> get partyAllies => [
        for (final id in _act3.party)
          if (_act3.ally(id) case final a?) a,
      ];

  /// 싸움에 데려가는 동료 (마차 임무에 나간 동료는 빠짐)
  List<AllyData> get fightAllies => _a3Enc?.kind == A3Kind.escort
      // #580 게시판 호위 습격은 호위에 갔던 동료와 함께
      ? escortAmbushAllies.take(BoardRules.escortAlliesMax).toList()
      : [
          for (final a in partyAllies)
            if (!cartAllies.contains(a.id) && !allyInTraining(a.id)) a,
        ];

  /// 이름 없는 동료 보유 한도: 처음 4 · 리안과 친해질 때마다 +1 (최대 +3)
  /// 주점 ★2 · ★3 마다 +2
  int get rosterLimit =>
      Act3Rules.rosterBase +
      math.min<int>(3, favorStage(Npc.lian).index) +
      (buildingsOpen ? (buildingStar(Building.tavern) - 1) * BuildingRules.rosterPerStar : 0);

  bool get rosterFull => nameless.length >= rosterLimit;

  /// #556 동료 별 (이야기 동료는 null). 별을 모르는 예전 동료는 능력치 평균으로
  int? allyStar(AllyData a) => a.isStory ? null : (a.star > 0 ? a.star : Act3Rules.starOfStats(a.stats));

  /// 모험가 한 명을 뽑는다 (모집권 1장). 못 뽑으면 null
  Future<AllyData?> recruit() => _serial(() async {
        if (!act3Open || _act3.tickets < 1 || rosterFull) return null;
        final r = _random;
        final race = AllyRace.values[r.nextInt(AllyRace.values.length)];
        final job = AllyJob.values[r.nextInt(AllyJob.values.length)];
        // #556 별 등급 뽑기 → 그 별의 폭에서 능력치 넷 (종족 +10%)
        final star = Act3Rules.rollStar(r);
        final (lo, hi) = Act3Rules.starRange[star - 1];
        int stat(int i) {
          var v = (lo + r.nextInt(hi - lo + 1)).toDouble();
          if (Act3Rules.raceStat[race] == i) v *= 1.1;
          return math.max(1, v.round());
        }

        final pool = [...Act3Rules.traits]..shuffle(r);
        final traits = [
          for (final t in pool.take(star == 5 || r.nextDouble() < Act3Rules.twoTraits ? 2 : 1)) t.id,
        ];
        final lv = math.max(1, player.level.level - 2);
        final a = AllyData(
          id: 'a${_act3.nextId}',
          race: race.name,
          job: job.name,
          name: Act3Rules.names[r.nextInt(Act3Rules.names.length)],
          stats: [for (var i = 0; i < 4; i++) stat(i)],
          traits: traits,
          level: lv,
          joinLevel: lv,
          star: star,
        );
        _act3 = _act3.copyWith(
          tickets: _act3.tickets - 1,
          allies: [..._act3.allies, a],
          nextId: _act3.nextId + 1,
          // 새로 온 동료 (동료 탭을 열면 사라짐)
          flags: {..._act3.flags, 'new:${a.id}'},
        );
        await _saveAct3();
        await _npcUse(Npc.lian);
        _notify();
        return a;
      });

  /// 이름 없는 동료 이름 바꾸기 (마을 사람 이름은 안 됨)
  Future<bool> renameAlly(String id, String name) => _serial(() async {
        final a = _act3.ally(id);
        final n = name.trim();
        if (a == null || a.isStory || n.isEmpty || npcNameReserved(n) || NameRules.banned(n)) return false;
        _act3 = _act3.replaceAlly(a.copyWith(name: n));
        await _saveAct3();
        _notify();
        return true;
      });

  /// 내보내기: 금화 조금 + 입던 장비는 가방으로 (이야기 동료는 내보낼 수 없음)
  Future<bool> releaseAlly(String id) => _serial(() async {
        final a = _act3.ally(id);
        if (a == null || a.isStory) return false;
        for (final g in a.gear) {
          await _giveEquipOrMail(g, title: '동료가 맡겨 둔 장비');
        }
        _act3 = _act3.copyWith(
          allies: [
            for (final x in _act3.allies)
              if (x.id != id) x
          ],
          party: [
            for (final p in _act3.party)
              if (p != id) p
          ],
          // 내보낸 동료의 NEW 표시도 지움
          flags: {
            for (final f in _act3.flags)
              if (f != 'new:$id') f
          },
        );
        await _saveAct3();
        // 훈련 중이던 동료면 훈련 칸도 비움
        if (_training.allyEnds.containsKey(id)) {
          await _saveTraining(_training.copyWith(allyEnds: {..._training.allyEnds}..remove(id)));
        }
        await _grant(Act3Rules.releaseGold, 0, const {});
        _notify();
        return true;
      });

  /// 데려갈 동료를 고른다 (2명까지, 같은 사람 두 번은 안 됨)
  Future<void> setParty(List<String> ids) => _serial(() async {
        final ok = [
          for (final id in ids.toSet())
            if (_act3.ally(id) != null && !allyInTraining(id)) id,
        ].take(2).toList();
        _act3 = _act3.copyWith(party: ok);
        await _saveAct3();
        _notify();
      });

  // 장비: 내 가방 장비를 입힘 (동료가 입은 건 나는 못 입음 — 가방에서 동료에게 옮김)

  /// 동료에게 입힐 수 있는 가방 장비 (내가 입은 것은 빼고)
  List<EquipItem> allyGearChoices(EquipSlot slot) => [
        for (final i in _armory.items)
          if (i.slot == slot && !_armory.isWorn(i)) i,
      ];

  Future<bool> equipAlly(String allyId, String uid) => _serial(() async {
        final a = _act3.ally(allyId);
        final item = _armory.byUid(uid);
        if (a == null || item == null || _armory.isWorn(item)) return false;
        final old = [
          for (final g in a.gear)
            if (g.slot == item.slot) g
        ];
        await _saveArmory(_armory.copyWith(items: [
          for (final i in _armory.items)
            if (i.uid != uid) i,
          ...old,
        ]));
        _act3 = _act3.replaceAlly(a.copyWith(gear: [
          for (final g in a.gear)
            if (g.slot != item.slot) g,
          item,
        ]));
        await _saveAct3();
        _notify();
        return true;
      });

  // ───────────── 동료 장비도 닳고 대장간에서 고침

  /// 동료 장비 고르기 — 그 동료가 지금 입은 것과 비교 (내 장비와 같은 계산 + 무기 「잘 맞아요」)
  /// 입은 게 없으면 모두 ↑. 같은 장비면 빈 목록
  List<(bool, String)> allyGearLines(AllyData a, EquipItem it) {
    final worn = [
      for (final g in a.gear)
        if (g.slot == it.slot) g
    ].firstOrNull;
    final lines = worn == null
        ? <(bool, String)>[
            for (final t in EquipmentRules.itemStatLabel(it).split(' · '))
              if (t.isNotEmpty) (true, t),
          ]
        : EquipmentRules.compareItems(it, worn);
    if (it.slot == EquipSlot.weapon) {
      final now = allyWeaponFitsBase(a, it.base);
      final before = worn != null && allyWeaponFitsBase(a, worn.base);
      if (now != before) lines.add(now ? (true, '잘 맞아요') : (false, '잘 맞는 무기가 아니에요'));
    }
    return lines;
  }

  /// ▲(전체로 더 좋음)인지
  bool allyGearBetter(AllyData a, EquipItem it) => EquipmentRules.markOf(allyGearLines(a, it)) == CompareMark.up;

  /// 함께 싸운 동료 장비가 닳는다 (대장장이 「튼튼한 손」은 내 장비에만). 망가진 것은 위 알림으로
  Future<void> _wearAllies(int n, {int take = 99}) async {
    if (n <= 0) return;
    var s = _act3;
    var changed = false;
    for (final a in fightAllies.take(take)) {
      if (a.gear.isEmpty) continue;
      final gear = <EquipItem>[];
      for (final g in a.gear) {
        // 내 장비의 절반 (반으로 떨어지는 몫은 쌓아 두었다가 1이 되면 1)
        final (d, carry) = Act3Rules.allyWearStep(g.durability, g.wearCarry, n);
        if (d == 0 && g.durability > 0) {
          _allyBroken.add(Act3Rules.allyBrokenLine(a.name, EquipmentRules.info(g.base).name));
        }
        if (d != g.durability || carry != g.wearCarry) {
          gear.add(g.copyWith(durability: d, wearCarry: carry));
          changed = true;
        } else {
          gear.add(g);
        }
      }
      s = s.replaceAlly(a.copyWith(gear: gear));
    }
    if (!changed) return;
    _act3 = s;
    await _saveAct3();
  }

  /// 방금 망가진 동료 장비 알림 (띄우고 비움)
  List<String> takeAllyBroken() {
    final l = [..._allyBroken];
    _allyBroken.clear();
    return l;
  }

  /// 대장간 「동료 장비」: 동료마다 고칠 장비 (내구도가 깎인 것)
  List<({AllyData ally, List<EquipItem> gear})> get allyRepairs => [
        for (final a in _act3.allies)
          if (a.gear.any((g) => g.durability < EquipmentRules.maxDurability))
            (
              ally: a,
              gear: [
                for (final g in a.gear)
                  if (g.durability < EquipmentRules.maxDurability) g
              ]
            ),
      ];

  /// 동료 장비 하나를 다 고친다 (내 장비와 같은 값)
  Future<bool> repairAllyGear(String allyId, String uid) => _serial(() => _repairAlly(allyId, uid));

  Future<bool> _repairAlly(String allyId, String uid) async {
    final a = _act3.ally(allyId);
    final item = a?.gear.where((g) => g.uid == uid).firstOrNull;
    if (a == null || item == null) return false;
    final cost = masteryRepairCost(item);
    if (cost <= 0 || player.gold < cost) return false;
    final today = await _todayRecord();
    await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, {Wallet.gold: cost})));
    _act3 = _act3.replaceAlly(a.copyWith(gear: [
      for (final g in a.gear) g.uid == uid ? g.copyWith(durability: EquipmentRules.maxDurability, wearCarry: 0) : g,
    ]));
    await _saveAct3();
    await gainMastery(Mastery.smith, MasteryRules.repair,
        details: [MasteryRules.smithKey(MasteryRules.smithKind(item.base))]);
    await _npcUse(Npc.dorgun);
    _notify();
    return true;
  }

  /// 「모두 수리」 동료 몫 (내 장비를 먼저 고친 뒤, 금화가 남는 만큼). 고친 수
  Future<int> repairAllAllies() => _serial(_repairAllAllies);

  Future<int> _repairAllAllies() async {
    var n = 0;
    for (final r in allyRepairs) {
      for (final g in r.gear) {
        if (await _repairAlly(r.ally.id, g.uid)) n++;
      }
    }
    return n;
  }

  Future<bool> unequipAlly(String allyId, EquipSlot slot) => _serial(() async {
        final a = _act3.ally(allyId);
        if (a == null) return false;
        final old = [
          for (final g in a.gear)
            if (g.slot == slot) g
        ];
        if (old.isEmpty) return false;
        for (final g in old) {
          await _giveEquipOrMail(g, title: '동료가 맡겨 둔 장비');
        }
        _act3 = _act3.replaceAlly(a.copyWith(gear: [
          for (final g in a.gear)
            if (g.slot != slot) g
        ]));
        await _saveAct3();
        _notify();
        return true;
      });

  // 스킬 4칸 (① → ②·③ → ④, 동료 레벨이 오르면 포인트)

  List<AllySkillInfo> allySkills(AllyData a) => a.isStory
      ? Act3Rules.story(StoryAlly.values.byName(a.story!)).skills
      : Act3Rules.jobSkills(AllyJob.values.byName(a.job!));

  int allyPoints(AllyData a) {
    final total = math.max(0, a.level - a.joinLevel) ~/ Act3Rules.levelsPerPoint;
    // 훈련으로 거저 연 칸은 포인트를 쓰지 않음
    final spent = a.skills.fold<int>(0, (t, s) => t + (a.freeSkills.contains(s) ? 0 : Act3Rules.skillCost(s)));
    return total - spent;
  }

  /// 이 칸을 열 수 있는지 (앞 칸 · 포인트 · 퀘스트)
  bool canUnlockSkill(AllyData a, int slot) {
    if (a.skills.contains(slot) || slot < 0 || slot > 3) return false;
    if (a.isStory &&
        Act3Rules.lockedByQuest(StoryAlly.values.byName(a.story!), slot) &&
        !allyQuestDone(StoryAlly.values.byName(a.story!))) {
      return false;
    }
    final pre = switch (slot) {
      1 || 2 => a.skills.contains(0),
      3 => a.skills.contains(1) && a.skills.contains(2),
      _ => true,
    };
    return pre && allyPoints(a) >= Act3Rules.skillCost(slot);
  }

  Future<bool> unlockAllySkill(String id, int slot) => _serial(() async {
        final a = _act3.ally(id);
        if (a == null || !canUnlockSkill(a, slot)) return false;
        _act3 = _act3.replaceAlly(a.copyWith(skills: [...a.skills, slot]..sort()));
        await _saveAct3();
        _notify();
        return true;
      });

  /// 전투 버튼에 끼울 스킬
  Future<bool> setAllySkill(String id, int slot) => _serial(() async {
        final a = _act3.ally(id);
        if (a == null || !a.skills.contains(slot)) return false;
        _act3 = _act3.replaceAlly(a.copyWith(slot: slot));
        await _saveAct3();
        _notify();
        return true;
      });

  // 동료 보여 주기

  String allyJobName(AllyData a) => a.isStory
      ? Act3Rules.story(StoryAlly.values.byName(a.story!)).roleName
      : '${Act3Rules.raceNames[AllyRace.values.byName(a.race!)]} '
          '${Act3Rules.jobNames[AllyJob.values.byName(a.job!)]}';

  ({String? art, String? face, int color}) allyLook(AllyData a) {
    if (a.isStory) {
      final s = Act3Rules.story(StoryAlly.values.byName(a.story!));
      return (art: s.image, face: s.face, color: 0xFFE8C77A);
    }
    // 직업 그림 6장 (종족 특징은 아직 없음)
    final img = 'assets/images/ally_job_${a.job}.webp';
    return (
      art: img,
      face: img,
      color: Act3Rules.jobColor[AllyJob.values.byName(a.job!)] ?? 0xFF9AA6D8,
    );
  }

  /// 동료가 든 무기가 직업에 잘 맞는지 (숨은 값 공격 +10%)
  bool allyWeaponFits(AllyData a) => allyWeaponFitsBase(
      a,
      [
        for (final g in a.gear)
          if (g.slot == EquipSlot.weapon) g
      ].firstOrNull?.base);

  /// 이 무기가 그 동료에게 잘 맞는지
  bool allyWeaponFitsBase(AllyData a, EquipBase? base) {
    final kind = MasteryRules.weaponKind(base);
    if (kind == null) return false;
    final role = a.isStory ? Act3Rules.story(StoryAlly.values.byName(a.story!)).role : AllyJob.values.byName(a.job!);
    final fit =
        a.story == StoryAlly.garen.name ? const {'staff', 'spear'} : Act3Rules.jobWeapons[role] ?? const <String>{};
    return fit.contains(kind);
  }

  /// 마법사 속성 (종족에 따라)
  Element? allyElement(AllyData a) {
    if (a.isStory || a.job != AllyJob.mage.name) return null;
    return Act3Rules.mageElement[AllyRace.values.byName(a.race!)];
  }

  /// 전투에 나오는 동료 (지금 레벨 · 능력치 · 장비 · 특성)
  BattleAlly battleAlly(AllyData a) {
    final lv = a.level;
    final g = EquipmentRules.bonusOf(a.gear);
    final traits = [
      for (final t in a.traits)
        if (Act3Rules.trait(t) case final x?) x
    ];
    double sum(double Function(AllyTraitInfo) f) => traits.fold(0.0, (t, x) => t + f(x));
    final job = a.isStory ? null : AllyJob.values.byName(a.job!);
    final magic = job == AllyJob.mage || job == AllyJob.priest;
    final atkStat = (magic ? a.statsNow[3] : a.statsNow[0]) / Act3Rules.baseStat;
    final hpStat = a.statsNow[1] / Act3Rules.baseStat;
    final skills = allySkills(a);
    final skill = a.skills.contains(a.slot) ? skills[a.slot] : skills[a.skills.first];
    Element? bonus;
    for (final t in traits) {
      bonus ??= t.element;
    }
    return BattleAlly(
      id: a.id,
      name: a.name,
      maxHp: math.max(
          1, (BattleRules.baselineMaxHp(lv) * Act3Rules.allyHp * hpStat * (1 + g.maxHp + sum((t) => t.hp))).round()),
      attack: math.max(
          1,
          (BattleRules.baselineAttack(lv) *
                  Act3Rules.allyAttack *
                  atkStat *
                  (1 + g.attack + sum((t) => t.attack) + (allyWeaponFits(a) ? Act3Rules.fitBonus : 0)))
              .round()),
      skill: skill,
      chargeTicks: math.max(3, Act3Rules.allyCharge - sum((t) => t.charge.toDouble()).round()),
      crit: (0.05 + (a.statsNow[2] - Act3Rules.baseStat) * 0.01 + sum((t) => t.crit)).clamp(0.0, 0.5),
      element: allyElement(a),
      heal: sum((t) => t.heal),
      ash: sum((t) => t.ash),
      elementBonus: bonus,
    );
  }

  // ───────────── 싸움 (필드 · 요새 층 · 보스 · 이야기 싸움)은 [A3Enc] 하나로

  bool canFieldFight(String placeId) =>
      act3Open && _act3.energy >= Act3Rules.energyField && hp > 0 && Act3Rules.place(placeId)?.monster != null;

  /// 지역 지도의 필드 사냥 (여정 기력 Act3Rules.energyField). 잿빛 들판 고블린은 무리로 (둘)
  Battle? startAct3Fight(String placeId) {
    final m = Act3Rules.place(placeId)?.monster;
    if (m == null || !canFieldFight(placeId)) return null;
    return startEncounter(A3Enc(
      kind: A3Kind.field,
      place: placeId,
      foes: [m, if (m == MonsterId.goblinRaider) m],
      energy: Act3Rules.energyField,
    ));
  }
}
