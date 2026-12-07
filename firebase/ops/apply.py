"""운영 설정 (#541): 백업 · 시점 복구 · TTL · 장애 알림 · 예산 알림을 켠다 (여러 번 돌려도 같은 결과).

권한이 없어 못 한 것은 「대표가 할 일」로 모아 마지막에 찍고, 하나라도 못 하면 실패로 끝낸다.
공개 CI 기록이라 이메일 · 결제 계정 번호는 찍지 않는다.
"""
import glob
import json
import os
import re
import subprocess
import sys

P = os.environ.get("P", "arca-d0cab")
EMAILS = [e.strip() for e in os.environ.get("ADMIN_EMAILS", "").split(",") if e.strip()]
HERE = os.path.dirname(os.path.abspath(__file__))
SA = os.environ.get("SA_EMAIL", "(서비스 계정)")
TODO = []
DONE = []


def gc(*args, quiet_out=False):
    """gcloud 를 부르고 (성공 여부, 표준 출력) — 오류 글에 이메일이 섞일 수 있어 줄여서만 찍음"""
    r = subprocess.run(["gcloud", *args, "--project", P, "--quiet"], capture_output=True, text=True)
    if r.returncode != 0:
        msg = (r.stderr or "").strip().splitlines()
        msg = [m for m in msg if "@" not in m or "iam.gserviceaccount.com" in m]
        line = msg[-1] if msg else "알 수 없음"
        # 결제 계정 번호(XXXXXX-XXXXXX-XXXXXX) · 긴 숫자는 가림
        line = re.sub(r"[0-9A-F]{6}-[0-9A-F]{6}-[0-9A-F]{6}", "(결제 계정)", line)
        line = re.sub(r"\d{8,}", "(번호)", line)
        print("  실패:", line[:300])
    return r.returncode == 0, (r.stdout or "")


def denied(out_ok, what, role):
    if not out_ok:
        TODO.append(f"{what}: 서비스 계정에 역할 {role} 추가 (IAM)")
    return out_ok


def firestore():
    print("## Firestore 시점 복구 (PITR, 7일)")
    ok, out = gc("firestore", "databases", "describe", "--database=(default)", "--format=value(pointInTimeRecoveryEnablement)")
    if ok and "ENABLED" in out and "DISABLED" not in out:
        print("  이미 켜짐")
        DONE.append("시점 복구 켜짐 (이미)")
    else:
        ok, _ = gc("firestore", "databases", "update", "--database=(default)", "--enable-pitr")
        if denied(ok, "Firestore 시점 복구", "roles/datastore.owner"):
            DONE.append("시점 복구 켬")
    print("## Firestore 매일 백업 (7일 보관)")
    ok, out = gc("firestore", "backups", "schedules", "list", "--database=(default)", "--format=json")
    have = []
    if ok:
        try:
            have = json.loads(out or "[]")
        except ValueError:
            have = []
    daily = [s for s in have if s.get("dailyRecurrence") is not None]
    if daily:
        print(f"  이미 있음: 보관 {daily[0].get('retention')}")
        DONE.append("매일 백업 있음 (이미)")
    elif denied(ok, "Firestore 백업 일정 읽기", "roles/datastore.owner"):
        ok, _ = gc("firestore", "backups", "schedules", "create", "--database=(default)", "--recurrence=daily", "--retention=7d")
        if denied(ok, "Firestore 매일 백업 만들기", "roles/datastore.owner"):
            DONE.append("매일 백업 만듦 (7일 보관)")
    print("## TTL (스스로 지우기)")
    groups = ["presence", "dayclaims", "inquiryDays", "inquiries", "inquiryPhotos", "msgs", "chatReport",
              "suspects", "stepLog", "appCheckStats", "marketLog", "marketPair", "marketDay", "mailGold", "econ",
              "status", "adminLog", "serverStats", "marketDaily"]
    bad = 0
    for g in groups:
        ok, _ = gc("firestore", "fields", "ttls", "update", "expireAt", f"--collection-group={g}", "--enable-ttl", "--async")
        bad += 0 if ok else 1
    ok, out = gc("firestore", "fields", "ttls", "list", "--format=value(name,ttlConfig.state)")
    if ok:
        for line in out.splitlines():
            parts = line.split("collectionGroups/")
            if len(parts) > 1:
                print("  ", parts[1].replace("/fields/", " ").strip())
    if bad:
        TODO.append(f"TTL 켜기 {bad}곳 실패: 서비스 계정에 역할 roles/datastore.owner 추가 (IAM)")
    else:
        DONE.append(f"TTL {len(groups)}곳 켬 (켜지는 데 시간이 걸릴 수 있음)")


