#!/usr/bin/env node
'use strict';
// {순번}_{Object} 변환 — 원천 추출 CSV → Bulk API 적재 CSV
//
// 매핑 문서: docs/data-migration/mapping/{순번}_{Object}.md (이 스크립트는 매핑 문서의 "필드 매핑"·"코드값 매핑" 절과 같아야 한다)
// 실행 (프로젝트 루트에서):
//   node scripts/migration/{순번}_{Object}.js <원천 csv> [--encoding euc-kr]
// 결과 (migration-data/ — 커밋하지 않는다):
//   migration-data/load/{순번}_{Object}.csv      적재 파일 (UTF-8, LF)
//   migration-data/load/{순번}_{Object}.reject.csv  변환 단계에서 거른 행 + 사유 (원천 값 포함, 담당자만 연다)
//
// 화면에는 건수와 거부 사유별 건수만 출력한다. 레코드 값을 console.log 로 찍지 않는다 (Claude 세션 대화에 남는다).

const fs = require('fs');
const path = require('path');
const mig = require('../../.claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js');

const NAME = '{순번}_{Object}';
const OUT_DIR = path.join('migration-data', 'load');

// 적재 파일 머리글 = 대상 필드 API Name. 부모 참조는 External ID 관계 표기 (예: 'Account.LegacyId__c')
const HEADER = ['LegacyId__c', 'Name' /* , 'Account.LegacyId__c', 'RecordTypeId', 'OwnerId', ... */];

// 코드값 매핑 (매핑 문서 "코드값 매핑" 표와 같게). 매핑에 없는 값은 거부한다
const CODE = {
  // Type: { A01: 'Customer', B02: 'Partner' },
};

// RecordTypeId · OwnerId 는 Org 마다 다르다. 적재 직전에 대상 Org 에서 조회한 값을 migration-data/ref/ 에 두고 읽는다
// (예: RecordType — sf data query -q "SELECT Id, DeveloperName FROM RecordType WHERE SobjectType = '{Object}'" -o <alias> -r csv > migration-data/ref/recordtype.csv)

/**
 * 원천 한 행 → 적재 한 행. 거부할 행은 throw new Reject('사유') 로 알린다.
 * @param {Object<string,string>} src  원천 행 (원천 컬럼 이름 → 값)
 * @returns {Object<string,string>}  HEADER 의 각 API Name → 값
 */
function transform(src) {
  const out = {};
  out.LegacyId__c = required(src.CUST_ID, 'CUST_ID 없음');
  out.Name = maxLength(required(src.CUST_NM, '이름 없음').trim(), 255, 'Name 255자 초과');
  // out.Type = code(CODE.Type, src.BIZ_TYPE_CD, 'BIZ_TYPE_CD 매핑 없음');
  // out.EstablishedDate__c = convert(mig.fmt.date(src.REG_DT), 'REG_DT 날짜 형식');
  // out.AnnualRevenue = convert(mig.fmt.number(src.AMT), 'AMT 숫자 형식');
  return out;
}

// ---------------------------------------------------------------------------

class Reject extends Error {}
const required = (v, reason) => {
  if (v === undefined || String(v).trim() === '') throw new Reject(reason);
  return v;
};
const maxLength = (v, max, reason) => {
  if (String(v).length > max) throw new Reject(reason);
  return v;
};
const convert = (v, reason) => {
  if (v === null) throw new Reject(reason);
  return v;
};
const code = (map, v, reason) => convert(mig.mapCode(map, v), reason);

async function main() {
  const args = process.argv.slice(2);
  const file = args.find((a) => !a.startsWith('--'));
  const encIdx = args.indexOf('--encoding');
  if (!file) {
    console.error(`사용법: node scripts/migration/${NAME}.js <원천 csv> [--encoding euc-kr]`);
    process.exit(2);
  }
  const loadFile = path.join(OUT_DIR, `${NAME}.csv`);
  const rejectFile = path.join(OUT_DIR, `${NAME}.reject.csv`);
  fs.mkdirSync(OUT_DIR, { recursive: true });
  fs.rmSync(rejectFile, { force: true }); // 지난 회차 거부 파일이 남아 헷갈리지 않게
  const load = mig.createCsvWriter(loadFile, HEADER);
  let reject = null;
  const reasons = new Map();
  const seen = new Set();

  const res = await mig.readCsv(file, { encoding: encIdx >= 0 ? args[encIdx + 1] : 'utf-8' }, (src, index, values, header) => {
    try {
      const row = transform(src);
      if (seen.has(row.LegacyId__c)) throw new Reject('LegacyId__c 중복');
      seen.add(row.LegacyId__c);
      load.write(row);
    } catch (e) {
      if (!(e instanceof Reject)) throw e;
      if (!reject) reject = mig.createCsvWriter(rejectFile, ['_row', '_reason', ...header]);
      reject.write([index, e.message, ...values]);
      reasons.set(e.message, (reasons.get(e.message) || 0) + 1);
    }
  });
  await load.close();
  if (reject) await reject.close();

  const rejected = [...reasons.values()].reduce((a, b) => a + b, 0);
  console.log(`[${NAME}] 원천 ${res.rows}행 → 적재 ${load.rows}행, 거부 ${rejected}행 (${res.encoding})`);
  if (res.badRows.length) console.log(`  컬럼 수가 머리글과 다른 원천 행: ${res.badRows.join(', ')}`);
  for (const [reason, n] of [...reasons.entries()].sort((a, b) => b[1] - a[1])) console.log(`  거부 ${n}행 — ${reason}`);
  console.log(`  적재 파일: ${loadFile}${reject ? `\n  거부 파일: ${rejectFile} (원천 값 포함 — 담당자만 연다)` : ''}`);
}

main().catch((e) => {
  console.error(`[${NAME}] ${e.message}`);
  process.exit(1);
});
