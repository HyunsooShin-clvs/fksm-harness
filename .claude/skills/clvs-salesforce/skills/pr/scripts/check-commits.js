#!/usr/bin/env node
'use strict';
// CLVS — 커밋 메시지 형식 검사 (pr skill · CI 공용, 0.15.0)
//
//   node .claude/skills/clvs-salesforce/skills/pr/scripts/check-commits.js <범위> [--json]
//   예) node …/check-commits.js origin/develop..HEAD
//
// - 프로젝트 루트(현재 폴더)의 .claude/clvs.json git.commitPattern 을 쓰고, 없으면 guard-sf-org 와 같은 기본 형식이다.
//   [REQ-SAL-001] 요약 / [REQ-SAL-001][DEF-012] 요약 / [DEF-012] / [CR-003] / [IF-ERP-001] / [CMN] 요약, Merge·Revert 자동 메시지
// - 형식이 다른 커밋이 있으면 목록을 출력하고 exit 1. 메시지 본문(커밋 제목) 외의 내용은 출력하지 않는다.
// - Node.js 20+ 표준 모듈만 쓴다.

const path = require('path');
const { execFileSync } = require('child_process');
const c = require(path.join(__dirname, '..', '..', '..', 'hooks', 'scripts', 'lib', 'common.js'));

function commitsIn(range, cwd) {
  const out = execFileSync('git', ['log', '--format=%h%x1f%s', range], { cwd, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  return out
    .split('\n')
    .filter(Boolean)
    .map((line) => {
      const [sha, subject] = line.split('\x1f');
      return { sha, subject: subject || '' };
    });
}

function check(range, cwd = process.cwd()) {
  const cfg = c.loadProjectConfig(cwd);
  const pattern = c.commitPatternOf(cfg);
  const commits = commitsIn(range, cwd);
  const bad = commits.filter((x) => !pattern.test(x.subject.trim()));
  const tags = { REQ: new Set(), DEF: new Set(), CR: new Set(), IF: new Set() };
  for (const x of commits) {
    for (const m of x.subject.matchAll(/\[((REQ|DEF|CR|IF)(?:-[A-Z0-9]+)+)\]/gi)) tags[m[2].toUpperCase()].add(m[1].toUpperCase());
  }
  return {
    range,
    total: commits.length,
    bad,
    pattern: pattern.source,
    tags: Object.fromEntries(Object.entries(tags).map(([k, v]) => [k, [...v].sort()])),
  };
}

function main(argv) {
  const args = argv.slice(2);
  const json = args.includes('--json');
  const range = args.find((a) => !a.startsWith('--'));
  if (!range) {
    process.stderr.write('사용법: check-commits.js <범위 예: origin/develop..HEAD> [--json]\n');
    return 2;
  }
  let r;
  try {
    r = check(range);
  } catch (e) {
    process.stderr.write(`git log 실패: ${String((e && e.message) || e).split('\n')[0]}\n`);
    return 2;
  }
  if (json) {
    process.stdout.write(JSON.stringify(r, null, 2) + '\n');
  } else {
    process.stdout.write(`범위 ${r.range}: 커밋 ${r.total}건, 형식 위반 ${r.bad.length}건\n`);
    for (const k of ['REQ', 'DEF', 'CR', 'IF']) if (r.tags[k].length) process.stdout.write(`  ${k}: ${r.tags[k].join(', ')}\n`);
    if (r.bad.length) {
      process.stdout.write('형식 위반:\n');
      for (const x of r.bad) process.stdout.write(`  ${x.sha} ${x.subject}\n`);
      process.stdout.write(
        '형식: [REQ-SAL-001] 요약 / [REQ-SAL-001][DEF-012] 요약 / [DEF-012] 요약 / [CR-003] 요약 / [IF-ERP-001] 요약 / [CMN] 요약 (docs/git-workflow.md)\n' +
          '고치기: push 전이면 마지막 커밋은 git commit --amend -m "…", 여러 건은 개발자가 git rebase -i 로 바꾼다. 이미 push 한 브랜치면 PL과 상의한다 (강제 push 는 Claude 세션에서 차단된다).\n'
      );
    }
  }
  return r.bad.length ? 1 : 0;
}

if (require.main === module) process.exit(main(process.argv));

module.exports = { check, main };
