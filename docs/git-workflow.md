# Git 브랜치 · 커밋 · PR

> CLVS 표준 (템플릿 0.20.0). 프로젝트에 맞게 바꾸면 이 파일과 `.claude/clvs.json` `git` 항목을 함께 고치고 커밋한다. 저장소는 GitHub 기준이다.

## 1. 브랜치와 Org

환경(Org)마다 브랜치를 하나씩 둔다. 브랜치가 Org 의 "들어가야 할 상태"를 나타낸다.

| 브랜치                       | 반영 Org                   | 들어오는 방법                                                       | 승인 (게이트)                        | 보호 |
| ---------------------------- | -------------------------- | ------------------------------------------------------------------- | ------------------------------------ | ---- |
| `feature/REQ-SAL-001-<요약>` | 개발자 Sandbox (Developer) | 개발자 커밋                                                         | —                                    | —    |
| `fix/DEF-012-<요약>`         | 개발자 Sandbox             | 결함 조치 커밋                                                      | —                                    | —    |
| `cmn/<요약>`                 | 개발자 Sandbox             | 공통 작업(하네스 sync, Core, 설정, 기준 설계 `cmn/baseline-<요약>`) | —                                    | —    |
| `develop`                    | QA·SIT Sandbox (`acme-qa`) | feature·fix·cmn PR 머지                                             | G4 머지 — PL                         | ●    |
| `release`                    | UAT Sandbox (`acme-uat`)   | `develop` → `release` PR                                            | G5 UAT 반영 — PL (SIT 종료)          | ●    |
| `main`                       | 운영 (`acme-prod`)         | `release` → `main` PR                                               | G6 운영 배포 — PL·PM (UAT 검수 승인) | ●    |
| `hotfix/DEF-031-<요약>`      | (운영 결함)                | `main` 에서 분기 → `main` PR → `release`·`develop` 으로 back-merge  | G6                                   | —    |

- 보호 브랜치(●)는 PR 머지로만 바꾼다. 직접 push·직접 커밋·강제 push 는 하지 않는다. Claude 세션에서는 guard-sf-org 가 보호 브랜치 push·커밋을 확인 창으로, 강제 push 를 차단으로 돌린다 (`.claude/clvs.json` `git.protectedBranches`).
- 1인 프로젝트·파일럿처럼 PR 을 쓰지 않으면 이 표의 "들어오는 방법"을 "PL 확인 후 직접 머지" 로 바꿔 적고, guard 확인 창에서 승인한다. 승인 기록은 커밋 메시지에 남긴다 (`docs/roles.md` G4 비고).
- 브랜치와 Org 대응은 `.claude/clvs.json` `git.branchOrgs` 에도 적는다 (`pr` skill·CI 가 읽는다).

## 2. 작업 흐름

1. `develop` 최신화 → `git checkout -b feature/REQ-SAL-001-quote-approval origin/develop`
2. 개발·테스트 (개발자 Sandbox) → 커밋 (§3). 세션을 시작할 때마다 `git fetch origin` 후 `git merge origin/develop` 으로 다른 개발자·PL 의 변경(특히 기준 설계)을 받는다 (§9)
3. `/clvs-salesforce:deploy-check --target-org <개발 Sandbox>` → `/clvs-salesforce:pr` (PR 설명 초안, 커밋 형식·체크리스트·다른 REQ 영향 점검)
4. push → GitHub 에서 PR 생성 (`develop` 대상). CI(`.github/workflows/clvs-pr.yml`)가 커밋 형식·Code Analyzer·(설정 시) QA validate 를 돌린다
5. PL 리뷰·승인 → 머지 (§4) → 배포 담당자가 QA Org 에 배포
6. SIT 종료(G5) → `develop` → `release` PR → UAT Org 배포
7. UAT 종료·고객 검수(G6) → `release` → `main` PR → 운영 validate → Quick Deploy → 릴리스 태그 (§5)
8. 운영 반영 후 `main` 을 `release`·`develop` 에 back-merge 해 세 브랜치를 맞춘다

### 2.1 여러 날에 걸친 개발

REQ 하나를 며칠 동안 개발할 때도 Claude 대화를 이어 쓰지 않는다. 세션 사이의 연결은 브랜치·커밋·설계서다.

