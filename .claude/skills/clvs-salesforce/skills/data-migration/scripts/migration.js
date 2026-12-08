#!/usr/bin/env node
'use strict';
// CLVS data-migration — 이관 CSV 도구 (clvs-salesforce 0.14.0)
//
// 원천·적재·결과 CSV 에는 고객 실데이터가 들어 있다. 이 도구는 레코드 값을 출력하지 않고
// 건수·컬럼 통계·오류 유형만 보여 준다. guard-sf-org hook 은 migration-data/ 를 읽는 명령 중
// 이 스크립트(플러그인 내장본 경로)만 확인 없이 통과시킨다.
//
//   node <이 파일> profile <csv> [--encoding utf-8|euc-kr|cp949] [--delimiter comma|tab|semicolon|pipe] [--json]
//       행 수, 컬럼별 채움 건수·고유값 수·최대 길이·값 형태(숫자/날짜/코드 등)·개인정보 추정 표시
//   node <이 파일> count <csv> [--encoding …] [--delimiter …]
//       행 수만 (대사용)
//   node <이 파일> values <csv> --column <이름> [--limit 50] [--allow-flagged]
//       코드성 컬럼의 고유값과 건수 (코드값 → Picklist 매핑용). 고유값이 limit 를 넘거나
//       개인정보로 추정되는 컬럼은 거부한다. 이메일·전화·주민번호 형태의 값은 가린다
//   node <이 파일> errors <결과 csv> [--top 20] [--json]
//       sf data bulk results 의 *-failed-records.csv / Data Loader error*.csv 의 오류 메시지를 유형별로 센다
//       (메시지 안의 값·Id 는 가린다). 성공 파일이면 성공·생성·수정 건수
//
// 모듈 (scripts/migration/ 변환 스크립트에서):
//   const mig = require('../../.claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js');
//   await mig.readCsv(file, { encoding }, (row, i) => { ... });   // row: { 컬럼명: 값 }
//   const out = mig.createCsvWriter(file, ['Name', 'LegacyId__c']); out.write({ ... }); await out.close();
//   mig.fmt.date('2024.03.05') → '2024-03-05', mig.fmt.datetime('2024-03-05 13:20') → '2024-03-05T13:20:00+09:00'

const fs = require('fs');

// ---------------------------------------------------------------------------
// CSV 읽기 (스트리밍, 따옴표·따옴표 안 줄바꿈·CRLF·BOM)
// ---------------------------------------------------------------------------

const DELIMITERS = { comma: ',', tab: '\t', semicolon: ';', pipe: '|', ',': ',', '\t': '\t', ';': ';', '|': '|' };

function normalizeEncoding(enc) {
  const e = String(enc || 'utf-8').toLowerCase().replace(/_/g, '-');
  if (['utf8', 'utf-8'].includes(e)) return 'utf-8';
  if (['cp949', 'ms949', 'euc-kr', 'euckr', 'windows-949', 'ks-c-5601-1987'].includes(e)) return 'euc-kr';
  throw new Error(`지원하지 않는 인코딩: ${enc} (utf-8 / euc-kr / cp949)`);
}

class CsvParser {
  constructor(delimiter, onRecord) {
    this.d = delimiter;
    this.onRecord = onRecord;
    this.field = '';
    this.record = [];
    this.inQuotes = false;
    this.quoteSeen = false; // 따옴표 안에서 " 를 만났고 다음 글자를 아직 보지 않음
    this.started = false;
    this.pendingCR = false;
  }
  push(text) {
    let s = text;
    if (!this.started) {
      if (s.charCodeAt(0) === 0xfeff) s = s.slice(1);
      if (s.length) this.started = true;
    }
    for (let i = 0; i < s.length; i++) {
      const ch = s[i];
      if (this.pendingCR) {
        this.pendingCR = false;
        if (ch === '\n') continue;
      }
      if (this.inQuotes) {
        if (this.quoteSeen) {
          this.quoteSeen = false;
          if (ch === '"') {
            this.field += '"';
            continue;
          }
          this.inQuotes = false; // 닫는 따옴표였다 — 아래에서 이 글자를 일반 글자로 처리
        } else if (ch === '"') {
          this.quoteSeen = true;
          continue;
        } else {
          this.field += ch;
          continue;
        }
      }
      if (ch === '"' && this.field === '') {
        this.inQuotes = true;
      } else if (ch === this.d) {
        this.record.push(this.field);
        this.field = '';
      } else if (ch === '\n' || ch === '\r') {
        this.endRecord();
        if (ch === '\r') this.pendingCR = true;
      } else {
        this.field += ch;
      }
    }
  }
  endRecord() {
    this.record.push(this.field);
    this.field = '';
    const rec = this.record;
    this.record = [];
    if (rec.length === 1 && rec[0] === '') return; // 빈 줄
    this.onRecord(rec);
  }
  end() {
    if (this.inQuotes && !this.quoteSeen) throw new Error('닫히지 않은 따옴표가 있습니다 (파일 끝)');
    this.inQuotes = false;
    this.quoteSeen = false;
    if (this.field !== '' || this.record.length) this.endRecord();
  }
}

