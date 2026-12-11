import 'dart:math' as math;

import 'highland_rules.dart';
import 'materials.dart';
import 'monsters.dart';

/// 하이랜드 쿼터뷰 구름 걷기 — 구름 미로 (묶음 115 #609).
///
/// 오를 때마다 새 판(씨앗)을 섞고, 한 번 오른 동안은 같은 판. 3층(아래 정원 → 무너진 회랑 → 꼭대기 제단).
/// 한 층 = 조각 섬 여러 개 (5×5 를 둥글게 깎은 21칸). 조각 섬끼리는 숨은 문 (두 개가 한 쌍)으로만 오간다.
/// 밝힌 칸과 맞닿은(상하좌우) 구름만 바람 1로 걷는다. 빈 칸 금빛 숫자 = 둘레 8칸에 숨은 유물 조각 수 (문은 세지 않음).
enum SkyCell { empty, crystal, stone, spring, soldier, shard, stair, altar, door, chest }

/// 조각 섬의 종류 (들어가 봐야 안다)
enum SkyIslet { start, normal, stair, treasure, nest }

class SkyFloorInfo {
  const SkyFloorInfo({
    required this.floor,
    required this.name,
    required this.islets,
    required this.doors,
    required this.wind,
    required this.crystals,
    required this.stones,
    required this.springs,
    required this.monsters,
  });

  /// 1 · 2 · 3
  final int floor;
  final String name;

  /// 조각 섬 수 · 숨은 문 (쌍)
  final int islets;
  final int doors;

  /// 이 층에 오를 때 더하는 바람 (깃털 하나로 채우는 바람도 이만큼)
  final int wind;

  /// 층 전체에 흩어 놓는 수 (부록 1장 표의 「유물 조각」 칸 = 하늘 결정, 유물 조각은 층마다 하나)
  final int crystals;
  final int stones;
  final int springs;

  /// 몬스터 (절반쯤 석상 병사, 나머지 섬의 두 종)
  final int monsters;

  int get soldiers => (monsters + 1) ~/ 2;

  bool get top => floor == SkyWalkRules.floorCount;
}

class SkyWalkRules {
  SkyWalkRules._();

  static const int floorCount = 3;

  static const List<SkyFloorInfo> floors = [
    SkyFloorInfo(
        floor: 1, name: '아래 정원', islets: 3, doors: 2, wind: 28, crystals: 4, stones: 2,
        springs: 2, monsters: 3),
    SkyFloorInfo(
        floor: 2, name: '무너진 회랑', islets: 4, doors: 4, wind: 30, crystals: 5, stones: 3,
        springs: 2, monsters: 5),
    SkyFloorInfo(
        floor: 3, name: '꼭대기 제단', islets: 5, doors: 5, wind: 32, crystals: 4, stones: 3,
        springs: 2, monsters: 6),
  ];

  static SkyFloorInfo floor(int f) => floors[(f - 1).clamp(0, floorCount - 1)];

  /// 칸 하나 걷는 바람 · 바람 샘
  static const int windPerCell = 1;
  static const int springWind = 5; // +3 → +5 (12-12)

  /// 조각 섬 (5×5 를 둥글게 깎은 21칸)
  static const int isletSize = 5;
  static int get isletCells => isletSize * isletSize;

  /// 들어온 조각 섬의 문은 입구에서 세 걸음 넘게
  static const int startDoorMin = 4;

  /// 계단 · 제단 · 몬스터는 문에서 이만큼 떨어진 곳에 (안 되면 가까이)
  static const int clearance = 2;

  /// 둥지 섬: 몬스터 셋 · 가운데 상자 (하늘 돌 조각 2 + 그 섬 결정 1)
  static const int nestMonsters = 3;
  static const int chestStones = 2;
  static const int chestCrystals = 1;

  /// 2층 장식 기둥 (빈 칸에)
  static const int columnsMin = 5;
  static const int columnsMax = 7;

  /// 석상 병사를 이기면 하늘 돌 조각 (지금 그대로)
  static int get soldierStoneMin => HighlandRules.soldierStoneMin;
  static int get soldierStoneMax => HighlandRules.soldierStoneMax;

  static MaterialId crystalOf(Isle i) => HighlandRules.info(i).crystal;

