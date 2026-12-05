part of '../app_controller.dart';

/// 3막 필드 싸움 결과
/// 묶음 99 #518: 마차 임무 결과
class CartResult {
  const CartResult({
    required this.kind,
    this.gold = 0,
    this.mats = const {},
    this.gear,
    this.clue = false,
    this.hidden = false,
    this.ambush = false,
    this.lines = const [],
  });

  final String kind;
  final int gold;
  final Map<MaterialId, int> mats;
  final EquipItem? gear;
  final bool clue;
  final bool hidden;
  final bool ambush;
  final List<String> lines;
}

class Act3FightResult {
  const Act3FightResult({
    required this.won,
    this.exp = 0,
    this.gold = 0,
    this.items = const [],
    this.allyLevels = const {},
    this.firstFight = false,
    this.lines = const [],
    this.tickets = 0,
    this.lamp = false,
    this.road = 0,
  });

  /// 묶음 98 #505: 이 싸움으로 채운 길 (걸음)
  final int road;

  /// 묶음 53: 이야기 한 줄 (은빛 털 · 편지 · 퀘스트 진행 등)
  final List<String> lines;

  /// 받은 모집권
  final int tickets;

  /// 이번에 처음 등불을 켰는지 (등불 장면을 보여 줌)
  final bool lamp;

  final bool won;
  final int exp;
  final int gold;

  /// 떨어진 장비
  final List<EquipItem> items;

  /// 레벨이 오른 동료 (이름 → 새 레벨)
  final Map<String, int> allyLevels;

  /// 메인 ① 「잿빛 들판에서 첫 싸움」을 이번에 끝냈는지
  final bool firstFight;
}

/// 3막 다리 너머 탐험 (묶음 52 #243): 틀.
/// 열리는 때 · 다리 장면 · 걸음(다음 지역 길 · 여정 기력 · 모집권) · 동료(주점) · 지역 1 필드 사냥 · 전리품
extension Act3Ops on AppController {
  Act3State get act3 => _act3;

  String get _a3Day => DailyRecord.dayKeyOf(_clock());

  // ───────────── 열리는 때 (Lv.21 + 본체 뒤 + 결말 뒤 만남을 지남)

  bool get act3Available =>
      _act2Ready &&
      !inTutorial &&
      _act2.kingDone &&
      _village.contains('meet') &&
      player.level.level >= Act3Rules.openLevel;

  /// 처음 다리를 건너는 장면을 볼 때 (#124: 예전 Lv.21 이상 결말 계정도 다음에 다리를 누르면)
  bool get bridgeScenePending => act3Available && !_act3.sceneSeen;

  /// 다리 장면을 끝냈을 때: 3막이 열린다 (리안 · 가렌이 주점 동료 · 처음 모집권 · 이때부터 걸음을 셈)
  Future<void> openAct3() => _serial(() async {
        if (!act3Available || _act3.opened) {
          if (!_act3.sceneSeen) {
            _act3 = _act3.copyWith(sceneSeen: true);
            await _saveAct3();
          }
          return;
        }
        final lv = player.level.level;
        final steps = player.today?.steps ?? 0;
        AllyData story(StoryAlly a) => AllyData(
              id: a.name,
              story: a.name,
              name: Act3Rules.story(a).name,
              stats: Act3Rules.story(a).stats,
              level: math.max(1, lv - 1),
              joinLevel: math.max(1, lv - 1),
            );
        _act3 = _act3.copyWith(
          opened: true,
          sceneSeen: true,
          walkDay: _a3Day,
          walkSteps: steps,
          ticketDay: _a3Day,
          ticketSteps: steps,
          energy: Act3Rules.energyMax,
          tickets: _act3.tickets + Act3Rules.ticketStarter,
          allies: [story(StoryAlly.lian), story(StoryAlly.garen)],
          party: const ['lian', 'garen'],
        ).flag('clue99');
        await _saveAct3();
        _notify();
      });

  bool get act3Open => act3Available && _act3.opened;

  /// 묶음 91 #453: 새로 온 동료인지 (모집으로 온 모험가 · 지역에서 합류한 이야기 동료)
  bool allyIsNew(String id) => _act3.flags.contains('new:$id');

  /// 새로 온 동료가 있는지 (주점 「동료」 탭 · 마을 주점 빨간 점)
  bool get hasNewAllies => act3Open && _act3.allies.any((a) => allyIsNew(a.id));

  /// 동료 탭을 열면 모두 본 것으로
  Future<void> seeNewAllies() async {
    if (!_act3.flags.any((f) => f.startsWith('new:'))) return;
    _act3 = _act3.copyWith(flags: {
      for (final f in _act3.flags)
        if (!f.startsWith('new:')) f
    });
    await _saveAct3();
    _notify();
  }

  // ───────────── 걸음 (3막이 열린 뒤만): 다음 지역 길 · 여정 기력 · 모집권