/**
 * CSV 를 한 행씩 읽는다.
 * @param {string} file
 * @param {{ encoding?: string, delimiter?: string }} [opts]
 * @param {(row: Object<string,string>, index: number, values: string[], header: string[]) => void} [onRow]
 * @returns {Promise<{ header: string[], rows: number, encoding: string, badRows: number[] }>}
 */
function readCsv(file, opts = {}, onRow) {
  const encoding = normalizeEncoding(opts.encoding);
  const delimiter = DELIMITERS[opts.delimiter || 'comma'] || opts.delimiter;
  if (!delimiter || delimiter.length !== 1) return Promise.reject(new Error(`구분자를 알 수 없습니다: ${opts.delimiter}`));
  const decoder = new TextDecoder(encoding, { fatal: true });
  let header = null;
  let rows = 0;
  const badRows = []; // 컬럼 수가 머리글과 다른 행 (최대 20개 행 번호)
  const parser = new CsvParser(delimiter, (rec) => {
    if (!header) {
      header = rec.map((h) => h.trim());
      return;
    }
    rows++;
    if (rec.length !== header.length && badRows.length < 20) badRows.push(rows);
    if (onRow) {
      const row = {};
      header.forEach((h, i) => {
        row[h] = rec[i] === undefined ? '' : rec[i];
      });
      onRow(row, rows, rec, header);
    }
  });
  return new Promise((resolve, reject) => {
    const stream = fs.createReadStream(file);
    stream.on('data', (chunk) => {
      try {
        parser.push(decoder.decode(chunk, { stream: true }));
      } catch (e) {
        stream.destroy();
        reject(decodeError(e, encoding));
      }
    });
    stream.on('error', reject);
    stream.on('end', () => {
      try {
        parser.push(decoder.decode());
        parser.end();
        resolve({ header: header || [], rows, encoding, badRows });
      } catch (e) {
        reject(decodeError(e, encoding));
      }
    });
  });
}

function decodeError(e, encoding) {
  if (e && e.code === 'ERR_ENCODING_INVALID_ENCODED_DATA') {
    return new Error(
      encoding === 'utf-8'
        ? 'UTF-8 이 아닌 파일입니다. --encoding euc-kr 로 다시 실행하세요 (Bulk API 는 UTF-8 만 받으므로 적재 파일은 변환 스크립트에서 UTF-8 로 쓴다)'
        : `${encoding} 으로 읽을 수 없는 바이트가 있습니다 (원천 추출 인코딩을 확인하세요)`
    );
  }
  return e;
}

// ---------------------------------------------------------------------------
// CSV 쓰기 (UTF-8, BOM 없음, LF — sf data import bulk --line-ending LF 와 맞춘다)
// ---------------------------------------------------------------------------

