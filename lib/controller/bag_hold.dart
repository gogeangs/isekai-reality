part of '../app_controller.dart';

/// 가방이 가득해 들어가지 못한 것은 모두 우편함으로 (「가방이 가득 찼어요」 창 없음).
/// 칸이 줄어 넘친 것도 가장 최근에 얻은 것부터 우편함으로 — 어떤 길로 얻어도 가방은 칸을 넘지 않는다.
extension BagHoldOps on AppController {
  /// 가방이 가득해 우편함에 맡긴 것 수 (띠를 띄우고 0으로)
  int takeBagMailed() {
    final n = _bagMailed;
    _bagMailed = 0;
    return n;
  }

  int get pendingBagMailed => _bagMailed;

  /// 가방 칸이 줄어 우편함에 넣은 것 수 (띠를 띄우고 0으로)
  int takeBagShrunk() {
    final n = _bagShrunk;
    _bagShrunk = 0;
    return n;
  }

  int get pendingBagShrunk => _bagShrunk;

  // ───────────── 낡은 책장 · 희귀 스킬북 조각

  /// 행운의 손 (몬스터가 물건을 더 자주) — 귀한 재료 확률에 더함
  double get luckyHandBonus {
    final lv = commonLevel(JobSkill.bookLuckyHand);
    return lv > 0 ? JobRules.luckyHandBonus(lv) : 0;
  }

  void _addDrop(Map<MaterialId, int> mats, MaterialId m, double chance, [int n = 1]) {
    if (JobRules.isShard(m)) {
      // 조각은 책마다 하루 1장 (그날 이미 얻었으면 더 안 나옴 · 화면 표시 없음)
      if (!_shardOpen(m) || (mats[m] ?? 0) > 0) return;
      n = BookDropRules.shardPerDay;
    }
    if (_random.nextDouble() < chance) mats[m] = (mats[m] ?? 0) + n;
  }

  /// 시험용: [m] 을 확률 1로 [tries]번 굴려 실제로 얻은 수 (하루 한도 확인)
  @visibleForTesting
  Future<int> debugShardRolls(MaterialId m, int tries) async {
    var got = 0;
    for (var i = 0; i < tries; i++) {
      final mats = <MaterialId, int>{};
      _addDrop(mats, m, 1.0);
      if (mats.isEmpty) continue;
      await _grant(0, 0, mats);
      got += mats[m]!;
    }
    return got;
  }

  /// 오늘(게임 날짜) 이 조각을 아직 안 얻었는지
  bool _shardOpen(MaterialId m) {
    if (_history.isEmpty || _history.last.dayKey != DailyRecord.dayKeyOf(_clock())) return true;
    return (_history.last.gains[m.name] ?? 0) < BookDropRules.shardPerDay;
  }

  /// 필드 싸움 (1막 사냥 · 3막 필드 · 원정): 책장 가끔 · 밤이면 그림자 걸음 조각
  void _fieldBookDrops(Map<MaterialId, int> mats) {
    _addDrop(mats, MaterialId.oldPage, BookDropRules.fieldPage);
    if (BookDropRules.isNight(_clock())) _addDrop(mats, MaterialId.shardShadowStep, BookDropRules.nightShadow);
  }

  /// 보스 싸움: 유성 베기 조각
  void _bossBookDrops(Map<MaterialId, int> mats) => _addDrop(mats, MaterialId.shardMeteor, BookDropRules.bossMeteor);

  /// 결과 줄 (「낡은 책장 1장을 얻었어요」)
  List<String> _bookLines(Map<MaterialId, int> got) => [
        for (final e in got.entries)
          if (e.key == MaterialId.oldPage || e.key.name.startsWith('shard'))
            '${Materials.info(e.key).name} ${e.value}장을 얻었어요',
      ];

  // ───────────── 가방이 가득할 때 보통 전투 보상은 결과 창에서 팔기 / 버리기

  /// 고르지 않고 넘겨서 저절로 판 것 (개수 · 금화). 띠를 띄우고 0으로
  ({int count, int gold}) takeBagSold() {
    final r = (count: _bagSoldN, gold: _bagSoldGold);
    _bagSoldN = 0;
    _bagSoldGold = 0;
    return r;
  }

