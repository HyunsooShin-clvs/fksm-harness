#!/usr/bin/env node
'use strict';
// SessionStart — 세션 시작 시 현재 프로젝트의 Org 상황과 하네스 로드 상태를 Claude 컨텍스트에 주입하고(additionalContext),
// 한 줄 요약과 경고를 사용자에게 보여준다(systemMessage).
// sf CLI를 호출하지 않고 로컬 설정 파일만 읽어 1초 안에 끝낸다 (git 브랜치 확인만 git rev-parse 를 한 번 부른다).
//
// 배포 방식(0.2.0~): 고객사 프로젝트의 .claude/skills/clvs-salesforce/ 에 내장한다(skills-directory plugin).
// 마켓플레이스 설치본이나 ~/.claude/skills 복사본처럼 다른 위치의 "다른 버전"이 로드되면 경고한다.
//
// 0.3.0~: sfdx-project.json 의 sourceApiVersion 기준으로 Apex 실행 모드 안내를 넣는다
// (API 67.0 / Summer '26 부터 Apex DB 작업의 기본 실행 모드가 user mode — Apex Versioned Behavior Changes).
//
// 0.4.0~: 경로 기반 표준 skill(user-invocable: false + paths)을 SKILL.md frontmatter 에서 찾아,
// 해당 경로의 파일을 만들거나 고치기 "전에" 먼저 불러오라는 안내를 넣는다.
// paths 자동 로드는 매칭 파일을 다룰 때 일어나므로, 아직 없는 파일을 새로 쓰는 첫 작성에는 표준이 늦게 들어올 수 있다.
// skill 을 추가·삭제하거나 paths 를 바꾸면 이 안내도 자동으로 따라간다(하드코딩 목록 없음).
//
// 0.15.0: 실행 환경 점검을 더한다 —
//   Node.js 20 미만, PATH 에 sf CLI 없음, CLVS Core 설치 상태(미설치·새 버전 있음),
//   VS Code 저장 시 자동 배포(.vscode/settings.json), 기본 target-org 가 개인정보 Org,
//   현재 git 브랜치가 보호 브랜치(docs/git-workflow.md).
//
// 0.18.0: 프로젝트 단계(.claude/clvs.json phase — lib/phase.js).
//   "build" 면 유지보수 전환 시점 안내, "maintenance" 면 inquiry·hotfix 중심 작업 안내와
//   문의 원장(미결·긴급·기한 지남)·인수인계서 §10 만료·정기 릴리스 점검 시기를 알린다.
//   phase 가 없으면 0.17.0 과 같은 출력이다.
//
// 0.21.1: 안내를 만들다 오류가 나도 exit 0 으로 최소 안내([CLVS Salesforce Harness] + 오류 한 줄)를 출력한다.
//   전에는 exit 1 로 끝나 컨텍스트에 안내가 없었고, CLAUDE.md "하네스 로드 확인" 이 원인과 다른
//   "폴더 신뢰·루트에서 시작" 을 안내했다. hook·skill 은 로드된 상태이므로 Org 보호 hook 은 그대로 동작한다.
//
// 0.21.2: hook 입력의 permission_mode 가 bypassPermissions 면 경고한다 (compact·clear 때도).
//   이 모드는 확인 창을 건너뛰므로 hook 의 ask(개인정보 조회·이관 데이터·보호 브랜치·하네스 설정 편집)가 동작하지 않는다.
//   템플릿 0.22.5 settings.json 의 disableBypassPermissionsMode 가 1차 방어이고, 이 경고는 그 설정이 없는 프로젝트·PC 용이다.
//   세션 중에 모드를 바꾸면 잡지 못한다.
//   안내 길이: additionalContext·systemMessage 는 각각 10,000자까지만 그대로 들어간다 (넘으면 앞 2,000자 미리보기).
//   tests/fixes-0212.test.js 가 최대 구성 출력이 CONTEXT_BUDGET 이하인지 확인한다.

const fs = require('fs');
const path = require('path');
const c = require('./lib/common');
const ph = require('./lib/phase');