function csvCell(v) {
  if (v === null || v === undefined) return '';
  const s = String(v);
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

/**
 * @param {string} file
 * @param {string[]} header  Salesforce 필드 API Name (관계는 `Account.LegacyId__c` 처럼)
 */
function createCsvWriter(file, header) {
  const out = fs.createWriteStream(file, { encoding: 'utf8' });
  out.write(header.map(csvCell).join(',') + '\n');
  let rows = 0;
  return {
    write(row) {
      const values = Array.isArray(row) ? row : header.map((h) => row[h]);
      out.write(values.map(csvCell).join(',') + '\n');
      rows++;
    },
    get rows() {
      return rows;
    },
    close() {
      return new Promise((resolve, reject) => {
        out.on('error', reject);
        out.end(() => resolve(rows));
      });
    },
  };
}

// ---------------------------------------------------------------------------
// 값 형태 판별
// ---------------------------------------------------------------------------

const RE = {
  int: /^[+-]?\d{1,3}(,\d{3})+$|^[+-]?\d+$/,
  dec: /^[+-]?(\d{1,3}(,\d{3})+|\d+)?\.\d+$/,
  date: /^(19|20)\d{2}[-./](0?[1-9]|1[0-2])[-./](0?[1-9]|[12]\d|3[01])$/,
  date8: /^(19|20)\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])$/,
  datetime: /^(19|20)\d{2}[-./]?(0?[1-9]|1[0-2])[-./]?(0?[1-9]|[12]\d|3[01])[ T]([01]?\d|2[0-3]):[0-5]\d(:[0-5]\d(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})?$/,
  bool: /^(y|n|yes|no|true|false|t|f)$/i,
  email: /^[^\s@]+@[^\s@]+\.[^\s@]+$/,
  phone: /^(\+?82[- ]?)?0\d{1,2}[- )]?\d{3,4}[- ]?\d{4}$/,
  rrn: /^\d{6}-?[1-8]\d{6}$/,
  card: /^\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}$/,
};

const SHAPE_LABEL = {
  int: '정수',
  dec: '소수',
  date: '날짜',
  date8: '날짜(YYYYMMDD)',
  datetime: '날짜시간',
  bool: '예/아니오',
  email: '이메일',
  phone: '전화번호',
  rrn: '주민번호 형태',
  card: '카드번호 형태',
  text: '텍스트',
};
const PII_SHAPES = new Set(['email', 'phone', 'rrn', 'card']);

function shapeOf(v) {
  if (RE.rrn.test(v)) return 'rrn';
  if (RE.card.test(v)) return 'card';
  if (RE.phone.test(v)) return 'phone';
  if (RE.date8.test(v)) return 'date8';
  if (RE.int.test(v)) return 'int';
  if (RE.dec.test(v)) return 'dec';
  if (RE.date.test(v)) return 'date';
  if (RE.datetime.test(v)) return 'datetime';
  if (RE.bool.test(v)) return 'bool';
  if (RE.email.test(v)) return 'email';
  return 'text';
}

// 컬럼 이름으로 본 개인정보 추정 (한글·영문, 구시스템의 대문자·밑줄 이름 포함)
const PII_NAME_RE =
  /(성명|이름|고객명|회원명|담당자|대표자|연락처|전화|휴대|핸드폰|팩스|메일|주소|우편|생년|생일|주민|계좌|카드|여권|면허|성별|나이|email|e_?mail|phone|mobile|cell|tel(?![a-z])|fax|addr|zip|postal|birth|dob|ssn|rrn|passport|licen[cs]e|gender|(^|_)age($|_)|first_?name|last_?name|full_?name|person|contact_?nm|cust(omer)?_?(nm|name)|emp(loyee)?_?(nm|name)|user_?(nm|name)|owner_?(nm|name))/i;

function piiByName(name) {
  return PII_NAME_RE.test(name);
}

function mask(v) {
  const s = v.trim();
  const shape = shapeOf(s);
  return PII_SHAPES.has(shape) ? `<${SHAPE_LABEL[shape]}>` : v;
}

// ---------------------------------------------------------------------------
// 명령
// ---------------------------------------------------------------------------

const DISTINCT_CAP = 1000;

async function profile(file, opts) {
  const cols = [];
  const newCol = (name) => ({ name, filled: 0, distinct: new Set(), over: false, maxLength: 0, shapes: {} });
  const res = await readCsv(file, opts, (row, i, values, header) => {
    if (!cols.length) header.forEach((name) => cols.push(newCol(name)));
    cols.forEach((col, idx) => {
      const raw = values[idx] === undefined ? '' : values[idx];
      const v = raw.trim();
      if (!v) return;
      col.filled++;
      if (raw.length > col.maxLength) col.maxLength = raw.length;
      if (!col.over) {
        col.distinct.add(v);
        if (col.distinct.size > DISTINCT_CAP) {
          col.over = true;
          col.distinct = null;
        }
      }
      const s = shapeOf(v);
      col.shapes[s] = (col.shapes[s] || 0) + 1;
    });
  });
  if (!cols.length) res.header.forEach((name) => cols.push(newCol(name)));
  const columns = cols.map((col) => {
    const shapes = Object.entries(col.shapes).sort((a, b) => b[1] - a[1]);
    const shapeText = shapes
      .slice(0, 2)
      .map(([k, n]) => `${SHAPE_LABEL[k]} ${Math.round((n / col.filled) * 100)}%`)
      .join(', ');
    const distinct = col.over ? DISTINCT_CAP + 1 : col.distinct.size;
    const piiShape = shapes.some(([k, n]) => PII_SHAPES.has(k) && n / col.filled >= 0.5);
    return {
      name: col.name,
      filled: col.filled,
      fillRate: res.rows ? Math.round((col.filled / res.rows) * 1000) / 10 : 0,
      distinct,
      distinctText: col.over ? `>${DISTINCT_CAP}` : String(distinct),
      maxLength: col.maxLength,
      shape: shapeText || '(빈 컬럼)',
      codeLike: !col.over && distinct > 0 && distinct <= 50 && col.filled > distinct,
      pii: piiShape || piiByName(col.name),
    };
  });
  return { file, encoding: res.encoding, rows: res.rows, columnCount: res.header.length, badRows: res.badRows, columns };
}

