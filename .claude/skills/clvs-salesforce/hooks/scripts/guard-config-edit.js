#!/usr/bin/env node
'use strict';
// PreToolUse(Write|Edit|MultiEdit) — 하네스가 판단 기준으로 쓰는 파일을 Claude가 바꾸지 못하게 한다 (0.10.0)
//
//  - .claude/skills/clvs-salesforce/**  (회사 공통 플러그인 내장본)        → 차단(deny). PL이 sync-clvs-plugin 으로만 갱신
//  - .claude/clvs.json 의 orgs · security · hooks · git(0.15.0) 변경 (또는 새로 만들기)   → 사람 확인(ask), 바뀌는 키를 보여준다
//    client · training · core 만 바뀌면 관여하지 않는다 (core-setup·user-training 이 쓰는 키)
//  - .claude/settings.json · .claude/settings.local.json                      → 사람 확인(ask)
//    (권한 규칙과 CLVS_PROD_WRITE 가 들어 있다. acceptEdits 모드에서도 확인 창이 뜬다)
//
// guard-sf-org 는 clvs.json 의 Org 분류를 믿고 운영 쓰기를 막으므로, 이 파일을 Claude가 고칠 수 있으면
// 운영 alias 를 nonProduction 으로 옮기는 편집 한 번으로 차단이 풀린다. Bash 로 고치는 경우는 guard-sf-org 가 본다.
//
// 0.12.0: 검사 중 오류가 나면 .claude/ 아래 파일은 사람 확인으로 돌린다. hook 자체가 실행되지 못하거나 시간을 넘기면
//         hooks.json 의 onFailure: "block" 으로 편집이 막힌다.
//
// 0.13.0: 프로젝트에서 고치지 않는 파일 (.claude/clvs.json hooks.protectedFiles: false 로 끈다)
//  - docs/requirements/raw/** (고객 합의 근거 원문, raw/README.md 제외)   → 새 파일·맨 아래 덧붙이기("정정" 절)는 통과, 기존 내용 변경은 차단
//  - 설치된 CLVS Core 파일 (clvs.json core.components, projectOwned·Label 파일 제외) → 사람 확인
//    설치하지 않은 Core 구성요소와 같은 이름의 새 파일 Write                       → 사람 확인 (core-setup 으로 설치)
//  - manifest/destructiveChanges*.xml (삭제 배포 목록)                              → 사람 확인
//  - .vscode/settings.json 에서 Salesforce 확장의 저장 시 자동 배포를 켜는 편집     → 사람 확인

const fs = require('fs');
const path = require('path');
const c = require('./lib/common');

const GUARDED_KEYS = ['orgs', 'security', 'hooks', 'git']; // 0.15.0: git (보호 브랜치·커밋 형식)
const EDIT_TOOLS = new Set(['Write', 'Edit', 'MultiEdit']);
const MANIFEST = path.join(__dirname, '..', '..', 'skills', 'core-setup', 'assets', 'manifest.json');
const RAW_DIR = 'docs/requirements/raw/';
const DESTRUCTIVE_RE = /(^|\/)destructivechanges(pre|post)?\.xml$/i;
const DEPLOY_ON_SAVE_ON = /"salesforcedx-vscode-core\.push-or-deploy-on-save\.enabled"\s*:\s*true/;

function loadManifest(file = MANIFEST) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    return null;
  }
}

/** force-app/main/default/<x> 의 <x> 가 Core 자산 파일이면 구성요소 정보 */
function coreFileOf(rel, manifest) {
  if (!manifest || !Array.isArray(manifest.components)) return null;
  const m = /(^|\/)main\/default\/(.+)$/i.exec(rel);
  if (!m) return null;
  const sub = m[2].toLowerCase();
  const suffix = manifest.templateSuffix || '.template';
  const dest = (f) => (String(f).endsWith(suffix) ? String(f).slice(0, -suffix.length) : String(f));
  if (manifest.labelsFile && dest(manifest.labelsFile).toLowerCase() === sub) return null; // 프로젝트 Label 과 같이 쓰는 파일
  for (const comp of manifest.components) {
    const owned = new Set((comp.projectOwned || []).map((f) => dest(f).toLowerCase()));
    for (const f of comp.files || []) {
      if (dest(f).toLowerCase() === sub) return { component: comp.id, file: dest(f), projectOwned: owned.has(sub) };
    }
  }
  return null;
}

