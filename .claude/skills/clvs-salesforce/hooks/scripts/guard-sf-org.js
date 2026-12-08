#!/usr/bin/env node
'use strict';
// PreToolUse(Bash|PowerShell) — Salesforce Org 보호 가드
//
//  1) 운영(Production) Org에 변경을 일으키는 sf 명령 → 차단(deny)
//     - 배포·데이터 변경·권한 할당·패키지 설치·사용자/Sandbox 생성·Sandbox refresh·Agentforce 에이전트 활성화,
//       REST(GET 외)·GraphQL mutation 직접 호출(sf api request) 등
//     - 배포 담당자만 settings.local.json 의 env CLVS_PROD_WRITE=ask 로 "사람 확인" 모드 사용 가능
//  2) Org 변경 명령에 --target-org(-o) 누락 → 차단 (기본 Org에 실수로 배포하는 사고 방지)
//     대상 Org 가 변수($ORG, %ORG%)면 판별할 수 없으므로 사람 확인(ask)
//     환경변수(SF_TARGET_ORG)로 대상을 정한 명령도 --target-org 를 명시해야 한다 (0.12.0)
//  3) 분류할 수 없는 Org(clvs.json 미등록 + sf org list로도 판별 불가) → 차단
//  4) clvs.json 에 비운영으로 등록된 alias 가 이 PC에서는 운영 Org 를 가리킴 → 차단 (0.10.0)
//     (sf org list 의 isSandbox·instanceUrl, clvs.json orgs.productionDomains / productionOrgIds 로 확인)
//  5) 익명 Apex(sf apex run) → 운영은 차단, 비운영은 사람 확인(ask)
//  6) 비운영 Org 에 삭제 포함 배포(--pre/--post-destructive-changes, --purge-on-delete) → 사람 확인 (0.10.0)
//  7) 인증정보 출력 명령 → 차단
//     - sf org auth show-access-token / show-sfdx-auth-url / show-user-password (Salesforce CLI의 "sensitive auth info" 명령)
//     - sf org display --verbose (SFDX auth URL = refresh token 포함), sf org login sfdx-url, sf org generate password
//     - sf org open --url-only / -r (frontdoor URL에 세션 토큰 포함, 0.10.0)
//     - 홈 폴더의 ~/.sf · ~/.sfdx 를 읽거나 복사하는 명령 (0.10.0, settings 의 Read deny 는 Bash 를 막지 못한다)
//     - user-training 캡쳐용 로그인 세션 reports/training-auth/ 를 읽거나 옮기는 명령 (0.12.0, 세션 쿠키)
//  8) 하네스 설정(.claude/clvs.json, .claude/settings*.json, .claude/skills/clvs-salesforce/)을 Bash 로 고치는 명령 → 사람 확인 (0.10.0)
//     요구사항 원문(docs/requirements/raw/)·삭제 목록(destructiveChanges*.xml)을 셸로 바꾸는 명령 → 사람 확인 (0.13.0, hooks.protectedFiles)
//  9) 개인정보가 있는 Org 의 레코드 값 조회 → 사람 확인, 운영 Org 레코드 내보내기 → 차단 (0.11.0)
//     - 대상: 운영 Org(clvs.json · productionDomains/OrgIds · sf org list 상 운영 — 비운영으로 등록된 alias 포함, 0.12.0),
//       orgs.personalData(Full Sandbox 등)
//     - 대상 Org: -o → 같은 명령의 SF_TARGET_ORG 대입·export·$env:·set (0.12.0) → hook 프로세스 환경변수 → .sf/config.json
//     - 명령: sf data query / search / get record / export tree·bulk, data query --output-file, sf api request rest(GET 레코드·query)·graphql(query)
//     - 통과: 집계만(COUNT·COUNT_DISTINCT·SUM·AVG), --use-tooling-api, 설정·메타데이터 객체(PermissionSet, FlowDefinitionView 등),
//       clvs.json security.nonPersonalObjects. hooks.personalDataCheck=false 로 끈다
// 10) 데이터 이관 폴더(migration-data/, 원천 추출·적재·결과 CSV)의 파일 내용을 읽을 수 있는 명령 → 사람 확인 (0.14.0)
//     - 같은 명령 안에서 cd 로 그 폴더에 들어간 뒤의 명령도 본다
//     - 통과: 목록·존재 확인(ls, Test-Path 등), wc, 폴더 이동·생성, 복사·이동·삭제, sf 명령(적재 — Org 규칙과 settings 가 본다),
//       플러그인 내장 이관 도구 node …/clvs-salesforce/skills/data-migration/scripts/migration.js (값을 출력하지 않는다)
//     - hooks.personalDataCheck=false 로 함께 꺼진다
// 11) Git 규칙 (0.15.0, 템플릿 docs/git-workflow.md · clvs.json git · hooks.gitCheck=false 로 끈다)
//     - git commit -m 메시지 첫 줄이 [REQ-…]·[DEF-…]·[CR-…]·[IF-…]·[CMN] 형식이 아님 → 차단 (Claude 가 고쳐 다시 실행)
//     - 강제 push(--force·-f·--force-with-lease·--mirror·+refspec) → 차단
//     - 보호 브랜치(git.protectedBranches, 기본 main·master·release·develop) push·삭제, 보호 브랜치에서 직접 커밋 → 사람 확인
//
// 0.10.0: 셸 래핑을 펼쳐서 본다 — 단일 &, ( ) · { } 묶음, $( ) · ` ` 치환, bash -c · pwsh -Command · cmd /c · eval,
//         npx @salesforce/cli, 줄 이음, 실행하는 스크립트 파일(.sh/.ps1/.cmd/.bat)의 내용.
//         펼치지 못한 명령(읽을 수 없는 스크립트, -EncodedCommand)에 운영 alias 가 보이면 사람 확인.
// 0.12.0: Windows 의 PowerShell 도구(tool_name "PowerShell")도 같은 규칙으로 본다 (hooks.json matcher "Bash|PowerShell").
//         검사 중 오류가 나면 통과시키지 않고 사람 확인으로 돌린다. hook 자체가 실행되지 못하거나 시간을 넘기면
//         hooks.json 의 onFailure: "block" 으로 명령이 막힌다.
// 0.20.0: 운영 차단 메시지 — 운영 반영은 배포 담당자가 직접 실행한다 (CI 는 validate 까지만).
//
// 통과(관여하지 않음): 개인정보가 없는 조회, sf project deploy validate, sf project deploy start --dry-run (검증 전용, Org에 저장하지 않음)