function profileMarkdown(p) {
  const lines = [];
  lines.push(`- 파일: \`${p.file}\` · 인코딩: ${p.encoding}${p.encoding === 'utf-8' ? '' : ' (적재 파일은 UTF-8 로 변환)'} · 행 수: ${p.rows} · 컬럼 수: ${p.columnCount}`);
  if (p.badRows.length) lines.push(`- 컬럼 수가 머리글과 다른 행: ${p.badRows.join(', ')}${p.badRows.length >= 20 ? ' …' : ''} (구분자·따옴표·줄바꿈 확인)`);
  lines.push('');
  lines.push('| # | 원천 컬럼 | 채움 | 채움률 | 고유값 | 최대 길이 | 값 형태 | 코드성 | 개인정보 추정 |');
  lines.push('| --- | --- | --- | --- | --- | --- | --- | --- | --- |');
  p.columns.forEach((c, i) => {
    lines.push(`| ${i + 1} | \`${c.name}\` | ${c.filled} | ${c.fillRate}% | ${c.distinctText} | ${c.maxLength} | ${c.shape} | ${c.codeLike ? '예' : ''} | ${c.pii ? '예' : ''} |`);
  });
  lines.push('');
  lines.push('> 값은 출력하지 않는다. 코드성 컬럼의 값 목록은 `values --column <이름>`, 개인정보 추정 컬럼은 매핑 문서에 값 없이 규칙만 적는다.');
  return lines.join('\n');
}

async function values(file, opts) {
  const column = opts.column;
  if (!column) throw new Error('--column <원천 컬럼 이름> 이 필요합니다');
  const limit = Number(opts.limit || 50);
  if (piiByName(column) && !opts.allowFlagged) {
    throw new Error(`'${column}' 은 이름으로 보아 개인정보 컬럼으로 추정됩니다. 코드성 컬럼(상태·구분 코드)이 확실할 때만 사용자 확인 후 --allow-flagged 로 다시 실행하세요`);
  }
  const counts = new Map();
  let over = false;
  let found = false;
  const res = await readCsv(file, opts, (row) => {
    if (!(column in row)) return;
    found = true;
    if (over) return;
    const v = row[column].trim();
    counts.set(v, (counts.get(v) || 0) + 1);
    if (counts.size > limit) over = true;
  });
  if (!found && !res.header.includes(column)) throw new Error(`컬럼 '${column}' 이 없습니다. 컬럼: ${res.header.join(', ')}`);
  if (over) throw new Error(`'${column}' 의 고유값이 ${limit}개를 넘습니다. 코드성 컬럼이 아니면 값 목록을 뽑지 않습니다 (매핑 문서에는 변환 규칙만 적는다)`);
  const list = [...counts.entries()].sort((a, b) => b[1] - a[1]).map(([v, n]) => ({ value: v === '' ? '(빈 값)' : mask(v), count: n }));
  return { file, column, rows: res.rows, distinct: list.length, values: list };
}

function valuesMarkdown(r) {
  const lines = [`- \`${r.file}\` · 컬럼 \`${r.column}\` · 행 ${r.rows} · 고유값 ${r.distinct}`, '', '| 원천 값 | 건수 | 대상 값 (Picklist API Name) |', '| --- | --- | --- |'];
  r.values.forEach((v) => lines.push(`| ${String(v.value).replace(/\|/g, '\\|')} | ${v.count} | |`));
  return lines.join('\n');
}