| 기준               | 내용                                                                                                                                                                                                   |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 작업 단위          | 설계서 §9 배포 대상 표를 구성요소 묶음으로 나눈다 — 데이터 모델(필드·Validation Rule·PS) → 자동화(Flow·Trigger Handler·Service) → 화면(LWC·페이지) → 테스트 보강 → 리뷰·점검·PR. 묶음 하나 = 세션 하나 |
| 커밋               | 묶음 하나가 끝나고 개발 Sandbox 배포·테스트가 통과하면 커밋한다 (하루 2~5번). 커밋 전에 배포를 끝내 Org 와 소스를 맞춘다                                                                               |
| 메시지             | 머지 커밋 방식(§4)이라 개별 커밋이 develop 이력과 변경 이력서에 남는다. `WIP` 대신 끝난 내용을 쓴다 — `[REQ-SAL-001] 승인 Service 기본 흐름 (예외 처리 전)`                                            |
| 퇴근 전            | 하다 만 작업도 위 형식으로 커밋하고 기능 브랜치를 push 한다 (stash 는 PC 에만 남는다). 남은 일·막힌 점·시도한 방법은 `reports/dev/<REQ-ID>.md` 에 적는다 (`reports/` 는 커밋하지 않는다)               |
| 다음 세션 시작     | "feature/REQ-SAL-001 작업 이어서 할게. 설계서 §9, git log, git status, reports/dev/REQ-SAL-001.md 보고 끝난 것과 남은 것 정리해줘" — §2 의 develop 최신화 확인도 이때 한다                             |
| 세션을 끊는 때     | 묶음 하나를 커밋했을 때, 오류 로그로 대화가 길어졌을 때(원인은 메모에 남기고 새 세션), `/context` 가 절반을 넘었을 때, 다음 날. 배포 → 오류 → 수정을 반복하는 동안은 같은 세션을 유지한다              |
| 이어 쓰기          | `claude --continue`·`--resume` 은 이전 대화 전체를 다시 싣는다. 짧게 끊긴 경우에만 쓴다                                                                                                                |
| 대화에만 있는 결정 | 설계와 달라야 하는 점은 기준 설계 변경 요청(`docs/design/baseline/requests/<REQ-ID>.md`), 고객 확인 사항은 설계서 §10 으로 옮긴 뒤 세션을 닫는다                                                       |
| 리뷰·테스트        | sf-code-reviewer·sf-test-engineer 는 별도 컨텍스트를 쓰는 subagent 다. 마지막 세션에서 브랜치 전체를 대상으로 돌린다                                                                                   |

- push 한 커밋은 `--amend`·rebase 로 고치지 않는다 (강제 push 는 hook 이 막는다). 메시지를 정리하고 싶으면 push 전에 개발자가 직접 한다.
- 커밋 전에 `git status` 로 `migration-data/`·`reports/`·`.claude/settings.local.json` 이 빠졌는지 본다 (`.gitignore`).

## 3. 커밋 메시지

첫 줄 형식 (guard-sf-org 와 CI 가 검사한다):

| 경우                              | 형식                                                 | 예                                                                |
| --------------------------------- | ---------------------------------------------------- | ----------------------------------------------------------------- |
| 요구사항 개발                     | `[REQ-ID] 요약`                                      | `[REQ-SAL-001] 견적 무상제공 필드·Flow 추가`                      |
| 여러 REQ                          | `[REQ-ID][REQ-ID] 요약`                              | `[REQ-SAL-001][REQ-SAL-003] 견적 승인 분기`                       |
| 결함 조치                         | `[REQ-ID][DEF-ID] 요약` / REQ 없으면 `[DEF-ID] 요약` | `[REQ-SAL-001][DEF-012] 금액 0 처리 수정`                         |
| 변경 요청 반영                    | `[CR-ID] 요약` (+ REQ)                               | `[REQ-SAL-003][CR-003] 승인 단계 추가`                            |
| 인터페이스                        | `[IF-ID] 요약` (+ REQ)                               | `[REQ-INT-001][IF-ERP-001] 거래처 수신 매핑`                      |
| 공통 작업                         | `[CMN] 요약`                                         | `[CMN] clvs-salesforce 0.19.0 반영`                               |
| 기준 설계 변경 요청 (기능 브랜치) | `[REQ-ID] 기준 설계 변경 요청`                       | `[REQ-SAL-001] 기준 설계 변경 요청 — 할인 사유 필드`              |
| 기준 설계 반영 (PL)               | `[CMN] 기준 설계 v… — 요약` (+ 반영한 REQ)           | `[CMN][REQ-SAL-001][REQ-SAL-007] 기준 설계 v1.3 — 견적 할인 사유` |

