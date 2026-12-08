'use strict';
// CLVS Salesforce harness — 프로젝트 단계 (0.18.0)
//
// .claude/clvs.json 의 "phase": "build"(구축, 기본값) | "maintenance"(유지보수)
// session-context 가 단계에 맞는 작업 안내를 넣고, 유지보수 단계에서는 로컬 문서만 읽어 아래를 알린다 (sf CLI·네트워크 호출 없음).
//   - 문의 원장(docs/sm/README.md): 미결·긴급·처리 기한 지남
//   - 유지보수 인수인계서(docs/handover/sm-handover.md) §10: 30일 안 만료·이미 만료
//   - 정기 릴리스 점검(docs/handover/checks/): 정기 릴리스(2·6·10월) 한 달 전인데 최근 45일 안 점검 없음
// Org 보호(guard-sf-org)는 단계와 관계없이 같다 — 운영 Org 쓰기 차단·개인정보 조회 확인은 두 단계 모두 같은 기준이다.
// 외부 npm 의존성 없이 Node.js 20+ 표준 모듈만 사용한다.

const fs = require('fs');
const path = require('path');

const PHASES = { build: '구축', maintenance: '유지보수' };
// 문의가 끝난(또는 다른 원장으로 넘어간) 상태
const CLOSED_INQUIRY = new Set(['종료', '취소', '결함전환', '요청전환']);
// 처리 기한을 우리 쪽이 지켜야 하는 상태 (고객확인중·답변완료는 고객 회신 대기)
const OUR_SIDE = new Set(['접수', '분석중', '답변준비']);
// Salesforce 정기 릴리스(Spring 2월 · Summer 6월 · Winter 10월 무렵) 한 달 전
const RELEASE_PREP_MONTHS = new Set([1, 5, 9]);
const EXPIRY_WINDOW_DAYS = 30;
const CHECK_FRESH_DAYS = 45;
const LIST_LIMIT = 5;
const DATE_RE = /\b(\d{4})-(\d{2})-(\d{2})\b/;

/** 로컬 날짜 YYYY-MM-DD */
function localToday(d = new Date()) {
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

function addDays(ymd, n) {
  const [y, m, d] = ymd.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d + n)).toISOString().slice(0, 10);
}

function daysBetween(a, b) {
  const t = (s) => {
    const [y, m, d] = s.split('-').map(Number);
    return Date.UTC(y, m - 1, d);
  };
  return Math.round((t(b) - t(a)) / 86400000);
}

function readText(file) {
  try {
    return fs.readFileSync(file, 'utf8').replace(/^﻿/, '');
  } catch (_) {
    return null;
  }
}

/**
 * clvs.json 의 phase.
 * @returns {{ value: 'build'|'maintenance', label: string, explicit: boolean, invalid?: string }}
 *   explicit: clvs.json 에 phase 가 적혀 있다 (없으면 안내를 넣지 않아 0.17.0 이전과 같은 출력)
 */
function readPhase(dir) {
  let raw = null;
  const text = readText(path.join(dir, '.claude', 'clvs.json'));
  if (text !== null) {
    try {
      raw = JSON.parse(text);
    } catch (_) {
      raw = null;
    }
  }
  const v = raw && typeof raw === 'object' && !Array.isArray(raw) ? raw.phase : undefined;
  if (v === undefined || v === null || v === '') return { value: 'build', label: PHASES.build, explicit: false };
  const key = String(v).trim().toLowerCase();
  if (Object.prototype.hasOwnProperty.call(PHASES, key)) return { value: key, label: PHASES[key], explicit: true };
  return { value: 'build', label: PHASES.build, explicit: true, invalid: String(v) };
}

/** Markdown 표 한 줄 → 셀 배열 (표가 아니면 null). 셀 양끝의 `코드` 표시는 벗긴다 */
function cells(line) {
  const t = String(line).trim();
  if (!t.startsWith('|')) return null;
  return t
    .replace(/^\|/, '')
    .replace(/\|$/, '')
    .split('|')
    .map((s) => s.trim().replace(/^`(.*)`$/, '$1').trim());
}

const SEPARATOR = /^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)*\|?\s*$/;

