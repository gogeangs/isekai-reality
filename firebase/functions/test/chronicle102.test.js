// 묶음 102 #531: 에르바르드 연대기 편마다 여는 운영자 스위치
const test = require('node:test');
const assert = require('node:assert');
const { MemDb } = require('../src/memdb');
const CH = require('../src/chronicle_switch');

test.afterEach(() => CH.set(null));

test('문서가 없으면 1편만 열림', async () => {
  const db = new MemDb();
  const v = await CH.load(db);
  assert.deepEqual(v, { 1: true, 2: false, 3: false });
  assert.deepEqual(CH.publicView(), { 1: true, 2: false, 3: false });
});

test('운영자가 2편을 열고 저장하면 다시 읽어도 그대로 · 1편 닫기도 됨', async () => {
  const db = new MemDb();
  await CH.load(db);
  const next = CH.toggled(2, true);
  await db.doc('erbard/chronicle').set(next);
  CH.set(null);
  assert.deepEqual(await CH.load(db), { 1: true, 2: true, 3: false });
  await db.doc('erbard/chronicle').set(CH.toggled(1, false));
  assert.deepEqual(await CH.load(db), { 1: false, 2: true, 3: false });
});

test('없는 편은 거절', () => {
  assert.throws(() => CH.toggled(4, true), (e) => e.code === 'bad_part');
  assert.throws(() => CH.toggled('x', true), (e) => e.code === 'bad_part');
});

test('이상한 값은 기본으로 · true 만 열림', () => {
  assert.deepEqual(CH.normalize({ open: { 1: 'yes', 3: true } }), { 1: false, 2: false, 3: true });
  assert.deepEqual(CH.normalize(null), { 1: true, 2: false, 3: false });
});