  Future<void> _act3Walk() async {
    if (!_act3.opened) return;
    final today = player.today;
    if (today == null) return;
    final day = today.dayKey;
    final from = _act3.walkDay == day ? _act3.walkSteps : 0;
    final delta = today.steps - from;
    final before = _act3;
    var s = _act3;
    if (delta > 0) {
      final rem = s.energyRem + delta;
      var add = rem ~/ Act3Rules.energyStepUnit * Act3Rules.energyPerStep;
      // 묶음 57 #244 아스트라(페가수스)와 걸으면 여정 기력이 조금 더 (숨김)
      if (add > 0 && _heroWith(PetSpecies.pegasus)) add += (add * PetRules.pegasusEnergy).ceil();
      // 묶음 59: 길드 Lv.5 → 함께 걸으면 조금 더 (숨김)
      if (add > 0 && guildEnergyBonus > 0) add += (add * guildEnergyBonus).ceil();
      // 묶음 58: 나오미의 순례 지팡이를 들고 걸으면 조금 더 (숨김)
      if (add > 0 && _armory.items.any((i) => i.base == EquipBase.uniqNaomiStaff && _armory.isWorn(i))) {
        add += (add * RegionRules.naomiStaffEnergy).ceil();
      }
      _act3 = s;
      _regionWalk(delta);
      s = _act3;
      _act3 = s;
      _addRoad(Act3Rules.srcWalk, delta);
      s = _act3;
      s = s.copyWith(
        walkDay: day,
        walkSteps: today.steps,
        energy: math.min(Act3Rules.energyMax, s.energy + add),
        energyRem: rem % Act3Rules.energyStepUnit,
      );
    } else if (s.walkDay != day) {
      s = s.copyWith(walkDay: day, walkSteps: today.steps);
    }
    // 모집권: 5,000보마다 1장 (하루 2장까지)
    final tDay = s.ticketDay == day;
    final base = tDay ? s.ticketSteps : 0;
    final got = tDay ? s.ticketGot : 0;
    final want = math.min(Act3Rules.ticketStepsPerDay, math.max(0, today.steps - base) ~/ Act3Rules.ticketSteps);
    if (!tDay) s = s.copyWith(ticketDay: day, ticketSteps: 0, ticketGot: 0);
    if (want > got) {
      s = s.copyWith(tickets: s.tickets + want - got, ticketGot: want);
    }
    if (!identical(s, before)) {
      _act3 = s;
      await _saveAct3();
      _notify();
    }
  }

  int get journeyEnergy => _act3.energy;
  int get recruitTickets => _act3.tickets;

  /// 다음 지역 길 (「또는 걸어서」 걸음 · 필요한 걸음 · 다음 지역 · 레벨이 되는지)
  ({int steps, int need, RegionInfo? next, bool levelOk}) get road {
    final i = _act3.region + 1;
    final next = i < Act3Rules.regions.length ? Act3Rules.regions[i] : null;
    return (
      steps: _act3.roadSteps,
      need: Act3Rules.roadSteps,
      next: next,
      levelOk: next != null && player.level.level >= next.level,
    );
  }

  RegionInfo get currentRegion => Act3Rules.regions[_act3.region.clamp(0, 4)];

  // ───────────── 묶음 99 #518: 길의 단서 3개 (또는 걸어서 2만 보) · 마차 임무

  /// 다음 지역 길이 남아 있는지 (마지막 지역이면 길이 없음)
  bool get _roadOpen => _act3.opened && road.next != null;

  /// 지금 지역에서 찾은 단서 (1 이야기 · 2 탐색 · 3 마차)
  String _clueKey(int n, [Region? r]) => 'clue:${(r ?? currentRegion.id).name}:$n';
  bool clueFound(int n, [Region? r]) => _act3.has(_clueKey(n, r));
  int get cluesFound => [for (var n = 1; n <= Act3Rules.clueCount; n++) if (clueFound(n)) n].length;

  /// 단서 하나를 찾음 — 셋 다 모이면 큰 알림 한 번
  void _findClue(int n) {
    if (!_roadOpen || clueFound(n)) return;
    _act3 = _act3.flag(_clueKey(n));
    if (cluesFound >= Act3Rules.clueCount) _roadFound = '${road.next!.name} 가는 길을 찾았어요!';
  }

  /// 단서 셋이 다 모였을 때 큰 알림 (한 번)
  String? takeRoadFound() {
    final n = _roadFound;
    _roadFound = null;
    return n;
  }

  /// 오늘 채운 「또는 걸어서」 (방법마다 걸음)
  Map<String, int> get roadToday => _act3.roadDay == _a3Day ? _act3.roadLog : const {};

  /// 「또는 걸어서」 막대에 [n]걸음을 더함 (저장은 부르는 쪽에서)
  void _addRoad(String src, int n) {
    if (n <= 0) return;
    final log = _act3.roadDay == _a3Day ? {..._act3.roadLog} : <String, int>{};
    log[src] = (log[src] ?? 0) + n;
    _act3 = _act3.copyWith(roadSteps: _act3.roadSteps + n, roadDay: _a3Day, roadLog: log);
  }

  /// 지금 계정: 처음 한 번 — 이미 쓰러뜨린 중간 보스면 단서 ①, 걸음은 0부터
  void _clueStart() {
    if (_act3.has('clue99') || !_act3.opened) return;
    final reg = RegionRules.of(currentRegion.id);
    final midDone = reg == null
        ? _act3.floorBest > 3 || baldrinLit
        : regionFloorNow(reg) > 3 || regionLit(currentRegion.id);
    _act3 = _act3.copyWith(roadSteps: 0).flag('clue99');
    if (midDone && road.next != null) _act3 = _act3.flag(_clueKey(Act3Rules.clueStory));
  }

  // ───────────── 마차 임무 (탐색 · 호위)

  int get cartGold => Act3Rules.cartGold(_act3.region);
  int get cartRunsToday => _act3.cartDay == _a3Day ? _act3.cartRuns : 0;
  Map<String, Object?>? get cartJob => _act3.cartJob;
  bool get cartAway => _act3.cartJob != null;
  DateTime? get cartReadyAt => switch (_act3.cartJob?['readyAt']) {
        final String t => DateTime.tryParse(t),
        _ => null,
      };
  bool get cartReady => cartAway && !(cartReadyAt?.isAfter(_clock()) ?? false);
  String? get cartKind => _act3.cartJob?['kind'] as String?;

  /// 마차 임무에 나가 있는 동료 (돌아올 때까지 그 지역 싸움에 못 데려감)
  Set<String> get cartAllies => {...((_act3.cartJob?['allies'] as List?) ?? const []).map((e) => '$e')};

  /// 지금 보낼 수 있는지 (이유가 있으면 그 줄)
  String? cartBlock(String kind, List<String> allies) {
    if (!_act3.opened) return '3막에서 쓸 수 있어요';
    if (cartAway) return '마차가 아직 돌아오지 않았어요';
    if (cartRunsToday >= Act3Rules.cartPerDay) return '오늘 마차는 다 썼어요 · 내일 또';
    final need = kind == 'explore' ? 1 : 2;
    if (allies.isEmpty || allies.length > need) return kind == 'explore' ? '동료 한 명을 골라요' : '동료를 한두 명 골라요';
    if (player.gold < cartGold) return '금화가 모자라요';
    return null;
  }