  static String tile(Isle i, int floor) =>
      'assets/images/tile_sky_${i.name}_${floor.clamp(1, 3)}.webp';
  static const String cloudA = 'assets/images/cloud_sky_a.webp';
  static const String cloudB = 'assets/images/cloud_sky_b.webp';
  static const String under = 'assets/images/sky_island_under.webp';
  static const String shardArt = 'assets/images/item_skyRelicShard.webp';
  static const String altarArt = 'assets/images/sky_altar.webp';
  static const String springArt = 'assets/images/sky_windSpring.webp';
  static const String columnArt = 'assets/images/sky_column_broken.webp';
  static const String stairArt = 'assets/images/sky_stair.webp';
  static const String doorArt = 'assets/images/sky_door.webp';
  static const String chestArt = 'assets/images/chest_partySilver.webp';

  /// 안내 글 (부록 6장)
  static const String doorGuide = '구름 속 어딘가에 다른 섬으로 가는 문이 숨어 있대. 문을 찾아서 계단까지 가 보자!';
  static const String doorFirstLine = '문이다! 눌러서 들어가 보자.';

  static int hash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h;
  }
}

/// 한 층의 판 (씨앗이 같으면 같은 판). 조각 섬 여러 개 · 칸 번호 = 섬 × 25 + y × 5 + x
class SkyBoard {
  SkyBoard._({
    required this.info,
    required this.cells,
    required this.kinds,
    required this.pos,
    required this.doors,
    required this.monsters,
    required this.entrance,
    required this.goal,
    required this.shard,
    required this.columns,
  });

  final SkyFloorInfo info;

  /// 칸. 섬 밖(둥글게 깎은 모서리)이면 null
  final List<SkyCell?> cells;

  /// 조각 섬의 종류
  final List<SkyIslet> kinds;

  /// 작은 지도 자리 (가로 0~2 · 세로 0~2, 아래가 입구)
  final List<(int, int)> pos;

  /// 숨은 문 → 짝 문
  final Map<int, int> doors;

  /// 몬스터 칸 → 몬스터
  final Map<int, MonsterId> monsters;

  /// 입구 (들어온 조각 섬)
  final int entrance;

  /// 계단 · 제단 칸
  final int goal;

  /// 유물 조각 칸 (층마다 하나)
  final int shard;

  /// 장식 기둥 칸 (2층)
  final Set<int> columns;

  /// 한 섬의 가로세로 칸
  int get n => SkyWalkRules.isletSize;
  int get floor => info.floor;
  int get isletCount => kinds.length;
  int get count => cells.where((c) => c != null).length;

  int isletOf(int i) => i ~/ SkyWalkRules.isletCells;
  int xOf(int i) => (i % SkyWalkRules.isletCells) % n;
  int yOf(int i) => (i % SkyWalkRules.isletCells) ~/ n;
  int cellAt(int islet, int x, int y) => islet * SkyWalkRules.isletCells + y * n + x;
  bool inside(int i) => i >= 0 && i < cells.length && cells[i] != null;
  SkyCell? at(int i) => i >= 0 && i < cells.length ? cells[i] : null;

  /// 한 조각 섬의 칸
  Iterable<int> cellsOf(int islet) sync* {
    final o = islet * SkyWalkRules.isletCells;
    for (var k = 0; k < SkyWalkRules.isletCells; k++) {
      if (cells[o + k] != null) yield o + k;
    }
  }

  /// 몬스터 (몬스터 칸이 아니면 null)
  MonsterId? monsterAt(int i) => monsters[i];

  /// 둥지 섬 번호 (없으면 null)
  int? get nest {
    final k = kinds.indexOf(SkyIslet.nest);
    return k < 0 ? null : k;
  }

