part of '../app_controller.dart';

/// 보상형 광고 (묶음 21: [AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension AdsOps on AppController {

  bool get adsReady => watchAd != null;

  Future<bool> _watchAd(String placement) async {
    final w = watchAd;
    if (w == null) return false;
    try {
      return await w(placement);
    } catch (_) {
      return false;
    }
  }
}