const PLUGIN_NAME = 'clvs-salesforce';
// hooks/scripts/ → 플러그인 루트
const PLUGIN_ROOT = path.resolve(__dirname, '..', '..');
const USER_MODE_DEFAULT_API = 67;
const MIN_NODE_MAJOR = 20;
const DEPLOY_ON_SAVE_KEY = 'salesforcedx-vscode-core.push-or-deploy-on-save.enabled';

function embeddedPath(dir) {
  return path.join(dir, '.claude', 'skills', PLUGIN_NAME);
}

function pluginVersion(root) {
  const manifest = c.readJson(path.join(root, '.claude-plugin', 'plugin.json'));
  return (manifest && manifest.version) || 'unknown';
}

function samePath(a, b) {
  const norm = (p) => {
    let r = path.resolve(p);
    try {
      r = fs.realpathSync(r);
    } catch (e) {
      /* 없는 경로는 그대로 비교 */
    }
    return process.platform === 'win32' ? r.toLowerCase() : r;
  };
  return norm(a) === norm(b);
}

/**
 * 플러그인 로드 위치 점검.
 * @returns {{ version: string, embedded: boolean, line: string, warning?: string }}
 */
function pluginStatus(dir, pluginRoot = PLUGIN_ROOT) {
  const version = pluginVersion(pluginRoot);
  const embedded = embeddedPath(dir);
  const hasEmbedded = fs.existsSync(path.join(embedded, '.claude-plugin', 'plugin.json'));

  if (hasEmbedded && samePath(pluginRoot, embedded)) {
    return { version, embedded: true, line: `- 플러그인: ${PLUGIN_NAME} ${version} (프로젝트 내장 .claude/skills/${PLUGIN_NAME})` };
  }

  const line = `- 플러그인: ${PLUGIN_NAME} ${version} (로드 위치: ${pluginRoot})`;
  if (!hasEmbedded) {
    return {
      version,
      embedded: false,
      line,
      warning:
        `이 프로젝트에 .claude/skills/${PLUGIN_NAME} 이 없습니다. ` +
        'PL이 scripts/sync-clvs-plugin 으로 플러그인을 내장하고 커밋해야 팀 전체가 같은 버전을 씁니다.',
    };
  }

  const embeddedVersion = pluginVersion(embedded);
  if (embeddedVersion !== version) {
    return {
      version,
      embedded: false,
      line,
      warning:
        `프로젝트 내장본(${embeddedVersion}) 대신 ${pluginRoot} 의 ${PLUGIN_NAME} ${version} 이 로드되었습니다. ` +
        '마켓플레이스 설치본이나 ~/.claude/skills 복사본이 프로젝트 버전을 가리고 있습니다. ' +
        '하네스 개발용 --plugin-dir 실행이 아니면 scripts/setup-claude 를 다시 실행해 정리하세요.',
    };
  }

  // 같은 버전이 다른 경로에서 로드됨 (예: worktree에서 main checkout의 내장본) — 안내만 한다
  return { version, embedded: false, line };
}

/** sourceApiVersion 기준 Apex 실행 모드 안내 한 줄. 버전을 모르면 undefined. */
function apiVersionLine(api) {
  if (api === null || api === undefined) return undefined;
  const v = api.toFixed(1);
  if (api >= USER_MODE_DEFAULT_API) {
    return (
      `- sourceApiVersion ${v}: API 67.0+ Apex 클래스는 SOQL/SOSL/DML이 기본 user mode(CRUD·FLS·공유 적용)로 실행된다. ` +
      'WITH SECURITY_ENFORCED 는 쓸 수 없으니 WITH USER_MODE 를 쓰고, 시스템 권한이 꼭 필요한 처리만 WITH SYSTEM_MODE / AccessLevel.SYSTEM_MODE 를 사유 주석과 함께 쓴다. ' +
      'Trigger 본문은 system mode지만 Handler·Service 클래스는 각자 -meta.xml apiVersion 기준으로 동작한다.'
    );
  }
  return (
    `- sourceApiVersion ${v}: 클래스의 apiVersion을 67.0 이상으로 올리면 Apex DB 작업의 기본 실행 모드가 user mode로 바뀐다(WITH SECURITY_ENFORCED 사용 불가). ` +
    '올릴 때는 다른 변경과 섞지 말고, 권한이 제한된 사용자 테스트(System.runAs)로 동작을 확인한다.'
  );
}