const c = require('./lib/common');

const SF_WORD = /(^|[^\w.-])sf(dx)?(\.cmd|\.exe|\.ps1)?(?=\s|$)|@salesforce\/cli/i;
const SHELL_TOOLS = new Set(['Bash', 'PowerShell']);

function deny(reason) {
  return { decision: 'deny', reason };
}
function ask(reason) {
  return { decision: 'ask', reason };
}

const where = (leaf) => (leaf.from ? ` (스크립트 ${leaf.from})` : '');

/** 운영 alias 가 단어로 들어 있는가 */
function mentionsAlias(text, aliases) {
  const lower = String(text).toLowerCase();
  return aliases.find((a) => new RegExp(`(^|[^\\w.-])${a.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?=[^\\w.-]|$)`).test(lower));
}

/**
 * 0.11.0 — 개인정보가 있는 Org 의 레코드 값 조회.
 * 대상: clvs.json 운영 Org, sf org list 상 운영인 Org(비운영으로 잘못 등록된 alias 포함, 0.12.0), orgs.personalData(Full Sandbox 등).
 * @param {{ kind: string, object: string }} read
 * @param {{ value: string, scope: string } | null} targetInfo  대상 Org 와 그 출처 (flag · command-env)
 * @returns {{ decision: 'deny'|'ask', reason: string } | null}
 */
