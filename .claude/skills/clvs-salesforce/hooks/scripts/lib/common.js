'use strict';
// CLVS Salesforce harness — hook 공통 유틸리티
// 외부 npm 의존성 없이 Node.js 20+ 표준 모듈만 사용한다 (Windows / macOS / Linux 공통).

const fs = require('fs');
const path = require('path');
const os = require('os');
const { execFileSync } = require('child_process');

/** stdin 전체를 읽어 JSON으로 파싱한다. 실패 시 빈 객체. */
function readHookInput() {
  try {
    const raw = fs.readFileSync(0, 'utf8');
    return raw.trim() ? JSON.parse(raw) : {};
  } catch (e) {
    return {};
  }
}

function projectDir(input) {
  return process.env.CLAUDE_PROJECT_DIR || (input && input.cwd) || process.cwd();
}

function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    return null;
  }
}

/** "https://Acme.my.salesforce.com/" → "acme.my.salesforce.com" */
function hostOf(url) {
  if (!url) return '';
  return String(url)
    .trim()
    .toLowerCase()
    .replace(/^[a-z]+:\/\//, '')
    .replace(/[/?#].*$/, '');
}

/** Org Id 비교용 앞 15자리 (15/18자리 모두 받는다) */
function orgId15(id) {
  return id ? String(id).trim().slice(0, 15) : '';
}

/** 0.12.0 — clvs.json 값이 배열이 아니어도 받는다 ("production": "acme-prod" 같은 실수) */
function list(v) {
  if (Array.isArray(v)) return v.filter((x) => x !== null && x !== undefined && x !== '');
  if (v === null || v === undefined || v === '') return [];
  return [v];
}

/** 고객사 프로젝트의 .claude/clvs.json (Org 분류·정책). 없으면 기본값. */
function loadProjectConfig(dir) {
  const raw = readJson(path.join(dir, '.claude', 'clvs.json'));
  const cfg = raw && typeof raw === 'object' && !Array.isArray(raw) ? raw : {};
  const orgs = cfg.orgs && typeof cfg.orgs === 'object' ? cfg.orgs : {};
  const hooks = cfg.hooks && typeof cfg.hooks === 'object' ? cfg.hooks : {};
  const security = cfg.security && typeof cfg.security === 'object' ? cfg.security : {};
  const lower = (v) => list(v).map((s) => String(s).toLowerCase());
  return {
    found: fs.existsSync(path.join(dir, '.claude', 'clvs.json')),
    client: cfg.client || '',
    production: lower(orgs.production),
    nonProduction: lower(orgs.nonProduction),
    // 0.10.0: alias 는 PC마다 다를 수 있으므로 운영 Org 를 My Domain / Org Id 로도 식별한다
    productionDomains: list(orgs.productionDomains).map(hostOf).filter(Boolean),
    productionOrgIds: list(orgs.productionOrgIds).map(orgId15).filter(Boolean),
    verifyOrgs: hooks.verifyOrgs !== false,
    // 0.11.0: 개인정보가 있는 Org (운영 Org 는 등록하지 않아도 포함). Full Sandbox 처럼 운영 데이터 사본을 등록한다
    personalData: lower(orgs.personalData),
    personalDataCheck: hooks.personalDataCheck !== false,
    nonPersonalObjects: lower(security.nonPersonalObjects),
    // 0.13.0: guard-mcp 가 확인 없이 통과시키는 MCP 서버(또는 server__tool) 패턴, guard-config-edit 의 Core 파일 판단
    allowedMcpServers: list(security.allowedMcpServers).map((s) => String(s)),
    core: {
      version: (cfg.core && cfg.core.version) || '',
      components: list(cfg.core && cfg.core.components).map((s) => String(s)),
    },
    // 0.15.0: Git 규칙 (docs/git-workflow.md). 비어 있으면 기본값
    git: {
      protectedBranches: (() => {
        const v = list(cfg.git && cfg.git.protectedBranches).map((s) => String(s).toLowerCase());
        return v.length ? v : DEFAULT_PROTECTED_BRANCHES;
      })(),
      commitPattern: (cfg.git && typeof cfg.git.commitPattern === 'string' && cfg.git.commitPattern) || '',
    },
    gitCheck: hooks.gitCheck !== false,
    hooks,
  };
}

// 0.12.0 — sf CLI 가 대상 Org 로 쓰는 환경변수 (플래그 > 환경변수 > 프로젝트 설정 > 전역 설정 순)
const TARGET_ENV_VARS = ['SF_TARGET_ORG', 'SFDX_DEFAULTUSERNAME'];

/** 환경변수 객체에서 대상 Org alias. 없으면 undefined */
function envTargetOrg(env) {
  if (!env) return undefined;
  for (const k of TARGET_ENV_VARS) {
    const v = env[k];
    if (typeof v === 'string' && v.trim()) return v.trim();
  }
  return undefined;
}

/**
 * sf CLI 기본 target-org (환경변수 → 프로젝트 → 사용자 홈 순).
 * @param {string} dir  프로젝트 루트
 * @param {object} [env]  0.12.0 — 넘기면 SF_TARGET_ORG 등을 먼저 본다 (guard 는 hook 프로세스 환경을 넘긴다)
 */
function defaultTargetOrg(dir, env) {
  const fromEnv = envTargetOrg(env);
  if (fromEnv) return { value: fromEnv, scope: 'env' };
  const local = readJson(path.join(dir, '.sf', 'config.json'));
  if (local && local['target-org']) return { value: local['target-org'], scope: 'project' };
  const global = readJson(path.join(os.homedir(), '.sf', 'config.json'));
  if (global && global['target-org']) return { value: global['target-org'], scope: 'global' };
  return null;
}

/** "67.0" → 67. 숫자가 아니면 null. */
function parseApiVersion(v) {
  if (v === undefined || v === null) return null;
  const n = parseFloat(String(v).trim());
  return Number.isFinite(n) ? n : null;
}

/** sfdx-project.json 의 sourceApiVersion (숫자). 없으면 null. */
function sourceApiVersion(dir) {
  const proj = readJson(path.join(dir, 'sfdx-project.json'));
  return proj ? parseApiVersion(proj.sourceApiVersion) : null;
}

/** <file>-meta.xml 의 <apiVersion>. 파일이 없거나 값이 없으면 null. */
function metaApiVersion(filePath) {
  try {
    const xml = fs.readFileSync(`${filePath}-meta.xml`, 'utf8');
    const m = /<apiVersion>\s*([\d.]+)\s*<\/apiVersion>/.exec(xml);
    return m ? parseApiVersion(m[1]) : null;
  } catch (e) {
    return null;
  }
}

/** 출력 헬퍼 — PreToolUse 권한 결정 */
function emitPermission(decision, reason) {
  process.stdout.write(
    JSON.stringify({
      hookSpecificOutput: {
        hookEventName: 'PreToolUse',
        permissionDecision: decision, // 'deny' | 'ask' | 'allow'
        permissionDecisionReason: reason,
      },
    })
  );
}

// ---------------------------------------------------------------------------
// Shell 명령 파싱
//  - 따옴표, && || ; | & 개행 분리 (2>&1 · &> 같은 리다이렉트의 & 는 분리하지 않는다)
//  - 0.10.0: 줄 이음(\ · PowerShell `), $( ) · ` ` · <( ) 명령 치환, ( ) { } 묶음,
//    bash/sh -c · pwsh -Command · cmd /c · eval 래핑, 스크립트 파일(.sh/.ps1/.cmd/.bat) 내용까지 펼친다
//  - 0.12.0: 대상 Org 환경변수(SF_TARGET_ORG 등)의 대입·export·$env:·set 을 따라가 leaf.env 에 남긴다
// ---------------------------------------------------------------------------

function splitSegments(command) {
  const segments = [];
  let cur = '';
  let quote = null;
  for (let i = 0; i < command.length; i++) {
    const ch = command[i];
    const next = command[i + 1];
    const prev = command[i - 1];
    if (quote) {
      cur += ch;
      if (ch === quote) quote = null;
      continue;
    }
    if (ch === '"' || ch === "'") {
      quote = ch;
      cur += ch;
      continue;
    }
    if ((ch === '&' && next === '&') || (ch === '|' && next === '|')) {
      segments.push(cur);
      cur = '';
      i++;
      continue;
    }
    if (ch === '&') {
      // 2>&1, >&2, &> 는 리다이렉트
      if (prev === '>' || next === '>') {
        cur += ch;
        continue;
      }
      segments.push(cur);
      cur = '';
      continue;
    }
    if (ch === ';' || ch === '|' || ch === '\n') {
      segments.push(cur);
      cur = '';
      continue;
    }
    cur += ch;
  }
  segments.push(cur);
  return segments.map((s) => s.trim()).filter(Boolean);
}

function tokenize(segment) {
  const tokens = [];
  const re = /"([^"]*)"|'([^']*)'|(\S+)/g;
  let m;
  while ((m = re.exec(segment)) !== null) {
    tokens.push(m[1] !== undefined ? m[1] : m[2] !== undefined ? m[2] : m[3]);
  }
  return tokens;
}

/** 줄 이음(bash `\`+개행, PowerShell `` ` ``+개행)을 공백으로 */
function joinContinuations(s) {
  return String(s).replace(/\\\r?\n/g, ' ').replace(/`\r?\n/g, ' ');
}

/**
 * $( ) · <( ) · >( ) · ` ` 명령 치환을 꺼낸다. 작은따옴표 안은 그대로 둔다.
 * @returns {{ outer: string, inner: string[] }}
 */
function extractSubstitutions(command) {
  const inner = [];
  let outer = '';
  let i = 0;
  let single = false;
  while (i < command.length) {
    const ch = command[i];
    if (single) {
      outer += ch;
      if (ch === "'") single = false;
      i++;
      continue;
    }
    if (ch === "'") {
      single = true;
      outer += ch;
      i++;
      continue;
    }
    if ((ch === '$' || ch === '<' || ch === '>') && command[i + 1] === '(') {
      let depth = 1;
      let j = i + 2;
      while (j < command.length && depth > 0) {
        if (command[j] === '(') depth++;
        else if (command[j] === ')') depth--;
        j++;
      }
      inner.push(command.slice(i + 2, depth === 0 ? j - 1 : j));
      outer += ' ';
      i = j;
      continue;
    }
    if (ch === '`') {
      const j = command.indexOf('`', i + 1);
      if (j > i) {
        inner.push(command.slice(i + 1, j));
        outer += ' ';
        i = j + 1;
        continue;
      }
    }
    outer += ch;
    i++;
  }
  return { outer, inner };
}