function unquote(s) {
  const t = String(s).trim();
  return /^(["']).*\1$/.test(t) ? t.slice(1, -1) : t;
}

/**
 * SKILL.md frontmatter 에서 키 값과 paths 목록을 읽는다.
 * 지원 형식: `key: value`, `paths:` 아래 `- "glob"` 목록, `paths: "a, b"`, `paths: ["a", "b"]`. CRLF 도 허용.
 * @returns {{ paths: string[], [key: string]: any } | null}
 */
function readSkillMeta(file) {
  let text;
  try {
    text = fs.readFileSync(file, 'utf8');
  } catch (e) {
    return null;
  }
  const m = /^﻿?---\r?\n([\s\S]*?)\r?\n---/.exec(text);
  if (!m) return null;
  const meta = { paths: [] };
  let inPaths = false;
  for (const raw of m[1].split(/\r?\n/)) {
    const item = /^\s+-\s*(.+?)\s*$/.exec(raw);
    if (inPaths && item) {
      meta.paths.push(unquote(item[1]));
      continue;
    }
    inPaths = false;
    const kv = /^([A-Za-z][\w-]*):\s*(.*?)\s*$/.exec(raw);
    if (!kv) continue;
    const key = kv[1];
    const value = kv[2];
    if (key === 'paths') {
      if (value) {
        meta.paths.push(
          ...unquote(value)
            .replace(/^\[|\]$/g, '')
            .split(',')
            .map(unquote)
            .filter(Boolean)
        );
      } else {
        inPaths = true;
      }
    } else {
      meta[key] = unquote(value);
    }
  }
  return meta;
}

/**
 * 경로 기반 표준 skill 목록 — frontmatter 가 `user-invocable: false` 이고 `paths` 가 있는 skill. 폴더 이름순.
 * @returns {{ name: string, paths: string[], file: string }[]}
 */
function standardSkills(pluginRoot = PLUGIN_ROOT) {
  const skillsDir = path.join(pluginRoot, 'skills');
  let names;
  try {
    names = fs.readdirSync(skillsDir).sort();
  } catch (e) {
    return [];
  }
  const out = [];
  for (const n of names) {
    const file = path.join(skillsDir, n, 'SKILL.md');
    const meta = readSkillMeta(file);
    if (!meta || String(meta['user-invocable']).toLowerCase() !== 'false' || !meta.paths.length) continue;
    out.push({ name: meta.name || n, paths: meta.paths, file });
  }
  return out;
}

/** 프로젝트 안이면 상대 경로, 밖이면 절대 경로. 구분자는 / 로 통일. */
function displayPath(dir, file) {
  const rel = path.relative(dir, file);
  const p = rel && !rel.startsWith('..') && !path.isAbsolute(rel) ? rel : file;
  return p.split(path.sep).join('/');
}

/** 개발 전 표준 skill 로드 안내. 표준 skill 이 없으면 빈 배열. */
function standardSkillLines(dir, pluginRoot = PLUGIN_ROOT) {
  const skills = standardSkills(pluginRoot);
  if (!skills.length) return [];
  const lines = [
    '- 개발 전 표준 skill 로드: 아래 경로의 파일을 새로 만들거나 고치기 전에 해당 skill을 Skill 도구로 먼저 불러온다. ' +
      '경로 기반 자동 로드는 이미 있는 파일을 다룰 때 일어나므로 새 파일의 첫 작성에는 보장되지 않는다. ' +
      'Skill 도구로 불러올 수 없으면 괄호 안의 SKILL.md 를 직접 읽는다. ' +
      '여러 유형을 함께 개발하면(예: Trigger + Handler + LWC) 해당 skill을 모두 불러오고, 이미 불러와 내용이 대화에 있으면 다시 부르지 않는다.',
  ];
  for (const s of skills) {
    lines.push(`  - \`${PLUGIN_NAME}:${s.name}\` — ${s.paths.join(', ')} (${displayPath(dir, s.file)})`);
  }
  return lines;
}

function orgTypeOf(cfg, alias) {
  const key = String(alias).toLowerCase();
  if (cfg.production.includes(key)) return '운영';
  if (cfg.nonProduction.includes(key)) return '비운영';
  return '미분류';
}

function isSfdxProject(dir) {
  return fs.existsSync(path.join(dir, 'sfdx-project.json'));
}

// ---------------------------------------------------------------------------
// 0.15.0 — 실행 환경 점검 (모두 실패해도 세션을 막지 않는다)
// ---------------------------------------------------------------------------

/** PATH 에서 실행 파일 찾기 (Windows 는 PATHEXT) */
function onPath(name, env = process.env, platform = process.platform) {
  const dirs = String(env.PATH || env.Path || '').split(path.delimiter).filter(Boolean);
  const exts = platform === 'win32' ? String(env.PATHEXT || '.EXE;.CMD;.BAT;.PS1').split(';').concat(['']) : [''];
  for (const d of dirs) {
    for (const e of exts) {
      try {
        if (fs.statSync(path.join(d, name + e.toLowerCase())).isFile()) return true;
      } catch (_) {
        /* 없음 */
      }
      if (e) {
        try {
          if (fs.statSync(path.join(d, name + e)).isFile()) return true;
        } catch (_) {
          /* 없음 */
        }
      }
    }
  }
  return false;
}

/** "1.2.3" 비교 (a<b → -1) */
function compareVersion(a, b) {
  const pa = String(a).split('.').map((n) => parseInt(n, 10) || 0);
  const pb = String(b).split('.').map((n) => parseInt(n, 10) || 0);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    if ((pa[i] || 0) !== (pb[i] || 0)) return (pa[i] || 0) < (pb[i] || 0) ? -1 : 1;
  }
  return 0;
}

/** JSONC(주석·끝 쉼표) 를 느슨하게 읽는다. 실패하면 null */
function readJsonc(file) {
  let text;
  try {
    text = fs.readFileSync(file, 'utf8');
  } catch (_) {
    return null;
  }
  const stripped = text
    .replace(/^﻿/, '')
    .replace(/("(?:[^"\\]|\\.)*")|\/\/[^\n]*|\/\*[\s\S]*?\*\//g, (m, str) => str || '')
    .replace(/,(\s*[}\]])/g, '$1');
  try {
    return JSON.parse(stripped);
  } catch (_) {
    return null;
  }
}

