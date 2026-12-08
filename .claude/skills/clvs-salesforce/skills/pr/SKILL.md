---
name: pr
description: Git 브랜치의 변경을 PR(Pull Request)로 올리기 전에 점검하고 PR 설명을 만든다. 브랜치 이름·커밋 메시지 형식([REQ-…]·[DEF-…]), 대상 브랜치(develop·release·main)별 게이트(G4·G5·G6) 체크리스트, 설계서·결함·테스트 현황 연결, 배포 대상 메타데이터, 다른 개발자의 REQ 에 주는 영향(공유 구성요소·같은 파일을 바꾸는 진행 중 브랜치·기준 설계 변경 요청)을 정리해 reports/pr/ 에 PR 설명 초안을 쓰고, 사용자가 지시하면 gh 로 PR 을 만든다. 개발 완료 후 머지 요청, UAT 반영(release), 운영 반영(main) PR 준비에 사용한다.
when_to_use: '"PR 만들어줘", "PR 올리기 전에 점검해줘", "머지 요청 준비해줘", "UAT 반영 PR 만들어줘", "운영 반영 PR 준비해줘", "커밋 메시지 형식 확인해줘" 라고 할 때.'
argument-hint: "[점검 | 생성] [--base develop|release|main]"
---

# PR 준비

입력: $ARGUMENTS

브랜치 전략·보호 브랜치·커밋 규칙·공유 문서 규칙은 프로젝트 `docs/git-workflow.md` 가 기준이다 (없으면 아래 기본값). 보호 브랜치와 커밋 형식은 `.claude/clvs.json` `git` 항목에 있다.

| 대상(base) | 게이트 | 머지 승인 | 대상 Org |
| --- | --- | --- | --- |
| `develop` | G4 머지 | PL | QA·SIT Sandbox |
| `release` | G5 UAT 반영 | PL (SIT 종료 판단) | UAT Sandbox |
| `main` | G6 운영 배포 | PL·PM (UAT 검수 승인) | 운영 |

`.claude/clvs.json` `git.branchOrgs` 에 브랜치별 Org alias 가 있으면 그것을 쓴다.

## 모드

| 첫 단어 | 하는 일 |
| --- | --- |
| `점검` (기본) | 아래 1~7 을 하고 PR 설명 초안을 `reports/pr/<브랜치 이름의 / 를 _ 로>.md` 에 쓴다. 원격·Org 를 바꾸지 않는다 |
| `생성` | `점검` 후 사용자가 확인하면 `gh pr create --base <base> --head <branch> --title "<제목>" --body-file <초안>` 을 실행한다. `gh` 가 없거나 로그인돼 있지 않으면 초안 위치와 GitHub 화면에서 만드는 방법만 알려준다 |

`--base` 가 없으면 브랜치 이름으로 정한다: `feature/*`·`fix/*`·`cmn/*` → `develop`, `develop` → `release`, `release`·`hotfix/*` → `main`.

## 점검 절차

1. **브랜치**: `git rev-parse --abbrev-ref HEAD`, `git status --short`. 커밋하지 않은 변경이 있으면 먼저 알린다. 현재 브랜치가 보호 브랜치이면서 base 가 아니면(예: develop 에서 develop 으로) 중단한다. 이름 규칙(`feature/REQ-SAL-001-<요약>`, `fix/DEF-012-<요약>`, `hotfix/DEF-031-<요약>`, `cmn/<요약>`)과 다르면 알리기만 한다.
2. **원격 기준**: `git fetch origin` 후 범위는 `origin/<base>..HEAD`. fetch 가 안 되면 로컬 `<base>` 를 쓰고 알린다.
   - **최신화** (0.19.0): `git log --oneline HEAD..origin/<base>` 가 있으면 base 에 이 브랜치에 없는 커밋이 있다. 그중 `docs/design/baseline`·`docs/requirements/README.md`·이 브랜치가 바꾼 파일과 겹치는 커밋을 따로 보여주고, PR 전에 `git merge origin/<base>` 로 맞추고 다시 테스트할 것을 권한다 (rebase 는 push 한 브랜치에 강제 push 가 필요해 쓰지 않는다). 겹치는 파일이 없으면 알리기만 한다.