  /// 둥지 상자 칸
  int? get chest {
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == SkyCell.chest) return i;
    }
    return null;
  }

  /// 조각 섬을 잇는 쌍 (작은 섬 번호 쌍, 같은 쌍이 두 번이면 문이 둘)
  List<(int door, int other)> get doorPairs => [
        for (final e in doors.entries)
          if (e.key < e.value) (e.key, e.value),
      ];

  Iterable<int> neighbors4(int i) sync* {
    final s = isletOf(i), x = xOf(i), y = yOf(i);
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= n || ny >= n) continue;
      final j = cellAt(s, nx, ny);
      if (cells[j] != null) yield j;
    }
  }

  Iterable<int> neighbors8(int i) sync* {
    final s = isletOf(i), x = xOf(i), y = yOf(i);
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= n || ny >= n) continue;
        final j = cellAt(s, nx, ny);
        if (cells[j] != null) yield j;
      }
    }
  }

  /// 걷을 수 있는 칸: 아직 구름 · 밝힌 칸과 상하좌우로 맞닿음 (같은 조각 섬 안)
  bool canReveal(int i, Set<int> opened) =>
      inside(i) && !opened.contains(i) && neighbors4(i).any(opened.contains);

  /// 빈 칸 숫자: 둘레 8칸에 아직 숨은 유물 조각 수 (문은 세지 않음)
  int hint(int i, Set<int> opened) =>
      neighbors8(i).where((j) => cells[j] == SkyCell.shard && !opened.contains(j)).length;

  /// 섬 모양 (5×5 를 둥글게 깎은 21칸)
  static bool _shape(int dx, int dy) => dx * dx + dy * dy <= 5;

  /// 입구에서 걸음 수 (문은 0걸음으로 이어짐 · 닿을 수 없으면 -1)
  late final List<int> dist = () {
    final d = List<int>.filled(cells.length, -1);
    d[entrance] = 0;
    final q = [entrance];
    for (var k = 0; k < q.length; k++) {
      final i = q[k];
      for (final j in [...neighbors4(i), if (doors[i] != null) doors[i]!]) {
        if (d[j] >= 0) continue;
        d[j] = d[i] + (doors[i] == j ? 0 : 1);
        q.add(j);
      }
    }
    return d;
  }();

  /// 한 조각 섬 안 걸음 수 (from 에서)
  List<int> distFrom(int from) {
    final dist = List<int>.filled(cells.length, -1);
    dist[from] = 0;
    final q = [from];
    for (var k = 0; k < q.length; k++) {
      for (final j in neighbors4(q[k])) {
        if (dist[j] >= 0) continue;
        dist[j] = dist[q[k]] + 1;
        q.add(j);
      }
    }
    return dist;
  }

  static SkyBoard generate(int seed, int floor, {Isle isle = Isle.wind}) {
    final info = SkyWalkRules.floor(floor);
    final rng = math.Random(SkyWalkRules.hash('sky|$seed|$floor'));
    const z = SkyWalkRules.isletSize;
    final per = SkyWalkRules.isletCells;

    // ── 조각 섬과 잇는 모양
    // 1층: 줄기 (들어온 섬 – 보통 섬 – 끝 섬), 계단은 2 · 3번째 섬 가운데 하나
    // 2층: 들어온 섬 – 보통 섬 =(문 둘)= 계단 섬, 보물 섬은 보통 · 계단 섬 가운데 하나에 붙은 막다른 섬
    // 3층: 2층 모양에 둥지 섬 (막다른 섬)을 하나 더
    final kinds = <SkyIslet>[];
    final pos = <(int, int)>[];
    final edges = <(int, int)>[];
    if (floor == 1) {
      final stairLast = rng.nextBool();
      kinds.addAll([SkyIslet.start, stairLast ? SkyIslet.normal : SkyIslet.stair,
          stairLast ? SkyIslet.stair : SkyIslet.normal]);
      pos.addAll(const [(1, 2), (1, 1), (1, 0)]);
      edges.addAll(const [(0, 1), (1, 2)]);
    } else {
      kinds.addAll([SkyIslet.start, SkyIslet.normal, SkyIslet.stair, SkyIslet.treasure]);
      pos.addAll(const [(1, 2), (1, 1), (1, 0)]);
      edges.addAll(const [(0, 1), (1, 2), (1, 2)]);
      final tAt = 1 + rng.nextInt(2);
      final tLeft = rng.nextBool();
      pos.add((tLeft ? 0 : 2, tAt == 1 ? 1 : 0));
      edges.add((tAt, 3));
      if (info.islets >= 5) {
        kinds.add(SkyIslet.nest);
        // 둥지는 보물 섬 맞은편 (같은 자리에 겹치지 않게)
        final nAt = 1 + rng.nextInt(2);
        pos.add((tLeft ? 2 : 0, nAt == 1 ? 1 : 0));
        edges.add((nAt, 4));
      }
    }
    final islets = kinds.length;

    // ── 칸
    final cells = List<SkyCell?>.filled(islets * per, null);
    for (var s = 0; s < islets; s++) {
      for (var y = 0; y < z; y++) {
        for (var x = 0; x < z; x++) {
          if (_shape(x - z ~/ 2, y - z ~/ 2)) cells[s * per + y * z + x] = SkyCell.empty;
        }
      }
    }
    final b0 = SkyBoard._(
      info: info,
      cells: cells,
      kinds: kinds,
      pos: pos,
      doors: const {},
      monsters: const {},
      entrance: 0,
      goal: 0,
      shard: -1,
      columns: const {},
    );
    // 입구: 들어온 섬의 맨 앞(쿼터뷰 아래 끝 · x + y 가장 큼), 같으면 가운데 줄 · 오른쪽
    var entrance = -1;
    for (final i in b0.cellsOf(0)) {
      if (entrance < 0) {
        entrance = i;
        continue;
      }
      final x = b0.xOf(i), y = b0.yOf(i), ex = b0.xOf(entrance), ey = b0.yOf(entrance);
      final s = x + y, es = ex + ey;
      if (s > es || (s == es && ((x - y).abs() < (ex - ey).abs() || ((x - y).abs() == (ex - ey).abs() && x > ex)))) {
        entrance = i;
      }
    }
    List<int> shuffled(Iterable<int> l) => l.toList()..shuffle(rng);
    int manhattan(int a, int c) => (b0.xOf(a) - b0.xOf(c)).abs() + (b0.yOf(a) - b0.yOf(c)).abs();

    // ── 숨은 문 (쌍마다 섬 하나에 하나씩). 들어온 섬은 입구에서 세 걸음 넘게, 다른 섬은 문끼리 떨어지게
    final doors = <int, int>{};
    final taken = <int>{entrance};
    final startDist = b0.distFrom(entrance);
    int placeDoor(int islet) {
      final free = shuffled(b0.cellsOf(islet).where((i) => !taken.contains(i)));
      final mine = [for (final d in doors.keys) if (b0.isletOf(d) == islet) d];
      bool ok(int i, int gap) =>
          (islet != 0 || startDist[i] >= SkyWalkRules.startDoorMin) && mine.every((d) => manhattan(d, i) >= gap);
      final at = free.firstWhere((i) => ok(i, 3),
          orElse: () => free.firstWhere((i) => ok(i, 2), orElse: () => free.firstWhere((i) => ok(i, 1))));
      taken.add(at);
      return at;
    }

    // 둥지 상자 자리 (가운데) 는 문보다 먼저 잡아 둠
    final nestAt = kinds.indexOf(SkyIslet.nest);
    if (nestAt >= 0) {
      final c = b0.cellAt(nestAt, z ~/ 2, z ~/ 2);
      cells[c] = SkyCell.chest;
      taken.add(c);
    }
    for (final (a, c) in edges) {
      final da = placeDoor(a), dc = placeDoor(c);
      doors[da] = dc;
      doors[dc] = da;
      cells[da] = SkyCell.door;
      cells[dc] = SkyCell.door;
    }
    // 섬마다 문에서 걸음 수 (가장 가까운 문 · 들어온 섬은 입구도)
    final near = List<int>.filled(cells.length, 99);
    for (final from in [entrance, ...doors.keys]) {
      final d = b0.distFrom(from);
      for (var i = 0; i < cells.length; i++) {
        if (d[i] >= 0 && d[i] < near[i]) near[i] = d[i];
      }
    }
    // 가까운 칸은 뒤로 (먼 칸부터 고름)
    List<int> far(int islet, {int min = SkyWalkRules.clearance}) {
      final free = shuffled(b0.cellsOf(islet).where((i) => cells[i] == SkyCell.empty && !taken.contains(i)));
      return [
        ...free.where((i) => near[i] >= min),
        ...free.where((i) => near[i] < min),
      ];
    }

    int put(int islet, SkyCell what, {int min = SkyWalkRules.clearance}) {
      final l = far(islet, min: min);
      if (l.isEmpty) return -1;
      final at = l.first;
      cells[at] = what;
      taken.add(at);
      return at;
    }

    // ── 계단 · 제단 (계단 섬에서 문에서 가장 먼 칸 가운데 하나)
    final stairIslet = kinds.indexOf(SkyIslet.stair);
    final goalCands = shuffled(b0.cellsOf(stairIslet).where((i) => cells[i] == SkyCell.empty));
    final best = goalCands.map((i) => near[i]).fold(0, math.max);
    final goal = goalCands.firstWhere((i) => near[i] >= math.min(best, 3));
    cells[goal] = info.top ? SkyCell.altar : SkyCell.stair;
    taken.add(goal);

    // ── 둥지 상자 (가운데) · 몬스터
    final monsters = <int, MonsterId>{};
    final species = HighlandRules.cloudMonsters(isle);
    var speciesLeft = info.monsters - info.soldiers;
    if (nestAt >= 0) {
      for (var k = 0; k < SkyWalkRules.nestMonsters; k++) {
        final at = put(nestAt, SkyCell.soldier);
        if (at >= 0) monsters[at] = species[k % species.length];
      }
      speciesLeft -= SkyWalkRules.nestMonsters;
    }
    // 나머지는 둥지 아닌 섬에 (들어온 섬은 첫 문 가는 길을 막지 않게 하나까지)
    final wild = [
      for (var k = 0; k < info.soldiers; k++) MonsterId.stoneSoldier,
      for (var k = 0; k < math.max(0, speciesLeft); k++) species[rng.nextInt(species.length)],
    ]..shuffle(rng);
    final roam = [for (var s = 0; s < islets; s++) if (s != nestAt) s];
    var r = rng.nextInt(roam.length);
    var inStart = 0;
    for (final m in wild) {
      var s = roam[r++ % roam.length];
      if (s == 0 && inStart >= 1) s = roam[r++ % roam.length];
      if (s == 0) inStart++;
      final at = put(s, SkyCell.soldier);
      if (at >= 0) monsters[at] = m;
    }

    // ── 유물 조각 (들어온 섬 · 둥지 섬 말고)
    final shardIslets = [for (var s = 1; s < islets; s++) if (s != nestAt) s];
    final shard = put(shardIslets[rng.nextInt(shardIslets.length)], SkyCell.shard, min: 1);

    // ── 하늘 결정 · 하늘 돌 · 바람 샘. 보물 섬이 있으면 결정 · 돌의 반 넘게 보물 섬에
    final tAt = kinds.indexOf(SkyIslet.treasure);
    final spread = [for (var s = 0; s < islets; s++) if (s != nestAt && s != tAt) s];
    void scatter(SkyCell what, int count, {bool treasure = true}) {
      var left = count;
      if (treasure && tAt >= 0) {
        final t = (count + 1) ~/ 2;
        for (var k = 0; k < t; k++) {
          put(tAt, what, min: 1);
        }
        left -= t;
      }
      final order = shuffled(spread);
      for (var k = 0; k < left; k++) {
        put(order[k % order.length], what, min: 1);
      }
    }

    scatter(SkyCell.crystal, info.crystals);
    scatter(SkyCell.stone, info.stones);
    scatter(SkyCell.spring, info.springs, treasure: false);

    // ── 2층 장식 기둥 (빈 칸, 입구 제외)
    final columns = <int>{};
    if (floor == 2) {
      final k = SkyWalkRules.columnsMin +
          rng.nextInt(SkyWalkRules.columnsMax - SkyWalkRules.columnsMin + 1);
      for (final i in shuffled([for (var i = 0; i < cells.length; i++) if (cells[i] == SkyCell.empty && i != entrance) i])) {
        if (columns.length >= k) break;
        columns.add(i);
      }
    }
    return SkyBoard._(
      info: info,
      cells: cells,
      kinds: kinds,
      pos: pos,
      doors: doors,
      monsters: monsters,
      entrance: entrance,
      goal: goal,
      shard: shard,
      columns: columns,
    );
  }
}