/**
 * 실행 환경 점검.
 * @param {object} [deps]  테스트용 { nodeVersion, hasSf, branch }
 * @returns {{ info: string[], warnings: string[] }}
 */
function environmentStatus(dir, cfg, pluginRoot = PLUGIN_ROOT, deps = {}) {
  const info = [];
  const warnings = [];

  const nodeVersion = deps.nodeVersion || process.versions.node;
  if ((parseInt(String(nodeVersion).split('.')[0], 10) || 0) < MIN_NODE_MAJOR) {
    warnings.push(`Node.js ${nodeVersion} 입니다. 하네스 hook·이관 도구는 Node.js ${MIN_NODE_MAJOR} 이상을 기준으로 합니다 (scripts/setup-claude 로 확인).`);
  }

  const hasSf = deps.hasSf !== undefined ? deps.hasSf : onPath('sf');
  if (!hasSf) {
    warnings.push('PATH 에 Salesforce CLI(sf)가 없습니다. Org 작업 skill(deploy-check·apex-test·security-audit 등)이 동작하지 않습니다. `npm install --global @salesforce/cli` 후 Claude Code 를 다시 시작하세요.');
  }

  // CLVS Core
  const manifest = c.readJson(path.join(pluginRoot, 'skills', 'core-setup', 'assets', 'manifest.json'));
  const latest = manifest && manifest.version;
  if (latest) {
    const installed = cfg.core && cfg.core.version;
    if (!installed) {
      info.push(`- CLVS Core: 설치 기록 없음 (.claude/clvs.json core). 고객사 프레임워크를 쓰기로 했으면 client-conventions.md 를 따르고, 아니면 PL이 \`/${PLUGIN_NAME}:core-setup 점검\` 으로 설치를 정한다.`);
    } else if (compareVersion(installed, latest) < 0) {
      info.push(`- CLVS Core: 설치 ${installed} (${(cfg.core.components || []).join(', ') || '구성요소 기록 없음'}), 플러그인에 ${latest} 이 있다 — PL이 \`/${PLUGIN_NAME}:core-setup 갱신\` 으로 반영 여부를 정한다.`);
    } else {
      info.push(`- CLVS Core: ${installed} (${(cfg.core.components || []).join(', ') || '구성요소 기록 없음'})`);
    }
  }

  // VS Code 저장 시 자동 배포 (프로젝트 설정만 볼 수 있다)
  const vs = readJsonc(path.join(dir, '.vscode', 'settings.json'));
  if (vs && vs[DEPLOY_ON_SAVE_KEY] === true) {
    warnings.push('.vscode/settings.json 에서 저장 시 자동 배포(push-or-deploy-on-save)가 켜져 있습니다. 저장할 때마다 기본 Org 로 배포되고 hook 을 거치지 않습니다. false 로 바꾸세요.');
  }

  // git 브랜치
  const branch = deps.branch !== undefined ? deps.branch : c.currentGitBranch(dir);
  if (branch) {
    const protectedSet = new Set((cfg.git && cfg.git.protectedBranches) || c.DEFAULT_PROTECTED_BRANCHES);
    if (protectedSet.has(branch)) {
      info.push(`- git 브랜치: ${branch} (보호 브랜치). 개발은 feature/REQ-xxx · fix/DEF-xxx 브랜치에서 하고 PR 로 머지한다 (docs/git-workflow.md). 커밋 메시지는 [REQ-…]·[DEF-…]·[CMN] 형식.`);
    } else {
      info.push(`- git 브랜치: ${branch}. 커밋 메시지는 [REQ-SAL-001] 요약 · [REQ-SAL-001][DEF-012] 요약 · [CMN] 요약 형식 (docs/git-workflow.md).`);
    }
  }
  return { info, warnings };
}