/** ( ... ) / { ...; } 묶음과 앞의 ! 를 벗긴다 */
function unwrapSegment(seg) {
  let s = seg.trim();
  let prev;
  do {
    prev = s;
    s = s.replace(/^[!({]\s*/, '').replace(/\s*[)}]$/, '').trim();
  } while (s !== prev);
  return s;
}

const PREFIX_COMMANDS = new Set(['env', 'time', 'sudo', 'exec', 'nohup', 'command', 'builtin', 'xargs', 'call', 'nice']);
const SHELL_BINS = new Set(['bash', 'sh', 'zsh', 'dash', 'ksh', 'git-bash']);
const PWSH_BINS = new Set(['pwsh', 'powershell']);
const SCRIPT_EXT = /\.(sh|bash|zsh|ps1|cmd|bat)$/i;
const ASSIGNMENT = /^([A-Za-z_][A-Za-z0-9_]*)=(.*)$/s;

function binName(token) {
  return path
    .basename(String(token || '').replace(/\\/g, '/'))
    .toLowerCase()
    .replace(/\.(exe|cmd)$/, '');
}

// 스크립트 제어 구문 키워드 (if sf ...; then sf ...; fi · for ...; do sf ...; done)
const SHELL_KEYWORDS = new Set(['if', 'then', 'else', 'elif', 'do', 'while', 'until', '!']);