const ERROR_COLUMNS = ['sf__Error', 'ERROR', 'Error', 'error', 'sf__error'];
const ID_RE = /\b(?=[0-9A-Za-z]*\d)(?=[0-9A-Za-z]*[A-Za-z])[0-9A-Za-z]{15}(?:[0-9A-Za-z]{3})?\b/g;

/** 오류 메시지에서 레코드 값·Id 를 가린다 */
function normalizeError(msg) {
  let m = String(msg || '').replace(/\s+/g, ' ').trim();
  m = m.replace(/(data value too large:).*?(\(max length=\d+\))/gi, '$1 <값> $2');
  m = m.replace(/(invalid email address:).*?(?=:|$)/gi, '$1 <값>');
  m = m.replace(/(duplicate value found:.*?with id:)\s*\S+/gi, '$1 <Id>');
  m = m.replace(/[^\s@:;,]+@[^\s@:;,]+\.[A-Za-z]{2,}/g, '<email>');
  m = m.replace(/(\+?82[- ]?)?0\d{1,2}[- ]\d{3,4}[- ]\d{4}/g, '<phone>');
  m = m.replace(/\d{6}-[1-8]\d{6}/g, '<주민번호>');
  m = m.replace(ID_RE, '<Id>');
  return m.length > 200 ? m.slice(0, 200) + '…' : m;
}

async function errors(file, opts) {
  let column = null;
  let total = 0;
  let created = 0;
  let success = false;
  const groups = new Map();
  const res = await readCsv(file, opts, (row) => {
    if (column === null) {
      column = ERROR_COLUMNS.find((c) => c in row) || '';
      success = !column && ('sf__Id' in row || 'ID' in row || 'Id' in row);
    }
    total++;
    if (column) {
      const key = normalizeError(row[column]) || '(메시지 없음)';
      groups.set(key, (groups.get(key) || 0) + 1);
    } else if (success && String(row.sf__Created || '').toLowerCase() === 'true') {
      created++;
    }
  });
  if (column === null) column = ERROR_COLUMNS.find((c) => res.header.includes(c)) || '';
  const top = Number(opts.top || 20);
  const list = [...groups.entries()].sort((a, b) => b[1] - a[1]).map(([message, count]) => ({ code: (/^([A-Z_]{4,}):/.exec(message) || [])[1] || '', message, count }));
  return {
    file,
    kind: column ? 'failed' : success ? 'success' : 'unknown',
    errorColumn: column || null,
    rows: total,
    created: success ? created : undefined,
    groups: list.slice(0, top),
    otherGroups: Math.max(0, list.length - top),
  };
}

function errorsMarkdown(r) {
  if (r.kind === 'success') return `- 성공 파일 \`${r.file}\` · ${r.rows}건 (생성 ${r.created} / 수정 ${r.rows - r.created})`;
  if (r.kind === 'unknown') return `- \`${r.file}\` 에서 오류 컬럼(${ERROR_COLUMNS.join(', ')})을 찾지 못했습니다 · ${r.rows}행`;
  const lines = [`- 실패 파일 \`${r.file}\` · ${r.rows}건 · 오류 유형 ${r.groups.length + r.otherGroups}개`, '', '| # | 오류 코드 | 메시지 (값·Id 가림) | 건수 |', '| --- | --- | --- | --- |'];
  r.groups.forEach((g, i) => lines.push(`| ${i + 1} | ${g.code} | ${g.message.replace(/\|/g, '\\|')} | ${g.count} |`));
  if (r.otherGroups) lines.push(`| | | 그 밖의 유형 ${r.otherGroups}개 | |`);
  return lines.join('\n');
}

// ---------------------------------------------------------------------------
// 변환 스크립트용 값 변환 (원천 형식 → Bulk API 형식)
// ---------------------------------------------------------------------------

const pad = (n) => String(n).padStart(2, '0');