function buildContext(dir, pluginRoot = PLUGIN_ROOT, deps = {}) {
  const cfg = c.loadProjectConfig(dir);
  const lines = ['[CLVS Salesforce Harness]'];

  if (!isSfdxProject(dir)) {
    lines.push('- sfdx-project.json 이 없는 폴더입니다. Salesforce 프로젝트가 아니면 이 안내는 무시하세요.');
    return lines.join('\n');
  }

  const plugin = pluginStatus(dir, pluginRoot);
  lines.push(plugin.line);
  if (plugin.warning) lines.push(`- 경고: ${plugin.warning}`);

  if (!cfg.found) {
    lines.push('- 경고: .claude/clvs.json 이 없습니다. 운영/비운영 Org를 등록하기 전까지 Org 변경 명령은 sf org list 판별에 의존하며, 판별 불가 시 차단됩니다.');
  } else {
    if (cfg.client) lines.push(`- 고객사: ${cfg.client}`);
    lines.push(`- 운영 Org(쓰기 차단): ${cfg.production.join(', ') || '(미등록)'}`);
    lines.push(`- 비운영 Org: ${cfg.nonProduction.join(', ') || '(미등록)'}`);
  }

  const def = c.defaultTargetOrg(dir);
  if (def) {
    const type = orgTypeOf(cfg, def.value);
    lines.push(`- 기본 target-org: ${def.value} (${def.scope} 설정, ${type})`);
    if (type === '운영') {
      lines.push('- 경고: 기본 target-org가 운영 Org입니다. 개발자에게 `sf config set target-org <sandbox-alias>` 로 변경을 권하세요.');
    } else if ((cfg.personalData || []).includes(String(def.value).toLowerCase())) {
      lines.push('- 기본 target-org 가 개인정보 Org(orgs.personalData)다. 레코드 값 조회는 확인 창이 뜨므로, 개발·조회는 개발 Sandbox 를 기본으로 두기를 권한다.');
    }
  } else {
    lines.push('- 기본 target-org: 없음');
  }

  const apiLine = apiVersionLine(c.sourceApiVersion(dir));
  if (apiLine) lines.push(apiLine);

  const envStatus = environmentStatus(dir, cfg, pluginRoot, deps);
  lines.push(...envStatus.info);
  for (const w of envStatus.warnings) lines.push(`- 경고: ${w}`);

  // 0.18.0 — 프로젝트 단계
  const phaseInfo = ph.phaseStatus(dir, ph.readPhase(dir), deps);
  lines.push(...phaseInfo.info);
  for (const w of phaseInfo.warnings) lines.push(`- 경고: ${w}`);
  for (const n of phaseInfo.notices) lines.push(`- 알림: ${n}`);

  lines.push('- 규칙: Org를 변경하는 sf 명령(deploy start/quick, data 변경, apex run 등)은 항상 --target-org 를 명시한다. 운영 반영은 릴리스 절차로만 한다.');
  lines.push(`- 표준과 산출물 양식은 ${PLUGIN_NAME} 플러그인의 skill을 따른다 (/clvs-salesforce:req-analysis, :design-doc, :deploy-check, :pr 등).`);
  lines.push(...standardSkillLines(dir, pluginRoot));
  lines.push(`- .claude/skills/${PLUGIN_NAME}/ 는 회사 공통 플러그인 내장본이다. 직접 수정하지 않는다 (원본: clvs-claude-harness 저장소).`);
  return lines.join('\n');
}

