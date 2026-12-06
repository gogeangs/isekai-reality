// 묶음 102 #531: 에르바르드 연대기 — 편마다 여는 운영자 스위치 (대표가 업데이트처럼 하나씩 엶)
//
// erbard/chronicle 문서 하나: { open: { "1": true, "2": false, "3": false } }
// 문서가 없으면 1편만 열림 (1편은 5막 첫 편 3장 뒤 바로). 앱은 /notices 로 받아 남겨 둠.
const PARTS = [1, 2, 3];
const DEFAULT = { 1: true, 2: false, 3: false };

let S = { ...DEFAULT };

function normalize(d) {
  const o = (d && d.open) || {};
  const out = {};
  for (const n of PARTS) out[n] = o[n] === undefined ? DEFAULT[n] : o[n] === true;
  return out;
}

const get = () => ({ ...S });
const set = (d) => {
  S = normalize(d);
};

async function load(db) {
  const d = (await db.doc('erbard/chronicle').get()).data();
  S = normalize(d);
  return get();
}

/** 앱에 보내는 값: { "1": true, "2": false, "3": false } */
const publicView = () => ({ ...S });

/** 운영자: 그 편을 열거나 닫음 → 저장할 문서 */
function toggled(part, open) {
  const n = Number(part);
  if (!PARTS.includes(n)) {
    const e = new Error('bad_part');
    e.code = 'bad_part';
    throw e;
  }
  return { open: { ...S, [n]: !!open } };
}

module.exports = { PARTS, DEFAULT, normalize, get, set, load, publicView, toggled };