- `Merge …`, `Revert …` 자동 메시지는 그대로 둔다.
- 태그가 release-note(변경 이력서의 요구사항·결함 표), test-scenario(재테스트 범위), `design-doc 추적` 의 근거다. 태그 없는 커밋은 이력서에 "요구사항 미매핑" 으로 나온다.
- 형식을 프로젝트에서 바꾸려면 `.claude/clvs.json` `git.commitPattern` (정규식)을 고친다. guard 와 CI 가 같은 값을 쓴다.
- 기존 클래스 apiVersion 상향, 포맷 정리(Prettier)는 기능 변경과 다른 커밋으로 한다.

## 4. PR

- 양식: `.github/pull_request_template.md` (GitHub 이 PR 설명에 자동으로 넣는다). Claude 는 `/clvs-salesforce:pr` 로 같은 양식의 초안을 만든다.
- 제목: `[REQ-SAL-001] 요약` / `[CMN] 기준 설계 v1.3` / `[CMN] UAT 반영 2026-11-20` / `[CMN] 운영 반영 2026-11-27`.
- 머지 방식: **Create a merge commit** (squash 하지 않는다 — 개별 커밋의 REQ·DEF 태그를 남기기 위해). 저장소 설정에서 squash·rebase merge 를 끄기를 권한다.
- 리뷰어: PL (작성자와 다른 사람). PR 설명 "다른 REQ 영향" 에 다른 개발자의 REQ 가 있으면 그 담당도 리뷰어로 넣거나 코멘트로 멘션한다 (§9). 1인 개발이면 sf-code-reviewer 결과를 PR 에 붙이고, 운영 배포 전 사내 다른 PL 1명이 확인한다 (`docs/roles.md`).

## 5. 릴리스 태그

- 운영 반영이 끝난 `main` 커밋에 `release-YYYY-MM-DD` (같은 날 두 번째는 `-2`) 주석 태그를 단다. 배포 담당자가 한다.
  ```
  git tag -a release-2026-11-27 -m "[CMN] 운영 반영 2026-11-27" <커밋>
  git push origin release-2026-11-27
  ```
- release-note 는 직전 `release-*` 태그부터 변경을 모은다.

## 6. GitHub 설정 (PL, 저장소 생성 시 1회)

| 설정                                           | 값                                                                                                                                                                                          |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Branch protection (`main`·`release`·`develop`) | Require a pull request (승인 1명), Require status checks (`commit-format`, `code-analyzer`), Do not allow force pushes, Do not allow deletions                                              |
| Merge 버튼                                     | Allow merge commits 만                                                                                                                                                                      |
| Environments (CI validate 를 쓸 때)            | `develop`·`release`·`main` — 각 환경에 Org 인증 secrets (§7). `main` 은 Required reviewers 지정                                                                                             |
| CODEOWNERS (선택, 여러 개발자)                 | `.github/CODEOWNERS` 에 `docs/design/baseline/ @<PL 계정>` — 기준 설계를 바꾸는 PR 에 PL 리뷰를 자동 요청한다. Branch protection 에서 "Require review from Code Owners" 를 켜면 필수가 된다 |

## 7. CI (`.github/workflows/clvs-pr.yml`)

PR 이 `develop`·`release`·`main` 으로 열리면:

| Job             | 하는 일                                                                                                | 필요 설정                                                                                                         |
| --------------- | ------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------- |
| `commit-format` | PR 범위 커밋 메시지 형식 (`check-commits.js`, guard 와 같은 규칙)                                      | 없음                                                                                                              |
| `code-analyzer` | `sf code-analyzer run` (프로젝트 `code-analyzer.yml`), High(2) 이상이면 실패, 결과 HTML 을 artifact 로 | 없음                                                                                                              |
| `lwc`           | `package.json` 이 있으면 `npm ci` → `npm run lint` → `npm run test:unit`                               | 없음                                                                                                              |
| `validate`      | 대상 브랜치의 Org 에 `sf project deploy validate` (JWT 로그인)                                         | 저장소 변수 `SF_VALIDATE=true` + 환경별 secrets `SF_CLIENT_ID`·`SF_USERNAME`·`SF_JWT_KEY`, 변수 `SF_INSTANCE_URL` |

