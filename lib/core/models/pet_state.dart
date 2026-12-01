import '../rules/element_rules.dart';
import '../rules/pet_rules.dart';

/// 펫 알 (가방 한 칸). 품으면 [incubatedAt] 부터 12시간 뒤 부화.
class PetEgg {
  const PetEgg(
      {required this.id,
      this.source = '',
      this.incubatedAt,
      this.element,
      this.adHalved = false,
      this.grade = EggGrade.common});

  /// 묶음 75 #334: 알 등급 (얻는 순간 정함). 깨어날 때는 이 등급 안에서 종류만
  final EggGrade grade;

  /// 광고로 남은 시간을 절반으로 줄였는지 (알 하나에 한 번, 묶음 32 #187)
  final bool adHalved;

  /// 알을 얻을 때의 주 속성 (11-11 #63): 그 속성 펫이 잘 태어난다
  final String? element;

  final String id;

  /// 어디서 얻었는지 ('field', 'dungeon', 'board', 'gift', 'letter')
  final String source;
  final DateTime? incubatedAt;

  PetEgg incubate(DateTime at, {bool? adHalved}) => PetEgg(
      id: id,
      source: source,
      incubatedAt: at,
      element: element,
      adHalved: adHalved ?? this.adHalved,
      grade: grade);

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        if (incubatedAt != null) 'incubatedAt': incubatedAt!.toIso8601String(),
        if (element != null) 'element': element,
        if (adHalved) 'adHalved': true,
        if (grade != EggGrade.common) 'grade': grade.name,
      };

  factory PetEgg.fromJson(Map<String, dynamic> j) => PetEgg(
        id: j['id'] as String,
        source: j['source'] as String? ?? '',
        incubatedAt: j['incubatedAt'] == null
            ? null
            : DateTime.tryParse(j['incubatedAt'] as String),
        element: j['element'] as String?,
        adHalved: j['adHalved'] == true,
        grade: EggGrade.values.asNameMap()[j['grade']] ?? EggGrade.common,
      );
}

/// 함께 사는 펫 하나
class Pet {
  const Pet({
    required this.uid,
    required this.species,
    required this.name,
    this.exp = 0,
    this.bond = 0,
    required this.bornAt,
    this.evoElement,
  });

  /// 묶음 92 #459: 진화 갈래 (속성 이름 · 호문쿨루스 현자는 'sage'). 있으면 진화한 펫
  final String? evoElement;

  /// 진화 갈래 (없으면 null)
  PetEvo? get evo => PetRules.evoOf(species, evoElement);
  bool get evolved => evo != null;

  /// 원정 특기가 세진 진화 (같은 속성 갈래)
  bool get evoBoost => evo?.expedition ?? false;

  /// Lv.20 · 일반/희귀 · 아직 진화 안 함
  bool get canEvolve => !evolved && PetRules.canEvolve(species) && level >= PetRules.evoLevel;

  /// 종류 이름 (진화하면 진화 이름)
  String get kindName => evo?.name ?? info.name;

  /// 전투 스킬 (다른 속성 갈래면 바뀐 스킬)
  PetSkill get skill => evo?.skill ?? info.skill;
  String get skillName => evo?.skillName ?? info.skillName;
  String get skillText => evo?.skill != null ? evo!.text : adult ? info.skillTextAdult : info.skillText;

  /// 원정 특기 문장
  String get specialText => evoBoost ? evo!.text : adult ? info.specialAdult : info.special;

  /// 펫 속성: 종류의 기본 속성
  Element? get element => PetRules.info(species).element;

  final String uid;
  final PetSpecies species;
  final String name;
  final int exp;

  /// 친밀도 0~100
  final int bond;
  final DateTime bornAt;

  int get level => PetRules.levelFor(exp);
  bool get adult => level >= PetRules.adultLevel;
  PetSpeciesInfo get info => PetRules.info(species);

  /// 영웅 펫인지 (묶음 49 #235). 전설 펫(묶음 57 #244)도 같은 틀(아기 · 성체 · 각성 모습)
  bool get hero => PetRules.isHero(species) || legend;

  /// 전설 펫인지 (묶음 57 #244)
  bool get legend => PetRules.isLegend(species);

  /// 영웅 펫이 단짝(친밀도 100)이 되면 「각성 모습」
  bool get awake => hero && bond >= PetRules.maxBond;