  int get pendingBagSold => _bagSoldN;

  /// 보통 전투 보상을 주는 동안 넘친 것을 모은다 (보스 · 의뢰 · 가게 · 선물은 부르지 않음 → 우편함)
  Future<T> _battleLoot<T>(Future<T> Function() f) async {
    if (_sinkMats != null) return f();
    _sinkMats = {};
    _sinkEquips = [];
    try {
      return await f();
    } finally {
      final rest = _restOf(_sinkMats!, _sinkEquips!);
      _sinkMats = null;
      _sinkEquips = null;
      if (rest != null) {
        // 앞 결과 창에서 고르지 않은 것이 남았으면 (드묾) 합친다
        final old = _battleRest;
        if (old == null) {
          _battleRest = rest;
        } else {
          final m = {...old.mats};
          rest.mats.forEach((k, v) => m[k] = (m[k] ?? 0) + v);
          _battleRest = _restOf(m, [...old.equips, ...rest.equips]);
        }
      }
    }
  }

  /// 원정 하나를 정하는 동안 넘친 것 (원정 기록에 붙인다)
  Future<BagRest?> _expeditionLoot(Future<void> Function() f) async {
    final outerM = _sinkMats, outerE = _sinkEquips;
    _sinkMats = {};
    _sinkEquips = [];
    try {
      await f();
      return _restOf(_sinkMats!, _sinkEquips!);
    } finally {
      _sinkMats = outerM;
      _sinkEquips = outerE;
    }
  }

  BagRest? _restOf(Map<String, int> mats, List<EquipItem> equips) {
    final m = {
      for (final e in mats.entries)
        if (e.value > 0) e.key: e.value
    };
    if (m.isEmpty && equips.isEmpty) return null;
    return BagRest(mats: m, equips: List.unmodifiable(equips), gold: _restGold(m, equips));
  }

  /// 잡화상에 팔 때와 같은 값 (미리 보이는 값 그대로)
  int _restGold(Map<String, int> mats, List<EquipItem> equips) {
    var g = 0;
    mats.forEach((k, v) {
      if (EggGrade.ofKey(k) case final e?) {
        g += e.price * v;
      } else if (k.startsWith('item:')) {
        final it = _shopItemNamed(k.substring(5));
        if (it != null) g += _sellPreview(_abacus(tradeGold(v * BagRules.itemPrice(it))));
      } else if (Materials.byName(k) case final m?) {
        g += _sellPreview(_abacus(tradeGold(v * BagRules.materialPrice(m))));
      }
    });
    for (final e in equips) {
      g += _sellPreview(_abacus(tradeGold(BagRules.equipPrice(e))));
    }
    return g;
  }

  /// 방금 끝난 보통 전투에서 가방에 못 들어간 것 (결과 창 팔기 / 버리기, 없으면 null)
  BagRest? get battleRest => _battleRest;

  /// 「모두 팔기」: 받은 금화
  Future<int> sellBattleRest() => _serial(() => _sellRest(auto: false));

  /// 「버리기」 (한 번 더 눌렀을 때)
  Future<void> discardBattleRest() => _serial(() async {
        _battleRest = null;
        _notify();
      });

  /// 결과 창을 고르지 않고 닫음 → 팔기 + 위 알림
  Future<int> settleBattleRest() => _serial(() => _sellRest(auto: true));

  Future<int> _sellRest({required bool auto}) async {
    final r = _battleRest;
    if (r == null) return 0;
    _battleRest = null;
    await _creditRest(r, auto: auto);
    _notify();
    return r.gold;
  }

  Future<void> _creditRest(BagRest r, {required bool auto}) async {
    if (r.gold > 0) {
      final today = await _todayRecord();
      await _save(today.copyWith(gains: DailyRecord.addCounts(today.gains, {Wallet.gold: r.gold})));
    }
    if (auto) {
      _bagSoldN += r.count;
      _bagSoldGold += r.gold;
    }
  }