function decideRead(read, targetInfo, leaf, cfg, provider, opts, env) {
  let alias = targetInfo && targetInfo.value;
  let scope = targetInfo && targetInfo.scope;
  if (!alias) {
    const def = c.defaultTargetOrg(opts.projectDir || opts.cwd || process.cwd(), env);
    if (!def) return null; // 대상이 없으면 sf 가 실행하지 못한다
    alias = def.value;
    scope = def.scope;
  }
  const key = String(alias).toLowerCase();
  const what = read.kind === 'export' ? '레코드를 파일로 내보냅니다' : '레코드 값을 조회합니다';
  const via = scope === 'env' || scope === 'command-env' ? ` (대상 Org 를 환경변수 SF_TARGET_ORG 로 지정)` : '';
  const hint =
    '개인정보가 대화 기록·로그에 남습니다. 건수만 필요하면 SELECT COUNT() 로, 구조는 sf sobject describe 나 --use-tooling-api 로 확인하세요. ' +
    '꼭 필요하면 개인정보 필드(이름·연락처·이메일·주소·식별번호 등)를 빼고 LIMIT 를 둔 쿼리인지 확인한 뒤 승인하세요.';

  if (/[$%]/.test(alias)) {
    return ask(`[CLVS] '${leaf.text}'${where(leaf)} 가 ${read.object} ${what}. 대상 Org 가 변수(${alias})라 개인정보 Org 인지 판별할 수 없습니다. ${hint}`);
  }

  let type = null;
  if ((cfg.production || []).includes(key)) type = 'production';
  else {
    // 0.12.0 — 비운영으로 등록된 alias 도 쓰기와 같은 기준(classifyOrg)으로 실제 Org 를 확인한다
    if (cfg.verifyOrgs !== false) {
      const org = c.classifyOrg(alias, cfg, provider);
      if (org.type === 'production' || org.type === 'mismatch') type = 'production';
    }
    if (!type && (cfg.personalData || []).includes(key)) type = 'personal';
  }
  if (!type) return null;

  const label = type === 'production' ? '운영 Org' : '개인정보 Org(clvs.json orgs.personalData)';
  if (read.kind === 'export' && type === 'production') {
    return deny(
      `[CLVS] ${label} '${alias}'${via} 의 ${read.object} 레코드를 파일로 내보내는 명령은 Claude 세션에서 차단됩니다${where(leaf)}. ` +
        '운영 데이터 반출은 고객사 승인과 반출 절차(.claude/rules/security.md)를 따라 담당자가 직접 실행하세요. 건수 확인은 SELECT COUNT() 로 가능합니다.'
    );
  }
  return ask(`[CLVS] ${label} '${alias}'${via} 에서 ${read.object} ${what}${where(leaf)}. ${hint}`);
}

/**
 * 0.15.0 — Git 규칙. 커밋 메시지 형식 위반·강제 push 는 차단(Claude 가 고쳐서 다시 실행), 보호 브랜치 push·삭제·직접 커밋은 사람 확인.
 * @returns {{ decision: 'deny'|'ask', reason: string } | null}
 */
