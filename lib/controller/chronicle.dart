part of '../app_controller.dart';

/// 싸움 하나 (연대기)
class _ChronFight {
  const _ChronFight(this.key, this.slot);
  final String key;
  final int slot;
}

/// 건네기 결과
enum ChronGiveResult { ok, short, done, closed }

/// 묶음 102 #531: 에르바르드 연대기 1~3편 — 장 흐름 · 장면 · 걸음 · 건네기 · 싸움 · 보상 · 운영자 스위치
extension ChronicleOps on AppController {
  ChronicleState get chronicle => _chron;

  Future<void> _saveChron() => _saveJson(AppController._chronKey, _chron.toJson());

  /// 운영자 스위치로 열린 편 (서버 /notices 에서 받아 남겨 둠)
  Set<int> get chronOpenParts => _chronOpen;
  bool chronPartOpen(int n) => _chronOpen.contains(n);

  Future<void> _loadChronOpen() async {
    final raw = await store.loadSide('chronOpen');
    if (raw == null) {
      _chronOpen = {...ChronicleRules.defaultOpen};
      return;
    }
    _chronOpen = {
      for (final x in raw.split(','))
        if (int.tryParse(x) case final n? when n >= 1 && n <= 3) n,
    };
  }

  /// 서버가 알려 준 열린 편 (운영자 스위치)
  Future<void> _setChronOpen(Object? v) async {
    if (v is! Map) return;
    final open = <int>{
      for (final e in v.entries)
        if (e.value == true && int.tryParse('${e.key}') != null) int.parse('${e.key}'),
    };
    if (open.length == _chronOpen.length && open.containsAll(_chronOpen)) return;
    _chronOpen = open;
    await store.saveSide('chronOpen', (open.toList()..sort()).join(','));
    _chronRoll();
    _notify();
  }

  /// 5막 첫 편을 끝낸 계정
  bool get chronAvailable => _act5.done;

  /// 지금 보는 편 (열려 있고 아직 안 끝낸 편)
  int get chronPart => _chron.part;

  /// 지금 장 (편을 끝냈거나 아직 열지 않았으면 null)
  ChronChapter? get chronChapter {
    final p = _chron.part;
    if (p <= 0 || _chron.partDone(p)) return null;
    return ChronicleRules.chapter(p, _chron.chapter);
  }

  /// 다음 편이 열리기를 기다리는지 (앞 편은 끝냈지만 스위치가 닫힘) → 「다음 이야기는 업데이트 때」
  bool get chronWaiting {
    if (!chronAvailable) return false;
    if (_chron.part == 0) return !chronPartOpen(1);
    return _chron.partDone(_chron.part) && (_chron.part >= 3 || !chronPartOpen(_chron.part + 1));
  }

  /// 셋 다 끝냈는지
  bool get chronAllDone => _chron.partDone(3);

  /// 편을 연다 · 다음 편으로 (조건이 되면). 앱을 켤 때 · 스위치를 받을 때 · 화면을 볼 때
  void _chronRoll() {
    if (!chronAvailable) return;
    final p = _chron.part;
    int? next;
    if (p == 0) {
      if (chronPartOpen(1)) next = 1;
    } else if (_chron.partDone(p) && p < 3 && chronPartOpen(p + 1)) {
      next = p + 1;
    }
    if (next == null) return;
    _chron = _chron.copyWith(part: next, chapter: 1, chapterSteps: _totalSteps, given: const {}, wins: const {});
    unawaited(_saveChron());
  }

  /// 장을 연 뒤 걸음
  int get chronStepsIn => math.max(0, _totalSteps - _chron.chapterSteps);

  /// 걸음 막대 (0~1, 숫자 없이)
  double get chronStepProgress {
    final ch = chronChapter;
    if (ch == null || !_chron.has(ch.opening.id)) return 0;
    return (chronStepsIn / ch.steps).clamp(0.0, 1.0);
  }

  bool get chronStepsDone {
    final ch = chronChapter;
    return ch != null && _chron.has(ch.opening.id) && chronStepsIn >= ch.steps;
  }

  /// 건넨 개수
  int chronGiven(ChronGive g) => _chron.given[g.key] ?? 0;
  bool chronGiveDone(ChronGive g) => chronGiven(g) >= g.count;

  /// 가방에 낼 만큼 있는지 (아무 젤리는 모두 더해서)
  int chronHave(ChronGive g) {
    if (g.anyJelly) {
      return ChronicleRules.jellies.fold(0, (s, m) => s + player.materialExact(m));
    }
    return g.material == null ? 0 : player.materialExact(g.material!);
  }

  /// 우리 길드가 가진 영지인지 (공성전이 열려 있을 때만)
  bool chronOwned(String estate) =>
      siegeOpen && erbardGuild && (erbard.owners[estate]?.kind == 'mine' || erbard.myEstates.contains(estate));