3. **커밋 형식**: `node .claude/skills/clvs-salesforce/skills/pr/scripts/check-commits.js origin/<base>..HEAD`. 위반이 있으면 목록을 보여주고, push 전인 마지막 커밋만 `git commit --amend -m` 으로 고칠지 묻는다. 여러 건은 개발자가 `git rebase -i` 로 고치게 안내한다 (Claude 세션에서는 대화형 rebase 와 강제 push 를 하지 않는다).
4. **연결 정보** (check-commits 의 태그 목록 기준)
   - REQ: `docs/requirements/README.md` 의 상태·설계서 링크·담당. 설계서가 없거나 REQ 가 `확정` 전이면 "확인 필요" 로 적는다.
   - DEF: `docs/test/defects.md` 의 심각도·상태·발견 회차. base 가 `release`·`main` 이면 `조치완료` 가 아닌 결함을 표시한다.
   - CR·IF: CR 표 상태, `docs/design/interfaces/<IF-ID>.md` 링크.
   - 태그가 없는 커밋(`[CMN]` 제외)은 "요구사항 미매핑" 으로 둔다.
5. **변경 메타데이터**: `git diff --name-status origin/<base>..HEAD -- force-app manifest` 를 유형·API Name·신규/수정/삭제로 바꾼다. 권한·공유(`permissionsets`·`profiles`·`sharingRules`·`objects/*/*.object-meta.xml` 의 sharingModel), 삭제(`D`, `destructiveChanges*.xml`), Flow 활성 버전, Named Credential·Remote Site 변경은 따로 표시한다.
6. **다른 REQ 영향** (0.19.0, base 가 `develop` 일 때. `release`·`main` 은 이미 develop 에서 본 것이므로 a 만 본다)
   - a. **공유 문서 변경**: `git diff --name-status origin/<base>..HEAD -- docs/design/baseline docs/requirements/README.md`.
     - 기능 브랜치(`feature/*`·`fix/*`)에서 `docs/design/baseline/` 의 `requests/` 밖 파일이 바뀌었으면 "기준 설계 직접 수정" 으로 표시한다 — `docs/git-workflow.md` §9 위반일 수 있으니 PL 확인 항목으로 둔다 (1인 프로젝트로 `.claude/clvs.json` `hooks.sharedDocCheck: false` 면 표시하지 않는다).
     - `requests/` 파일은 "기준 설계 변경 요청" 으로 행 수와 함께 적고, `git show origin/<base>:docs/design/baseline/README.md` 의 §5 "변경 요청 처리" 에 그 파일·행의 `반영`·`병합` 기록이 있는지 본다. 없는 행은 "PL 반영 전" — 이 브랜치의 메타데이터가 아직 기준 설계에 없는 구성요소를 만들고 있다는 뜻이므로 G4 체크리스트에 미확인으로 둔다.
     - `docs/requirements/README.md` 의 바뀐 행(`git diff -U0`) 중 이 PR 의 REQ 가 아닌 행, CR 표·새 REQ 행 추가는 "다른 REQ 행 수정" 으로 표시한다 (§9: 기능 브랜치에서는 자기 REQ 행만 고친다).
   - b. **공유 구성요소**: 5 의 API Name 마다 `docs/design/baseline/traceability.md` 에서 이 PR 의 REQ 가 아닌 REQ 를 찾는다 (§2 공유 구성요소 표 → §1). 그 REQ 의 상태·담당(`docs/requirements/README.md`)과 구분(신규·수정·참조)을 적는다. 기준 설계가 없으면 `force-app/` 에서 그 API Name 을 참조하는 다른 파일을 Grep 하고, 그 파일을 마지막으로 바꾼 커밋의 REQ 태그(`git log -1 --format=%s -- <파일>`)로 대신한다.
   - c. **진행 중인 다른 브랜치**: `git branch -r --no-merged origin/develop` 의 `origin/feature/*`·`origin/fix/*`(현재 브랜치 제외) 마다 `git diff --name-only origin/develop...<브랜치>` 와 이 PR 의 변경 파일이 겹치는지 본다. 겹치면 브랜치·파일·작성자(`git log -1 --format=%an <브랜치>`)를 적는다 — 먼저 머지되는 쪽이 생기면 다른 쪽은 merge 충돌이나 동작 변경을 겪는다. 브랜치가 20개를 넘으면 최근 30일 커밋이 있는 것만 본다.
   - 결과를 PR 초안의 "다른 REQ 영향" 절에 쓰고, "알릴 사람"(영향받는 REQ 담당, 겹치는 브랜치 작성자)을 정리한다. 리뷰어 지정·연락은 사람이 한다. 영향이 없으면 "없음 (확인: 추적표·진행 중 브랜치 n개)" 로 근거와 함께 적는다.