  Future<bool> sendCart(String kind, List<String> allies) => _serial(() async {
        if (cartBlock(kind, allies) != null) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(spends: DailyRecord.addCounts(t.spends, {Wallet.gold: cartGold})));
        final back = _clock().add(kind == 'explore' ? Act3Rules.cartExplore : Act3Rules.cartEscort);
        _act3 = _act3.copyWith(
          cartDay: _a3Day,
          cartRuns: cartRunsToday + 1,
          cartJob: {
            'kind': kind,
            'allies': allies,
            'region': _act3.region,
            'readyAt': back.toIso8601String(),
          },
        );
        await _saveAct3();
        _notify();
        return true;
      });

  /// 「⚡ 바로」 마석 (원정과 같은 값)
  int get cartRushCost => VitalRules.rushCost(math.max(0, (cartReadyAt ?? _clock()).difference(_clock()).inSeconds));

  Future<bool> rushCart() => _serial(() async {
        if (!cartAway || cartReady) return false;
        final cost = cartRushCost;
        if (player.manaStones < cost) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(spends: DailyRecord.addCounts(t.spends, {Wallet.manaStone: cost})));
        _act3 = _act3.copyWith(cartJob: {..._act3.cartJob!, 'readyAt': _clock().toIso8601String()});
        await _saveAct3();
        _notify();
        return true;
      });

  /// 돌아온 마차를 맞음 — 결과 줄들 · 가끔 호위에서 싸움 한 번
  Future<CartResult?> collectCart() => _serial(() async {
        final job = _act3.cartJob;
        if (job == null || !cartReady) return null;
        final kind = job['kind'] as String? ?? 'explore';
        final ri = ((job['region'] as num?) ?? _act3.region).toInt();
        final lines = <String>[];
        var gold = 0;
        final mats = <MaterialId, int>{};
        EquipItem? gear;
        var clue = false, hidden = false, ambush = false;
        _act3 = _act3.copyWith(clearCartJob: true);
        if (kind == 'explore') {
          // 단서 ③ (아직 없으면 높은 확률)
          if (ri == _act3.region && _roadOpen && !clueFound(Act3Rules.clueCart) &&
              _random.nextDouble() < Act3Rules.clueCartChance) {
            _findClue(Act3Rules.clueCart);
            clue = true;
            lines.add('길의 단서를 찾았어요');
          }
          final reg = RegionRules.of(Act3Rules.regions[ri].id);
          final mat = reg?.weaponMat ?? MaterialId.hollowPlate;
          mats[mat] = 1;
          mats[HarvestRules.mainOre(oreAct)] = Act3Rules.cartExploreMats;
          if (reg != null && !_rh(reg, 'hidden') && _random.nextDouble() < Act3Rules.cartHiddenChance) {
            _act3 = _act3.flag(_rk(reg, 'hidden'));
            hidden = true;
            lines.add('숨은 장소를 찾았어요');
          }
        } else {
          final n = ((job['allies'] as List?) ?? const []).length;
          gold = Act3Rules.cartEscortGold(ri, n);
          // 묶음 98 #505 걸음 의뢰 → 마차 호위
          for (final r in RegionRules.all) {
            for (final q in r.quests) {
              if (q.kind == RQKind.escort && questState(q) == 1 && questProg(q) < q.target) {
                _act3 = _act3.copyWith(prog: {..._act3.prog, q.id: questProg(q) + 1});
                lines.add('「${q.title}」 호위 ${questProg(q)} / ${q.target}');
              }
            }
          }
          ambush = _random.nextDouble() < Act3Rules.cartAmbushChance;
          if (ambush) _cartAmbush = Act3Rules.cartAmbushGold(ri);
        }
        _addRoad(Act3Rules.srcCart, Act3Rules.roadCart);
        await _saveAct3();
        if (gold > 0 || mats.isNotEmpty) await _grant(gold, 0, mats, title: '마차 임무');
        if (kind != 'explore' && _random.nextDouble() < Act3Rules.cartEscortGear) {
          gear = await _a3Normal(RegionRules.of(Act3Rules.regions[ri].id));
        }
        _notify();
        return CartResult(
          kind: kind,
          gold: gold,
          mats: mats,
          gear: gear,
          clue: clue,
          hidden: hidden,
          ambush: ambush,
          lines: lines,
        );
      });

  /// 호위에서 돌아와 싸움 한 번 (이기면 금화 더) — 그 지역 첫 필드
  String? get cartAmbushPlace => _cartAmbush == null
      ? null
      : currentRegion.places.where((p) => p.kind == SpotKind.field).firstOrNull?.id;

  /// 호위 싸움을 그만둠 (지거나 나가면)
  void dropCartAmbush() => _cartAmbush = null;

  /// 광고로 모집권 (하루 1장)
  bool get canAdTicket => adsReady && act3Open && _act3.adDay != _a3Day;

  /// 묶음 93 #465: 오늘 광고 모집권을 이미 받았는지
  bool get adTicketUsedToday => adsReady && act3Open && _act3.adDay == _a3Day;

  Future<bool> adTicket() async {
    if (!canAdTicket || !await _watchAd('recruit_ticket')) return false;
    return _serial(() async {
      _act3 = _act3.copyWith(adDay: _a3Day, tickets: _act3.tickets + 1);
      await _saveAct3();
      _notify();
      return true;
    });
  }

  // ───────────── 동료 (주점 「동료」 탭)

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

  /// 묶음 99 #518: 싸움에 데려가는 동료 (마차 임무에 나간 동료는 빠짐)
  List<AllyData> get fightAllies => [
        for (final a in partyAllies)
          if (!cartAllies.contains(a.id)) a,
      ];

  /// 이름 없는 동료 보유 한도: 처음 4 · 리안과 친해질 때마다 +1 (최대 +3)
  /// 묶음 54: 주점 ★2 · ★3 마다 +2
  int get rosterLimit =>
      Act3Rules.rosterBase +
      math.min<int>(3, favorStage(Npc.lian).index) +
      (buildingsOpen ? (buildingStar(Building.tavern) - 1) * BuildingRules.rosterPerStar : 0);

  bool get rosterFull => nameless.length >= rosterLimit;

  /// 모험가 한 명을 뽑는다 (모집권 1장). 못 뽑으면 null
  Future<AllyData?> recruit() => _serial(() async {
        if (!act3Open || _act3.tickets < 1 || rosterFull) return null;
        final r = _random;
        final race = AllyRace.values[r.nextInt(AllyRace.values.length)];
        final job = AllyJob.values[r.nextInt(AllyJob.values.length)];
        final high = r.nextDouble() < Act3Rules.highChance;
        int stat(int i) {
          final lo = high ? 1.0 : Act3Rules.rollMin;
          final hi = high ? Act3Rules.rollHigh : 1.0;
          var v = Act3Rules.baseStat * (lo + r.nextDouble() * (hi - lo));
          if (Act3Rules.raceStat[race] == i) v *= 1.1;
          return math.max(1, v.round());
        }

        final pool = [...Act3Rules.traits]..shuffle(r);
        final traits = [
          for (final t in pool.take(r.nextDouble() < Act3Rules.twoTraits ? 2 : 1)) t.id,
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
        );
        _act3 = _act3.copyWith(
          tickets: _act3.tickets - 1,
          allies: [..._act3.allies, a],
          nextId: _act3.nextId + 1,
          // 묶음 91 #453: 새로 온 동료 (동료 탭을 열면 사라짐)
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
          // 묶음 93 #463: 내보낸 동료의 NEW 표시도 지움
          flags: {
            for (final f in _act3.flags)
              if (f != 'new:$id') f
          },
        );
        await _saveAct3();
        await _grant(Act3Rules.releaseGold, 0, const {});
        _notify();
        return true;
      });

  /// 데려갈 동료를 고른다 (2명까지, 같은 사람 두 번은 안 됨)
  Future<void> setParty(List<String> ids) => _serial(() async {
        final ok = [
          for (final id in ids.toSet())
            if (_act3.ally(id) != null) id,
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

  // ───────────── 묶음 95 #482: 동료 장비도 닳고 대장간에서 고침

  /// 묶음 95 #483: 동료 장비 고르기 — 그 동료가 지금 입은 것과 비교 (내 장비와 같은 계산 + 무기 「잘 맞아요」)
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
        // 묶음 96 #484: 내 장비의 절반 (반으로 떨어지는 몫은 쌓아 두었다가 1이 되면 1)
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
    final spent = a.skills.fold<int>(0, (t, s) => t + Act3Rules.skillCost(s));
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
    // 묶음 53: 직업 그림 6장 (종족 특징은 아직 없음)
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

  /// 묶음 95 #483: 이 무기가 그 동료에게 잘 맞는지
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
    final atkStat = (magic ? a.stats[3] : a.stats[0]) / Act3Rules.baseStat;
    final hpStat = a.stats[1] / Act3Rules.baseStat;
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
      crit: (0.05 + (a.stats[2] - Act3Rules.baseStat) * 0.01 + sum((t) => t.crit)).clamp(0.0, 0.5),
      element: allyElement(a),
      heal: sum((t) => t.heal),
      ash: sum((t) => t.ash),
      elementBonus: bonus,
    );
  }

  // ───────────── 싸움 (필드 · 요새 층 · 보스 · 이야기 싸움): 묶음 53에서 [A3Enc] 로 묶음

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

  /// 싸움 하나를 시작한다 (여정 기력을 쓰는 싸움이면 먼저 씀). 못 하면 null
  Battle? startEncounter(A3Enc e) {
    if (!act3Open || hp <= 0 || _act3.energy < e.energy) return null;
    final lv = player.level.level;
    final reg = RegionRules.byPlace(e.place ?? '');
    final floors = [for (final m in e.foes) _a3Foe(m, e.kind, lv, reg)];
    if (e.energy > 0) {
      _act3 = _act3.copyWith(energy: _act3.energy - e.energy);
      unawaited(_saveAct3());
    }
    _a3Enc = e;
    _stopResting();
    // 묶음 97 #492: 3막 지역(속성) 싸움 · 보스 · 요새 층은 속성 공격이 더 아픔
    return _withEdge(
        e.kind.boss || e.kind == A3Kind.floor ? AlchemyRules.edgeBoss : AlchemyRules.edgeRegion, _a3Battle(floors));
  }

  /// 묶음 87 #439: 등불 보스는 턴제 (말풍선 예고 · 동료 스킬 · 보스마다 특별 규칙)
  bool isLampTurn(A3Enc e) => e.kind == A3Kind.lamp && e.foes.isNotEmpty && LampTurnRules.of(e.foes.first) != null;

  LampTurn? startLampTurn(A3Enc e) {
    final boss = e.foes.isEmpty ? null : LampTurnRules.of(e.foes.first);
    if (boss == null || !act3Open || hp <= 0 || _act3.energy < e.energy) return null;
    final reg = RegionRules.byPlace(e.place ?? '');
    final region = reg?.region.index ?? 0;
    if (e.energy > 0) {
      _act3 = _act3.copyWith(energy: _act3.energy - e.energy);
    }
    final key = 'lampTurn:${boss.name}';
    final first = !_act3.has(key);
    if (first) _act3 = _act3.flag(key);
    unawaited(_saveAct3());
    _a3Enc = e;
    _stopResting();
    final lv = player.level.level;
    final b = _a3Battle([_a3Foe(e.foes.first, e.kind, lv, reg)]);
    final pet = companionPet;
    return LampTurn(
      boss: boss,
      level: Act3Rules.foeLevel(lv, Act3Rules.regions[region].level),
      region: region,
      heroMaxHp: b.playerMaxHp,
      heroHp: b.playerHp,
      heroAttack: b.playerAttack,
      crit: b.playerCrit,
      evade: b.playerEvade,
      damageTaken: b.damageTaken,
      dealMult: b.dealMult,
      mp: _jobs.awakened ? jobMp : 0,
      mpMax: _jobs.awakened ? jobMpMax : 0,
      skills: [
        if (_jobs.awakened)
          for (final (sk, cost, power) in battleJobSlots.take(2))
            AshTurnSkill(
                key: sk.name, name: JobRules.skill(sk).name, mp: cost, attack: JobRules.skill(sk).attack, power: power),
      ],
      allies: [
        for (final a in fightAllies.take(2))
          if (battleAlly(a) case final x)
            LampAlly(
              name: x.name,
              story: a.story,
              maxHp: x.maxHp,
              attack: x.attack,
              skill: x.skill,
              crit: x.crit,
              every: math.max(2, (x.chargeTicks / 2.3).round()),
              light: x.element == Element.light || a.story == StoryAlly.teo.name,
              priest: !a.isStory && a.job == AllyJob.priest.name,
            ),
      ],
      hasPet: pet != null,
      petAdult: pet?.adult ?? false,
      potions: [
        for (final p in battlePotions)
          if (p.hpRatio > 0) p
      ],
      hints: first,
      rng: _random,
    );
  }

  /// 묶음 87 #439: 등불 보스 턴제가 끝났을 때 (이기면 보통 싸움과 같은 보상 · 지면 그 지역 마을로)
  Future<Act3FightResult> finishLampTurn(LampTurn t) => _serial(() async {
        final e = _a3Enc ?? A3Enc(kind: A3Kind.lamp, foes: [LampTurnRules.monster(t.boss)]);
        _a3Enc = null;
        if (!t.isOver) return const Act3FightResult(won: false);
        await _consumePotionKeys(t.potionsUsed);
        _vitals = _vitals.copyWith(hp: t.hp, lastMaxHp: maxHp);
        await store.saveVitals(_vitals);
        if (_jobs.awakened) await _setJobMp(t.mp);
        await _spendBattleBuffs();
        // 묶음 95 #482: 함께 싸운 동료(둘) 장비가 닳음
        // 묶음 96 #484: 내 장비도 닳음 (보스 2 · 지면 +2는 아래 _defeated) · 동료 둘은 그 절반
        await _wear(Act3Rules.fightWear(true));
        await _wearAllies(Act3Rules.fightWear(true) + (t.won ? 0 : RuleConstants.defeatExtraWear), take: 2);
        if (!t.won) {
          await _defeated();
          _notify();
          return const Act3FightResult(won: false);
        }
        return _a3Win(e, count: 1, extraLoot: t.extraLoot, first: e.foes.first);
      });

  /// 3막 전투 하나 (내 능력 · 장비 · 펫 · 동료 · 이름 있는 장비)
  Battle _a3Battle(List<Foe> floors) {
    final p0 = player;
    return _withUnicorn(_withJob(Battle.forPlayer(
      level: p0.level.level,
      stats: combatStats,
      floors: floors,
      rng: _random,
      startHp: hp,
      skillChargeTicks: _skillTicks(p0),
      gear: gear,
      power: combatPower() * jobPower,
      petSkill: companionPet?.skill,
      petAdult: companionPet?.adult ?? false,
      petResonant: companionPet != null && petResonant(companionPet!),
      potions: battlePotions,
      autoHp: _alc.autoHp,
      autoCure: _alc.autoCure,
      resist: activeResists,
      skillElement: companionPet?.element,
      mainElement: mainElement,
      weaponPotion: weaponPotionElement,
      telegraphs: true,
      heroSkills: true,
      allies: [for (final a in fightAllies) battleAlly(a)],
    )));
  }

  /// 묶음 57 #244: 루체(유니콘)와 함께면 3막에서 져도 한 번 그 자리에서 다시 일어남
  Battle _withUnicorn(Battle b) {
    if (_heroWith(PetSpecies.unicorn)) b.revives += 1;
    // 묶음 57 지역 2~5 이름 있는 장비 (숨김)
    bool worn(EquipBase x) => _armory.items.any((i) => i.base == x && _armory.isWorn(i));
    if (worn(EquipBase.uniqPhoenixCharm)) b.revives += RegionRules.phoenixCharmRevive;
    final h = _clock().hour;
    if (worn(EquipBase.uniqMoonFang) && (h >= 19 || h < 6)) b.dealMult *= 1 + RegionRules.moonFangNight;
    final w = _armory.wornIn(EquipSlot.weapon);
    if (w?.base == EquipBase.uniqGrumHammer) {
      b.dealMult *= 1 + RegionRules.grumHammerPerLevel * w!.enhance;
    }
    return b;
  }

  Foe _a3Foe(MonsterId m, A3Kind k, int lv, [RegionContent? reg]) {
    final (hpX, atkX) = switch (k) {
      A3Kind.mid => (BaldrinRules.midHp, BaldrinRules.midAtk),
      A3Kind.lamp => (BaldrinRules.lampHp, BaldrinRules.lampAtk),
      A3Kind.den => (BaldrinRules.denHp, BaldrinRules.denAtk),
      _ => (Act3Rules.fieldHp, Act3Rules.fieldAttack),
    };
    // 묶음 57: 지역 2~5는 그 지역 레벨 · 지역마다 조금 더 · 심층은 층마다 더
    final regionLv = reg == null ? Act3Rules.openLevel : Act3Rules.region(reg.region).level;
    final b = BattleRules.fieldFoe(level: Act3Rules.foeLevel(lv, regionLv), monster: m);
    var scale = reg == null ? 1.0 : RegionRules.hpScale(reg.region);
    final deep = reg != null && regionFloorNow(reg) > reg.floors.length && (k == A3Kind.floor || k == A3Kind.mid);
    if (deep) scale *= RegionRules.deepScale(regionFloorNow(reg));
    // 묶음 87 #438: 요새 층 · 중간 보스 · 숨은 보스 (심층은 그대로)
    final ri = reg?.region.index ?? 0;
    final tune = deep
        ? 1.0
        : switch (k) {
            A3Kind.floor => Act3Rules.floorTune[ri],
            A3Kind.mid => Act3Rules.midTune[ri],
            A3Kind.den => Act3Rules.hiddenTune[ri],
            _ => 1.0,
          };
    // 묶음 99 #516: 지역마다 +7% (필드 · 요새 층 · 등불 · 중간 · 숨은 보스 모두)
    final power = Act3Rules.regionPower(ri);
    return Foe(
      monster: m,
      maxHp: math.max(1, (b.maxHp * hpX * scale * tune * power).round()),
      attack: math.max(1, (b.attack * atkX * (1 + (scale - 1) / 2) * tune * power).round()),
      defense: b.defense,
      speed: b.speed,
    );
  }

  /// 장비 하나를 굴려 가방(넘치면 우편)으로
  Future<EquipItem> _a3Gear(EquipBase base, {bool rare = false, Element? element, MonsterId? monster}) async {
    final grade = EquipmentRules.rollGrade(_random, rare: rare);
    final a = _armory;
    final item = EquipItem(
      uid: 'eq${a.nextId}',
      base: base,
      grade: grade,
      // 묶음 99 #513: 3막 장비는 3막 표 · 그 몬스터가 잘 주는 능력
      extras: EquipmentRules.rollExtras(grade, _random, act: 3, monster: monster),
      element: element ?? (base == EquipBase.baldrinWeapon ? Element.light : null),
    );
    await _saveArmory(a.copyWith(nextId: a.nextId + 1));
    await _giveEquipOrMail(item, title: '저쪽 세계 전리품');
    if (BaldrinRules.uniques.contains(base) || RegionRules.all.any((r) => r.uniques.contains(base))) {
      _act3 = _act3.copyWith(found: {..._act3.found, base.name});
    }
    return item;
  }

  Future<EquipItem> _a3Normal([RegionContent? r, MonsterId? monster]) {
    final pool = r?.gear ?? Act3Rules.baldrinGear;
    return _a3Gear(pool[_random.nextInt(pool.length)], element: r?.weaponElement, monster: monster);
  }

  /// 이름 있는 장비 하나 (아직 없는 것 먼저)
  Future<EquipItem> _a3Unique(List<EquipBase> from) {
    final fresh = [
      for (final b in from)
        if (!_act3.found.contains(b.name)) b
    ];
    final pool = fresh.isEmpty ? from : fresh;
    final base = pool[_random.nextInt(pool.length)];
    return _a3Gear(base, rare: true, element: base == EquipBase.uniqTeoSpear ? Element.light : null);
  }

  /// 싸움이 끝났을 때: 이기면 경험치 · 금화 · 장비 · 동료 경험치 · 퀘스트 진행.
  /// 지면 얻은 것은 그대로, 그 지역 마을로 돌아감(화면) · 여정 기력만 쓴 만큼
  Future<Act3FightResult> finishAct3Fight(Battle battle) => _serial(() async {
        final e = _a3Enc ?? const A3Enc(kind: A3Kind.field, foes: []);
        _a3Enc = null;
        if (!battle.isOver) return const Act3FightResult(won: false);
        await keepBattleHp(battle);
        await _spendBattleBuffs();
        // 묶음 95 #482: 함께 싸운 동료 장비가 닳음 (지면 더)
        // 묶음 96 #484: 내 장비도 같은 표로 (지면 +2는 아래 _defeated에서 한 번만) · 동료는 그 절반
        final wear = Act3Rules.fightWear(e.kind.boss || e.kind == A3Kind.floor);
        await _wear(wear);
        await _wearAllies(wear + (battle.phase != BattlePhase.cleared ? RuleConstants.defeatExtraWear : 0));
        if (battle.phase != BattlePhase.cleared) {
          _cartAmbush = null; // 묶음 99 #518: 호위 싸움에서 지면 보상 없음
          await _defeated();
          _notify();
          return const Act3FightResult(won: false);
        }
        // 묶음 95 #479: 보통 싸움은 넘친 것을 결과 창 팔기 / 버리기로, 보스(중간 · 등불 · 숨은)는 우편함 그대로
        Future<Act3FightResult> win() =>
            _a3Win(e, count: battle.floors.length, extraLoot: battle.extraLoot, first: battle.floors.first.monster);
        return e.kind.boss ? win() : _battleLoot(win);
      });

  /// 이긴 뒤: 경험치 · 금화 · 장비 · 동료 경험치 · 퀘스트 진행 (실시간 · 턴제 같이)
  Future<Act3FightResult> _a3Win(A3Enc e,
      {required int count, required bool extraLoot, required MonsterId first}) async {
    final reg = RegionRules.byPlace(e.place ?? '');
    final boss = e.kind == A3Kind.mid || e.kind == A3Kind.lamp || e.kind == A3Kind.den;
    final exp0 = switch (e.kind) {
      A3Kind.mid => RuleConstants.fieldMonsterExp * BaldrinRules.midExp,
      A3Kind.lamp => RuleConstants.fieldMonsterExp * BaldrinRules.lampExp,
      A3Kind.den => RuleConstants.fieldMonsterExp * BaldrinRules.denExp,
      _ => Act3Rules.fieldExp * count,
    };
    // 묶음 66 #265: 잡는 순간의 레벨만큼 (숨김) · 묶음 98 #502: 3막은 기본값 약 40% 낮게
    // 묶음 99 #516: 경험치도 지역 배율 (금화는 아님)
    final exp = (exp0 *
            Act3Rules.expCut *
            Act3Rules.regionPower(reg?.region.index ?? 0) *
            WalkRewardRules.huntMult(player.level.level) *
            (1 + gear.exOf(ExtraRules.exp)))
        .round();
    var gold = boss
        ? BaldrinRules.bossGoldMin + _random.nextInt(BaldrinRules.bossGoldMax - BaldrinRules.bossGoldMin + 1)
        : Act3Rules.fieldGoldMin + _random.nextInt(Act3Rules.fieldGoldMax - Act3Rules.fieldGoldMin + 1);
    // 묶음 57: 흑등 상회의 빛 등불 — 이기면 금화 조금 더 (숨김)
    if (_armory.items.any((i) => i.base == EquipBase.uniqBlackLantern && _armory.isWorn(i))) {
      gold = (gold * (1 + RegionRules.blackLanternGold)).round();
    }
    // 묶음 99 #513: 장비 「금화」
    gold = (gold * (1 + gear.exOf(ExtraRules.gold))).round();
    final today = await _todayRecord();
    await _save(today.copyWith(
      gains: DailyRecord.addCounts(today.gains, {'exp': exp, Wallet.gold: gold}),
      counters: DailyRecord.addCounts(today.counters, {'act3Fight': 1, 'a3fight:${reg?.prefix ?? 'baldrin'}': 1}),
    ));
    final items = <EquipItem>[];
    final lines = <String>[];
    var tickets = 0;
    // 장비: 보통 싸움은 가끔 하나 (훔치기면 한 번 더), 보스는 더 자주
    final gearChance = switch (e.kind) {
      A3Kind.mid => 0.6,
      A3Kind.lamp || A3Kind.den => 1.0,
      _ => Act3Rules.gearDrop,
    };
    for (var k = 0; k < (extraLoot ? 2 : 1); k++) {
      if (_random.nextDouble() < gearChance * (1 + gear.exOf(ExtraRules.drop))) items.add(await _a3Normal(reg, first));
    }
    // 이름 있는 장비 (아주 드물게, 숨은 보스는 처음 한 번 꼭)
    final firstDen = e.kind == A3Kind.den && !_act3.has(reg == null ? 'denBoss' : '${reg.prefix}:hiddenBoss');
    final uChance = reg != null
        ? switch (e.kind) {
            A3Kind.lamp => RegionRules.uniqLamp,
            A3Kind.mid => RegionRules.uniqMid,
            A3Kind.den => firstDen ? 1.0 : RegionRules.uniqHidden,
            _ => 0.0,
          }
        : switch (e.kind) {
            A3Kind.lamp => BaldrinRules.uniqLamp,
            A3Kind.mid => BaldrinRules.uniqMid,
            A3Kind.den => firstDen ? 1.0 : BaldrinRules.uniqDen,
            _ => 0.0,
          };
    if (reg != null && _random.nextDouble() < uChance) {
      items.add(await _a3Unique(reg.uniques));
    } else if (reg == null && _random.nextDouble() < uChance) {
      items.add(await _a3Unique(switch (e.kind) {
        A3Kind.den => const [EquipBase.uniqWindPendant],
        A3Kind.lamp => const [EquipBase.uniqVolkHelm, EquipBase.uniqTeoSpear],
        _ => const [EquipBase.uniqVolkHelm],
      }));
    }
    // 동료 경험치 (내 레벨을 넘지 못함)
    final ups = <String, int>{};
    var s = _act3;
    for (final id in s.party) {
      final a = s.ally(id);
      if (a == null || cartAllies.contains(id)) continue;
      // 묶음 97 #485: 뒤처진 동료는 배수 (보스 3배와 곱함)
      var lv = a.level,
          xp = a.exp + Act3Rules.allyExpField * (boss ? 3 : 1) * Act3Rules.allyCatchUp(a.level, player.level.level);
      while (lv < player.level.level && xp >= Act3Rules.allyExpToNext(lv)) {
        xp -= Act3Rules.allyExpToNext(lv);
        lv++;
      }
      if (lv >= player.level.level) xp = 0;
      if (lv != a.level) ups[a.name] = lv;
      s = s.replaceAlly(a.copyWith(level: lv, exp: xp));
      // 마을 사람 동료는 함께 싸우면 친해지기 점수 (하루 쓰기 한도 안)
      if (a.story == StoryAlly.lian.name) await _npcUse(Npc.lian);
      if (a.story == StoryAlly.garen.name) await _npcUse(Npc.garen);
      // 묶음 57: 바르칸 · 포포 · 세라도 마을 사람 친해지기와 이어짐
      if (a.story == StoryAlly.barkan.name) await _npcUse(Npc.barkan);
      if (a.story == StoryAlly.popo.name) await _npcUse(Npc.popo);
      if (a.story == StoryAlly.sera.name) await _npcUse(Npc.sera);
    }
    final firstFight = !s.firstFight && first == MonsterId.goblinRaider && e.kind == A3Kind.field;
    _act3 = s.copyWith(firstFight: s.firstFight || firstFight, wins: s.wins + 1);
    // 묶음 57: 지역 2~5
    var lampNow = false;
    if (reg != null) {
      final (t, l) = await _regionAfterWin(reg, e, lines);
      tickets += t;
      lampNow = l;
    }
    // 장소·퀘스트 진행 (발드린)
    if (reg == null) {
      switch (e.kind) {
        case A3Kind.field:
          if (e.place == 'baldrin_ashplain') _sideStep(SideQuest.beacon, lines, '봉화대에 다시 불을 붙였어요');
          if (e.place == 'baldrin_wallroad') _sideStep(SideQuest.roster, lines, '무너진 돌 틈에서 신병 이름표를 찾았어요');
          if (e.place == 'baldrin_wolfhill' && !_act3.has('fur') && _random.nextDouble() < BaldrinRules.furChance) {
            _act3 = _act3.flag('fur');
            lines.add(BaldrinRules.furLine);
          }
        case A3Kind.nest:
          _sideStep(SideQuest.child, lines, '하피 둥지에서 울고 있던 아이를 구했어요');
        case A3Kind.wall:
          _act3 = _act3.flag('wallFought');
          lines.add(BaldrinRules.letterLine);
        case A3Kind.mid:
          if (_act3.quests[SideQuest.dew.name] == 1 && !_act3.has('dew')) {
            _act3 = _act3.flag('dew');
            _sideStep(SideQuest.dew, lines, '사냥개 우리 뒤 숨은 샘에서 빛 이슬을 떠 왔어요');
          }
        case A3Kind.lamp:
          final plates = _act3.has('lamp') ? BaldrinRules.plateAgain : BaldrinRules.plateFirst;
          await _grant(0, 0, {MaterialId.hollowPlate: plates}, title: '잿빛 빈 갑주 조각');
          lines.add('빈 갑주 조각 $plates개를 얻었어요');
          if (!_act3.has('dungeon')) {
            _act3 = _act3.flag('dungeon');
            tickets += BaldrinRules.dungeonTicket;
          }
          if (!_act3.has('lamp')) {
            _act3 = _act3.flag('lamp');
            tickets += BaldrinRules.lampTickets;
            final t = await _todayRecord();
            await _save(t.copyWith(
                counters: DailyRecord.addCounts(t.counters, {TitleRules.skyCounter(TitleId.baldrinLamp): 1})));
          }
        case A3Kind.den:
          if (firstDen) {
            _act3 = _act3.flag('denBoss');
            final t = await _todayRecord();
            await _save(t.copyWith(
                counters: DailyRecord.addCounts(t.counters, {TitleRules.skyCounter(TitleId.windMemory): 1})));
          }
        case A3Kind.floor || A3Kind.event:
          break;
      }
    }
    // 묶음 92 #459 · 묶음 93 #467: 3막 등불 보스 · 숨은 보스 — 처음 쓰러뜨리면 진화의 돌 1개, 다시면 가끔
    if (e.kind == A3Kind.lamp || e.kind == A3Kind.den) {
      final k = '${e.kind == A3Kind.lamp ? 'evoLamp' : 'evoDen'}:${reg?.prefix ?? 'baldrin'}';
      final first = !_act3.has(k);
      // 묶음 93 #466: 등불 보스는 쓰러뜨릴 때마다 그 지역 속성 보석 (처음 3개 · 다시 1~2개)
      if (e.kind == A3Kind.lamp) {
        final gem = Materials.elementGem(PetEvoRules.lampGemElement(reg?.weaponElement));
        final n = first
            ? PetEvoRules.lampGemFirst
            : PetEvoRules.lampGemMin + _random.nextInt(PetEvoRules.lampGemMax - PetEvoRules.lampGemMin + 1);
        await _grant(0, 0, {gem: n}, title: Materials.info(gem).name);
        lines.add('${Materials.info(gem).name} $n개를 얻었어요');
      }
      // 묶음 94 #474: 숨은 보스는 독 보석 (처음 3개 · 다시 1~2개)
      if (e.kind == A3Kind.den) {
        final gem = Materials.elementGem(PetEvoRules.denGemElement);
        final n = first
            ? PetEvoRules.denGemFirst
            : PetEvoRules.denGemMin + _random.nextInt(PetEvoRules.denGemMax - PetEvoRules.denGemMin + 1);
        await _grant(0, 0, {gem: n}, title: Materials.info(gem).name);
        lines.add('${Materials.info(gem).name} $n개를 얻었어요');
      }
      if (first || _random.nextDouble() < PetEvoRules.lampAgain) {
        if (first) _act3 = _act3.flag(k);
        await _giveEvoStone('진화의 돌');
        lines.add('진화의 돌을 얻었어요');
      }
    }
    if (tickets > 0) _act3 = _act3.copyWith(tickets: _act3.tickets + tickets);
    // 묶음 98 #505 · 99 #518: 이기면 「또는 걸어서」 막대를 조금 (보스는 더) · 단서 ① 중간 보스 · ② 필드 낡은 이정표
    var roadGot = 0;
    if (_roadOpen) {
      roadGot = switch (e.kind) {
        A3Kind.floor => Act3Rules.roadFloorWin,
        A3Kind.mid => Act3Rules.roadMidWin,
        A3Kind.den => Act3Rules.roadDenWin,
        A3Kind.lamp => Act3Rules.roadLampWin,
        _ => Act3Rules.roadFieldWin,
      };
      _addRoad(Act3Rules.srcFight, roadGot);
      if (e.kind == A3Kind.mid) _findClue(Act3Rules.clueStory);
      final place = e.place;
      if (!e.kind.boss && e.kind != A3Kind.floor && place != null && !clueFound(Act3Rules.clueSearch)) {
        final roll = 'clueRoll:$place:$_a3Day';
        if (!_act3.has(roll)) {
          _act3 = _act3.flag(roll);
          if (_random.nextDouble() < Act3Rules.clueSearchChance) {
            _findClue(Act3Rules.clueSearch);
            lines.add('낡은 이정표를 찾았어요 · 길의 단서');
          }
        }
      }
    }
    // 마차 호위에서 돌아와 붙은 싸움을 이기면 금화 더
    if (_cartAmbush case final bonus?) {
      _cartAmbush = null;
      await _grant(bonus, 0, const {}, title: '마차 호위');
      lines.add('수레를 지켜 냈어요 · 금화 +$bonus');
    }
    // 묶음 97 #488: 책장 · 조각 (보통 싸움 = 책장 · 밤 그림자 걸음, 보스 = 유성 베기, 요새 층 · 등불 = 수호의 맹세)
    final book = <MaterialId, int>{};
    if (e.kind.boss) {
      _bossBookDrops(book);
    } else {
      _fieldBookDrops(book);
    }
    if (e.kind == A3Kind.floor) _addDrop(book, MaterialId.shardGuardOath, BookDropRules.floorGuard);
    if (e.kind == A3Kind.lamp) _addDrop(book, MaterialId.shardGuardOath, BookDropRules.lampGuard);
    if (book.isNotEmpty) {
      await _grant(0, 0, book);
      lines.addAll(_bookLines(book));
    }
    await _saveAct3();
    await gainMastery(Mastery.combat, MasteryRules.fieldWin);
    _notify();
    return Act3FightResult(
      won: true,
      exp: exp,
      gold: gold,
      items: items,
      allyLevels: ups,
      firstFight: firstFight,
      lines: lines,
      tickets: tickets,
      lamp: lampNow || (reg == null && e.kind == A3Kind.lamp && tickets >= BaldrinRules.lampTickets),
      road: roadGot,
    );
  }

  /// 동료 다음 레벨까지 경험치
  int allyExpToNext(AllyData a) => Act3Rules.allyExpToNext(a.level);

  Future<void> _saveAct3() => _saveJson(AppController._act3Key, _act3.toJson());
}