- `validate` 의 인증은 JWT Bearer Flow 다: Org 마다 External Client App(또는 Connected App)에 인증서를 올리고, CI 전용 연동 사용자에게 배포 권한 PS 만 준다. 개인 계정·비밀번호·SFDX auth URL 을 secrets 에 넣지 않는다.
- 운영(`main`) validate 는 고객사 보안 정책이 허용할 때만 켠다. 허용되지 않으면 배포 담당자가 직접 validate 하고 Job ID 를 PR 에 적는다.
- CI 는 배포(`deploy start`·`quick`)를 하지 않는다. Org 반영은 배포 담당자가 한다.

## 8. Sandbox 와 브랜치를 맞출 때

- Sandbox refresh 뒤에는 그 Org 에 대응하는 브랜치를 다시 배포해 상태를 맞춘다 (refresh 하면 운영 상태로 돌아간다).
- 고객·관리자가 UAT·운영 Org 에서 직접 바꾼 설정은 retrieve 해 `cmn/` 또는 해당 REQ 브랜치로 커밋한다. 그대로 두면 다음 배포가 덮어쓴다 (`deploy-check` 의 Org 직접 변경 확인).

## 9. 여러 개발자 — 공유 문서

REQ 를 나눠 개발해도 문서는 두 종류다. REQ 별 문서는 담당자가 자기 브랜치에서 쓰고, 공유 원장은 고치는 창구를 정해 둔다. Claude 세션은 로컬 체크아웃만 읽으므로, 다른 개발자의 결정은 develop 에 머지되고 내가 merge 해야 내 세션에 보인다.

### 9.1 문서별 수정 창구

| 문서                                                                                                            | 성격                         | 누가 · 어느 브랜치에서                                                              |
| --------------------------------------------------------------------------------------------------------------- | ---------------------------- | ----------------------------------------------------------------------------------- |
| `docs/requirements/<REQ-ID>_*.md`(분석), `docs/design/<REQ-ID>_*.md`(기능 설계서), `docs/test/` 의 REQ 시나리오 | REQ 별                       | 담당 Dev — 자기 `feature/` 브랜치                                                   |
| `docs/design/interfaces/<IF-ID>.md`                                                                             | IF 별                        | IF 담당 — 자기 브랜치                                                               |
| `docs/design/baseline/requests/<REQ-ID>.md`                                                                     | REQ 별 (기준 설계 변경 요청) | 요청자만 — 자기 `feature/` 브랜치. 행은 덧붙이기만                                  |
| `docs/design/baseline/` 나머지 (README·data-model·automation·security·traceability)                             | **공유 원장**                | **PL — `cmn/baseline-<요약>` 브랜치**, 먼저 develop 에 머지                         |
| `docs/requirements/README.md` 목록                                                                              | 공유 원장 (행 단위)          | 각 Dev 는 **자기 REQ 행의 상태·설계서 링크만**. 새 REQ·CR 표·담당 배분은 PL(`cmn/`) |
| `docs/decisions/NNNN-*.md` (ADR)                                                                                | 결정 기록                    | PL. 번호가 겹치지 않게 PL 이 매긴다                                                 |
| `CLAUDE.md`, `.claude/clvs.json`, `.claude/rules/`, `docs/roles.md`                                             | 프로젝트 설정                | PL — `cmn/`                                                                         |
| `docs/test/defects.md`                                                                                          | 공유 원장 (행 단위)          | 결함 등록·상태는 `docs/roles.md` §4 주체. 조치 Dev 는 자기 DEF 행의 조치 내용만     |
| `docs/harness-pilot/log/<날짜>-<이름>.md` (하네스 시범 기록, 이 프로젝트만)                                     | 사람·날짜별                  | 본인 — 어느 브랜치에서든. `improvements.md`·`reports/` 는 PL                        |

- 기능 브랜치(`feature/*`·`fix/*`)에서 기준 설계 파일(`requests/` 제외)을 Write·Edit 하면 guard-shared-docs hook 이 확인 창을 띄운다. design-doc 은 기능 브랜치에서 기준 설계를 고치지 않고 변경 요청을 쓴다.
- 1인 프로젝트는 `.claude/clvs.json` `hooks.sharedDocCheck: false` 로 끈다 (PL 이 바꾼다 — `hooks` 는 보호 항목이라 확인 창이 뜬다).

### 9.2 다른 개발자의 영역에 영향을 줄 때

예: Dev A 가 REQ-SAL-001, Dev B 가 REQ-SAL-007 을 맡았고 둘 다 `Quote.FreeOfChargeReason__c` 를 쓴다. B 가 Picklist 값을 추가해야 한다.