/** 0.13.0 — 원문·Core·삭제 목록·저장 시 배포 설정 */
function decideProtected(input, rel, abs, ti, cfg, manifest) {
  const exists = fs.existsSync(abs);
  const current = exists ? fs.readFileSync(abs, 'utf8') : null;

  if (rel.startsWith(RAW_DIR) && rel !== `${RAW_DIR}readme.md` && rel !== `${RAW_DIR}README.md`) {
    if (current === null) return null; // 새 원문 저장
    const next = nextContent(current, input.tool_name, ti);
    if (next !== null && next.startsWith(current.replace(/\s+$/, ''))) return null; // 맨 아래 덧붙이기 (정정 절)
    return {
      decision: 'deny',
      reason:
        `[CLVS] ${rel} 는 고객 요구사항 원문입니다. 원문은 고치지 않습니다 (분석·설계의 출처). ` +
        '잘못 받아 적은 것은 본문을 그대로 두고 맨 아래 "정정" 절에 날짜와 함께 덧붙이고(docs/requirements/raw/README.md), 정리·해석은 분석 문서에 씁니다.',
    };
  }

  if (DESTRUCTIVE_RE.test(rel)) {
    return {
      decision: 'ask',
      reason: `[CLVS] ${rel} 는 삭제 배포 목록입니다. 대상 Org 에서 메타데이터(와 그 데이터)를 지웁니다. 삭제할 구성요소가 설계서·CR 근거와 맞는지 PL·배포 담당자가 확인한 뒤 승인하세요.`,
    };
  }

  if (rel === '.vscode/settings.json') {
    const next = nextContent(current, input.tool_name, ti);
    if (next !== null && DEPLOY_ON_SAVE_ON.test(next) && !(current && DEPLOY_ON_SAVE_ON.test(current))) {
      return {
        decision: 'ask',
        reason:
          '[CLVS] .vscode/settings.json 에서 Salesforce 확장의 저장 시 자동 배포(push-or-deploy-on-save)를 켭니다. ' +
          '켜면 편집기에서 저장할 때마다 기본 Org 로 배포되어 guard hook 을 거치지 않습니다. 하네스 표준은 끔(false)입니다.',
      };
    }
    return null;
  }

  const core = coreFileOf(rel, manifest);
  if (core && !core.projectOwned) {
    const installed = ((cfg.core && cfg.core.components) || []).includes(core.component);
    if (installed) {
      return {
        decision: 'ask',
        reason:
          `[CLVS] ${rel} 는 CLVS Core ${(cfg.core && cfg.core.version) || ''} 의 ${core.component} 구성요소 파일입니다. Core 파일은 프로젝트에서 고치지 않습니다 — ` +
          '버그·개선은 하네스 오너에게 요청해 core-setup 갱신으로 반영합니다. 꼭 고쳐야 하면 PL 승인 후 .claude/rules/client-conventions.md "CLVS Core" 의 "Core 파일 수정" 에 파일·사유·승인자를 적고 승인하세요.',
      };
    }
    if (current === null && input.tool_name === 'Write') {
      return {
        decision: 'ask',
        reason:
          `[CLVS] ${rel} 는 CLVS Core ${core.component} 구성요소와 같은 이름입니다. Core 와 같은 역할의 코드는 새로 만들지 않습니다 — ` +
          `PL이 /clvs-salesforce:core-setup 설치 ${core.component} 로 설치합니다. 고객사 프레임워크를 쓰기로 했다면 client-conventions.md 의 매핑을 따르고 승인하세요.`,
      };
    }
  }
  return null;
}