function decideGit(command, leaves, cfg, opts) {
  const protectedSet = new Set(cfg.git && cfg.git.protectedBranches ? cfg.git.protectedBranches : c.DEFAULT_PROTECTED_BRANCHES);
  const branchOf = opts.currentBranch || c.currentGitBranch;
  const asks = [];

  // 커밋 메시지 형식
  const pattern = c.commitPatternOf(cfg);
  for (const msg of c.gitCommitMessages(command)) {
    const subject = c.commitSubject(msg);
    if (!pattern.test(subject)) {
      return deny(
        `[CLVS] 커밋 메시지 첫 줄 '${subject.slice(0, 80)}' 이 프로젝트 규칙과 다릅니다. ` +
          '형식: `[REQ-SAL-001] 요약`, 결함 조치 `[REQ-SAL-001][DEF-012] 요약` 또는 `[DEF-012] 요약`, CR `[CR-003] 요약`, 인터페이스 `[IF-ERP-001] 요약`, REQ 없는 공통 작업 `[CMN] 요약`. ' +
          'release-note·test-scenario 가 이 태그로 변경을 요구사항·결함에 연결합니다. 메시지를 고쳐 다시 실행하세요 (docs/git-workflow.md).'
      );
    }
  }

  for (const leaf of leaves) {
    const g = c.parseGitCommand(leaf.tokens);
    if (!g) continue;
    const cwd = g.cwd || opts.cwd;
    if (g.sub === 'push') {
      const p = c.analyzeGitPush(g.args);
      if (p.force) {
        return deny(
          `[CLVS] '${leaf.text}'${where(leaf)} 는 강제 push(--force · -f · --force-with-lease · --mirror · +refspec)입니다. ` +
            'Claude 세션에서는 원격 이력을 덮어쓰지 않습니다. 충돌이면 pull(rebase) 후 다시 push 하고, 꼭 필요하면 PL이 직접 실행하세요.'
        );
      }
      let targets = p.branches;
      if (p.noRefspec || targets.includes('head')) {
        const cur = branchOf(cwd);
        targets = targets.filter((b) => b !== 'head').concat(cur ? [cur] : []);
      }
      const hit = targets.filter((b) => protectedSet.has(b));
      if (p.all) asks.push(`[CLVS] '${leaf.text}'${where(leaf)} 는 모든 브랜치를 push 합니다 (보호 브랜치 ${[...protectedSet].join('·')} 포함 가능). 보호 브랜치 변경은 PR 로 합니다 (docs/git-workflow.md).`);
      else if (hit.length && p.del) asks.push(`[CLVS] '${leaf.text}'${where(leaf)} 가 보호 브랜치 ${hit.join('·')} 를 원격에서 삭제합니다. PL 확인 없이 승인하지 마세요.`);
      else if (hit.length)
        asks.push(
          `[CLVS] '${leaf.text}'${where(leaf)} 가 보호 브랜치 ${hit.join('·')} 에 직접 push 합니다. ` +
            '보호 브랜치(develop=QA·SIT, release=UAT, main=운영)는 PR 머지(G4·G5·G6)로만 바꾸는 것이 원칙입니다 (docs/git-workflow.md). 핫픽스 back-merge 처럼 PL이 정한 경우에만 승인하세요.'
        );
    } else if (g.sub === 'commit') {
      const cur = branchOf(cwd);
      if (cur && protectedSet.has(cur)) {
        asks.push(
          `[CLVS] 현재 브랜치 '${cur}' 는 보호 브랜치입니다. 개발 커밋은 feature/REQ-xxx · fix/DEF-xxx 브랜치에서 하고 PR 로 머지합니다 (docs/git-workflow.md). ` +
            '1인 프로젝트처럼 git-workflow.md 에서 직접 커밋을 허용했을 때만 승인하세요.'
        );
      }
    }
  }
  return asks.length ? ask([...new Set(asks)].join('\n')) : null;
}

/**
 * @param {string} command
 * @param {object} cfg  lib/common loadProjectConfig() 결과
 * @param {object} [env]  hook 프로세스 환경변수 (CLVS_PROD_WRITE, SF_TARGET_ORG)
 * @param {() => object[]|null} [orgListProvider]  테스트용. 기본은 sf org list
 * @param {{ cwd?: string, projectDir?: string }} [opts]  cwd: 스크립트 파일 위치 기준 폴더, projectDir: 기본 target-org 를 읽을 프로젝트 루트
 * @returns {{ decision: 'deny'|'ask', reason: string } | null}
 */
