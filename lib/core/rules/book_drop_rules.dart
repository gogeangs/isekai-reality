import 'materials.dart';

/// 묶음 97 #488: 낡은 책장 · 희귀 스킬북 조각이 나오는 곳 (숨은 값)
class BookDropRules {
  BookDropRules._();

  /// 낡은 책장: 필드 싸움 (1막 사냥 · 3막 필드 · 원정) 이기면 가끔 1장
  static const double fieldPage = 0.06;

  /// 던전 상자 (던전을 끝까지): 1~2장 (이 확률로)
  static const double dungeonPage = 0.7;

  /// 의뢰 보상을 받을 때 가끔 1장
  static const double questPage = 0.3;

  /// 걸음 상자 (첫 상자) 2장
  static const int stepPages = 2;

  /// 묶음 98 #500: 희귀 책 조각은 책마다 하루(게임 날짜) 최대 1장 · 확률은 묶음 97의 절반쯤
  static const int shardPerDay = 1;

  /// 유성 베기: 보스 싸움을 이기면
  static const double bossMeteor = 0.27; // 묶음 99 #515: 자주 약 2주 · 보통 약 3~4주

  /// 수호의 맹세: 3막 요새 층 · 등불 보스
  static const double floorGuard = 0.19;
  static const double lampGuard = 0.4;

  /// 그림자 걸음: 밤(저녁 7시 ~ 새벽 5시) 필드 싸움
  static const double nightShadow = 0.1;
  static bool isNight(DateTime t) => t.hour >= 19 || t.hour < 5;

  /// 행운의 손: 보물 상자 · 펫 원정 (이긴 원정)
  static const double chestLucky = 0.4;
  static const double expeditionLucky = 0.145;

  /// 바람 타기: 하이랜드 수호자 · 돌 병사
  static const double guardianWind = 0.4;
  static const double soldierWind = 0.19;

  /// 대지의 숨결: 채집 · 약초밭 거두기
  static const double harvestEarth = 0.08;
  static const double gardenEarth = 0.2;

  static const MaterialId page = MaterialId.oldPage;
}