/**
 * 사용자에게 보여줄 요약. 경고가 있으면 항상, 없으면 세션 시작·재개 때만 보여준다
 * (/clear, compact 마다 같은 줄이 반복되지 않도록).
 * @returns {string|undefined}
 */
function buildSystemMessage(dir, pluginRoot = PLUGIN_ROOT, source, deps = {}) {
  if (!isSfdxProject(dir)) return undefined;
  const cfg = c.loadProjectConfig(dir);
  const plugin = pluginStatus(dir, pluginRoot);
  const def = c.defaultTargetOrg(dir);
  const defType = def ? orgTypeOf(cfg, def.value) : null;
  const phase = ph.readPhase(dir);

  const warnings = [];
  const notices = [];
  if (plugin.warning) warnings.push(plugin.warning);
  if (!cfg.found) warnings.push('.claude/clvs.json 이 없습니다. 운영/비운영 Org를 등록하세요.');
  if (defType === '운영') warnings.push('기본 target-org가 운영 Org입니다. sf config set target-org <sandbox-alias> 로 바꾸세요.');

  const showSummary = !source || source === 'startup' || source === 'resume';
  // 0.15.0 실행 환경 경고는 세션 시작·재개 때만 (compact·clear 마다 반복하지 않는다. Claude 컨텍스트에는 항상 들어간다)
  if (showSummary) {
    warnings.push(...environmentStatus(dir, cfg, pluginRoot, deps).warnings);
    // 0.18.0 단계 경고·알림도 세션 시작·재개 때만
    const p = ph.phaseStatus(dir, phase, deps);
    warnings.push(...p.warnings);
    notices.push(...p.notices);
  }
  if (!showSummary && !warnings.length) return undefined;

  const parts = [`[CLVS Salesforce Harness] ${PLUGIN_NAME} ${plugin.version}${plugin.embedded ? ' (프로젝트 내장)' : ''}`];
  if (cfg.client) parts.push(`고객사 ${cfg.client}`);
  if (phase.explicit && phase.value === 'maintenance') parts.push('단계 유지보수');
  parts.push(def ? `기본 target-org ${def.value} (${defType})` : '기본 target-org 없음');
  return [parts.join(' · ')]
    .concat(warnings.map((w) => `경고: ${w}`))
    .concat(notices.map((n) => `알림: ${n}`))
    .join('\n');
}

/**
 * 0.21.1 — 안내를 만들다 오류가 났을 때의 최소 출력. `[CLVS Salesforce Harness]` 로 시작하므로
 * CLAUDE.md "하네스 로드 확인" 은 통과하고(hook·skill 은 로드됨), 원인을 사용자와 Claude 가 함께 본다.
 */