/** 텍스트의 Markdown 표들 → [{ line, header, rows }] */
function parseTables(text) {
  const lines = String(text || '').split(/\r?\n/);
  const tables = [];
  for (let i = 0; i < lines.length - 1; i++) {
    const header = cells(lines[i]);
    if (!header || !SEPARATOR.test(lines[i + 1].trim())) continue;
    const rows = [];
    let j = i + 2;
    for (; j < lines.length; j++) {
      const r = cells(lines[j]);
      if (!r) break;
      rows.push(r);
    }
    tables.push({ line: i, header, rows });
    i = j - 1;
  }
  return tables;
}

function limitList(ids) {
  return ids.length > LIST_LIMIT ? `${ids.slice(0, LIST_LIMIT).join(', ')} 외 ${ids.length - LIST_LIMIT}건` : ids.join(', ');
}

/**
 * 문의 원장 요약. 원장이 없으면 null.
 * @returns {null | { open: number, urgent: string[], overdue: string[] }}
 */
function inquiryStatus(dir, today = localToday()) {
  const text = readText(path.join(dir, 'docs', 'sm', 'README.md'));
  if (text === null) return null;
  const table = parseTables(text).find((t) => t.header.includes('INQ-ID'));
  if (!table) return { open: 0, urgent: [], overdue: [] };
  const col = (name) => table.header.findIndex((h) => h.replace(/\s+/g, '') === name.replace(/\s+/g, ''));
  const iPriority = col('우선순위');
  const iStatus = col('상태');
  const iDue = col('처리 기한');
  const out = { open: 0, urgent: [], overdue: [] };
  for (const r of table.rows) {
    const id = r[0] || '';
    if (!/^INQ-\d+/i.test(id)) continue;
    const status = iStatus >= 0 ? r[iStatus] || '' : '';
    if (CLOSED_INQUIRY.has(status)) continue;
    out.open++;
    if (iPriority >= 0 && r[iPriority] === '긴급') out.urgent.push(id);
    const due = iDue >= 0 ? DATE_RE.exec(r[iDue] || '') : null;
    if (due && OUR_SIDE.has(status) && due[0] < today) out.overdue.push(id);
  }
  return out;
}

/**
 * 유지보수 인수인계서 §10 만료·정기 일정 중 기간 안에 만료되거나 이미 만료된 항목.
 * @returns {null | Array<{ item: string, date: string, past: boolean }>}  인수인계서가 없으면 null
 */