  Pet copyWith({String? name, int? exp, int? bond, String? evoElement}) => Pet(
        uid: uid,
        species: species,
        name: name ?? this.name,
        exp: exp ?? this.exp,
        bond: bond ?? this.bond,
        bornAt: bornAt,
        evoElement: evoElement ?? this.evoElement,
      );

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'species': species.name,
        'name': name,
        'exp': exp,
        'bond': bond,
        'bornAt': bornAt.toIso8601String(),
        if (evoElement != null) 'evoElement': evoElement,
      };

  static Pet? fromJson(Map<String, dynamic> j) {
    final s = PetRules.byName(j['species'] as String? ?? '');
    if (s == null) return null;
    return Pet(
      uid: j['uid'] as String,
      species: s,
      name: j['name'] as String? ?? PetRules.info(s).name,
      exp: (j['exp'] as num?)?.toInt() ?? 0,
      bond: (j['bond'] as num?)?.toInt() ?? 0,
      bornAt: DateTime.tryParse(j['bornAt'] as String? ?? '') ?? DateTime(2026),
      evoElement: j['evoElement'] as String?,
    );
  }
}

/// 정령 이별 · 알 · 펫 · 편지 (11-11 #37·#38). 따로 저장한다 ('pets').
class PetState {
  const PetState({
    this.eggs = const [],
    this.pets = const [],
    this.companion,
    this.farewellAt,
    this.firstSpiritName,
    this.firstSpiritKind,
    this.firstEggFound = false,
    this.letters = const [],
    this.skippedLetters = const [],
    this.recipeNotes = 0,
    this.boardEggWeeks = const [],
    this.nextId = 1,
    this.stepsDay,
    this.stepsCounted = 0,
    this.seenSpecies = const [],
    this.firstPet,
    this.tired = const {},
    this.heroMiss = 0,
    this.legendMiss = 0,
    this.legendTalk = const [],
    this.mareFinds = const {},
    this.evoSeenDay,
    this.heroDay,
    this.heroLat,
    this.heroLng,
    this.heroWalk = 0,
    this.skyDay,
    this.heroMet = const [],
  });

  // ───────────── 묶음 49 #235 영웅 펫

  /// Lv.15 뒤 영웅 펫이 안 나온 부화 수 (확률이 조금씩 오름)
  final int heroMiss;

  /// 묶음 57 #244: 전설 펫이 안 나온 알 수 · 첫 만남 한마디를 한 마을 사람
  final int legendMiss;
  final List<String> legendTalk;

  /// 묶음 91 #455: 마레가 물가에서 주워 와 「팔까요?」 창을 기다리는 것 (재료 이름 → 개수)
  final Map<String, int> mareFinds;

  /// 묶음 92 #459: 「진화할 수 있어요」 빨간 점을 본 날 (펫 화면을 열면 그날은 사라짐)
  final String? evoSeenDay;

  /// 영웅 펫 동행 효과의 그날 기준 자리 (그날 처음 위치) · 그날 센 이른 아침 걸음
  final String? heroDay;
  final double? heroLat;
  final double? heroLng;
  final int heroWalk;

  /// 무: 하늘에서 떨어진 재료 상자를 연 날
  final String? skyDay;

  /// 영웅 펫을 보고 한마디 한 마을 사람
  final List<String> heroMet;

  /// 묶음 35 지침: 원정에서 진 펫이 풀리는 때 (uid → 시각). 지친 동안 원정은 못 감
  final Map<String, DateTime> tired;

  /// [now] 에 지쳐 있는 펫인지
  bool isTired(String uid, DateTime now) {
    final t = tired[uid];
    return t != null && now.isBefore(t);
  }

  /// 빛 조각에서 태어난 첫 펫 uid (묶음 29 #182). 이 펫만 말을 한다.
  /// null 이면 아직 새 이별 컷신을 보지 않았다 (예전 이별을 본 계정도 한 번 더)
  final String? firstPet;

  /// 한 번이라도 함께한 펫 종류 (도감 펫 탭)
  final List<String> seenSpecies;

  Set<PetSpecies> get seen => {
        for (final n in seenSpecies)
          if (PetRules.byName(n) case final s?) s,
        for (final p in pets) p.species,
      };