  /// 깬 자리 (비트)
  int chronWinsOf(ChronFight f) => _chron.wins[f.key] ?? 0;
  bool chronFightDone(ChronFight f) => chronWinsOf(f) == (1 << f.slots) - 1;

  /// 싸움 없이 조각을 받을 수 있는 거점 (2편 2장: 우리 길드 영지)
  bool chronFreePiece(ChronFight f) => f.piece && !chronFightDone(f) && chronOwned(f.estate);

  /// 목표를 다 했는지
  bool get chronGoalMet {
    final ch = chronChapter;
    if (ch == null || !_chron.has(ch.opening.id)) return false;
    return chronStepsIn >= ch.steps && ch.gives.every(chronGiveDone) && ch.fights.every(chronFightDone);
  }

  /// 일지 한 줄 (숫자 없이)
  String get chronGoal {
    if (!chronAvailable) return '';
    if (chronAllDone) return ChronicleRules.endLine;
    if (chronWaiting) return ChronicleRules.teaser;
    final ch = chronChapter;
    if (ch == null) return '';
    if (!_chron.has(ch.opening.id)) return '「${ch.title}」 이야기를 들어요';
    if (chronGoalMet) return ch.ending == null ? '「다음 장으로」를 눌러요' : '이야기를 마저 들어요';
    return ch.goal;
  }

  /// 볼 장면 (열 때 · 목표를 다 했을 때)
  Act4Scene? get pendingChronScene {
    if (!chronAvailable) return null;
    _chronRoll();
    final ch = chronChapter;
    if (ch == null) return null;
    if (!_chron.has(ch.opening.id)) return ch.opening;
    final end = ch.ending;
    if (end != null && chronGoalMet && !_chron.has(end.id)) return chronEndingOf(ch);
    return null;
  }

  /// 끝 장면 (1편 3장은 공성전 결과 한 줄이 덧붙을 수 있음)
  Act4Scene chronEndingOf(ChronChapter ch) {
    final end = ch.ending!;
    if (ch.part == 1 && ch.n == 3 && siegeOpen && erbardGuild &&
        erbard.myEstates.any((id) => ErbardRules.estate(id)?.province == Province.light)) {
      return Act4Scene(end.id, end.place, end.image, [...end.lines, ChronicleRules.bellGuildLine]);
    }
    return end;
  }

  /// 장면을 봤을 때
  Future<String?> markChronScene(Act4Scene s) => _serial(() async {
        final ch = chronChapter;
        if (ch == null || _chron.has(s.id)) return null;
        _chron = _chron.copyWith(seen: {..._chron.seen, s.id});
        String? note;
        if (s.id == ch.opening.id) {
          // 장면을 본 뒤부터 걸음을 셈
          _chron = _chron.copyWith(chapterSteps: _totalSteps);
        } else if (ch.ending != null && s.id == ch.ending!.id) {
          note = await _chronComplete(ch);
        }
        await _saveChron();
        _notify();
        return note;
      });

  /// 끝 장면이 없는 장: 「다음 장으로」
  Future<String?> chronNext() => _serial(() async {
        final ch = chronChapter;
        if (ch == null || ch.ending != null || !chronGoalMet) return null;
        final note = await _chronComplete(ch);
        await _saveChron();
        _notify();
        return note;
      });

  /// 장을 끝냄 → 다음 장 (마지막 장이면 편 보상). 알림 한 줄
  Future<String?> _chronComplete(ChronChapter ch) async {
    if (ch.n < 3) {
      _chron = _chron.copyWith(chapter: ch.n + 1, chapterSteps: _totalSteps, given: const {}, wins: const {});
      return ch.endNote;
    }
    final part = ChronicleRules.part(ch.part);
    _chron = _chron.copyWith(done: [..._chron.done, ch.part], given: const {}, wins: const {});
    final t = await _todayRecord();
    await _save(t.copyWith(counters: DailyRecord.addCounts(t.counters, {TitleRules.skyCounter(part.titleId): 1})));
    await _applyGifts({Wallet.gold: part.gold}, title: '에르바르드 연대기 · ${part.title}');
    _act4 = _act4.copyWith(seals: _act4.seals + part.seals);
    await _saveAct4();
    if (part.ledger) _chron = _chron.copyWith(ledger: true);
    if (part.charm) await _chronCharm();
    _chronRoll();
    final lines = [
      '칭호 「${TitleRules.info(part.titleId).name}」',
      '등불 인장 ${part.seals}',
      if (part.ledger) '「흑등의 장부」',
      if (part.charm) '브리타의 장신구',
    ];
    return '${lines.join(' · ')} · ${ch.endNote ?? ChronicleRules.teaser}';
  }

