#!/usr/bin/env node
'use strict';
// PostToolUse(Write|Edit) — Apex 저장 직후 CLVS 표준과 Salesforce 권장 사항 위반을 빠르게 찾아 Claude에게 되돌려준다.
// 정적 분석의 대체가 아니라 "즉시 피드백"용 휴리스틱이다. 정식 검사는 sf code-analyzer run (프로젝트 code-analyzer.yml).
//
// [수정 필요] decision=block — Claude가 바로 고친다
//  - Trigger 파일 안의 로직(SOQL/DML/루프) → Handler로 이동
//  - for/while 루프 안의 SOQL / DML
//  - 하드코딩: Record Id, Org URL(My Domain·*.force.com 등), setEndpoint 의 URL(→ Named Credential `callout:`)
//  - 최상위 class의 sharing 선언 누락
//  - 빈 catch 블록
//  - WITH SECURITY_ENFORCED 를 API 67.0+ 클래스에서 사용 (Salesforce: 67.0부터 사용 불가 → WITH USER_MODE)
//  - testMethod 키워드 (deprecated → @IsTest)
//  - 테스트 클래스의 SeeAllData=true, Assert 없는 테스트 메서드
//  - -meta.xml 누락
// [확인 권장] hookSpecificOutput.additionalContext — 작업을 막지 않고 Claude에게 알린다
//  - WITH SECURITY_ENFORCED (API 66.0 이하) → 지금 WITH USER_MODE 로 바꿔 두면 API 버전 상향 때 깨지지 않는다
//  - API 67.0+ 클래스의 system mode 사용(WITH SYSTEM_MODE, AccessLevel.SYSTEM_MODE, `as system`) 사유 주석 누락
//  - without sharing 사유 주석 누락
//  - @future 사용 → Queueable
//  - 운영 코드의 System.debug
//  - 문자열 연결로 만든 동적 SOQL → 바인드 변수 / Database.queryWithBinds
//
// .claude/clvs.json
//  - hooks.apexCheck=false    : 이 hook 전체를 끈다 (레거시 코드가 많은 프로젝트)
//  - hooks.apexWarnings=false : [확인 권장] 항목만 끈다
//  - hooks.formatOnEdit=true  : 프로젝트 로컬 prettier로 포맷

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const c = require('./lib/common');

const ID_PREFIXES = ['001', '003', '005', '006', '00Q', '00G', '00D', '00E', '00e', '012', '500', '701', '800', '801', '802', '00T', '00U', '01t', '01s', '0Q0'];
// API 67.0 (Summer '26)부터 Apex DB 작업의 기본 실행 모드가 user mode 다 (Apex Versioned Behavior Changes)
const USER_MODE_DEFAULT_API = 67;

/**
 * 주석(과 선택적으로 문자열 리터럴 내용)을 같은 길이의 공백으로 치환한다 (줄 번호·위치 보존).
 * keepStrings=true 이면 문자열 리터럴은 그대로 둔다.
 */
function strip(src, keepStrings) {
  let out = '';
  let i = 0;
  while (i < src.length) {
    const ch = src[i];
    const next = src[i + 1];
    if (ch === '/' && next === '/') {
      while (i < src.length && src[i] !== '\n') { out += ' '; i++; }
    } else if (ch === '/' && next === '*') {
      while (i < src.length && !(src[i] === '*' && src[i + 1] === '/')) { out += src[i] === '\n' ? '\n' : ' '; i++; }
      if (i < src.length) { out += '  '; i += 2; }
    } else if (ch === "'") {
      out += "'"; i++;
      while (i < src.length && src[i] !== "'") {
        if (src[i] === '\\') {
          out += keepStrings ? src.slice(i, i + 2) : '  ';
          i += 2;
          continue;
        }
        out += keepStrings ? src[i] : (src[i] === '\n' ? '\n' : ' ');
        i++;
      }
      if (i < src.length) { out += "'"; i++; }
    } else {
      out += ch; i++;
    }
  }
  return out;
}

/** 주석과 문자열 리터럴을 공백으로 치환 (코드 구조만 남긴다) */
function stripCommentsAndStrings(src) {
  return strip(src, false);
}