const fmt = {
  /** '2024.3.5' · '2024/03/05' · '20240305' · '2024-03-05' → '2024-03-05'. 빈 값 → ''. 형식이 다르면 null */
  date(v) {
    const s = String(v || '').trim();
    if (!s) return '';
    let m = /^((?:19|20)\d{2})[-./](\d{1,2})[-./](\d{1,2})$/.exec(s) || /^((?:19|20)\d{2})(\d{2})(\d{2})$/.exec(s);
    if (!m) return null;
    const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
    const dt = new Date(Date.UTC(y, mo - 1, d));
    if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== mo - 1 || dt.getUTCDate() !== d) return null;
    return `${y}-${pad(mo)}-${pad(d)}`;
  },
  /** '2024-03-05 13:20[:10]' (원천 시각, 기본 KST) → '2024-03-05T13:20:10+09:00'. 형식이 다르면 null */
  datetime(v, offset = '+09:00') {
    const s = String(v || '').trim();
    if (!s) return '';
    const m = /^(.+?)[ T](\d{1,2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?$/.exec(s);
    if (!m) return null;
    const d = fmt.date(m[1]);
    if (!d || Number(m[2]) > 23) return null;
    return `${d}T${pad(m[2])}:${m[3]}:${m[4] || '00'}${offset}`;
  },
  /** Y/N, 1/0, true/false, 예/아니오 → 'true'/'false'. 빈 값 → ''. 그 밖 → null */
  bool(v) {
    const s = String(v || '').trim().toLowerCase();
    if (!s) return '';
    if (['y', 'yes', 't', 'true', '1', '예'].includes(s)) return 'true';
    if (['n', 'no', 'f', 'false', '0', '아니오'].includes(s)) return 'false';
    return null;
  },
  /** '1,234.50' → '1234.50'. 숫자가 아니면 null */
  number(v) {
    const s = String(v || '').trim().replace(/,/g, '');
    if (!s) return '';
    return /^[+-]?(\d+\.?\d*|\.\d+)$/.test(s) ? s : null;
  },
};

/**
 * 코드값 → Picklist API Name. 매핑에 없으면 fallback (기본 null = 거부 대상)
 * @param {Object<string,string>} map
 */
function mapCode(map, v, fallback = null) {
  const s = String(v === undefined || v === null ? '' : v).trim();
  if (!s) return '';
  return Object.prototype.hasOwnProperty.call(map, s) ? map[s] : fallback;
}

// ---------------------------------------------------------------------------
// CLI
// ---------------------------------------------------------------------------

function parseArgs(argv) {
  const opts = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--json') opts.json = true;
    else if (a === '--allow-flagged') opts.allowFlagged = true;
    else if (a.startsWith('--')) {
      const key = a.slice(2).replace(/-([a-z])/g, (_, ch) => ch.toUpperCase());
      opts[key] = argv[++i];
    } else opts._.push(a);
  }
  return opts;
}

const USAGE = `사용법:
  node migration.js profile <csv> [--encoding utf-8|euc-kr] [--delimiter comma|tab|semicolon|pipe] [--json]
  node migration.js count <csv> [--encoding …]
  node migration.js values <csv> --column <이름> [--limit 50] [--allow-flagged]
  node migration.js errors <결과 csv> [--top 20] [--json]`;

async function main(argv) {
  const opts = parseArgs(argv);
  const [cmd, file] = opts._;
  if (!cmd || !file) {
    process.stdout.write(USAGE + '\n');
    return 2;
  }
  if (!fs.existsSync(file)) throw new Error(`파일이 없습니다: ${file}`);
  let result;
  let md;
  if (cmd === 'profile') {
    result = await profile(file, opts);
    md = profileMarkdown(result);
  } else if (cmd === 'count') {
    const r = await readCsv(file, opts);
    result = { file, rows: r.rows, encoding: r.encoding, badRows: r.badRows };
    md = `- \`${file}\` · ${r.rows}행 · ${r.encoding}${r.badRows.length ? ` · 컬럼 수가 다른 행 ${r.badRows.length}개 이상` : ''}`;
  } else if (cmd === 'values') {
    result = await values(file, opts);
    md = valuesMarkdown(result);
  } else if (cmd === 'errors') {
    result = await errors(file, opts);
    md = errorsMarkdown(result);
  } else {
    process.stdout.write(USAGE + '\n');
    return 2;
  }
  process.stdout.write((opts.json ? JSON.stringify(result, null, 2) : md) + '\n');
  return 0;
}

if (require.main === module) {
  main(process.argv.slice(2)).then(
    (code) => process.exit(code),
    (e) => {
      process.stderr.write(`[CLVS migration] ${e && e.message ? e.message : e}\n`);
      process.exit(1);
    }
  );
}

module.exports = { readCsv, createCsvWriter, profile, values, errors, normalizeError, shapeOf, piiByName, fmt, mapCode, CsvParser, main };