  /// 3편 보상: 브리타가 만든 흑철 단계 장신구 (추가 능력 2)
  Future<void> _chronCharm() async {
    const base = EquipBase.darkironAcc;
    final act = TierGearRules.tierOf(base)?.act ?? 3;
    // 서로 다른 능력 두 개 (같은 능력이 겹치거나 귀한 능력이 더 붙지 않게)
    final keys = [...ExtraRules.rollable]..shuffle(_random);
    final extras = <String, int>{
      for (final k in keys.take(2))
        k: () {
          final (lo, hi) = ExtraRules.rangeOf(k, act, EquipGrade.purple);
          return lo + _random.nextInt(hi - lo + 1);
        }(),
    };
    final item = EquipItem(uid: 'eq${_armory.nextId}', base: base, grade: EquipGrade.purple, extras: extras);
    await _saveArmory(_armory.copyWith(items: [..._armory.items, item], nextId: _armory.nextId + 1));
  }

  /// 부탁한 것을 건넴 (모두 한 번에)
  Future<ChronGiveResult> chronGive(ChronGive g) => _serial(() async {
        final ch = chronChapter;
        if (ch == null || !_chron.has(ch.opening.id) || !ch.gives.any((x) => x.key == g.key)) {
          return ChronGiveResult.closed;
        }
        final need = g.count - chronGiven(g);
        if (need <= 0) return ChronGiveResult.done;
        if (chronHave(g) < need) return ChronGiveResult.short;
        final take = <String, int>{};
        if (g.anyJelly) {
          // 많은 젤리부터
          final list = [...ChronicleRules.jellies]
            ..sort((a, b) => player.materialExact(b).compareTo(player.materialExact(a)));
          var left = need;
          for (final m in list) {
            if (left <= 0) break;
            final n = math.min(left, player.materialExact(m));
            if (n > 0) take[m.name] = n;
            left -= n;
          }
        } else {
          take[g.material!.name] = need;
        }
        final today = await _todayRecord();
        await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, take)));
        _chron = _chron.copyWith(given: {..._chron.given, g.key: g.count});
        await _saveChron();
        _notify();
        return ChronGiveResult.ok;
      });

  /// 싸움을 시작한다 (다 깼거나 장이 아니면 null)
  Battle? startChronFight(ChronFight f) {
    final ch = chronChapter;
    if (ch == null || !_chron.has(ch.opening.id) || !ch.fights.any((x) => x.key == f.key)) return null;
    final e = ErbardRules.estate(f.estate);
    if (e == null) return null;
    final mask = chronWinsOf(f);
    final slot = [for (var k = 0; k < f.slots; k++) k].where((k) => mask & (1 << k) == 0).firstOrNull;
    if (slot == null) return null;
    final m = f.foes[slot] ?? ErbardRules.wildMonster(e, slot);
    _chronFight = _ChronFight(f.key, slot);
    final lv = math.max(20, player.level.level);
    return _erbardBattle([_guardFoe(m, e, slot, lv, ChronicleRules.fightMult)]);
  }

  /// 싸움이 끝났을 때 (이기면 그 자리를 깸, 모두 깨면 조각)
  Future<ErbardFightResult> finishChronFight(Battle b) async {
    final f = _chronFight;
    _chronFight = null;
    if (f == null) return const ErbardFightResult();
    await _consumeBattlePotions(b);
    final won = b.phase == BattlePhase.cleared;
    final lines = <String>[];
    var full = false;
    if (won) {
      final ch = chronChapter;
      final fight = ch?.fights.where((x) => x.key == f.key).firstOrNull;
      if (fight != null) {
        final mask = chronWinsOf(fight) | (1 << f.slot);
        full = mask == (1 << fight.slots) - 1;
        _chron = _chron.copyWith(wins: {..._chron.wins, f.key: mask});
        if (full && fight.piece) {
          _chron = _chron.copyWith(pieces: _chron.pieces + 1);
          lines.add('장부 조각');
        }
        await _saveChron();
      }
      lines.insertAll(0, await _applyGifts({Wallet.gold: ErbardRules.wildWinGold}));
    }
    await gainMastery(Mastery.combat, TrainingRules.dailyMastery);
    _notify();
    return ErbardFightResult(won: won, full: full, lines: lines);
  }

  /// 우리 길드 영지인 거점: 싸움 없이 조각
  Future<bool> chronTakePiece(ChronFight f) => _serial(() async {
        if (!chronFreePiece(f)) return false;
        _chron = _chron.copyWith(
          wins: {..._chron.wins, f.key: (1 << f.slots) - 1},
          pieces: _chron.pieces + 1,
        );
        await _saveChron();
        _notify();
        return true;
      });

  /// 「흑등의 장부」를 읽음 (처음 한 번 기록)
  Future<void> readLedger() async {
    if (!_chron.ledger || _chron.ledgerRead) return;
    _chron = _chron.copyWith(ledgerRead: true);
    await _saveChron();
    _notify();
  }
}