function fallbackOutput(error, pluginRoot = PLUGIN_ROOT) {
  const msg = String((error && error.message) || error).split('\n')[0].slice(0, 200);
  let version = 'unknown';
  try {
    version = pluginVersion(pluginRoot);
  } catch (_) {
    /* 버전도 읽지 못하면 unknown */
  }
  const head = `[CLVS Salesforce Harness] ${PLUGIN_NAME} ${version}`;
  return {
    hookSpecificOutput: {
      hookEventName: 'SessionStart',
      additionalContext:
        `${head}\n` +
        `- 경고: session-context 가 세션 안내를 만들다 오류가 났습니다 (${msg}). 하네스 hook·skill 은 로드되었고 Org 보호 hook 은 그대로 동작한다. ` +
        'Org 구성·기본 target-org·단계 안내가 빠졌으니 .claude/clvs.json 과 CLAUDE.md "Org 구성" 을 직접 확인하고, 이 오류를 PL 에게 알리라고 사용자에게 안내한다.',
    },
    systemMessage: `${head}\n경고: session-context 오류 — ${msg}. .claude/clvs.json 형식을 확인하고 PL 에게 알리세요.`,
  };
}

/** 0.21.2 — additionalContext 길이 예산 (Claude Code 상한 10,000자보다 여유를 둔다) */
const CONTEXT_BUDGET = 8000;

/**
 * 0.21.2 — 권한 모드 경고. 확인 창 기반 보호가 꺼지는 모드면 문구, 아니면 undefined.
 * @param {string} [mode]  hook 입력 permission_mode
 */
function permissionModeWarning(mode) {
  if (mode !== 'bypassPermissions') return undefined;
  return (
    '권한 모드가 bypassPermissions 입니다. 확인 창을 건너뛰므로 하네스의 확인(개인정보 Org 레코드 조회, migration-data/ 읽기, 보호 브랜치 push·커밋, ' +
    '.claude/clvs.json·settings 편집, git clean·branch -D)이 동작하지 않습니다. 운영 Org 쓰기 차단(deny)만 남습니다. ' +
    'Manual 모드로 바꾸고, 프로젝트 .claude/settings.json 에 permissions.disableBypassPermissionsMode: "disable" 이 있는지 PL 에게 확인하세요 (템플릿 0.22.5).'
  );
}

/** hook 입력 → 출력 객체. 오류가 나면 fallbackOutput (테스트용으로 build 함수를 바꿀 수 있다) */
function sessionOutput(input, deps = {}) {
  const build = deps.buildContext || buildContext;
  const buildMsg = deps.buildSystemMessage || buildSystemMessage;
  try {
    const dir = c.projectDir(input);
    const output = {
      hookSpecificOutput: { hookEventName: 'SessionStart', additionalContext: build(dir) },
    };
    const message = buildMsg(dir, PLUGIN_ROOT, input && input.source);
    if (message) output.systemMessage = message;
    // 0.21.2 — 권한 모드 경고는 compact·clear 때도 낸다 (모드는 세션 중에 바뀔 수 있다)
    const pm = permissionModeWarning(input && input.permission_mode);
    if (pm) {
      output.hookSpecificOutput.additionalContext += `\n- 경고: ${pm}`;
      output.systemMessage = `${output.systemMessage ? `${output.systemMessage}\n` : `[CLVS Salesforce Harness] ${PLUGIN_NAME}\n`}경고: ${pm}`;
    }
    return output;
  } catch (e) {
    return fallbackOutput(e);
  }
}

function main() {
  process.stdout.write(JSON.stringify(sessionOutput(c.readHookInput())));
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    // 출력 단계의 오류만 여기로 온다. 세션을 막지 않는다 (SessionStart 는 원래 차단 hook 이 아니다)
    process.stderr.write(`[CLVS session-context] ${e && e.stack ? e.stack : e}\n`);
    process.exit(0);
  }
}

module.exports = {
  buildContext,
  buildSystemMessage,
  pluginStatus,
  apiVersionLine,
  standardSkills,
  readSkillMeta,
  environmentStatus,
  compareVersion,
  readJsonc,
  onPath,
  fallbackOutput,
  sessionOutput,
  // 0.21.2
  permissionModeWarning,
  CONTEXT_BUDGET,
};