function decide(command, cfg, env = process.env, orgListProvider, opts = {}) {
  const prodWriteMode = (env.CLVS_PROD_WRITE || 'deny').toLowerCase() === 'ask' ? 'ask' : 'deny';

  // sf org list 는 명령 하나에 한 번만 실행한다
  let cached;
  const baseProvider = orgListProvider || c.listLocalOrgs;
  const provider = () => {
    if (cached === undefined) cached = baseProvider();
    return cached;
  };

  const leaves = c.expandCommands(command, { cwd: opts.cwd });
  const asks = [];
  const targets = new Set();

  // 0.14.0 — 데이터 이관 원천·적재·결과 파일 (고객 실데이터)
  if (cfg.personalDataCheck !== false && c.MIGRATION_DATA_RE.test(command)) {
    for (const leaf of c.migrationDataReaders(leaves)) {
      asks.push(
        `[CLVS] '${leaf.text}'${where(leaf)} 가 데이터 이관 폴더(migration-data/, 고객 실데이터)의 파일 내용을 읽을 수 있습니다. ` +
          '레코드 값이 화면·대화에 나오지 않는 명령(건수만 출력하는 변환 스크립트 등)일 때만 승인하세요. ' +
          '컬럼 구조·건수·코드값·오류 유형은 data-migration 의 migration.js(profile·count·values·errors)로 확인 없이 볼 수 있습니다.'
      );
    }
  }

  // 0.15.0 — Git 규칙 (docs/git-workflow.md)
  if (cfg.gitCheck !== false && /\bgit\b/i.test(command)) {
    const g = decideGit(command, leaves, cfg, opts);
    if (g && g.decision === 'deny') return g;
    if (g) asks.push(g.reason);
  }

  for (const leaf of leaves) {
    // 인증 파일 읽기 · 하네스 설정 쓰기 (sf 명령이 아니어도 본다)
    if (c.readsAuthFiles(leaf.text)) {
      return deny(
        `[CLVS] '${leaf.text}'${where(leaf)} 는 홈 폴더의 .sf / .sfdx (Access Token·refresh token 저장소)에 접근합니다. ` +
          'Claude 세션에서는 실행할 수 없습니다. 필요한 정보는 sf org list / sf org display(--verbose 없이)로 확인하세요.'
      );
    }
    if (c.readsTrainingSession(leaf.text, leaf.tokens)) {
      return deny(
        `[CLVS] '${leaf.text}'${where(leaf)} 는 교육자료 캡쳐용 로그인 세션(reports/training-auth/, Salesforce 세션 쿠키)에 접근합니다. ` +
          'Claude 세션에서는 읽거나 옮길 수 없습니다. 세션이 만료됐으면 개발자가 터미널에서 capture_shots.py --login <역할> 을 다시 실행하세요.'
      );
    }
    if (c.writesHarnessConfig(leaf.text)) {
      asks.push(
        `[CLVS] '${leaf.text}'${where(leaf)} 가 하네스 설정(.claude/clvs.json · settings*.json · 플러그인 내장본)을 바꿀 수 있습니다. ` +
          'Org 운영/비운영 분류와 차단 정책이 바뀌는 변경입니다. PL이 확인한 변경일 때만 승인하세요.'
      );
      continue;
    }

    // 0.13.0 — 요구사항 원문(raw/)·삭제 목록(destructiveChanges*.xml)을 셸로 바꾸는 명령. sf 명령(--post-destructive-changes 등)은 아래에서 따로 본다
    if (!(cfg.hooks && cfg.hooks.protectedFiles === false) && !leaf.unresolved && !c.parseSfCommand(leaf.tokens) && c.writesProtectedFile(leaf.text)) {
      asks.push(
        `[CLVS] '${leaf.text}'${where(leaf)} 가 요구사항 원문(docs/requirements/raw/) 또는 삭제 배포 목록(destructiveChanges*.xml)을 바꿀 수 있습니다. ` +
          '새 원문을 넣는 것이면 승인하고, 기존 원문을 고치는 것이면 거부하세요 (정정은 맨 아래 "정정" 절에 덧붙인다). 삭제 목록은 PL·배포 담당자가 확인합니다.'
      );
    }

    if (leaf.unresolved) {
      if (SF_WORD.test(leaf.text) || leaf.unresolved.startsWith('스크립트')) {
        const prod = mentionsAlias(leaf.text, cfg.production || []);
        if (prod || leaf.unresolved !== '중첩이 너무 깊음') {
          asks.push(`[CLVS] '${leaf.text}' 의 내용을 확인할 수 없습니다(${leaf.unresolved}). Salesforce Org 를 바꾸는 명령이 들어 있지 않은지 확인한 뒤 승인하세요.`);
        }
      }
      continue;
    }

    const parsed = c.parseSfCommand(leaf.tokens);
    if (!parsed) continue;
    const target = c.targetOrgOf(parsed);
    const envTarget = c.envTargetOrg(leaf.env); // 0.12.0 — 같은 명령 안의 SF_TARGET_ORG=… / export / $env: / set
    if (target) targets.add(String(target).toLowerCase());
    if (envTarget) targets.add(String(envTarget).toLowerCase());
    const { kind } = c.classifyCommand(parsed, { cwd: opts.cwd });
    if (kind === 'other') {
      const read = cfg.personalDataCheck === false ? null : c.classifyRead(parsed, { cwd: opts.cwd, nonPersonalObjects: cfg.nonPersonalObjects || [] });
      if (read) {
        const info = target ? { value: target, scope: 'flag' } : envTarget ? { value: envTarget, scope: 'command-env' } : null;
        const r = decideRead(read, info, leaf, cfg, provider, opts, env);
        if (r && r.decision === 'deny') return r;
        if (r) asks.push(r.reason);
      }
      continue;
    }

    if (kind === 'secret') {
      return deny(
        `[CLVS] '${leaf.text}'${where(leaf)} 는 Access Token / SFDX Auth URL / 비밀번호 / 세션 URL 같은 인증정보를 출력하거나 다룹니다. ` +
          'Claude 세션에서는 실행할 수 없습니다(대화 기록·로그에 남습니다). 필요한 경우 개발자가 터미널에서 직접 실행하세요.'
      );
    }

    if (!target) {
      return deny(
        `[CLVS] Org를 변경하는 명령에는 --target-org(-o)를 반드시 명시해야 합니다: '${leaf.text}'${where(leaf)}. ` +
          '기본 Org에 실수로 반영되는 것을 막기 위한 회사 정책입니다. 대상 Org alias를 붙여 다시 실행하세요.' +
          (envTarget ? ` 환경변수(SF_TARGET_ORG=${envTarget})로 정한 대상도 --target-org 로 직접 적어야 합니다.` : '')
      );
    }

    if (/[$%]/.test(target)) {
      asks.push(`[CLVS] '${leaf.text}'${where(leaf)} 의 대상 Org 가 변수(${target})라 운영/비운영을 판별할 수 없습니다. 실제 값이 비운영 Org 인지 확인한 뒤 승인하세요.`);
      continue;
    }

    const org = c.classifyOrg(target, cfg, provider);

    if (org.type === 'unknown') {
      return deny(
        `[CLVS] 대상 Org '${target}' 가 운영인지 비운영인지 판별할 수 없습니다(${org.source}). ` +
          '.claude/clvs.json 의 orgs.production 또는 orgs.nonProduction 에 alias를 등록한 뒤 다시 실행하세요.'
      );
    }

    if (org.type === 'mismatch') {
      return deny(
        `[CLVS] '${target}' 는 .claude/clvs.json 에 비운영으로 등록되어 있지만 ${org.source} 입니다. ` +
          '운영 Org 에 잘못 붙은 alias 일 수 있어 차단합니다. `sf org list` 로 alias 를 확인하고, 실제 Sandbox 에 다시 로그인하거나 ' +
          'PL에게 clvs.json 확인을 요청하세요 (Org 가 운영이 아닌데 판별이 틀렸다면 hook 오탐으로 하네스 오너에게 알리세요).'
      );
    }

    if (org.type === 'production') {
      const what = kind === 'anon-apex' ? '익명 Apex 실행' : '배포·데이터·설정 변경';
      if (prodWriteMode === 'ask' && kind !== 'anon-apex') {
        asks.push(`[CLVS] 운영 Org '${target}' 에 ${what}을 시도합니다${where(leaf)}. 배포 승인(변경 이력서 · validate 결과)을 확인한 뒤에만 승인하세요.`);
        continue;
      }
      return deny(
        `[CLVS] 운영 Org '${target}' 에 대한 ${what}은 Claude 세션에서 차단됩니다(판별 근거: ${org.source})${where(leaf)}. ` +
          '운영 반영은 배포 담당자가 직접 실행합니다 (docs/release/README.md). ' +
          '사전 검증은 sf project deploy validate (또는 deploy start --dry-run) 로 가능합니다.'
      );
    }

    // 비운영 Org
    if (kind === 'anon-apex') {
      asks.push(`[CLVS] 비운영 Org '${target}' 에서 익명 Apex를 실행합니다${where(leaf)}. 데이터가 변경될 수 있으니 스크립트 내용을 확인 후 승인하세요.`);
      continue;
    }
    if (c.hasDestructiveChanges(parsed)) {
      asks.push(`[CLVS] 비운영 Org '${target}' 에 삭제(destructiveChanges)를 포함해 배포합니다${where(leaf)}. 삭제 대상 목록과 데이터 손실 여부를 확인한 뒤 승인하세요.`);
      continue;
    }
  }

  // 펼치지 못한 형태(node -e, 알 수 없는 래퍼)로 sf 와 운영 alias 가 함께 보이면 사람 확인
  if (SF_WORD.test(command)) {
    const prod = mentionsAlias(command, cfg.production || []);
    if (prod && !targets.has(prod)) {
      asks.push(`[CLVS] 명령에 sf 와 운영 Org alias '${prod}' 가 함께 있지만 hook 이 명령 구조를 해석하지 못했습니다. 운영 Org 를 바꾸는 명령이 아닌지 확인한 뒤 승인하세요.`);
    }
  }

  if (asks.length) return ask([...new Set(asks)].join('\n'));
  return null; // 관여하지 않음 → 일반 권한 규칙(settings.json)으로 진행
}