def channels():
    print("## 알림 받을 메일 (운영자 메일)")
    if not EMAILS:
        TODO.append("저장소 비밀값 ADMIN_EMAILS 가 비어 있음")
        return []
    ok, out = gc("alpha", "monitoring", "channels", "list", "--format=json")
    if not denied(ok, "알림 채널", "roles/monitoring.editor"):
        return []
    have = {}
    for c in json.loads(out or "[]"):
        if c.get("type") == "email":
            have[(c.get("labels") or {}).get("email_address", "").lower()] = c["name"]
    names = []
    for i, e in enumerate(EMAILS, 1):
        if e.lower() in have:
            names.append(have[e.lower()])
            continue
        ok, out = gc("alpha", "monitoring", "channels", "create", "--type=email",
                     f"--display-name=아르카 운영 메일 {i}", f"--channel-labels=email_address={e}", "--format=value(name)")
        if ok and out.strip():
            names.append(out.strip())
    print(f"  메일 채널 {len(names)}개")
    if names:
        DONE.append(f"알림 메일 채널 {len(names)}개")
    return names


def policies(chans):
    print("## 장애 알림 정책")
    if not chans:
        return
    ok, out = gc("alpha", "monitoring", "policies", "list", "--format=json")
    if not denied(ok, "알림 정책", "roles/monitoring.editor"):
        return
    have = {p.get("displayName"): p["name"] for p in json.loads(out or "[]")}
    for f in sorted(glob.glob(os.path.join(HERE, "alerts", "*.json"))):
        spec = json.load(open(f, encoding="utf-8"))
        spec["notificationChannels"] = chans
        tmp = f + ".tmp"
        json.dump(spec, open(tmp, "w", encoding="utf-8"), ensure_ascii=False)
        name = spec["displayName"]
        if name in have:
            ok, _ = gc("alpha", "monitoring", "policies", "update", have[name], f"--policy-from-file={tmp}")
        else:
            ok, _ = gc("alpha", "monitoring", "policies", "create", f"--policy-from-file={tmp}")
        os.remove(tmp)
        print(f"  {'됨' if ok else '실패'}: {name}")
        if ok:
            DONE.append(f"알림: {name}")
        else:
            TODO.append(f"알림 정책 「{name}」 만들기 실패 (역할 roles/monitoring.editor 확인)")


def budget(chans):
    print("## 예산 알림 (월 5만 · 10만 · 20만 원)")
    gc("services", "enable", "cloudbilling.googleapis.com", "billingbudgets.googleapis.com")
    ok, out = gc("billing", "projects", "describe", P, "--format=value(billingAccountName)")
    acct = out.strip().split("/")[-1] if ok else ""
    if not acct:
        TODO.append("예산: 결제 계정을 읽지 못함 → 대표가 콘솔에서 예산을 만들거나, 결제 계정에서 서비스 계정에 「결제 계정 비용 관리자(roles/billing.costsManager)」 추가")
        return
    ok, out = gc("billing", "budgets", "list", f"--billing-account={acct}", "--format=value(displayName)")
    if ok and "아르카 월 예산" in out:
        print("  이미 있음")
        DONE.append("예산 알림 있음 (이미)")
        return
    args = ["billing", "budgets", "create", f"--billing-account={acct}", "--display-name=아르카 월 예산",
            "--budget-amount=200000KRW", "--filter-projects=projects/" + P,
            "--threshold-rule=percent=0.25", "--threshold-rule=percent=0.5", "--threshold-rule=percent=1.0",
            "--format=value(name)"]
    if chans:
        args.append("--notifications-rule-monitoring-notification-channels=" + ",".join(chans[:5]))
    ok, _ = gc(*args)
    if ok:
        DONE.append("예산 알림 만듦 (20만 원의 25% · 50% · 100% = 5만 · 10만 · 20만 원)")
    else:
        TODO.append("예산 만들기 실패 → 대표가 콘솔(결제 → 예산 및 알림)에서 만들기 (결제 계정 통화가 원화가 아니면 금액을 그 통화로)")


def main():
    firestore()
    chans = channels()
    policies(chans)
    budget(chans)
    print("\n## 된 것")
    for d in DONE:
        print("  -", d)
    if TODO:
        print("\n## 대표가 할 일")
        for t in dict.fromkeys(TODO):
            print("  -", t)
        print(f"  (서비스 계정: {SA})")
        sys.exit(1)


if __name__ == "__main__":
    main()
