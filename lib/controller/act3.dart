part of '../app_controller.dart';

/// 3막 필드 싸움 결과
/// 마차 임무 결과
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

  /// 이 싸움으로 채운 길 (걸음)
  final int road;

  /// 이야기 한 줄 (은빛 털 · 편지 · 퀘스트 진행 등)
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

/// 3막 다리 너머 탐험: 틀.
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

  /// 처음 다리를 건너는 장면을 볼 때 (예전 Lv.21 이상 결말 계정도 다음에 다리를 누르면)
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

  /// 새로 온 동료인지 (모집으로 온 모험가 · 지역에서 합류한 이야기 동료)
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
      // #554 지난 지역에 있는 동안 걸은 걸음은 여정 기력으로 쌓지 않음 (돌아와도 안 참)
      final past = inPastRegion;
      final rem = past ? s.energyRem : s.energyRem + delta;
      var add = past ? 0 : rem ~/ Act3Rules.energyStepUnit * Act3Rules.energyPerStep;
      // 아스트라(페가수스)와 걸으면 여정 기력이 조금 더 (숨김)
      if (add > 0 && _heroWith(PetSpecies.pegasus)) add += (add * PetRules.pegasusEnergy).ceil();
      // 길드 Lv.5 → 함께 걸으면 조금 더 (숨김)
      if (add > 0 && guildEnergyBonus > 0) add += (add * guildEnergyBonus).ceil();
      // 나오미의 순례 지팡이를 들고 걸으면 조금 더 (숨김)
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
    final i = _act3.farIndex + 1;
    final next = i < Act3Rules.regions.length ? Act3Rules.regions[i] : null;
    return (
      steps: _act3.roadSteps,
      need: Act3Rules.roadSteps,
      next: next,
      levelOk: next != null && player.level.level >= next.level,
    );
  }

  RegionInfo get currentRegion => Act3Rules.regions[_act3.region.clamp(0, 4)];

  /// 가장 멀리 간 지역 (길 · 단서 · 마차는 이 지역 것)
  RegionInfo get frontRegion => Act3Rules.regions[_act3.farIndex.clamp(0, 4)];

  /// #554 지난 지역에 다녀오는 중 (3막을 끝내기 전만 — 끝난 뒤엔 모든 지역을 자유롭게)
  bool get inPastRegion => !act3Done && _act3.region < _act3.farIndex;

  // ───────────── 길의 단서 3개 (또는 걸어서 2만 보) · 마차 임무

  /// 다음 지역 길이 남아 있는지 (마지막 지역이면 길이 없음)
  bool get _roadOpen => _act3.opened && road.next != null;

  /// 지금 지역에서 찾은 단서 (1 이야기 · 2 탐색 · 3 마차)
  String _clueKey(int n, [Region? r]) => 'clue:${(r ?? frontRegion.id).name}:$n';
  bool clueFound(int n, [Region? r]) => _act3.has(_clueKey(n, r));
  int get cluesFound => [for (var n = 1; n <= Act3Rules.clueCount; n++) if (clueFound(n)) n].length;

  /// 단서 하나를 찾음 — 셋 다 모이면 큰 알림 한 번
  void _findClue(int n) {
    // #554 지난 지역에서 한 일은 지금 지역 길을 채우지 않음
    if (!_roadOpen || clueFound(n) || inPastRegion) return;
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
    // #554 지난 지역 싸움은 「또는 걸어서」를 채우지 않음 (걸음 · 마차는 그대로)
    if (inPastRegion && src == Act3Rules.srcFight) return;
    final log = _act3.roadDay == _a3Day ? {..._act3.roadLog} : <String, int>{};
    log[src] = (log[src] ?? 0) + n;
    _act3 = _act3.copyWith(roadSteps: _act3.roadSteps + n, roadDay: _a3Day, roadLog: log);
  }

  /// 지금 계정: 처음 한 번 — 이미 쓰러뜨린 중간 보스면 단서 ①, 걸음은 0부터
  void _clueStart() {
    if (_act3.has('clue99') || !_act3.opened) return;
    final reg = RegionRules.of(frontRegion.id);
    final midDone = reg == null
        ? _act3.floorBest > 3 || baldrinLit
        : regionFloorNow(reg) > 3 || regionLit(frontRegion.id);
    _act3 = _act3.copyWith(roadSteps: 0).flag('clue99');
    if (midDone && road.next != null) _act3 = _act3.flag(_clueKey(Act3Rules.clueStory));
  }

  // ───────────── 마차 임무 (탐색 · 호위)

  int get cartGold => Act3Rules.cartGold(_act3.farIndex);
  int get cartRunsToday => _act3.cartDay == _a3Day ? _act3.cartRuns : 0;
  Map<String, Object?>? get cartJob => _act3.cartJob;
  bool get cartAway => _act3.cartJob != null;
  DateTime? get cartReadyAt => switch (_act3.cartJob?['readyAt']) {
        final String t => DateTime.tryParse(t),
        _ => null,
      };
  bool get cartReady => cartAway && !(cartReadyAt?.isAfter(_clock()) ?? false);
  String? get cartKind => _act3.cartJob?['kind'] as String?;

  /// 마차 임무 · 마을 게시판 호위(#575)에 나가 있는 동료 (돌아올 때까지 3막 싸움 · 훈련 · 마차에 못 씀)
  Set<String> get cartAllies => {
        ...((_act3.cartJob?['allies'] as List?) ?? const []).map((e) => '$e'),
        ...escortAllies.keys,
      };

  /// 지금 보낼 수 있는지 (이유가 있으면 그 줄)
  String? cartBlock(String kind, List<String> allies) {
    if (!_act3.opened) return '3막에서 쓸 수 있어요';
    if (cartAway) return '마차가 아직 돌아오지 않았어요';
    if (cartRunsToday >= Act3Rules.cartPerDay) return '오늘 마차는 다 썼어요 · 내일 또';
    final need = kind == 'explore' ? 1 : 2;
    if (allies.isEmpty || allies.length > need) return kind == 'explore' ? '동료 한 명을 골라요' : '동료를 한두 명 골라요';
    if (allies.any(escortAllies.containsKey)) return '호위 의뢰에 나간 동료예요';
    if (allies.any(allyInTraining)) return '훈련 중인 동료예요';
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
            'region': _act3.farIndex,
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
        final ri = ((job['region'] as num?) ?? _act3.farIndex).toInt();
        final lines = <String>[];
        var gold = 0;
        final mats = <MaterialId, int>{};
        EquipItem? gear;
        var clue = false, hidden = false, ambush = false;
        _act3 = _act3.copyWith(clearCartJob: true);
        if (kind == 'explore') {
          // 단서 ③ (아직 없으면 높은 확률)
          if (ri == _act3.farIndex && _roadOpen && !clueFound(Act3Rules.clueCart) &&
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
          // 걸음 의뢰 → 마차 호위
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
        // #578 보낸 동료마다 경험치 (숫자 없이 「○○이 조금 더 강해졌어요」)
        final allies = [for (final e in (job['allies'] as List?) ?? const []) '$e'];
        lines.addAll(_cartAllyExp(allies, kind == 'explore' ? Act3Rules.cartExploreExp : Act3Rules.cartEscortExp));
        if (ambush) _cartAmbushAllies = allies;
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
  void dropCartAmbush() {
    _cartAmbush = null;
    _cartAmbushAllies = const [];
  }

  /// #578 마차 · 마을 게시판 호위에서 돌아온 동료 경험치 ([share] = 한 레벨 몫의 비율). 결과 줄을 돌려줌.
  /// 저장은 부른 쪽이 _saveAct3 로
  List<String> _cartAllyExp(List<String> ids, double share) {
    final out = <String>[];
    for (final id in ids) {
      final a = _act3.ally(id);
      if (a == null) continue;
      final gain = (Act3Rules.allyExpToNext(a.level) * share * Act3Rules.allyCatchUp(a.level, player.level.level)).round();
      if (gain <= 0) continue;
      final b = _allyGrow(a, gain);
      if (b.level == a.level && b.exp == a.exp && b.bank == a.bank) continue;
      _act3 = _act3.replaceAlly(b);
      out.add('${josa(a.name, '이/가')} 조금 더 강해졌어요');
    }
    return out;
  }

  /// 광고로 모집권 (하루 1장)
  bool get canAdTicket => adsReady && act3Open && _act3.adDay != _a3Day;

  /// 오늘 광고 모집권을 이미 받았는지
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

  Future<void> _saveAct3() => _saveJson(AppController._act3Key, _act3.toJson());
}
