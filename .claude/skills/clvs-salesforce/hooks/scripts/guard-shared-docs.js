#!/usr/bin/env node
'use strict';
// PreToolUse(Write|Edit|MultiEdit) — 여러 개발자가 함께 쓰는 공유 원장을 기능 브랜치에서 고치려 하면 사람 확인 (0.19.0)
//
//  - docs/design/baseline/** (기준 설계: README·data-model·automation·security·traceability)
//    현재 브랜치가 feature/* · fix/* 이면 → 사람 확인(ask)
//    docs/design/baseline/requests/** (기준 설계 변경 요청, REQ·IF 마다 한 파일) 는 관여하지 않는다
//  - cmn/* · develop · release · main · hotfix/* · 브랜치를 알 수 없음(Git 저장소 아님, detached HEAD) → 관여하지 않는다
//  - .claude/clvs.json hooks.sharedDocCheck: false 로 끈다 (1인 프로젝트)
//
// 기준 설계는 design-doc 이 파일 전체(특히 traceability.md)를 다시 만들기 때문에, 두 기능 브랜치에서 각각 고치면
// 머지 때 충돌이 크고 서로의 결정을 덮어쓴다. 기준 설계 변경은 PL 이 cmn/baseline-<요약> 브랜치에서 하고 먼저 머지한다
// (템플릿 docs/git-workflow.md §9). 기능 브랜치에서는 requests/<REQ-ID>.md 에 변경 요청만 남긴다.
//
// 차단이 아니라 확인이다: PL 이 1인 브랜치에서 의도적으로 고치는 경우가 있다. 셸 명령으로 고치는 경우는 보지 않는다
// (CLAUDE.md: 문서·소스는 Write·Edit 도구로 고친다). 이 hook 이 실패해도 편집을 막지 않는다 (hooks.json 에 onFailure 없음).

const path = require('path');
const c = require('./lib/common');

const EDIT_TOOLS = new Set(['Write', 'Edit', 'MultiEdit']);
const BASELINE_DIR = 'docs/design/baseline/';
const REQUEST_DIR = `${BASELINE_DIR}requests/`;
const FEATURE_BRANCH = /^(feature|fix)\//i;

function relPath(dir, filePath) {
  const abs = path.resolve(dir, filePath);
  let rel = path.relative(path.resolve(dir), abs).split(path.sep).join('/');
  if (process.platform === 'win32') rel = rel.toLowerCase();
  return rel;
}

/**
 * @param {{ tool_name: string, tool_input: object }} input
 * @param {string} dir  프로젝트 루트
 * @param {{ currentBranch?: (dir: string) => string|null, config?: object }} [deps]  테스트용
 * @returns {{ decision: 'ask', reason: string } | null}
 */
function decideSharedDoc(input, dir, deps = {}) {
  if (!input || !EDIT_TOOLS.has(input.tool_name)) return null;
  const ti = input.tool_input || {};
  const filePath = ti.file_path || ti.path;
  if (!filePath) return null;

  const rel = relPath(dir, filePath);
  const lower = rel.toLowerCase();
  if (!lower.startsWith(BASELINE_DIR)) return null;
  if (lower.startsWith(REQUEST_DIR)) return null;

  const cfg = deps.config || c.loadProjectConfig(dir);
  if (cfg.hooks && cfg.hooks.sharedDocCheck === false) return null;

  const branchOf = deps.currentBranch || c.currentGitBranch;
  const branch = branchOf(dir);
  if (!branch || !FEATURE_BRANCH.test(branch)) return null;

  const req = /^(?:feature|fix)\/((?:REQ|DEF)(?:-[A-Za-z]+)?-\d+)/i.exec(branch);
  const reqId = req ? req[1].toUpperCase() : '<REQ-ID>';
  return {
    decision: 'ask',
    reason:
      `[CLVS] 기능 브랜치(${branch})에서 기준 설계 ${rel} 를 고치려고 합니다. 기준 설계는 여러 개발자가 함께 쓰는 원장이라 ` +
      'PL 이 cmn/baseline-<요약> 브랜치에서 `design-doc 기준` 으로 고치고 먼저 develop 에 머지합니다 (docs/git-workflow.md §9). ' +
      `기능 브랜치에서는 ${REQUEST_DIR}${reqId}.md 에 변경 요청을 남기세요 (design-doc 이 기능 브랜치에서는 이렇게 한다). ` +
      'PL 이 의도한 변경이면 승인하세요.',
  };
}

/** hook 입력 하나를 판단한다. 검사 중 오류는 관여하지 않음으로 둔다 (안내용 hook) */
function evaluateSharedDoc(input, deps) {
  try {
    return decideSharedDoc(input, c.projectDir(input), deps);
  } catch (e) {
    return null;
  }
}

function main() {
  const result = evaluateSharedDoc(c.readHookInput());
  if (result) c.emitPermission(result.decision, result.reason);
}

if (require.main === module) {
  try {
    main();
  } catch (e) {
    process.stderr.write(`[CLVS guard-shared-docs] ${e && e.stack ? e.stack : e}\n`);
    process.exit(0);
  }
}

module.exports = { decideSharedDoc, evaluateSharedDoc, FEATURE_BRANCH };