  /// 원정에서 넘친 것 (그 원정 결과 창, 없으면 null)
  BagRest? expeditionRest(Expedition ex) {
    final e = _latestExpedition(ex);
    return _restOf(e.over, e.overEquips);
  }

  /// 원정 결과 창 「모두 팔기」 · 「버리기」. 넘기면([auto]) 팔기 + 위 알림
  Future<int> settleExpeditionRest(Expedition ex, {bool sell = true, bool auto = false}) => _serial(() async {
        final e = _latestExpedition(ex);
        final r = _restOf(e.over, e.overEquips);
        if (r == null) return 0;
        _vitals = _vitals.copyWith(expeditions: [
          for (final x in _vitals.expeditions)
            x.spawnId == e.spawnId && x.petUid == e.petUid ? x.copy(clearOver: true) : x,
        ]);
        await _saveVitals();
        if (sell) await _creditRest(r, auto: auto);
        _notify();
        return sell ? r.gold : 0;
      });

  ShopItem? _shopItemNamed(String name) {
    for (final it in ShopItem.values) {
      if (it.name == name) return it;
    }
    return null;
  }

  /// 가방 칸을 쓰는 선물인지 (재료 · 잡화상 물건 · 알 · 공방 물약). 걸음 주머니는 우편으로만 (#567)
  bool _bagKey(String k) =>
      EggGrade.ofKey(k) != null ||
      k.startsWith('item:') ||
      k.startsWith('alc:') ||
      Materials.byName(k) != null;

  int _haveOf(String k) {
    if (EggGrade.ofKey(k) != null) return 0;
    if (k.startsWith('item:')) {
      final it = _shopItemNamed(k.substring(5));
      return it == null ? 0 : bagCount(it);
    }
    if (k.startsWith('alc:')) return _alc.potions[k.substring(4)] ?? 0;
    final m = Materials.byName(k);
    return m == null ? 0 : player.materialExact(m);
  }

  /// 지금 가방에 들어가는 만큼([fit])과 남는 것([rest])으로 나눈다.
  /// 이미 있는 칸에 쌓이는 것은 칸을 더 쓰지 않는다. 알은 하나에 한 칸.
  ({Map<String, int> fit, Map<String, int> rest}) _splitBag(Map<String, int> incoming) {
    final fit = <String, int>{};
    final rest = <String, int>{};
    var free = bagFree;
    for (final e in incoming.entries) {
      if (e.value <= 0) continue;
      if (e.key == 'pouch') {
        fit[e.key] = e.value; // 칸을 쓰지 않음 (_giveBag 가 우편으로)
        continue;
      }
      final egg = EggGrade.ofKey(e.key) != null;
      final have = _haveOf(e.key);
      final room = egg || have == 0 ? 0 : BagRules.stacks(have) * BagRules.stackMax - have;
      var take = math.min(room, e.value);
      var left = e.value - take;
      while (left > 0 && free > 0) {
        final n = egg ? 1 : math.min(BagRules.stackMax, left);
        take += n;
        left -= n;
        free--;
      }
      if (take > 0) fit[e.key] = take;
      if (left > 0) rest[e.key] = left;
    }
    return (fit: fit, rest: rest);
  }