// sf 명령, 스크립트 실행, 인증 폴더, 하네스 설정 파일, 캡쳐 세션, 보호 파일, 이관 데이터, git 이 보일 때만 본다 (빠른 경로)
const QUICK = /\bsf(dx)?\b|@salesforce\/cli|\.(sh|bash|zsh|ps1|cmd|bat)\b|\.claude[\\/]|\bsource\s|(^|\s)\.\s|training-auth|requirements[\\/]+raw|destructiveChanges|migration-data|\bgit\b/i;

/**
 * hook 입력 하나를 판단한다. 검사 중 오류가 나면 통과시키지 않고 사람 확인으로 돌린다 (0.12.0).
 * @param {{ tool_name?: string, tool_input?: { command?: string }, cwd?: string }} input
 * @param {object} [env]
 * @param {Function} [decideFn]  테스트용
 * @returns {{ decision: 'deny'|'ask', reason: string } | null}
 */
function evaluate(input, env = process.env, decideFn = decide) {
  if (!input || !SHELL_TOOLS.has(input.tool_name)) return null;
  const command = (input.tool_input && input.tool_input.command) || '';
  if (!QUICK.test(command)) return null;
  try {
    const dir = c.projectDir(input);
    const cfg = c.loadProjectConfig(dir);
    return decideFn(command, cfg, env, undefined, { cwd: input.cwd || dir, projectDir: dir });
  } catch (e) {
    const msg = String((e && e.message) || e).split('\n')[0].slice(0, 200);
    return ask(
      `[CLVS] guard-sf-org 가 이 명령을 검사하다 오류가 났습니다 (${msg}). Org 보호 판단을 할 수 없어 사람 확인으로 돌립니다. ` +
        '운영 Org 를 바꾸거나 개인정보를 조회하는 명령이 아닌지 확인한 뒤 승인하고, 이 메시지를 PL에게 알려 주세요 (.claude/clvs.json 형식 오류일 수 있습니다).'
    );
  }
}

function main() {
  const result = evaluate(c.readHookInput());
  if (result) c.emitPermission(result.decision, result.reason);
}

if (require.main === module) {
  // 0.21.2: 출력 단계의 오류는 exit 2 로 명령을 막는다 (onFailure: "block" 과 이중 안전장치)
  c.runGuard('guard-sf-org', main);
}

module.exports = { decide, evaluate };