7. **게이트 체크리스트**: base 에 맞는 항목을 채운다. Claude 가 확인한 것은 근거(명령·파일)와 함께 `확인`, 사람이 봐야 하는 것은 `미확인` 으로 둔다. 실행하지 않은 점검을 `확인` 으로 적지 않는다.
   - 공통: 커밋 형식, 설계서 일치(설계서 §9 배포 대상과 5. 비교), 커버리지 85%·Assert(최근 `apex-test`·`deploy-check` 결과가 대화나 `reports/` 에 있을 때), sf-code-reviewer 필수 0건(없으면 실행을 제안한다), Code Analyzer High 이상 0건
   - `develop` (0.19.0): base 최신화, 기준 설계 직접 수정 없음 또는 PL 확인, 변경 요청이 기준 설계에 반영됨, 다른 REQ 영향이 있으면 해당 담당 확인(리뷰어 또는 코멘트)
   - `release`: `/clvs-salesforce:test-scenario 현황 SIT` 의 종료 기준 판단, 미종료 치명·높음 결함, 배포 후 수동 작업
   - `main`: UAT 종료·고객 검수 승인 근거, `release-note` 이력서, validate Job ID(Quick Deploy 10일), Cutover 계획(첫 오픈이면 `release-note 오픈`), security-audit
8. `templates/pr-template.md` 양식으로 초안을 쓴다. 프로젝트에 `.github/pull_request_template.md` 가 있으면 그 절 순서를 따른다 (0.18.0 이하 양식이라 "다른 REQ 영향" 절이 없으면 "변경 메타데이터" 다음에 넣는다). 제목은 `[REQ-SAL-001] 요약` 형식(여러 REQ 면 대표 1개 + "외 n건", base 가 release·main 이면 `[CMN] UAT 반영 2026-11-20` 처럼).

## 원칙

- PR 설명은 고객사 저장소에 남는다. 개인정보·운영 데이터·인증정보·내부 메모를 넣지 않는다. "알릴 사람" 은 프로젝트 담당자 표·Git 작성자 이름만 쓴다.
- 머지·브랜치 보호 설정 변경·리뷰 승인·리뷰어 지정은 하지 않는다 (사람이 GitHub 에서 한다). `gh pr merge` 를 실행하지 않는다.
- push 는 사용자가 지시할 때만 한다. 보호 브랜치 push 와 강제 push 는 guard-sf-org 가 확인 창·차단으로 돌린다.
- 다른 브랜치는 읽기만 한다 (`git diff`·`git log`·`git show`). checkout·merge 하지 않는다.

## 마지막 요약

- 범위·커밋 수·형식 위반 건수, REQ·DEF·CR·IF 목록, 미매핑 커밋
- base 에 없는 커밋 수와 겹치는 파일, 기준 설계 직접 수정·변경 요청(반영 전 행 수)·다른 REQ 행 수정
- 다른 REQ 영향: 공유 구성요소와 그 REQ·담당, 겹치는 진행 중 브랜치, 알릴 사람
- 체크리스트 `미확인` 항목과 담당(롤: `docs/roles.md`)
- 초안 위치, 생성했다면 PR URL