function relPath(dir, filePath) {
  const abs = path.resolve(dir, filePath);
  let rel = path.relative(path.resolve(dir), abs).split(path.sep).join('/');
  if (process.platform === 'win32') rel = rel.toLowerCase();
  return rel;
}

/** 도구 입력을 현재 파일에 적용한 결과. 적용할 수 없으면 null */
function nextContent(current, toolName, ti) {
  if (toolName === 'Write' || ti.content !== undefined) return String(ti.content || '');
  if (current === null) return null;
  const edits = Array.isArray(ti.edits) ? ti.edits : [ti];
  let text = current;
  for (const e of edits) {
    if (!e || typeof e.old_string !== 'string') return null;
    if (!text.includes(e.old_string)) return null;
    text = e.replace_all ? text.split(e.old_string).join(e.new_string || '') : text.replace(e.old_string, () => e.new_string || '');
  }
  return text;
}

function stable(v) {
  if (Array.isArray(v)) return `[${v.map(stable).join(',')}]`;
  if (v && typeof v === 'object') {
    return `{${Object.keys(v)
      .sort()
      .map((k) => `${JSON.stringify(k)}:${stable(v[k])}`)
      .join(',')}}`;
  }
  return JSON.stringify(v === undefined ? null : v);
}

/** 바뀐 하위 키 경로 (orgs.nonProduction, hooks.apexCheck ...) */
function changedPaths(before, after, prefix) {
  const out = [];
  const keys = new Set([...Object.keys(before || {}), ...Object.keys(after || {})]);
  for (const k of keys) {
    const b = before ? before[k] : undefined;
    const a = after ? after[k] : undefined;
    if (stable(b) === stable(a)) continue;
    const p = `${prefix}.${k}`;
    if (b && a && typeof b === 'object' && typeof a === 'object' && !Array.isArray(b) && !Array.isArray(a)) {
      out.push(...changedPaths(b, a, p));
    } else {
      out.push(`${p}: ${JSON.stringify(b === undefined ? null : b)} → ${JSON.stringify(a === undefined ? null : a)}`);
    }
  }
  return out;
}

/**
 * @param {{ tool_name: string, tool_input: object }} input
 * @param {string} dir  프로젝트 루트
 * @param {{ manifest?: object|null }} [deps]  테스트용 — Core manifest (기본: 플러그인 skills/core-setup/assets/manifest.json)
 * @returns {{ decision: 'deny'|'ask', reason: string } | null}
 */