1. **착수 전 확인** — B: `git merge origin/develop` 후 `/clvs-salesforce:design-doc 추적 Quote.FreeOfChargeReason__c`. 같은 구성요소를 쓰는 REQ·담당(A), 열린 변경 요청, 같은 파일을 바꾸는 진행 중 브랜치가 나온다.
2. **요청** — B: `/clvs-salesforce:design-doc REQ-SAL-007`. 기준 설계와 다르게 해야 하는 부분은 `docs/design/baseline/requests/REQ-SAL-007.md` 에 요청 행과 영향(A 의 REQ)으로 남는다. 커밋 `[REQ-SAL-007] 기준 설계 변경 요청 — …` → push → PL 과 A 에게 알린다 (팀 채널·PR 초안 코멘트).
3. **결정·반영** — PL: `git checkout -b cmn/baseline-quote-reason origin/develop` → `/clvs-salesforce:design-doc 기준`. design-doc 이 develop 에 아직 없는 기능 브랜치의 요청 파일을 찾아 보여주고, 고른 파일을 내용 그대로 가져온다(`git checkout origin/feature/REQ-SAL-007-… -- <요청 파일>`). 충돌이면 README §3 에 올라오고 PL 이 결정한다(필요하면 A·B 와 협의, 되돌리기 어려우면 ADR). 처리 결과는 기준 설계 README §5 에 남는다. 확정 행이 바뀌면 `기준 확정` 까지 → 커밋 `[CMN][REQ-SAL-007] 기준 설계 v1.3 — …` → PR → 머지.
4. **각자 반영** — A·B: `git merge origin/develop`. `기준 확정` 요약에 "다시 봐야 하는 설계서" 로 A 의 설계서가 나왔으면 A 가 설계서·메타데이터를 고친다 (A 의 REQ 커밋으로).
5. **PR** — B: `/clvs-salesforce:pr` 이 "다른 REQ 영향"(REQ-SAL-001·A)과 요청 반영 여부를 PR 설명에 넣는다. A 를 리뷰어로 넣거나 멘션한다.

- 요청이 반영되기 전에 B 가 그 구성요소를 개발 Sandbox 에서 먼저 만들어 보는 것은 괜찮다. 다만 PR(G4)은 반영 뒤에 올린다 — `pr` 이 "PL 반영 전" 행을 체크리스트 미확인으로 남긴다.
- 사람 사이의 논의는 메신저·회의로 해도 되지만, 결정은 기준 설계 README §3·§5, ADR, 추적표에 남긴다. 그래야 다른 개발자의 Claude 세션도 같은 결정을 따른다.

### 9.3 충돌을 줄이는 습관

- 기능 브랜치는 짧게(REQ 하나, 며칠 단위) 유지하고, 세션 시작 때 `git fetch origin` → `git merge origin/develop`. push 한 브랜치는 rebase 하지 않는다 (강제 push 가 필요하고, hook 이 막는다).
- 같은 메타데이터(같은 객체의 field·Flow·Permission Set·Layout)를 두 브랜치가 고치면 XML 충돌이 난다. `design-doc 추적`·`pr` 이 겹치는 진행 중 브랜치를 보여주면, 먼저 머지할 쪽을 정하고 다른 쪽은 그 뒤 develop 을 merge 해서 이어간다. Permission Set 은 기능 단위로 나눠 두면(`clvs-security-standards`) 충돌이 줄어든다.
- 머지 충돌 해결:
  - `docs/requirements/README.md`·`docs/test/defects.md` 표 — 양쪽 행을 모두 남긴다 (다른 REQ 행을 지우지 않는다).
  - `docs/design/baseline/` (requests 제외) — 기능 브랜치에서는 develop 쪽을 택한다(`git checkout --theirs <파일>` — merge 중 theirs = origin/develop). 기능 브랜치에서 바꿨던 내용은 변경 요청으로 다시 남긴다.
  - `requests/<REQ-ID>.md` — 요청자의 파일이므로 내 쪽을 택한다 (PL 은 내용을 바꾸지 않고 가져가므로 보통 충돌하지 않는다).
  - 메타데이터 XML — 양쪽 요소를 합친 뒤 개발 Sandbox 에 배포해 확인하고, Flow 는 Flow Builder 에서 열어 본다. 판단이 어려우면 상대 브랜치 작성자와 함께 본다.
- 주 1회(또는 `status-report` 때) PL 이 `/clvs-salesforce:design-doc 기준` 으로 미처리 요청과 추적표를 정리한다.