  /// 가방에 넣는다 (칸은 이미 확인했다)
  Future<void> _giveBag(Map<String, int> g) async {
    if (g.isEmpty) return;
    final mats = <MaterialId, int>{};
    final counters = <String, int>{};
    final eggs = <EggGrade>[];
    var a = _alc;
    var alc = false;
    var pouch = 0;
    g.forEach((k, v) {
      if (v <= 0) return;
      if (k == 'pouch') {
        pouch += v;
        return;
      }
      if (EggGrade.ofKey(k) case final g?) {
        eggs.addAll(List.filled(v, g));
      } else if (k.startsWith('item:')) {
        if (_shopItemNamed(k.substring(5)) case final it?) {
          final gk = TownRules.giftKey(it);
          counters[gk] = (counters[gk] ?? 0) + v;
        }
      } else if (k.startsWith('alc:')) {
        a = a.add(k.substring(4), v);
        alc = true;
      } else if (Materials.byName(k) case final m?) {
        mats[m] = (mats[m] ?? 0) + v;
      }
    });
    if (mats.isNotEmpty || counters.isNotEmpty) {
      final today = await _todayRecord();
      await _save(today.copyWith(
        gains: mats.isEmpty ? null : DailyRecord.addCounts(today.gains, HuntReward.ledger(materials: mats)),
        counters: counters.isEmpty ? null : DailyRecord.addCounts(today.counters, counters),
      ));
    }
    if (alc) await _saveAlc(a);
    if (pouch > 0) await _addPouchMail(pouch);
    if (eggs.isNotEmpty) {
      final p = _pets;
      await _savePets(p.copyWith(
        eggs: [
          ...p.eggs,
          for (final (n, g) in eggs.indexed)
            PetEgg(id: 'egg${p.nextId + n}', source: 'mail', element: mainElement?.name, grade: g),
        ],
        nextId: p.nextId + eggs.length,
        firstEggFound: true,
      ));
      _newEgg = _pets.farewellDone;
    }
  }

  /// 들어가는 만큼 넣고, 남는 것은 우편함에 맡긴다. 넣은 것을 돌려준다
  Future<Map<String, int>> _admitBag(Map<String, int> g, {String? title}) async {
    // #567 걸음 주머니는 칸을 쓰지 않고 우편 한 통으로
    final pouch = g['pouch'] ?? 0;
    if (pouch > 0) {
      await _addPouchMail(pouch);
      g = {...g}..remove('pouch');
    }
    final s = _splitBag(g);
    await _giveBag(s.fit);
    await _bagOverflowTo(s.rest, title: title);
    return s.fit;
  }

  /// 가방에 들어가지 못한 것: 우편함으로 (창 없음).
  /// 보통 전투 보상을 모으는 중이면 우편함 대신 결과 창 팔기 / 버리기로
  Future<void> _bagOverflowTo(Map<String, int> rest, {String? title, List<EquipItem> equips = const []}) async {
    final toMail = {
      for (final e in rest.entries)
        if (e.value > 0) e.key: e.value,
    };
    if (toMail.isEmpty && equips.isEmpty) return;
    if (_sinkMats != null) {
      toMail.forEach((k, v) => _sinkMats![k] = (_sinkMats![k] ?? 0) + v);
      _sinkEquips!.addAll(equips);
      return;
    }
    await _mailBagRest(toMail, equips: equips, title: title);
    _notify();
  }

  /// 가방이 가득해 우편함에 맡긴다 (사라지지 않음, 자리가 나면 받기)
  Future<void> _mailBagRest(Map<String, int> gifts,
      {List<EquipItem> equips = const [], String? title, bool shrunk = false}) async {
    final now = _clock();
    await _sendMail(MailItem(
      id: 'bag_${now.microsecondsSinceEpoch}_${_mail.sent.length}',
      kind: MailKind.letter,
      from: MailRules.operator,
      title: title ?? (shrunk ? '가방 칸이 줄어 맡아 둔 것' : '가방이 가득해 맡아 둔 것'),
      body: shrunk
          ? '늘어났던 가방 칸이 줄어서 넘친 것을 우편함에 맡아 두었어요. '
              '가방에 자리를 만든 뒤 받아 가세요.'
          : '가방이 가득 차서 우편함에 맡아 두었어요. '
              '가방에 자리를 만든 뒤 받아 가세요.',
      gifts: gifts,
      equips: equips,
      sentAt: now,
    ));
    if (shrunk) {
      _bagShrunk += gifts.length + equips.length;
    } else {
      _bagMailed += gifts.length + equips.length;
    }
  }

  /// 장비 보상 (마을 사람 특별 보상 · 유품 · 왕관): 칸이 없으면 우편함에
  Future<bool> _giveEquipOrMail(EquipItem item, {String? title}) async {
    if (bagFree > 0) {
      final a = _armory;
      await _saveArmory(a.copyWith(items: [...a.items, item]));
      return true;
    }
    if (_sinkEquips != null) {
      _sinkEquips!.add(item);
      return false;
    }
    await _mailBagRest(const {}, equips: [item], title: title);
    _notify();
    return false;
  }