/** 주석만 공백으로 치환 (문자열 리터럴은 남긴다) */
function stripComments(src) {
  return strip(src, true);
}

function lineOf(src, index) {
  return src.slice(0, index).split('\n').length;
}

/** 괄호 '(' 바로 뒤 index 부터 짝이 맞는 ')' 직전까지의 내용 */
function parenContent(code, start) {
  let depth = 1;
  let i = start;
  while (i < code.length && depth > 0) {
    if (code[i] === '(') depth++;
    else if (code[i] === ')') depth--;
    i++;
  }
  return code.slice(start, i - 1);
}

/** for/while 루프 본문 범위 [start, end) 목록 */
function loopRanges(code) {
  const ranges = [];
  const re = /\b(for|while)\s*\(/g;
  let m;
  while ((m = re.exec(code)) !== null) {
    // 조건부 괄호 건너뛰기
    let i = m.index + m[0].length;
    let depth = 1;
    while (i < code.length && depth > 0) {
      if (code[i] === '(') depth++;
      else if (code[i] === ')') depth--;
      i++;
    }
    while (i < code.length && /\s/.test(code[i])) i++;
    if (code[i] !== '{') continue; // 한 줄 루프는 생략
    const start = i;
    depth = 0;
    for (; i < code.length; i++) {
      if (code[i] === '{') depth++;
      else if (code[i] === '}') { depth--; if (depth === 0) break; }
    }
    ranges.push([start, i]);
  }
  return ranges;
}

const SOQL_RE = /\[\s*select\b|\bDatabase\.(query|queryWithBinds|getQueryLocator|getQueryLocatorWithBinds|countQuery|countQueryWithBinds)\s*\(/gi;
const DML_RE = /(^|[;{}\s])(insert|update|upsert|delete|undelete|merge)\s+[A-Za-z_(]|\bDatabase\.(insert|update|upsert|delete|undelete|merge)\s*\(/gim;
const ORG_URL_RE = /https?:\/\/[^\s'"]*?(\.my\.salesforce\.com|\.my\.salesforce-sites\.com|\.my\.site\.com|\.force\.com|\.visualforce\.com)|https?:\/\/(na|eu|ap|cs|um|gs)\d+\.salesforce\.com/i;
const SYSTEM_MODE_RE = /\bWITH\s+SYSTEM_MODE\b|\bAccessLevel\.SYSTEM_MODE\b|\b(insert|update|upsert|delete|undelete|merge)\s+as\s+system\b/gi;

function allMatches(re, text) {
  const r = new RegExp(re.source, re.flags.includes('g') ? re.flags : `${re.flags}g`);
  const out = [];
  let m;
  while ((m = r.exec(text)) !== null) {
    out.push(m);
    if (m[0] === '') r.lastIndex++;
  }
  return out;
}

/**
 * @param {string} filePath  .cls / .trigger 경로 (-meta.xml 확인에 사용)
 * @param {string} src       파일 내용
 * @param {{ apiVersion?: number|null, sourceApiVersion?: number|null }} [opts]
 *        apiVersion 을 주지 않으면 -meta.xml → sfdx-project.json sourceApiVersion 순으로 판단
 * @returns {{ errors: string[], warnings: string[], apiVersion: number|null }}
 */
function analyzeApex(filePath, src, opts = {}) {
  const errors = [];
  const warnings = [];
  const code = stripCommentsAndStrings(src); // 코드 구조
  const noComments = stripComments(src); // 문자열 리터럴 포함
  const srcLines = src.split('\n');
  const ncLines = noComments.split('\n');
  const isTrigger = filePath.endsWith('.trigger');
  const isTest = /@istest\b/i.test(code);

  const metaVersion = c.metaApiVersion(filePath);
  const apiVersion =
    opts.apiVersion !== undefined ? opts.apiVersion : metaVersion !== null ? metaVersion : opts.sourceApiVersion != null ? opts.sourceApiVersion : null;
  const userModeDefault = apiVersion !== null && apiVersion >= USER_MODE_DEFAULT_API;

  /** n행(1-based) 또는 바로 위 두 줄에 주석이 있는가 */
  const hasCommentNear = (lineNo) => {
    for (let k = lineNo - 3; k <= lineNo - 1; k++) {
      if (k >= 0 && k < srcLines.length && srcLines[k] !== ncLines[k]) return true;
    }
    return false;
  };

  // 1) Trigger 안 로직
  if (isTrigger) {
    if (new RegExp(SOQL_RE.source, 'i').test(code) || new RegExp(DML_RE.source, 'im').test(code) || /\b(for|while)\s*\(/.test(code)) {
      errors.push('Trigger 파일에 SOQL/DML/루프가 있습니다. CLVS 표준: Trigger는 Handler 호출 한 줄만 두고 로직은 <Object>TriggerHandler 로 옮기세요 (clvs-apex-standards 참고).');
    }
  }

  // 2) 루프 안 SOQL/DML
  const ranges = loopRanges(code);
  const inLoop = (idx) => ranges.some(([s, e]) => idx > s && idx < e);
  for (const [re, label] of [[SOQL_RE, 'SOQL'], [DML_RE, 'DML']]) {
    for (const m of allMatches(re, code)) {
      if (inLoop(m.index)) {
        errors.push(`${lineOf(code, m.index)}행: 루프 안에서 ${label} 실행 — Governor Limit 위험. 루프 밖에서 Collection으로 한 번에 처리하세요.`);
      }
    }
  }

  // 3) 하드코딩 — Record Id / setEndpoint URL / Org URL (주석 제외, 문자열 리터럴 대상)
  for (const m of allMatches(/'([a-zA-Z0-9]{15}|[a-zA-Z0-9]{18})'/g, noComments)) {
    const v = m[1];
    if (ID_PREFIXES.includes(v.slice(0, 3)) && /\d/.test(v.slice(3))) {
      errors.push(`${lineOf(noComments, m.index)}행: 하드코딩된 Record Id '${v}' — Org마다 Id가 다릅니다. Custom Metadata, Custom Label, DeveloperName 조회로 바꾸세요.`);
    }
  }
  const endpointLiterals = new Set();
  for (const m of allMatches(/\.setEndpoint\s*\(\s*'(https?:[^']*)'/gi, noComments)) {
    endpointLiterals.add(m.index + m[0].indexOf("'"));
    errors.push(
      `${lineOf(noComments, m.index)}행: setEndpoint 에 URL이 하드코딩되어 있습니다 — Named Credential(+ External Credential)을 만들고 'callout:<NamedCredential>/<path>' 로 호출하세요. 인증정보도 코드에 두지 않습니다.`
    );
  }
  for (const m of allMatches(/'((?:\\.|[^'\\\n])*)'/g, noComments)) {
    if (endpointLiterals.has(m.index)) continue;
    if (ORG_URL_RE.test(m[1])) {
      errors.push(
        `${lineOf(noComments, m.index)}행: Salesforce Org URL이 하드코딩되어 있습니다 — Sandbox·My Domain 변경 시 깨집니다. URL.getOrgDomainUrl(), System.DomainCreator, 또는 Named Credential을 사용하세요.`
      );
    }
  }

  // 4) sharing 선언 (최상위 class)
  if (!isTrigger && !isTest) {
    const declRe = /^\s*(?:global|public)\s+(?:virtual\s+|abstract\s+)?(?:(with|without|inherited)\s+sharing\s+)?(?:virtual\s+|abstract\s+)?class\s+(\w+)/m;
    const decl = declRe.exec(code);
    if (decl && !decl[1]) {
      errors.push(
        `class ${decl[2]}에 sharing 선언이 없습니다. 기본은 'with sharing', 호출자 컨텍스트를 따를 때는 'inherited sharing', 'without sharing'은 사유 주석과 함께 사용하세요.` +
          (userModeDefault ? ' (API 67.0+ 에서는 선언이 없으면 현재 사용자 컨텍스트로 실행되지만, CLVS는 명시를 원칙으로 한다)' : '')
      );
    } else if (decl && decl[1] === 'without' && !hasCommentNear(lineOf(code, decl.index + decl[0].length))) {
      warnings.push(`class ${decl[2]}: 'without sharing' 사유 주석이 없습니다. 레코드 공유를 우회해야 하는 이유를 선언 바로 위에 주석으로 남기세요.`);
    }
  }

  // 5) 빈 catch 블록
  for (const m of allMatches(/\bcatch\s*\([^)]*\)\s*\{\s*\}/g, code)) {
    errors.push(`${lineOf(code, m.index)}행: 빈 catch 블록 — 예외를 삼키지 말고 공통 로그 유틸로 기록하거나 사용자용 예외로 다시 던지세요.`);
  }

  // 6) 보안 실행 모드 — WITH SECURITY_ENFORCED, system mode
  for (const m of allMatches(/\bWITH\s+SECURITY_ENFORCED\b/gi, noComments)) {
    const ln = lineOf(noComments, m.index);
    if (userModeDefault) {
      errors.push(`${ln}행: WITH SECURITY_ENFORCED 는 API 67.0 이상(이 파일 ${apiVersion})에서 사용할 수 없습니다. WITH USER_MODE (또는 AccessLevel.USER_MODE)로 바꾸세요.`);
    } else {
      warnings.push(`${ln}행: WITH SECURITY_ENFORCED → WITH USER_MODE 로 바꾸세요. Salesforce 권장 방식이고, API 67.0 이상으로 올리면 WITH SECURITY_ENFORCED 는 사용할 수 없습니다.`);
    }
  }
  if (userModeDefault) {
    const lines = allMatches(SYSTEM_MODE_RE, code)
      .map((m) => lineOf(code, m.index))
      .filter((ln) => !hasCommentNear(ln));
    if (lines.length) {
      warnings.push(
        `${[...new Set(lines)].join(', ')}행: system mode 사용 — API 67.0+ 는 기본이 user mode(CRUD·FLS·공유 적용)입니다. 사용자 권한을 우회해야 하는 이유를 주석으로 남기고, 설계서/ADR에 근거가 있는지 확인하세요.`
      );
    }
  }

  // 7) deprecated / 비권장 구문
  for (const m of allMatches(/\btestMethod\b/gi, code)) {
    errors.push(`${lineOf(code, m.index)}행: testMethod 키워드는 deprecated 입니다. @IsTest 어노테이션을 사용하세요.`);
  }
  const futureLines = allMatches(/@future\b/gi, code).map((m) => lineOf(code, m.index));
  if (futureLines.length) {
    warnings.push(`${futureLines.join(', ')}행: @future — CLVS 표준은 Queueable(필요 시 Queueable Chain + Finalizer)입니다. 신규 코드라면 Queueable로 바꾸세요.`);
  }
  if (!isTest) {
    const debugLines = allMatches(/\bSystem\.debug\s*\(/g, code).map((m) => lineOf(code, m.index));
    if (debugLines.length) {
      const shown = debugLines.slice(0, 5).join(', ') + (debugLines.length > 5 ? ` 외 ${debugLines.length - 5}건` : '');
      warnings.push(`${shown}행: System.debug — 운영 코드에 디버그 로그를 남기지 않습니다. 필요한 로그는 공통 로그 유틸로 기록하세요.`);
    }
  }

  // 8) 동적 SOQL 문자열 연결 (SOQL Injection 위험)
  for (const m of allMatches(/\bDatabase\.(query|countQuery|getQueryLocator)\s*\(/g, code)) {
    const arg = parenContent(code, m.index + m[0].length);
    if (arg.includes('+')) {
      warnings.push(
        `${lineOf(code, m.index)}행: 동적 SOQL을 문자열 연결로 만들고 있습니다 — 바인드 변수(:var) 또는 Database.queryWithBinds(query, binds, AccessLevel.USER_MODE)를 사용하세요. 사용자 입력이 섞이면 SOQL Injection 위험이 있습니다.`
      );
    }
  }

  // 9) 테스트 클래스 규칙
  if (isTest) {
    if (/seealldata\s*=\s*true/i.test(code)) {
      errors.push('@IsTest(SeeAllData=true) 금지 — 테스트 데이터는 TestDataFactory로 생성하세요.');
    }
    const methodRe = /@istest\b[^{;]*?\b(?:static\s+)?void\s+(\w+)\s*\([^)]*\)\s*\{/gi;
    let mm;
    while ((mm = methodRe.exec(code)) !== null) {
      let i = mm.index + mm[0].length;
      let depth = 1;
      const start = i;
      while (i < code.length && depth > 0) {
        if (code[i] === '{') depth++;
        else if (code[i] === '}') depth--;
        i++;
      }
      const body = code.slice(start, i);
      if (!/\b(System\.assert\w*|Assert\.\w+)\s*\(/i.test(body)) {
        errors.push(`테스트 메서드 ${mm[1]}()에 Assert가 없습니다 — 커버리지만 올리는 테스트는 리뷰에서 반려됩니다.`);
      }
    }
  }

  // 10) meta.xml
  if (!fs.existsSync(`${filePath}-meta.xml`)) {
    errors.push(`${path.basename(filePath)}-meta.xml 이 없습니다. 배포 시 실패하므로 같은 폴더에 생성하세요 (apiVersion은 sfdx-project.json의 sourceApiVersion과 동일).`);
  }

  return { errors, warnings, apiVersion };
}

/** hook 출력 JSON. 지적이 없으면 null. */
function buildOutput(fileName, result, { warningsEnabled = true } = {}) {
  const warnings = warningsEnabled ? result.warnings : [];
  if (!result.errors.length && !warnings.length) return null;
  const out = {};
  if (result.errors.length) {
    out.decision = 'block';
    out.reason =
      `[CLVS] ${fileName} 표준 점검 결과 수정 필요 ${result.errors.length}건 — 수정 후 계속 진행하세요.\n` +
      result.errors.map((s) => `- ${s}`).join('\n');
  }
  if (warnings.length) {
    out.hookSpecificOutput = {
      hookEventName: 'PostToolUse',
      additionalContext:
        `[CLVS] ${fileName} 확인 권장 ${warnings.length}건 (작업은 계속할 수 있다. 이번 변경과 관련된 것만 반영하고, 기존 코드는 사용자에게 알린다):\n` +
        warnings.map((s) => `- ${s}`).join('\n'),
    };
  }
  return out;
}

function tryFormat(dir, filePath) {
  const bin = path.join(dir, 'node_modules', '.bin', process.platform === 'win32' ? 'prettier.cmd' : 'prettier');
  if (!fs.existsSync(bin)) return;
  try {
    execFileSync(bin, ['--write', filePath], { timeout: 20000, stdio: 'ignore', shell: process.platform === 'win32' });
  } catch (e) {
    /* 포맷 실패는 무시 */
  }
}

function main() {
  const input = c.readHookInput();
  const filePath = input.tool_input && (input.tool_input.file_path || input.tool_input.path);
  if (!filePath || !/\.(cls|trigger)$/i.test(filePath) || !fs.existsSync(filePath)) return;

  const dir = c.projectDir(input);
  const cfg = c.loadProjectConfig(dir);
  if (cfg.hooks && cfg.hooks.apexCheck === false) return; // 레거시 코드가 많은 프로젝트에서 끌 수 있음
  if (cfg.hooks && cfg.hooks.formatOnEdit) tryFormat(dir, filePath);

  const src = fs.readFileSync(filePath, 'utf8');
  const result = analyzeApex(filePath, src, { sourceApiVersion: c.sourceApiVersion(dir) });
  const out = buildOutput(path.basename(filePath), result, { warningsEnabled: !(cfg.hooks && cfg.hooks.apexWarnings === false) });
  if (out) process.stdout.write(JSON.stringify(out));
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    process.stderr.write(`[CLVS check-apex-edit] ${e && e.stack ? e.stack : e}\n`);
    process.exit(1);
  }
}

module.exports = { analyzeApex, buildOutput, stripCommentsAndStrings, stripComments, loopRanges };
