// 묶음 106 #545: 위치 확인자료 6개월 · 서버 약관 페이지 = 앱 문서
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const { MemDb } = require('../src/memdb');
const { PartyService } = require('../src/party');

const T0 = Date.parse('2026-12-08T03:00:00Z');
const me = (name) => ({ name, level: 22, steps: 0 });

test('#545 위치 이용사실 확인자료: 함께 있어요를 쓴 날 한 줄 · 칸 번호 없음 · 6개월(183일) 보존', async () => {
  const db = new MemDb();
  let now = T0;
  const s = new PartyService(db, { now: () => now, rand: () => 0.5 });
  const { party } = await s.create('a', { me: me('하루') });
  await s.join('b', { code: party.code, me: me('별') });
  await s.near('a', { r: 100, c: 200 });
  now += 600000;
  await s.near('a', { r: 101, c: 200 });
  const d = (await db.doc('locLog/a_2026-12-08').get()).data();
  assert.equal(d.uid, 'a');
  assert.equal(d.service, '함께 있어요');
  assert.equal(d.n, 2);
  assert.equal(d.first, T0);
  assert.equal(d.last, T0 + 600000);
  assert.equal(d.r, undefined, '칸 번호 · 좌표는 남기지 않음');
  assert.equal(d.c, undefined);
  assert.equal(d.expireAt.getTime(), T0 + 183 * 86400000);
  // 가짜 위치일 때는 칸을 받지 않으니 기록도 없음
  await s.near('b', { r: 1, c: 1, mock: true });
  assert.ok(!(await db.doc('locLog/b_2026-12-08').get()).exists);
  // 다음 날은 새 줄
  now = T0 + 86400000;
  await s.near('a', { r: 100, c: 200 });
  assert.ok((await db.doc('locLog/a_2026-12-09').get()).exists);
});

test('#545 서버 약관 페이지 글 = 앱 문서 · 빈칸 채움 · 시행일', () => {
  const j = require('../src/legal_texts.json');
  const root = path.join(__dirname, '..', '..', '..', 'assets', 'legal');
  for (const [k, f] of [['privacy', 'privacy'], ['location', 'location_terms'], ['terms', 'terms'], ['policy', 'operation']]) {
    assert.equal(j[k], fs.readFileSync(path.join(root, f + '.txt'), 'utf8'), k);
  }
  assert.ok(!j.privacy.includes('<!--'), '자리표시 없음');
  assert.ok(j.privacy.includes('책임자: 김지원 (매니저)'));
  // 묶음 107 #548: 네 문서 모두 빌드 날 바로 적용
  assert.ok(j.privacy.includes('2026년 12월 8일부터 적용'));
  assert.ok(j.location.includes('확인자료는 기록한 날부터 6개월 보존한 뒤 파기합니다.'));
  assert.ok(j.location.includes('2026년 12월 8일부터 적용'));
  assert.ok(j.terms.includes('개인정보 보호책임자 김지원(매니저)'));
  assert.ok(j.terms.includes('2026년 12월 8일부터 적용'));
  assert.ok(j.policy.includes('2026년 12월 8일부터 적용'));
});