  /// 시험용: 선물을 가방에 넣어 본다 (남는 것은 우편함으로)
  @visibleForTesting
  Future<Map<String, int>> admitBagForTest(Map<String, int> g) => _admitBag(g);

  // ───────────── 가방은 어떤 길로 얻어도 칸을 넘지 않는다

  /// 지금 가방에 든 것 (가방 화면 칸 열쇠와 같은 꼴: m: · i: · p: · g: · e: · pouch). 알 · 장비는 하나씩
  Map<String, int> _bagNow() {
    final out = <String, int>{};
    player.materials.forEach((m, v) {
      if (v > 0) out['m:${m.name}'] = v;
    });
    for (final i in TownRules.bagItems) {
      final n = bagCount(i);
      if (n > 0) out['i:${i.name}'] = n;
    }
    _alc.potions.forEach((k, v) {
      if (v > 0) out['p:$k'] = v;
    });
    if (_pets.farewellDone) {
      for (final e in _pets.eggs) {
        if (e.incubatedAt == null) out['g:${e.id}'] = 1;
      }
    }
    for (final e in _armory.items) {
      if (!_armory.isWorn(e)) out['e:${e.uid}'] = 1;
    }
    return out;
  }

  /// 칸을 넘었으면 가장 최근에 얻은 것부터 우편함으로 (예전 창에 맡겨 둔 것도 우편함으로).
  /// 일이 하나 끝날 때마다(잠금 안) 부른다. 넘친 까닭이 새로 얻은 것이면 「가방이 가득해…」,
  /// 칸이 줄어서면 「가방 칸이 줄어…」 띠
  Future<void> _settleBag() async {
    if (!_ready || _needsAwakening || _settlingBag) return;
    _settlingBag = true;
    try {
      // 켤 때 한 번: 예전 「가방이 가득 찼어요」 창에 맡겨 둔 것
      if (_bag.hold.isNotEmpty) {
        final h = _bag.hold;
        _bag = _bag.copyWith(hold: const {});
        await _saveJson(AppController._bagKey, _bag.toJson());
        await _mailBagRest(h);
      }
      final now = _bagNow();
      final snap = _bagSnap ?? now;
      final order = {..._bag.order};
      var seq = order.values.fold<int>(0, (m, v) => v > m ? v : m);
      final fresh = <String>{};
      var changed = false;
      for (final e in now.entries) {
        if (e.value > (snap[e.key] ?? 0)) {
          order[e.key] = ++seq;
          fresh.add(e.key);
          changed = true;
        } else if (!order.containsKey(e.key)) {
          // 예전 기록: 가방 화면이 기억한 차례 (그보다 앞)
          order[e.key] = bagOrderOf(e.key) - (1 << 30);
          changed = true;
        }
      }
      final before = order.length;
      order.removeWhere((k, _) => !now.containsKey(k));
      if (order.length != before) changed = true;
      var over = bagUsed - bagCapacity;
      final take = <String, int>{};
      if (over > 0) {
        final keys = order.keys.toList()
          ..sort((a, b) {
            final d = order[b]!.compareTo(order[a]!);
            return d != 0 ? d : b.compareTo(a);
          });
        for (final k in keys) {
          if (over <= 0) break;
          final v = now[k] ?? 0;
          if (v <= 0) continue;
          if (k.startsWith('g:') || k.startsWith('e:')) {
            take[k] = 1;
            over--;
            continue;
          }
          var left = v;
          while (over > 0 && left > 0) {
            final part = left - (BagRules.stacks(left) - 1) * BagRules.stackMax;
            take[k] = (take[k] ?? 0) + part;
            left -= part;
            over--;
          }
        }
      }
      if (take.isNotEmpty) await _bagTakeOut(take, shrunk: !take.keys.any(fresh.contains));
      if (changed || take.isNotEmpty) {
        _bag = _bag.copyWith(order: {
          for (final e in order.entries)
            if (now.containsKey(e.key) && (now[e.key]! - (take[e.key] ?? 0)) > 0) e.key: e.value,
        });
        await _saveJson(AppController._bagKey, _bag.toJson());
      }
      _bagSnap = take.isEmpty ? now : _bagNow();
    } finally {
      _settlingBag = false;
    }
  }