function expiryStatus(dir, today = localToday(), windowDays = EXPIRY_WINDOW_DAYS) {
  const text = readText(path.join(dir, 'docs', 'handover', 'sm-handover.md'));
  if (text === null) return null;
  const lines = text.split(/\r?\n/);
  const start = lines.findIndex((l) => /^##\s*10\.\s/.test(l));
  if (start < 0) return [];
  let end = lines.findIndex((l, i) => i > start && /^##\s/.test(l));
  if (end < 0) end = lines.length;
  const limit = addDays(today, windowDays);
  const out = [];
  for (const t of parseTables(lines.slice(start, end).join('\n'))) {
    for (const r of t.rows) {
      const m = DATE_RE.exec(r[1] || '');
      if (!m || m[0] > limit) continue;
      out.push({ item: r[0] || '(항목)', date: m[0], past: m[0] < today });
    }
  }
  return out;
}

/**
 * 정기 릴리스 점검 시기 판단. docs/handover/checks/<YYYY-MM-DD>_<alias>.md 의 가장 최근 날짜를 본다.
 * @returns {{ latest: string|null, due: boolean }}
 */
function checkStatus(dir, today = localToday()) {
  let names = [];
  try {
    names = fs.readdirSync(path.join(dir, 'docs', 'handover', 'checks'));
  } catch (_) {
    names = [];
  }
  const dates = names
    .map((n) => /^(\d{4}-\d{2}-\d{2})_.+\.md$/i.exec(n))
    .filter(Boolean)
    .map((m) => m[1])
    .sort();
  const latest = dates.length ? dates[dates.length - 1] : null;
  const month = Number(today.slice(5, 7));
  const due = RELEASE_PREP_MONTHS.has(month) && (!latest || daysBetween(latest, today) > CHECK_FRESH_DAYS);
  return { latest, due };
}

/**
 * 단계 안내.
 * @param {string} dir
 * @param {{ value: string, label: string, explicit: boolean, invalid?: string }} [phase]  readPhase(dir) 결과
 * @param {{ today?: string }} [deps]  테스트용
 * @returns {{ info: string[], warnings: string[], notices: string[] }}
 *   info: Claude 컨텍스트 줄, warnings: 사용자에게도 보여 줄 경고, notices: 사용자에게도 보여 줄 알림
 */
function phaseStatus(dir, phase = readPhase(dir), deps = {}) {
  const info = [];
  const warnings = [];
  const notices = [];
  if (!phase.explicit) return { info, warnings, notices };
  const today = deps.today || localToday();

  if (phase.invalid !== undefined) {
    warnings.push(`.claude/clvs.json 의 phase 값 '${phase.invalid}' 를 알 수 없습니다. "build"(구축) 또는 "maintenance"(유지보수)로 적으세요. 구축 단계로 봅니다.`);
  }

  if (phase.value === 'build') {
    info.push(
      '- 단계: 구축 (clvs.json phase). 오픈 후 안정화가 끝나고 유지보수 인수인계(`/clvs-salesforce:handover 인수인계` §12.3 확인)를 마치면 PL이 phase 를 "maintenance" 로 바꾼다.'
    );
    return { info, warnings, notices };
  }

  info.push(
    '- 단계: 유지보수 (clvs.json phase). 고객 문의는 `/clvs-salesforce:inquiry` 로 접수·조사하고 답변은 초안만 쓴다(발송은 사람). ' +
      '코드·메타데이터를 바꿔야 하면 inquiry `전환` 으로 DEF·REQ·CR 을 먼저 만들고 그 태그로 커밋한다. 운영 결함 조치는 hotfix 브랜치(docs/git-workflow.md), 운영 반영은 릴리스 절차로 한다.'
  );
  info.push(
    '- 유지보수 기준 문서: docs/handover/sm-handover.md(문서 지도·미결·결정 이력·예상 문의), docs/handover/operations-manual.md(운영 절차), docs/sm/README.md(문의 원장). ' +
      '구축 단계 skill(req-analysis 이관·질문지, data-migration, release-note 오픈, test-scenario 작성·회차, user-training 구성)은 승인된 CR 로 새 범위가 들어올 때만 쓴다.'
  );

  const expiries = expiryStatus(dir, today);
  if (expiries === null) {
    warnings.push('유지보수 단계인데 docs/handover/sm-handover.md(유지보수 인수인계서)가 없습니다. PL이 `/clvs-salesforce:handover 인수인계` 로 만드세요.');
  } else {
    for (const e of expiries.slice(0, LIST_LIMIT)) {
      if (e.past) warnings.push(`${e.item} 이(가) ${e.date} 에 만료되었습니다 (sm-handover §10). 갱신 여부를 확인하세요.`);
      else notices.push(`${e.item} 만료 예정 ${e.date} (sm-handover §10).`);
    }
    if (expiries.length > LIST_LIMIT) notices.push(`만료 일정 ${expiries.length - LIST_LIMIT}건 더 있음 (sm-handover §10).`);
  }

  const inq = inquiryStatus(dir, today);
  if (inq === null) {
    info.push('- 문의 원장: docs/sm/README.md 없음 (첫 `inquiry 접수` 때 만든다).');
  } else {
    info.push(`- 문의: 미결 ${inq.open}건 (긴급 ${inq.urgent.length}, 처리 기한 지남 ${inq.overdue.length}) — docs/sm/README.md`);
    if (inq.urgent.length) warnings.push(`긴급 문의가 미결입니다: ${limitList(inq.urgent)}. PM 보고 여부를 확인하세요.`);
    if (inq.overdue.length) warnings.push(`처리 기한이 지난 문의: ${limitList(inq.overdue)}.`);
  }

  const chk = checkStatus(dir, today);
  if (chk.due) {
    notices.push(
      `Salesforce 정기 릴리스(2·6·10월)가 다가옵니다. 최근 정기 점검: ${chk.latest || '기록 없음'} — \`/clvs-salesforce:handover 점검 --target-org <운영 alias>\` (읽기 전용).`
    );
  }
  return { info, warnings, notices };
}

module.exports = {
  PHASES,
  readPhase,
  phaseStatus,
  inquiryStatus,
  expiryStatus,
  checkStatus,
  parseTables,
  localToday,
  addDays,
  daysBetween,
};
