# 서버 기록 되살리기 (Firestore 백업 · 시점 복구)

묶음 105 #541. 실제 서버 `arca-d0cab` · 데이터베이스 `(default)` · 서울(asia-northeast3).

## 무엇이 켜져 있나
| | 범위 | 보관 | 쓰는 때 |
|---|---|---|---|
| 시점 복구 (PITR) | 지난 7일 안의 **아무 분** | 7일 | 잘못된 배포 · 실수로 지운 기록처럼 「몇 시 몇 분 전으로」가 필요할 때 |
| 매일 백업 | 하루 한 번 통째로 | 7일 | 데이터베이스 전체가 망가졌을 때 |

설정은 GitHub Actions 「운영 설정 (백업 · 알림 · 예산)」(ops.yml)이 켠다. 상태 확인: 「운영 점검 (읽기만)」.

## 먼저 할 일 (되살리기 전에)
1. 운영 페이지 공지로 점검을 알리고, 필요하면 앱이 서버를 덜 부르게 한다 (함께하는 기능은 잠시 오류가 날 수 있음).
2. **지금 데이터베이스를 덮어쓰지 않는다.** 되살리기는 늘 **새 데이터베이스**(예: `restore-1207`)로 한다. 확인한 뒤 필요한 문서만 옮긴다.

## A. 시점 복구 — 한 컬렉션 · 몇 사람만 되돌릴 때 (가장 흔함)
1. 되돌릴 시각을 정한다 (한국 시간 → UTC 로 바꿔 적기, 분 단위).
2. Cloud Shell(콘솔 오른쪽 위 `>_`)에서:
   ```
   gcloud firestore databases clone \
     --source-database='projects/arca-d0cab/databases/(default)' \
     --snapshot-time='2026-12-07T05:30:00Z' \
     --destination-database='restore-1207' --project=arca-d0cab
   ```
3. 콘솔 → Firestore → 데이터베이스 `restore-1207` 에서 그 시각의 문서를 본다.
4. 필요한 문서만 `(default)` 로 옮긴다 (개발에 「restore-1207 에서 ○○ 컬렉션 · 이 계정들을 옮겨 줘」라고 요청 — 옮기는 스크립트를 만들어 돌림).
5. 다 쓰면 `restore-1207` 을 지운다 (보관 비용):
   `gcloud firestore databases delete --database=restore-1207 --project=arca-d0cab`

## B. 매일 백업 — 전체를 되살릴 때
1. 백업 목록: `gcloud firestore backups list --location=asia-northeast3 --project=arca-d0cab`
2. 새 데이터베이스로 되살림:
   ```
   gcloud firestore databases restore \
     --source-backup='projects/arca-d0cab/locations/asia-northeast3/backups/<백업 id>' \
     --destination-database='restore-1207' --project=arca-d0cab
   ```
3. 확인한 뒤 A-4 처럼 필요한 것을 옮긴다. 전체를 바꿔야 하면 개발과 함께 서버가 `restore-1207` 을 보게 바꾸는 배포를 한다(앱은 그대로).

## 알아 둘 것
- 휴대폰 게임 기록은 각 휴대폰에 있고, 서버에는 백업(users/{uid})이 있다. 서버를 되살려도 휴대폰 기록은 바뀌지 않는다.
- 되살린 뒤 「운영 페이지 → 운영자 행동 기록」에 무엇을 되돌렸는지 남긴다.
- 권한: 되살리기는 대표 계정(소유자)으로 한다.
