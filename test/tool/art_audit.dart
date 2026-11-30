// 개발용: 묶음 89 그림 파일이 없어 기본 아이콘으로 나오는 것 찾기 (flutter test test/tool/art_audit.dart)
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/jobs/skill_icon.dart';

bool has(String p) => File(p.startsWith('assets/') ? p : 'assets/images/$p.webp').existsSync();

void main() {
  test('art audit', () {
    final miss = <String, List<String>>{};
    void chk(String group, String name, String path) {
      if (!has(path)) (miss[group] ??= []).add('$name ($path)');
    }
    for (final m in Materials.all) chk('재료', m.name, m.asset);
    for (final b in EquipBase.values) chk('장비', EquipmentRules.info(b).name, EquipmentRules.info(b).asset);
    for (final i in TownRules.items) chk('잡화상', i.name, i.icon);
    for (final p in AlchemyRules.all) chk('물약', p.name, p.asset);
    for (final t in TitleId.values) chk('칭호', TitleRules.info(t).name, TitleRules.asset(t));
    for (final m in Monsters.all) chk('몬스터', m.name, m.asset);
    for (final s in PetSpecies.values) {
      chk('펫', s.name, 'assets/images/pet_${s.name}_baby.webp');
      chk('펫', s.name, 'assets/images/pet_${s.name}_adult.webp');
      if (PetRules.isHero(s)) chk('펫', s.name, 'assets/images/pet_${s.name}_awake.webp');
    }
    for (final s in JobSkill.values) chk('스킬', JobRules.skill(s).name, SkillArt.job(s).$2);
    for (final j in JobId.values) chk('직업', j.name, 'job_${j.name}');
    for (final m in Mastery.values) chk('숙련', m.name, 'mastery_${m.name}');
    for (final e in miss.entries) {
      print('== ${e.key} ${e.value.length}');
      for (final x in e.value) {
        print('  $x');
      }
    }
    if (miss.isEmpty) print('없음');
  });
}