  /// 동행 펫 걸음 경험치를 센 날과 그날 센 걸음
  final String? stepsDay;
  final int stepsCounted;

  final List<PetEgg> eggs;
  final List<Pet> pets;

  /// 데리고 다니는 펫 uid
  final String? companion;

  /// 정령과 헤어진 때 (null 이면 아직 정령과 함께)
  final DateTime? farewellAt;

  /// 처음 함께한 정령 (이별 때 남긴다)
  final String? firstSpiritName;
  final String? firstSpiritKind;

  /// Lv.11 전 알을 이미 얻었는지
  final bool firstEggFound;

  /// 받은 편지 id (받은 순서)
  final List<String> letters;

  /// 이별 전에 이미 지나간 편지 (보내지 않는다)
  final List<String> skippedLetters;

  /// 아직 읽지 않은 레시피 쪽지 (연금술 공방이 열리면 쓴다)
  final int recipeNotes;

  /// 주간 의뢰 알을 받은 주 (월요일 'yyyy-mm-dd')
  final List<String> boardEggWeeks;
  final int nextId;

  bool get farewellDone => farewellAt != null;

  Pet? get companionPet {
    for (final p in pets) {
      if (p.uid == companion) return p;
    }
    return pets.isEmpty ? null : pets.first;
  }