/** 0.12.0 — 대상 Org 환경변수만 기록한다 (값의 따옴표 제거, 이름은 대문자) */
function recordEnv(store, name, value) {
  if (!store) return;
  const key = String(name).toUpperCase();
  if (!TARGET_ENV_VARS.includes(key)) return;
  store[key] = String(value === undefined || value === null ? '' : value)
    .trim()
    .replace(/^(['"])(.*)\1$/s, '$2')
    .trim();
}

/**
 * 환경변수 대입(FOO=bar), env/time/sudo/xargs 같은 앞 명령과 그 옵션, if/then/do 키워드를 걷어낸다
 * @param {string[]} tokens
 * @param {object} [assigned]  0.12.0 — 걷어낸 대입 중 대상 Org 환경변수를 여기에 기록한다
 */
function stripPrefixes(tokens, assigned) {
  const t = tokens.slice();
  for (;;) {
    if (t.length && SHELL_KEYWORDS.has(t[0])) {
      t.shift();
      continue;
    }
    if (t.length && ASSIGNMENT.test(t[0])) {
      const m = ASSIGNMENT.exec(t[0]);
      recordEnv(assigned, m[1], m[2]);
      t.shift();
      continue;
    }
    if (t.length && PREFIX_COMMANDS.has(binName(t[0]))) {
      t.shift();
      while (t.length && t[0].startsWith('-')) t.shift();
      continue;
    }
    break;
  }
  return t;
}

/**
 * 0.12.0 — 셸 상태를 바꾸는 환경변수 문장을 store 에 반영한다.
 *  bash: export X=v · declare -x X=v · typeset · readonly · unset X / cmd: set X=v · set "X=v" / PowerShell: $env:X = 'v'
 */
function applyEnvStatement(seg, tokens, store) {
  const ps = /^\$env:([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$/is.exec(seg);
  if (ps) {
    recordEnv(store, ps[1], ps[2]);
    return;
  }
  const bin = binName(tokens[0]);
  if (['export', 'declare', 'typeset', 'readonly', 'local', 'set'].includes(bin)) {
    for (const tk of tokens.slice(1)) {
      const m = ASSIGNMENT.exec(tk);
      if (m) recordEnv(store, m[1], m[2]);
    }
    return;
  }
  if (bin === 'unset') {
    for (const tk of tokens.slice(1)) delete store[String(tk).toUpperCase()];
  }
}

/** 0.10.0 — npx/pnpm/yarn 래핑과 npx @salesforce/cli 를 sf 로 본다 */
function stripRunners(tokens) {
  const t = tokens.slice();
  if (t.length && ['npx', 'pnpm', 'yarn', 'bunx'].includes(binName(t[0]))) {
    t.shift();
    while (t.length && (t[0].startsWith('-') || t[0] === 'exec' || t[0] === 'dlx')) t.shift();
    if (t.length && /^@salesforce\/cli(@.*)?$/i.test(t[0])) t[0] = 'sf';
  }
  return t;
}

function readScript(file, cwd) {
  try {
    const p = path.isAbsolute(file) ? file : path.join(cwd || process.cwd(), file);
    const st = fs.statSync(p);
    if (!st.isFile() || st.size > 256 * 1024) return null;
    return fs.readFileSync(p, 'utf8');
  } catch (e) {
    return null;
  }
}

/**
 * 명령 문자열을 실제로 실행될 단일 명령(leaf) 목록으로 펼친다.
 * @param {string} command
 * @param {{ cwd?: string, maxDepth?: number }} [opts]
 * @param {number} [depth]
 * @param {string} [from]  스크립트 파일에서 나온 leaf 면 그 파일
 * @param {object} [envState]  0.12.0 — 같은 셸에서 export 등으로 정한 대상 Org 환경변수 (호출 사이에 공유)
 * @returns {{ text: string, tokens: string[], env: object, unresolved?: string, from?: string }[]}
 *   unresolved: 펼치지 못한 이유 (스크립트를 읽을 수 없음, 인코딩된 명령, 깊이 초과)
 *   env: 그 leaf 가 실행될 때의 대상 Org 환경변수 (SF_TARGET_ORG 등)
 */
function expandCommands(command, opts = {}, depth = 0, from, envState) {
  const state = envState || {};
  const maxDepth = opts.maxDepth || 4;
  if (depth > maxDepth) return [{ text: command, tokens: tokenize(command), env: { ...state }, unresolved: '중첩이 너무 깊음', from }];
  const out = [];
  const { outer, inner } = extractSubstitutions(joinContinuations(command));
  for (const sub of inner) out.push(...expandCommands(sub, opts, depth + 1, from, { ...state }));

  for (const raw of splitSegments(outer)) {
    const seg = unwrapSegment(raw);
    if (!seg) continue;
    const prefixEnv = {};
    const tokens = stripRunners(stripPrefixes(tokenize(seg), prefixEnv));
    if (!tokens.length) {
      // 대입만 있는 문장 (SF_TARGET_ORG=x) — 현재 셸 변수로 남는다
      Object.assign(state, prefixEnv);
      continue;
    }
    applyEnvStatement(seg, tokens, state);
    const env = { ...state, ...prefixEnv };
    const bin = binName(tokens[0]);
    const rest = tokens.slice(1);

    // bash -c "..." / bash -lc "..." / bash script.sh
    if (SHELL_BINS.has(bin)) {
      const ci = rest.findIndex((x) => /^-[a-z]*c[a-z]*$/i.test(x));
      if (ci >= 0 && rest[ci + 1] !== undefined) {
        out.push(...expandCommands(rest[ci + 1], opts, depth + 1, from, { ...env }));
        continue;
      }
      const script = rest.find((x) => !x.startsWith('-'));
      if (script) {
        out.push(...expandScript(script, seg, opts, depth, from, { ...env }));
        continue;
      }
    }

    // pwsh -Command "..." / -File x.ps1 / -EncodedCommand
    if (PWSH_BINS.has(bin)) {
      const fi = rest.findIndex((x) => /^-f(ile)?$/i.test(x));
      if (fi >= 0 && rest[fi + 1]) {
        out.push(...expandScript(rest[fi + 1], seg, opts, depth, from, { ...env }));
        continue;
      }
      if (rest.some((x) => /^-e(nc|ncodedcommand)?$/i.test(x))) {
        out.push({ text: seg, tokens, env, unresolved: 'PowerShell -EncodedCommand', from });
        continue;
      }
      const ci = rest.findIndex((x) => /^-c(ommand)?$/i.test(x));
      const body = ci >= 0 ? rest.slice(ci + 1) : rest.filter((x) => !x.startsWith('-'));
      if (body.length) {
        out.push(...expandCommands(body.join(' '), opts, depth + 1, from, { ...env }));
        continue;
      }
    }

    // cmd /c "..." · cmd /k
    if (bin === 'cmd') {
      const ci = rest.findIndex((x) => /^\/[ck]$/i.test(x));
      if (ci >= 0 && rest.length > ci + 1) {
        out.push(...expandCommands(rest.slice(ci + 1).join(' '), opts, depth + 1, from, { ...env }));
        continue;
      }
    }

    // eval "..." · Invoke-Expression "..." · iex "..." (같은 셸에서 실행)
    if (bin === 'eval' || bin === 'invoke-expression' || bin === 'iex') {
      if (rest.length) {
        Object.assign(state, prefixEnv);
        out.push(...expandCommands(rest.join(' '), opts, depth + 1, from, state));
        continue;
      }
    }

    // source x.sh · . x.sh (같은 셸) · ./x.sh · scripts\x.ps1 · & ./x.ps1 (새 프로세스)
    if ((bin === 'source' || tokens[0] === '.') && rest[0]) {
      out.push(...expandScript(rest[0], seg, opts, depth, from, state));
      continue;
    }
    if (SCRIPT_EXT.test(tokens[0])) {
      out.push(...expandScript(tokens[0], seg, opts, depth, from, { ...env }));
      continue;
    }

    out.push({ text: seg, tokens, env, from });
  }
  return out;
}

function expandScript(file, seg, opts, depth, from, envState) {
  const content = readScript(file, opts.cwd);
  if (content === null) return [{ text: seg, tokens: tokenize(seg), env: { ...(envState || {}) }, unresolved: `스크립트를 읽을 수 없음 (${file})`, from }];
  // 주석 줄 제외
  const body = content
    .split(/\r?\n/)
    .filter((l) => !/^\s*(#|REM\b|::)/i.test(l))
    .join('\n');
  return expandCommands(body, opts, depth + 1, from || file, envState);
}

/**
 * 하나의 명령에서 sf/sfdx 호출을 해석한다.
 * @param {string|string[]} segmentOrTokens  명령 문자열 또는 tokenize 결과
 * 반환: null | { cli, sub: 'project deploy start', args: [...], flags: Map }
 */
function parseSfCommand(segmentOrTokens) {
  let tokens = Array.isArray(segmentOrTokens) ? segmentOrTokens.slice() : tokenize(segmentOrTokens);
  tokens = stripRunners(stripPrefixes(tokens));
  if (!tokens.length) return null;
  const bin = binName(tokens[0]).replace(/\.ps1$/, '');
  if (bin !== 'sf' && bin !== 'sfdx') return null;

  const rest = tokens.slice(1);
  const subParts = [];
  let i = 0;
  while (i < rest.length && !rest[i].startsWith('-')) {
    subParts.push(rest[i].toLowerCase());
    i++;
  }
  // 레거시 콜론 표기(force:source:deploy) → 공백 표기로 정규화
  const sub = subParts.join(' ').replace(/:/g, ' ');

  const flags = new Map();
  const args = rest.slice(i);
  for (let j = 0; j < args.length; j++) {
    const a = args[j];
    if (!a.startsWith('-')) continue;
    const eq = a.indexOf('=');
    if (eq > 0) {
      flags.set(a.slice(0, eq), a.slice(eq + 1));
    } else if (j + 1 < args.length && !args[j + 1].startsWith('-')) {
      flags.set(a, args[j + 1]);
      j++;
    } else {
      flags.set(a, true);
    }
  }
  return { cli: bin, sub, args, flags };
}

function flagValue(flags, names) {
  for (const n of names) {
    if (flags.has(n)) return flags.get(n);
  }
  return undefined;
}

// ---------------------------------------------------------------------------
// 명령 위험도 분류
// ---------------------------------------------------------------------------

// Org에 변경을 일으키는 명령 (sf v2 + 레거시 sfdx force:*)
const ORG_WRITE_PATTERNS = [
  /^project deploy (start|quick|resume)\b/,
  /^project delete source\b/,
  /^deploy metadata\b/,
  /^data (create|update|delete|upsert|import)\b/,
  /^data (delete|upsert|update|import) bulk\b/,
  /^org assign\b/,
  /^org create (user|agent-user|sandbox)\b/, // 대상 Org에 사용자 생성 / 운영 Org에서 Sandbox 생성
  /^org refresh sandbox\b/, // Sandbox 데이터·메타데이터를 덮어쓴다
  /^package (install|uninstall)\b/,
  /^org delete\b/,
  /^community publish\b/,
  /^agent (create|activate|deactivate|publish)\b/, // Agentforce 에이전트 생성·활성화 변경
  /^force (source|mdapi) deploy\b/,
  /^force source (push|delete)\b/,
  /^force data (record|bulk|tree) (create|update|delete|upsert|import)\b/,
  /^force apex execute\b/,
  // 0.10.0 — 레거시 sfdx 명령 보강
  /^force package (install|uninstall)\b/,
  /^force user (permset assign|permsetlicense assign|create)\b/,
  /^force org delete\b/,
  /^force community publish\b/,
];

// Salesforce CLI가 인증정보를 출력하는 명령 (공식: "Commands for printing sensitive auth info")
const SECRET_PATTERNS = [
  /^org auth show-(access-token|sfdx-auth-url|user-password)\b/,
  /^org (login|auth) .*sfdx-url/,
  /^org generate password$/,
  /^force (org display|user password generate)\b/,
];

// 익명 Apex 실행 — 데이터 변경 가능성이 있으므로 비운영에서도 사람 확인
function isAnonymousApex(sub) {
  return sub === 'apex run' || /^force apex execute\b/.test(sub);
}

// 검증 전용 배포 — Org에 저장하지 않는다 (sf: --dry-run, 레거시 sfdx: --checkonly/-c)
function isValidationOnly(parsed) {
  const { sub, flags } = parsed;
  if (/^project deploy start\b/.test(sub) && flags.has('--dry-run')) return true;
  if (/^force (source|mdapi) deploy\b/.test(sub) && (flags.has('--checkonly') || flags.has('-c'))) return true;
  return false;
}

// 0.10.0 — 삭제를 함께 배포하는 옵션 (비운영에서도 사람 확인)
const DESTRUCTIVE_FLAGS = ['--pre-destructive-changes', '--post-destructive-changes', '--predestructivechanges', '--postdestructivechanges', '--purge-on-delete'];
function hasDestructiveChanges(parsed) {
  return DESTRUCTIVE_FLAGS.some((f) => parsed.flags.has(f));
}

/** 0.10.0 — sf api request graphql 의 body 가 mutation 인가 (파일이면 읽어 본다, 모르면 true) */
function isGraphqlMutation(body, cwd) {
  if (typeof body !== 'string' || !body.trim()) return true;
  let text = body;
  if (!/[{\s]/.test(body)) {
    const content = readScript(body, cwd);
    if (content === null) return true;
    text = content;
  }
  return /\bmutation\b/i.test(text);
}

/**
 * @param {{ sub: string, flags: Map }} parsed
 * @param {{ cwd?: string }} [opts]
 * @returns {{ kind: 'secret'|'anon-apex'|'org-write'|'other' }}
 */
function classifyCommand(parsed, opts = {}) {
  const { sub, flags } = parsed;
  if (sub === 'org display' && (flags.has('--verbose') || flags.has('-v'))) {
    return { kind: 'secret' }; // Sfdx Auth URL(refresh token 포함) 노출
  }
  if (sub === 'force org display' && !(flags.has('--verbose') || flags.has('-v'))) {
    return { kind: 'other' };
  }
  // 0.10.0 — frontdoor URL(세션 토큰 포함)을 화면에 출력한다
  if (/^(org open|force org open)\b/.test(sub) && (flags.has('--url-only') || flags.has('-r') || flags.has('--urlonly'))) {
    return { kind: 'secret' };
  }
  if (SECRET_PATTERNS.some((re) => re.test(sub))) return { kind: 'secret' };
  if (isAnonymousApex(sub)) return { kind: 'anon-apex' };
  if (isValidationOnly(parsed)) return { kind: 'other' };
  if (ORG_WRITE_PATTERNS.some((re) => re.test(sub))) return { kind: 'org-write' };
  // 0.10.0 — REST/GraphQL 직접 호출 (GET·조회는 통과)
  if (/^api request rest\b/.test(sub)) {
    const method = String(flagValue(flags, ['--method', '-X']) || 'GET').toUpperCase();
    return { kind: method === 'GET' || method === 'HEAD' ? 'other' : 'org-write' };
  }
  if (/^api request graphql\b/.test(sub)) {
    return { kind: isGraphqlMutation(flagValue(flags, ['--body']), opts.cwd) ? 'org-write' : 'other' };
  }
  return { kind: 'other' };
}

function targetOrgOf(parsed) {
  const v = flagValue(parsed.flags, ['--target-org', '-o', '--targetusername', '-u']);
  return typeof v === 'string' ? v : undefined;
}

// ---------------------------------------------------------------------------
// 0.11.0 — 레코드 값 조회 (개인정보)
//  - 레코드 값을 화면·대화로 가져오는 명령: data query / search / get record / export, api request rest(GET)·graphql(query)
//  - 개인정보가 없는 조회는 관여하지 않는다: 집계만 (COUNT·COUNT_DISTINCT·SUM·AVG), Tooling API, 설정·메타데이터 객체
// ---------------------------------------------------------------------------

// 고객 레코드가 아닌 설정·메타데이터 객체 (security-audit · org-onboard · core-setup names 가 조회하는 것 포함)
const SETUP_OBJECTS = new Set(
  [
    'ApexClass', 'ApexTrigger', 'ApexPage', 'ApexComponent', 'ApexTestResult', 'ApexTestRunResult', 'ApexTestQueueItem',
    'ApexCodeCoverage', 'ApexCodeCoverageAggregate', 'ApexOrgWideCoverage', 'AsyncApexJob', 'CronTrigger', 'CronJobDetail',
    'AuraDefinitionBundle', 'LightningComponentBundle', 'StaticResource', 'CustomPermission', 'CustomObject', 'CustomField',
    'EntityDefinition', 'FieldDefinition', 'EntityParticle', 'RecordType', 'BusinessProcess', 'ValidationRule', 'Layout', 'FlexiPage',
    'FlowDefinitionView', 'FlowVersionView', 'FlowDefinition', 'Flow', 'WorkflowRule',
    'PermissionSet', 'PermissionSetGroup', 'PermissionSetGroupComponent', 'PermissionSetAssignment', 'PermissionSetLicense',
    'MutingPermissionSet', 'ObjectPermissions', 'FieldPermissions', 'SetupEntityAccess', 'Profile', 'UserRole', 'UserLicense',
    'Group', 'GroupMember', 'QueueSobject', 'Organization', 'Site', 'Network', 'Domain', 'NamedCredential', 'ExternalCredential',
    'AuthProvider', 'ConnectedApplication', 'PackageLicense', 'InstalledSubscriberPackage', 'Folder', 'Report', 'Dashboard',
    'ListView', 'EmailTemplate', 'CustomNotificationType', 'PlatformEventChannel', 'PlatformEventChannelMember', 'EventBusSubscriber',
    'DuplicateRule', 'MatchingRule', 'SecurityHealthCheck', 'SecurityHealthCheckRisks',
  ].map((s) => s.toLowerCase())
);

const AGGREGATE_ITEM = /^(count|count_distinct|sum|avg)\s*\(/i;
// GROUP BY 집계에서 함께 꺼내도 개인정보가 아닌 항목 (선택 목록·코드성 표준 필드, 설정 객체 이름, 날짜 함수)
const GROUP_SAFE_ITEM =
  /^((\w+\.)*(recordtype|profile|userrole|permissionset|permissionsetgroup|userlicense)\.(name|developername)|(\w+\.)?(industry|type|status|stagename|isactive|isclosed|iswon|isdeleted|leadsource|rating|priority|origin|reason|currencyisocode|forecastcategoryname|usertype|recordtypeid|sobjecttype|ownerid|createdbyid)|(calendar_year|calendar_quarter|calendar_month|fiscal_year|fiscal_quarter|fiscal_month|day_only|week_in_year|week_in_month)\s*\(.*\))(\s+\w+)?$/i;

/** 괄호 안(하위 쿼리·함수 인자)과 문자열 리터럴을 같은 길이의 공백으로 */
function maskNested(sql) {
  let out = '';
  let depth = 0;
  let quote = false;
  for (let i = 0; i < sql.length; i++) {
    const ch = sql[i];
    if (quote) {
      out += ch === "'" ? "'" : ' ';
      if (ch === '\\') {
        out += ' ';
        i++;
      } else if (ch === "'") quote = false;
      continue;
    }
    if (ch === "'") {
      quote = true;
      out += ch;
      continue;
    }
    if (ch === '(') {
      depth++;
      out += ch;
      continue;
    }
    if (ch === ')') {
      depth = Math.max(0, depth - 1);
      out += ch;
      continue;
    }
    out += depth > 0 ? ' ' : ch;
  }
  return out;
}

/**
 * SOQL 을 대략 해석한다.
 * @returns {{ object: string|null, aggregateOnly: boolean, safe: boolean }}
 */
function analyzeSoql(sql, extraSafe = []) {
  const text = String(sql || '');
  const masked = maskNested(text);
  const m = /\bselect\b([\s\S]*?)\bfrom\s+([A-Za-z0-9_]+)/i.exec(masked);
  if (!m) return { object: null, aggregateOnly: false, safe: false };
  const object = m[2];
  const listStart = m.index + m[0].indexOf(m[1]);
  const listOriginal = text.slice(listStart, listStart + m[1].length);
  const listMasked = masked.slice(listStart, listStart + m[1].length);
  const items = [];
  let last = 0;
  for (let i = 0; i <= listMasked.length; i++) {
    if (i === listMasked.length || listMasked[i] === ',') {
      items.push(listOriginal.slice(last, i).trim());
      last = i + 1;
    }
  }
  const grouped = /\bgroup\s+by\b/i.test(masked);
  const aggregateOnly =
    items.length > 0 &&
    items.some((it) => AGGREGATE_ITEM.test(it)) &&
    items.every((it) => AGGREGATE_ITEM.test(it) || (grouped && GROUP_SAFE_ITEM.test(it)));
  const key = object.toLowerCase();
  const safe = aggregateOnly || SETUP_OBJECTS.has(key) || extraSafe.includes(key);
  return { object, aggregateOnly, safe };
}

function queryTextOf(parsed, cwd) {
  const q = flagValue(parsed.flags, ['--query', '-q']);
  if (typeof q === 'string') return q;
  const f = flagValue(parsed.flags, ['--file', '-f']);
  if (typeof f === 'string') return readScript(f, cwd);
  return null;
}

function decodeUrl(s) {
  try {
    return decodeURIComponent(String(s).replace(/\+/g, ' '));
  } catch (e) {
    return String(s);
  }
}

/**
 * 레코드 값을 가져오는 명령인지 본다. 개인정보가 없는 조회(집계·Tooling·설정 객체)는 null.
 * @param {{ sub: string, flags: Map }} parsed
 * @param {{ cwd?: string, nonPersonalObjects?: string[] }} [opts]
 * @returns {null | { kind: 'record-read'|'export', object: string }}
 */
function classifyRead(parsed, opts = {}) {
  const { sub, flags } = parsed;
  const extra = opts.nonPersonalObjects || [];
  const tooling = flags.has('--use-tooling-api') || flags.has('-t') || flags.has('--usetoolingapi');
  const fromQuery = (kind) => {
    if (tooling) return null;
    const q = queryTextOf(parsed, opts.cwd);
    if (q === null) return { kind, object: '(쿼리를 확인할 수 없음)' };
    const a = analyzeSoql(q, extra);
    return a.safe ? null : { kind, object: a.object || '(쿼리를 해석할 수 없음)' };
  };

  if (/^(data query|force data soql query)\b/.test(sub)) {
    if (/\bresume\b/.test(sub)) return { kind: 'record-read', object: '(bulk 조회 결과)' };
    const toFile = flags.has('--output-file') || flags.has('--bulk');
    return fromQuery(toFile ? 'export' : 'record-read');
  }
  if (/^(data export (tree|bulk)|force data tree export)\b/.test(sub)) return fromQuery('export');
  if (/^data export resume\b/.test(sub)) return { kind: 'export', object: '(bulk 내보내기 결과)' };
  if (/^data search\b/.test(sub)) return { kind: 'record-read', object: '(SOSL 검색)' };
  if (/^(data get record|force data record get)\b/.test(sub)) {
    if (tooling) return null;
    const obj = String(flagValue(flags, ['--sobject', '-s', '--sobjecttype']) || '');
    if (SETUP_OBJECTS.has(obj.toLowerCase()) || extra.includes(obj.toLowerCase())) return null;
    return { kind: 'record-read', object: obj || '(객체 미지정)' };
  }
  if (/^api request rest\b/.test(sub)) {
    const method = String(flagValue(flags, ['--method', '-X']) || 'GET').toUpperCase();
    if (method !== 'GET') return null; // 변경 요청은 classifyCommand 가 org-write 로 본다
    const url = sub.replace(/^api request rest\s*/, '');
    if (/\/tooling\//i.test(url) || /\/describe\b/i.test(url)) return null;
    const qm = /[?&]q=([^&\s]+)/i.exec(url);
    if (/\/(query|queryall)\b/i.test(url)) {
      if (!qm) return { kind: 'record-read', object: '(REST query)' };
      const a = analyzeSoql(decodeUrl(qm[1]), extra);
      return a.safe ? null : { kind: 'record-read', object: a.object || '(REST query)' };
    }
    if (/\/(search|parameterizedsearch)\b/i.test(url)) return { kind: 'record-read', object: '(REST 검색)' };
    const rec = /\/sobjects\/([A-Za-z0-9_]+)\/[A-Za-z0-9]{15,18}\b/i.exec(url);
    if (rec && !SETUP_OBJECTS.has(rec[1].toLowerCase()) && !extra.includes(rec[1].toLowerCase())) return { kind: 'record-read', object: rec[1] };
    if (/\/ui-api\/(records|list-records|related-list-records)\b/i.test(url) || /\/composite\b/i.test(url)) return { kind: 'record-read', object: '(UI API / composite)' };
    return null;
  }
  if (/^api request graphql\b/.test(sub)) {
    if (isGraphqlMutation(flagValue(flags, ['--body']), opts.cwd)) return null; // org-write 로 처리
    return { kind: 'record-read', object: '(GraphQL query)' };
  }
  return null;
}

// ---------------------------------------------------------------------------
// 0.10.0 — sf 가 아닌 명령의 위험: 인증 파일 읽기, 하네스 설정 파일 쓰기
// ---------------------------------------------------------------------------

// 홈 폴더의 .sf / .sfdx (토큰·refresh token 이 들어 있다). 프로젝트의 .sf/config.json 은 해당하지 않는다.
const HOME_PREFIX = String.raw`(?:~|\$HOME|\$\{HOME\}|%USERPROFILE%|%HOMEPATH%|\$env:USERPROFILE|\$env:HOME|/Users/[^/\s'"]+|/home/[^/\s'"]+|/root|[A-Za-z]:\\Users\\[^\\\s'"]+)`;
const AUTH_DIR_RE = new RegExp(`${HOME_PREFIX}[\\\\/]\\.sf(dx)?(?=[\\\\/\\s'"]|$)`, 'i');

function readsAuthFiles(text) {
  if (AUTH_DIR_RE.test(text)) return true;
  const home = os.homedir();
  if (!home) return false;
  const esc = home.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  return new RegExp(`${esc}[\\\\/]\\.sf(dx)?(?=[\\\\/\\s'"]|$)`, 'i').test(text);
}

// 0.12.0 — user-training 캡쳐용 로그인 세션 (Playwright storage state = Salesforce 세션 쿠키)
const TRAINING_SESSION_RE = /reports[\\/]+training-auth\b/i;
// 파일 이름·존재만 확인하는 명령은 허용한다 (user-training skill 이 세션 유무를 본다)
const LISTING_BINS = new Set(['ls', 'dir', 'test', '[', 'test-path', 'get-childitem', 'gci', 'stat', 'find']);

/** 캡쳐용 로그인 세션 파일 내용을 읽거나 옮기는 명령인가 (파일 목록·존재 확인은 제외) */
function readsTrainingSession(leafText, tokens) {
  if (!TRAINING_SESSION_RE.test(leafText)) return false;
  const bin = binName((tokens && tokens[0]) || '');
  return !LISTING_BINS.has(bin);
}

// 하네스가 판단 기준으로 쓰는 파일
const CONFIG_FILE_RE = /\.claude[\\/](clvs\.json|settings(\.local)?\.json)|\.claude[\\/]skills[\\/]clvs-salesforce/i;
// 파일을 바꾸는 명령·리다이렉트 (/dev/null, $null, nul, &N 리다이렉트는 제외)
const WRITE_OP_RE =
  /(^|\s)\d?>>?\s*(?!\/dev\/null|\$null\b|nul\b|&\d)\S|\b(sed\s+(-[a-z]*i|--in-place)|tee|mv|cp|rm|del|erase|move|copy|rename|ren|truncate|dd|perl\s+-[a-z]*i|Set-Content|Add-Content|Out-File|Remove-Item|Move-Item|Copy-Item|Rename-Item|New-Item|writeFile(Sync)?|appendFile(Sync)?|rmSync|unlinkSync|renameSync)\b/i;

function writesHarnessConfig(text) {
  return CONFIG_FILE_RE.test(text) && WRITE_OP_RE.test(text);
}

// 0.13.0 — 프로젝트에서 고치지 않는 파일: 요구사항 원문(raw/), 삭제 배포 목록(destructiveChanges*.xml)
const PROTECTED_FILE_RE = /docs[\\/]+requirements[\\/]+raw[\\/]|destructiveChanges(Pre|Post)?\.xml/i;

/** Bash·PowerShell 로 원문·삭제 목록을 바꿀 수 있는 명령인가 (sf 명령 자체는 호출하는 쪽에서 제외한다) */
function writesProtectedFile(text) {
  return PROTECTED_FILE_RE.test(text) && WRITE_OP_RE.test(text);
}

// 0.14.0 — 데이터 이관 데이터 폴더 (migration-data/: 원천 추출·적재·결과 CSV = 고객 실데이터)
const MIGRATION_DATA_RE = /(^|[^\w.-])migration-data(?=[\\/\s'"]|$)/i;
const CD_BINS = new Set(['cd', 'pushd', 'set-location', 'push-location', 'sl', 'chdir']);
// 파일 내용을 화면에 내보내지 않는 명령: 목록·존재 확인, 건수, 폴더 이동·생성, 복사·이동·삭제
const MIGRATION_SAFE_BINS = new Set([
  ...LISTING_BINS,
  ...CD_BINS,
  'popd', 'pop-location', 'wc', 'du', 'mkdir', 'md', 'new-item', 'ni', 'touch',
  'cp', 'copy', 'copy-item', 'mv', 'move', 'move-item', 'rm', 'del', 'remove-item',
]);
// 값을 출력하지 않는 플러그인 이관 도구 (프로젝트 내장본 · 원본 저장소 경로)
const MIGRATION_TOOL_RE = /clvs-salesforce[\\/]+skills[\\/]+data-migration[\\/]+scripts[\\/]+migration\.js$/i;

/**
 * 이관 데이터 파일 내용을 읽을 수 있는 명령(leaf)을 찾는다.
 * migration-data 를 직접 가리키거나, 같은 명령 안에서 cd 로 그 폴더에 들어간 뒤의 명령을 본다.
 * sf 명령(적재·결과 받기)은 호출하는 쪽의 Org 규칙이 본다.
 * @param {Array<{ text: string, tokens?: string[] }>} leaves  expandCommands 결과
 * @returns {Array<{ text: string }>}
 */
function migrationDataReaders(leaves) {
  const found = [];
  let inDir = false;
  for (const leaf of leaves) {
    const tokens = leaf.tokens || [];
    const bin = binName(tokens[0] || '');
    const mentions = MIGRATION_DATA_RE.test(leaf.text);
    if (CD_BINS.has(bin)) {
      if (mentions) inDir = true; // 한 번 들어가면 이 명령이 끝날 때까지 안에 있다고 본다 (보수적)
      continue;
    }
    if (!mentions && !inDir) continue;
    if (MIGRATION_SAFE_BINS.has(bin) && !(bin === 'find' && tokens.some((t) => /^-(exec|execdir|ok|okdir|fprint|fls)$/.test(t)))) continue;
    if (bin === 'node' && MIGRATION_TOOL_RE.test(tokens[1] || '')) continue;
    if (parseSfCommand(tokens)) continue;
    found.push(leaf);
  }
  return found;
}

// ---------------------------------------------------------------------------
// Org 분류: clvs.json → sf org list(로컬 캐시) 순
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// 0.15.0 — Git 규칙 (템플릿 docs/git-workflow.md). clvs.json git · hooks.gitCheck
//  - 커밋 메시지 첫 줄: [REQ-SAL-001] 요약 / [REQ-SAL-001][DEF-012] 요약 / [DEF-012] 요약 / [CR-003] / [IF-ERP-001] / [CMN] 요약
//    (Merge·Revert 자동 메시지 통과). clvs.json git.commitPattern 으로 바꿀 수 있다
//  - 강제 push(--force·-f·--force-with-lease·--mirror·+refspec) 판단, 보호 브랜치(main·release·develop) push·삭제·직접 커밋 판단
// ---------------------------------------------------------------------------
const DEFAULT_COMMIT_PATTERN = String.raw`^(\[(?:(?:REQ|DEF|CR|IF)(?:-[A-Z0-9]+)+|CMN)\])+\s*\S|^(Merge|Revert)\b`;
const DEFAULT_PROTECTED_BRANCHES = ['main', 'master', 'release', 'develop'];

/**
 * 커밋 메시지 형식 정규식. 잘못된 사용자 패턴이면 기본값.
 * 0.21.1 — clvs.json git.commitPattern 도 기본값과 같이 대소문자를 구분하지 않는다 (i 플래그)
 */
function commitPatternOf(cfg) {
  const src = cfg && cfg.git && cfg.git.commitPattern;
  if (src) {
    try {
      return new RegExp(src, 'i');
    } catch (_) {
      /* 기본값으로 */
    }
  }
  return new RegExp(DEFAULT_COMMIT_PATTERN, 'i');
}

const GIT_VALUE_OPTS = new Set(['-C', '-c', '--git-dir', '--work-tree', '--namespace', '--exec-path']);

/** git [전역 옵션] <sub> [args] → { sub, args, cwd } */
function parseGitCommand(tokens) {
  if (!tokens || !tokens.length || binName(tokens[0]) !== 'git') return null;
  let i = 1;
  let cwd = null;
  while (i < tokens.length && tokens[i].startsWith('-')) {
    const t = tokens[i];
    if (t === '-C') cwd = tokens[i + 1] || null;
    i += GIT_VALUE_OPTS.has(t) ? 2 : 1;
  }
  if (i >= tokens.length) return null;
  return { sub: String(tokens[i]).toLowerCase(), args: tokens.slice(i + 1), cwd };
}

const PUSH_VALUE_OPTS = new Set(['-o', '--push-option', '--repo', '--receive-pack', '--exec']);

/**
 * git push 인자 해석.
 * @returns {{ force: boolean, all: boolean, del: boolean, tags: boolean, remote: string|null, branches: string[], noRefspec: boolean }}
 */
function analyzeGitPush(args) {
  const out = { force: false, all: false, del: false, tags: false, remote: null, branches: [], noRefspec: false };
  const pos = [];
  for (let i = 0; i < args.length; i++) {
    const a = String(args[i]);
    if (PUSH_VALUE_OPTS.has(a)) {
      i++;
      continue;
    }
    if (a.startsWith('--')) {
      const name = a.split('=')[0].toLowerCase();
      if (name === '--force' || name === '--force-with-lease' || name === '--force-if-includes' || name === '--mirror') out.force = true;
      else if (name === '--all' || name === '--branches') out.all = true;
      else if (name === '--delete') out.del = true;
      else if (name === '--tags' || name === '--follow-tags') out.tags = true;
      continue;
    }
    if (/^-[A-Za-z]+$/.test(a)) {
      if (a.includes('f')) out.force = true;
      if (a.includes('d')) out.del = true;
      continue;
    }
    pos.push(a);
  }
  out.remote = pos[0] || null;
  const refspecs = pos.slice(1);
  out.noRefspec = refspecs.length === 0 && !out.all && !out.tags;
  for (let r of refspecs) {
    if (r.startsWith('+')) {
      out.force = true;
      r = r.slice(1);
    }
    let dst = r.includes(':') ? r.slice(r.indexOf(':') + 1) : r;
    if (r.startsWith(':')) out.del = true;
    if (/^refs\/tags\//i.test(dst)) continue;
    dst = dst.replace(/^refs\/heads\//i, '');
    if (dst) out.branches.push(dst.toLowerCase());
  }
  return out;
}

/** 현재 브랜치 (실패하면 null) */
function currentGitBranch(cwd) {
  try {
    const out = execFileSync('git', ['rev-parse', '--abbrev-ref', 'HEAD'], {
      cwd: cwd || process.cwd(),
      encoding: 'utf8',
      timeout: 3000,
      stdio: ['ignore', 'pipe', 'ignore'],
      windowsHide: true,
    });
    const b = String(out).trim();
    return b && b !== 'HEAD' ? b.toLowerCase() : null;
  } catch (_) {
    return null;
  }
}

/** 큰따옴표 문자열 (\" 이스케이프) 끝까지 읽기. 명령 치환이 들어 있으면 null */
function readDoubleQuoted(s) {
  let out = '';
  for (let i = 1; i < s.length; i++) {
    const ch = s[i];
    if (ch === '\\' && i + 1 < s.length) {
      out += s[i + 1];
      i++;
      continue;
    }
    if (ch === '"') return /\$\(|`/.test(out) ? null : out;
    out += ch;
  }
  return null;
}

/**
 * 원문 명령에서 git commit 의 -m 메시지를 모두 꺼낸다 (heredoc · PowerShell here-string 포함).
 * 메시지를 알 수 없는 형태(-F 파일, 편집기, --fixup, 명령 치환)는 넣지 않는다.
 * @returns {string[]}
 */
function gitCommitMessages(command) {
  const text = String(command || '');
  const found = [];
  const re = /(^|[\s;&|(`])git(?:\.exe)?(?:\s+(?:-C|-c)\s+\S+|\s+--[\w-]+(?:=\S+)?)*\s+commit\b/gi;
  let m;
  while ((m = re.exec(text)) !== null) {
    const rest = text.slice(m.index + m[0].length);
    // -m 은 같은 명령 안(구분자 &&·||·;·|·개행 전)에 있어야 한다. 값(heredoc)은 줄을 넘을 수 있다
    const fm = /(^|\s)(?:-[a-zA-Z]*m|--message)(=|\s+)?/.exec(rest);
    if (!fm || /(&&|\|\||;|\||\r?\n)/.test(rest.slice(0, fm.index))) continue;
    const head = rest.slice(0, fm.index);
    if (/(^|\s)(--fixup|--squash|-F|--file|-C|-c|--reuse-message|--reedit-message)(=|\s|$)/.test(head)) continue;
    const v = rest.slice(fm.index + fm[0].length);
    let msg = null;
    const hd = /^"\$\(cat\s+<<-?\s*(['"]?)(\w+)\1\s*\r?\n([\s\S]*?)\r?\n\s*\2\s*\r?\n?\s*\)"/.exec(v);
    const ps = /^@(["'])\r?\n([\s\S]*?)\r?\n\1@/.exec(v);
    if (hd) msg = hd[3];
    else if (ps) msg = ps[2];
    else if (v.startsWith('"')) msg = readDoubleQuoted(v);
    else if (v.startsWith("'")) {
      const end = v.indexOf("'", 1);
      msg = end > 0 ? v.slice(1, end) : null;
    } else {
      const tok = /^[^\s;&|]+/.exec(v);
      msg = tok && !/^\$/.test(tok[0]) ? tok[0] : null;
    }
    if (msg !== null) found.push(msg);
  }
  return found;
}

/** 메시지 첫 줄(빈 줄 제외) */
function commitSubject(msg) {
  return (
    String(msg || '')
      .split(/\r?\n/)
      .map((l) => l.trim())
      .find(Boolean) || ''
  );
}

const SANDBOX_URL = /(--|\.sandbox\.my\.salesforce\.com|test\.salesforce\.com)/i;
const NONPROD_URL = /(\.develop\.my\.salesforce\.com|\.scratch\.my\.salesforce\.com|\.demo\.my\.salesforce\.com|-dev-ed\.|orgfarm-)/i;

function classifyByUrl(url) {
  if (!url) return null;
  if (SANDBOX_URL.test(url) || NONPROD_URL.test(url)) return 'non-production';
  return null;
}

function listLocalOrgs() {
  try {
    const out = execFileSync('sf', ['org', 'list', '--skip-connection-status', '--json'], {
      encoding: 'utf8',
      timeout: 20000,
      stdio: ['ignore', 'pipe', 'ignore'],
      shell: process.platform === 'win32',
    });
    const json = JSON.parse(out);
    const result = json.result || {};
    const all = [];
    for (const key of Object.keys(result)) {
      if (Array.isArray(result[key])) all.push(...result[key]);
    }
    return all;
  } catch (e) {
    return null;
  }
}

function findOrg(orgs, key) {
  return orgs.find((o) => {
    const aliases = []
      .concat(o.alias || [])
      .concat(o.aliases || [])
      .map((a) => String(a).toLowerCase());
    return aliases.includes(key) || String(o.username || '').toLowerCase() === key;
  });
}

/** clvs.json 의 productionDomains / productionOrgIds 와 같은 Org 인가 */
function matchesProductionId(o, cfg) {
  const domains = cfg.productionDomains || [];
  const ids = cfg.productionOrgIds || [];
  if (domains.length && domains.includes(hostOf(o.instanceUrl || o.loginUrl))) return true;
  if (ids.length && ids.includes(orgId15(o.orgId || o.id))) return true;
  return false;
}

/** sf org list 항목이 운영 Org 로 보이는가 (sandbox·scratch·비운영 URL·trial 이 아님) */
function looksProduction(o) {
  if (o.isSandbox === true || o.isScratch === true) return false;
  if (classifyByUrl(o.instanceUrl || o.loginUrl)) return false;
  if (o.trailExpirationDate || o.trialExpirationDate) return false;
  return true;
}

/**
 * @param {string} alias
 * @param {object} cfg  loadProjectConfig() 결과
 * @param {() => object[]|null} [orgListProvider]
 * @returns {{ type: 'production'|'non-production'|'unknown'|'mismatch', source: string }}
 *   mismatch: clvs.json 은 비운영인데 실제 Org 는 운영으로 보인다 (alias 오등록·PC마다 다른 alias)
 */
function classifyOrg(alias, cfg, orgListProvider = listLocalOrgs) {
  const key = String(alias).toLowerCase();
  if ((cfg.production || []).includes(key)) return { type: 'production', source: 'clvs.json' };

  if ((cfg.nonProduction || []).includes(key)) {
    if (cfg.verifyOrgs === false) return { type: 'non-production', source: 'clvs.json' };
    const orgs = orgListProvider();
    const match = orgs ? findOrg(orgs, key) : null;
    if (!match) return { type: 'non-production', source: 'clvs.json' };
    if (matchesProductionId(match, cfg)) {
      return { type: 'production', source: `clvs.json 운영 식별자와 일치 (${hostOf(match.instanceUrl) || match.orgId})` };
    }
    if (looksProduction(match)) {
      return { type: 'mismatch', source: `이 PC의 '${alias}' 는 ${hostOf(match.instanceUrl) || match.username} (sandbox 아님)` };
    }
    return { type: 'non-production', source: 'clvs.json + sf org list' };
  }

  const orgs = orgListProvider();
  if (!orgs) return { type: 'unknown', source: 'sf org list 실행 실패' };
  const match = findOrg(orgs, key);
  if (!match) return { type: 'unknown', source: 'sf org list에 없음' };
  if (matchesProductionId(match, cfg)) return { type: 'production', source: 'clvs.json 운영 식별자' };
  if (match.isSandbox === true || match.isScratch === true) {
    return { type: 'non-production', source: 'sf org list' };
  }
  const byUrl = classifyByUrl(match.instanceUrl || match.loginUrl);
  if (byUrl) return { type: byUrl, source: 'instanceUrl' };
  if (match.trailExpirationDate || match.trialExpirationDate) {
    return { type: 'non-production', source: 'trial org' };
  }
  return { type: 'production', source: 'sf org list (sandbox/scratch 아님)' };
}

/**
 * 0.21.2 — guard hook(guard-sf-org·guard-config-edit·guard-mcp)의 실행 진입점.
 * 출력 단계에서 예외가 나면 exit 2 로 끝내 작업을 막는다. exit 2 는 Claude Code 버전과 상관없이 PreToolUse 를 막고
 * stderr 를 Claude 에게 보여 준다 (hooks.json 의 onFailure: "block" 은 2.1.295 이상에서만 동작한다 — 이중 안전장치).
 * 검사 중 오류는 각 guard 의 evaluate*() 가 사람 확인(ask)으로 돌리므로 여기로 오지 않는다.
 * 한계: lib/common.js 자체를 불러오지 못하는 오류(문법 오류 등)는 이 함수 밖이라 onFailure 에만 기댄다.
 * @param {string} tag  hook 이름
 * @param {() => void} fn  main
 * @param {(code: number) => void} [exit]  테스트용
 * @returns {number} 0 정상, 2 차단
 */
function runGuard(tag, fn, exit = process.exit) {
  try {
    fn();
    return 0;
  } catch (e) {
    process.stderr.write(
      `[CLVS ${tag}] 검사 hook 이 오류로 끝나 이 작업을 막았습니다. 같은 작업을 다시 시도하지 말고 사용자에게 알리세요 (PL 보고).\n` +
        `${e && e.stack ? e.stack : e}\n`
    );
    exit(2);
    return 2;
  }
}

module.exports = {
  readHookInput,
  projectDir,
  readJson,
  hostOf,
  orgId15,
  list,
  loadProjectConfig,
  TARGET_ENV_VARS,
  envTargetOrg,
  defaultTargetOrg,
  parseApiVersion,
  sourceApiVersion,
  metaApiVersion,
  emitPermission,
  splitSegments,
  tokenize,
  extractSubstitutions,
  expandCommands,
  parseSfCommand,
  classifyCommand,
  hasDestructiveChanges,
  targetOrgOf,
  analyzeSoql,
  classifyRead,
  looksProduction,
  matchesProductionId,
  findOrg,
  readsAuthFiles,
  readsTrainingSession,
  migrationDataReaders,
  MIGRATION_DATA_RE,
  writesHarnessConfig,
  writesProtectedFile,
  // 0.15.0 — Git
  DEFAULT_COMMIT_PATTERN,
  DEFAULT_PROTECTED_BRANCHES,
  commitPatternOf,
  parseGitCommand,
  analyzeGitPush,
  currentGitBranch,
  gitCommitMessages,
  commitSubject,
  classifyOrg,
  classifyByUrl,
  listLocalOrgs,
  // 0.21.2
  runGuard,
};