function decideEdit(input, dir, deps = {}) {
  const ti = input.tool_input || {};
  const filePath = ti.file_path || ti.path;
  if (!filePath) return null;
  const rel = relPath(dir, filePath);

  if (rel.startsWith('.claude/skills/clvs-salesforce/')) {
    return {
      decision: 'deny',
      reason:
        `[CLVS] ${rel} 는 회사 공통 플러그인 내장본입니다. 프로젝트에서 직접 고치지 않습니다 — PL이 scripts/sync-clvs-plugin 으로만 갱신합니다. ` +
        '회사 공통 규칙 변경은 clvs-claude-harness 원본 저장소에 요청하고, 고객사 고유 규칙은 .claude/rules/ 에 두세요.',
    };
  }

  if (rel === '.claude/settings.json' || rel === '.claude/settings.local.json') {
    return {
      decision: 'ask',
      reason:
        `[CLVS] ${rel} 를 수정하려고 합니다. 권한 규칙(allow/ask/deny)과 운영 배포 모드(CLVS_PROD_WRITE)가 들어 있는 파일입니다. ` +
        '사용자가 직접 요청한 변경일 때만 승인하세요.',
    };
  }

  if (rel === '.claude/clvs.json') {
    const abs = path.resolve(dir, filePath);
    const current = fs.existsSync(abs) ? fs.readFileSync(abs, 'utf8') : null;
    const next = nextContent(current, input.tool_name, ti);
    if (next === null) {
      return { decision: 'ask', reason: '[CLVS] .claude/clvs.json 변경 내용을 확인할 수 없습니다. Org 분류(orgs)·보안·hook 설정이 바뀌는지 직접 확인한 뒤 승인하세요.' };
    }
    let after;
    try {
      after = JSON.parse(next);
    } catch (e) {
      return { decision: 'ask', reason: `[CLVS] .claude/clvs.json 이 JSON 형식이 아니게 됩니다 (${e.message}). guard hook 이 Org 를 판별하지 못하게 되므로 확인 후 승인하세요.` };
    }
    let before = {};
    if (current !== null) {
      try {
        before = JSON.parse(current);
      } catch (e) {
        before = {};
      }
    }
    const changes = [];
    for (const k of GUARDED_KEYS) {
      const b = before[k];
      const a = after[k];
      if (stable(b) === stable(a)) continue;
      if (b && a && typeof b === 'object' && typeof a === 'object') changes.push(...changedPaths(b, a, k));
      else changes.push(`${k}: ${JSON.stringify(b === undefined ? null : b)} → ${JSON.stringify(a === undefined ? null : a)}`);
    }
    if (!changes.length) return null;
    const shown = changes.slice(0, 8).map((s) => `  - ${s}`);
    if (changes.length > 8) shown.push(`  - 외 ${changes.length - 8}건`);
    return {
      decision: 'ask',
      reason:
        `[CLVS] .claude/clvs.json 의 ${current === null ? '새 파일 생성' : '보호 항목 변경'} — guard hook 의 운영/비운영 판별과 점검 정책이 바뀝니다. ` +
        'PL이 확인한 변경일 때만 승인하세요:\n' +
        shown.join('\n'),
    };
  }

  // 0.13.0 — 원문·Core·삭제 목록·저장 시 배포 설정
  const cfg = c.loadProjectConfig(dir);
  if (cfg.hooks && cfg.hooks.protectedFiles === false) return null;
  const manifest = 'manifest' in deps ? deps.manifest : loadManifest();
  return decideProtected(input, rel, path.resolve(dir, filePath), ti, cfg, manifest);
}

/**
 * hook 입력 하나를 판단한다. 검사 중 오류가 나면 .claude/ 아래 파일은 사람 확인으로 돌린다 (0.12.0).
 * @param {{ tool_name?: string, tool_input?: object }} input
 * @param {Function} [decideFn]  테스트용
 */
function evaluateEdit(input, decideFn = decideEdit) {
  if (!input || !EDIT_TOOLS.has(input.tool_name)) return null;
  const ti = input.tool_input || {};
  const filePath = ti.file_path || ti.path;
  if (!filePath) return null;
  try {
    return decideFn(input, c.projectDir(input));
  } catch (e) {
    if (!/\.claude[\\/]/i.test(String(filePath))) return null;
    const msg = String((e && e.message) || e).split('\n')[0].slice(0, 200);
    return {
      decision: 'ask',
      reason: `[CLVS] guard-config-edit 가 ${filePath} 편집을 검사하다 오류가 났습니다 (${msg}). 하네스 설정이 바뀌는지 직접 확인한 뒤 승인하고, 이 메시지를 PL에게 알려 주세요.`,
    };
  }
}

function main() {
  const result = evaluateEdit(c.readHookInput());
  if (result) c.emitPermission(result.decision, result.reason);
}

if (require.main === module) {
  // 0.21.2: 출력 단계의 오류는 exit 2 로 편집을 막는다 (onFailure: "block" 과 이중 안전장치)
  c.runGuard('guard-config-edit', main);
}

module.exports = { decideEdit, evaluateEdit, nextContent, changedPaths, coreFileOf };
