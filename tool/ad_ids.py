"""광고 ID 확인 (묶음 106 #546): 빌드 기록에 어느 계정 값인지 끝 4자리만 찍는다 (ID 전체는 찍지 않음).

ADS_REAL=1 이면 앱이 저장소 변수의 보상형 단위를, 아니면 Google 시험 단위를 쓴다.
"""
import os
import sys

TEST_PUB = "3940256099942544"  # Google 시험 광고 계정 (공개 값)


def show(name, real):
    v = os.environ.get(name, "")
    if not v:
        return f"{name}: (없음 → Google 시험 값)"
    pub = v.split("pub-")[1].split("~")[0].split("/")[0] if "pub-" in v else ""
    who = "Google 시험" if pub == TEST_PUB else f"계정 pub-…{pub[-4:]}"
    return f"{name}: {who} · 끝 {v[-4:]}"


real = os.environ.get("ADS_REAL", "0") == "1"
print("## 광고 ID")
print(f"  실제 광고(ADS_REAL): {'켬 — 아래 보상형 단위를 씀' if real else '끔 — 보상형 단위는 Google 시험 단위'}")
for n in ["ADMOB_APP_ID_IOS", "ADMOB_APP_ID_ANDROID", "ADMOB_REWARDED_IOS", "ADMOB_REWARDED_ANDROID"]:
    print("  " + show(n, real))
sys.exit(0)