  /// 가방에서 빼서 우편함 한 통으로
  Future<void> _bagTakeOut(Map<String, int> take, {required bool shrunk}) async {
    final spends = <String, int>{};
    final drops = <String, int>{};
    final gifts = <String, int>{};
    final eggIds = <String>{};
    final eqIds = <String>{};
    var a = _alc;
    var pouch = 0;
    void gift(String k, int n) => gifts[k] = (gifts[k] ?? 0) + n;
    take.forEach((k, n) {
      if (k.startsWith('m:')) {
        spends[k.substring(2)] = n;
        gift(k.substring(2), n);
      } else if (k.startsWith('i:')) {
        if (_shopItemNamed(k.substring(2)) case final it?) {
          drops[TownRules.dropKey(it)] = n;
          gift('item:${it.name}', n);
        }
      } else if (k.startsWith('p:')) {
        a = a.add(k.substring(2), -n);
        gift('alc:${k.substring(2)}', n);
      } else if (k == 'pouch') {
        pouch = n;
        gift('pouch', n);
      } else if (k.startsWith('g:')) {
        eggIds.add(k.substring(2));
      } else if (k.startsWith('e:')) {
        eqIds.add(k.substring(2));
      }
    });
    if (spends.isNotEmpty || drops.isNotEmpty) {
      final today = await _todayRecord();
      await _save(today.copyWith(
        spends: spends.isEmpty ? null : DailyRecord.addCounts(today.spends, spends),
        counters: drops.isEmpty ? null : DailyRecord.addCounts(today.counters, drops),
      ));
    }
    if (!identical(a, _alc)) await _saveAlc(a);
    if (pouch > 0) await _saveGather(_gather.copyWith(pouches: math.max(0, _gather.pouches - pouch)));
    if (eggIds.isNotEmpty) {
      for (final e in _pets.eggs) {
        if (eggIds.contains(e.id)) gift(e.grade.key, 1);
      }
      await _savePets(_pets.copyWith(eggs: [
        for (final e in _pets.eggs)
          if (!eggIds.contains(e.id)) e
      ]));
    }
    final equips = [
      for (final e in _armory.items)
        if (eqIds.contains(e.uid)) e
    ];
    if (equips.isNotEmpty) {
      await _saveArmory(_armory.copyWith(items: [
        for (final e in _armory.items)
          if (!eqIds.contains(e.uid)) e
      ]));
    }
    await _mailBagRest(gifts, equips: equips, shrunk: shrunk);
  }

  /// 일이 끝난 뒤 가방 맞추기 (실패해도 일은 그대로)
  Future<void> _settleBagQuiet() async {
    try {
      await _settleBag();
    } catch (_) {}
  }

  /// 시험용: 가방 넣기 함수를 거치지 않고 재료를 바로 더한다 (예전에 칸을 넘기던 길 흉내)
  @visibleForTesting
  Future<void> gainRawForTest(Map<String, int> gains) => _serial(() async {
        final today = await _todayRecord();
        await _save(today.copyWith(gains: DailyRecord.addCounts(today.gains, gains)));
      });

  /// 시험 · 화면: 가방을 지금 맞춘다 (칸이 줄었을 때 등)
  Future<void> settleBag() => _serial(() async {});
}

/// 가방이 가득해 들어가지 못한 보통 전투 보상 (재료 · 알 · 물건 → 수, 장비) · 파는 값
class BagRest {
  const BagRest({required this.mats, required this.equips, required this.gold});

  final Map<String, int> mats;
  final List<EquipItem> equips;
  final int gold;

  /// 고르지 않고 넘겨서 판 뒤 위 알림
  static String soldNotice(int count, int gold) => '가방이 가득해 $count개를 팔았어요 · 금화 ${comma(gold)}';

  /// 남은 수 (재료는 개수, 장비는 하나씩)
  int get count => mats.values.fold<int>(0, (a, b) => a + b) + equips.length;
}