  Pet? byUid(String uid) {
    for (final p in pets) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  PetState copyWith({
    List<PetEgg>? eggs,
    List<Pet>? pets,
    String? companion,
    DateTime? farewellAt,
    String? firstSpiritName,
    String? firstSpiritKind,
    bool? firstEggFound,
    List<String>? letters,
    List<String>? skippedLetters,
    int? recipeNotes,
    List<String>? boardEggWeeks,
    int? nextId,
    String? stepsDay,
    int? stepsCounted,
    List<String>? seenSpecies,
    String? firstPet,
    Map<String, DateTime>? tired,
    int? heroMiss,
    int? legendMiss,
    List<String>? legendTalk,
    Map<String, int>? mareFinds,
    String? evoSeenDay,
    String? heroDay,
    double? heroLat,
    double? heroLng,
    int? heroWalk,
    String? skyDay,
    List<String>? heroMet,
  }) =>
      PetState(
        heroMiss: heroMiss ?? this.heroMiss,
        legendMiss: legendMiss ?? this.legendMiss,
        legendTalk: legendTalk ?? this.legendTalk,
        mareFinds: mareFinds ?? this.mareFinds,
        evoSeenDay: evoSeenDay ?? this.evoSeenDay,
        heroDay: heroDay ?? this.heroDay,
        heroLat: heroLat ?? this.heroLat,
        heroLng: heroLng ?? this.heroLng,
        heroWalk: heroWalk ?? this.heroWalk,
        skyDay: skyDay ?? this.skyDay,
        heroMet: heroMet ?? this.heroMet,
        eggs: eggs ?? this.eggs,
        pets: pets ?? this.pets,
        companion: companion ?? this.companion,
        farewellAt: farewellAt ?? this.farewellAt,
        firstSpiritName: firstSpiritName ?? this.firstSpiritName,
        firstSpiritKind: firstSpiritKind ?? this.firstSpiritKind,
        firstEggFound: firstEggFound ?? this.firstEggFound,
        letters: letters ?? this.letters,
        skippedLetters: skippedLetters ?? this.skippedLetters,
        recipeNotes: recipeNotes ?? this.recipeNotes,
        boardEggWeeks: boardEggWeeks ?? this.boardEggWeeks,
        nextId: nextId ?? this.nextId,
        stepsDay: stepsDay ?? this.stepsDay,
        stepsCounted: stepsCounted ?? this.stepsCounted,
        firstPet: firstPet ?? this.firstPet,
        tired: tired ?? this.tired,
        seenSpecies: seenSpecies ??
            {
              ...this.seenSpecies,
              for (final p in pets ?? this.pets) p.species.name,
            }.toList(),
      );

  /// 펫 하나를 바꾼다
  PetState replace(Pet pet) =>
      copyWith(pets: [for (final p in pets) p.uid == pet.uid ? pet : p]);

  Map<String, dynamic> toJson() => {
        'eggs': [for (final e in eggs) e.toJson()],
        'pets': [for (final p in pets) p.toJson()],
        if (companion != null) 'companion': companion,
        if (farewellAt != null) 'farewellAt': farewellAt!.toIso8601String(),
        if (firstSpiritName != null) 'firstSpiritName': firstSpiritName,
        if (firstSpiritKind != null) 'firstSpiritKind': firstSpiritKind,
        'firstEggFound': firstEggFound,
        'letters': letters,
        'skippedLetters': skippedLetters,
        'recipeNotes': recipeNotes,
        'boardEggWeeks': boardEggWeeks,
        'nextId': nextId,
        if (stepsDay != null) 'stepsDay': stepsDay,
        'stepsCounted': stepsCounted,
        'seenSpecies': [for (final s in seen) s.name],
        if (firstPet != null) 'firstPet': firstPet,
        if (tired.isNotEmpty)
          'tired': {for (final e in tired.entries) e.key: e.value.toIso8601String()},
        if (heroMiss > 0) 'heroMiss': heroMiss,
        if (legendMiss > 0) 'legendMiss': legendMiss,
        if (legendTalk.isNotEmpty) 'legendTalk': legendTalk,
        if (mareFinds.isNotEmpty) 'mareFinds': mareFinds,
        if (evoSeenDay != null) 'evoSeenDay': evoSeenDay,
        if (heroDay != null) 'heroDay': heroDay,
        if (heroLat != null) 'heroLat': heroLat,
        if (heroLng != null) 'heroLng': heroLng,
        if (heroWalk > 0) 'heroWalk': heroWalk,
        if (skyDay != null) 'skyDay': skyDay,
        if (heroMet.isNotEmpty) 'heroMet': heroMet,
      };

  factory PetState.fromJson(Map<String, dynamic> j) {
    List<String> strings(Object? v) =>
        [for (final s in (v as List?) ?? const []) s as String];
    return PetState(
      eggs: [
        for (final e in (j['eggs'] as List?) ?? const [])
          PetEgg.fromJson(Map<String, dynamic>.from(e as Map)),
      ],
      pets: [
        for (final p in (j['pets'] as List?) ?? const [])
          if (Pet.fromJson(Map<String, dynamic>.from(p as Map)) case final pet?)
            pet,
      ],
      companion: j['companion'] as String?,
      farewellAt: j['farewellAt'] == null
          ? null
          : DateTime.tryParse(j['farewellAt'] as String),
      firstSpiritName: j['firstSpiritName'] as String?,
      firstSpiritKind: j['firstSpiritKind'] as String?,
      firstEggFound: j['firstEggFound'] as bool? ?? false,
      letters: strings(j['letters']),
      skippedLetters: strings(j['skippedLetters']),
      recipeNotes: (j['recipeNotes'] as num?)?.toInt() ?? 0,
      boardEggWeeks: strings(j['boardEggWeeks']),
      nextId: (j['nextId'] as num?)?.toInt() ?? 1,
      stepsDay: j['stepsDay'] as String?,
      stepsCounted: (j['stepsCounted'] as num?)?.toInt() ?? 0,
      seenSpecies: strings(j['seenSpecies']),
      firstPet: j['firstPet'] as String?,
      tired: {
        for (final e in ((j['tired'] as Map?) ?? const {}).entries)
          if (DateTime.tryParse('${e.value}') case final t?) '${e.key}': t,
      },
      heroMiss: (j['heroMiss'] as num?)?.toInt() ?? 0,
      legendMiss: (j['legendMiss'] as num?)?.toInt() ?? 0,
      legendTalk: [for (final x in (j['legendTalk'] as List?) ?? const []) '$x'],
      evoSeenDay: j['evoSeenDay'] as String?,
      mareFinds: {
        for (final e in ((j['mareFinds'] as Map?) ?? const {}).entries)
          if (e.value is num && (e.value as num) > 0) '${e.key}': (e.value as num).toInt(),
      },
      heroDay: j['heroDay'] as String?,
      heroLat: (j['heroLat'] as num?)?.toDouble(),
      heroLng: (j['heroLng'] as num?)?.toDouble(),
      heroWalk: (j['heroWalk'] as num?)?.toInt() ?? 0,
      skyDay: j['skyDay'] as String?,
      heroMet: strings(j['heroMet']),
    );
  }
}
