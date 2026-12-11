# {고객사명} Salesforce 구축 프로젝트

> CLVS 표준 템플릿. `{ }` 표시는 프로젝트 시작 시 채운다 (`/clvs-salesforce:org-onboard` 가 Org 섹션 초안을 만든다).
> 회사 공통 규칙(코딩 표준, 산출물 양식, 배포 점검)은 **clvs-salesforce 플러그인**(`.claude/skills/clvs-salesforce/`, 회사 공통 내장본)에 있다. 이 파일에는 이 고객사에만 해당하는 내용만 적는다.

## 하네스 로드 확인 (세션 시작 때 먼저)

- 정상 세션이면 컨텍스트에 `[CLVS Salesforce Harness]` 로 시작하는 안내(세션 시작 hook)가 있다. 이 안내가 없으면 회사 하네스(운영 Org 차단·개인정보 확인 hook, 표준 skill)가 **로드되지 않은 세션**이다.
- 그때는 Org 를 바꾸는 sf 명령(배포, 데이터 변경, 익명 Apex), 레코드 조회, 메타데이터 생성을 하지 않는다. 사용자에게 이렇게 알린다: "하네스가 로드되지 않았습니다. VS Code 에서 프로젝트 루트(sfdx-project.json 이 있는 폴더)를 열고, 통합 터미널의 `claude` 또는 Claude Code 채팅 패널에서 새 세션을 시작해 폴더 신뢰를 승인해 주세요. 하위 폴더에서 시작했거나 폴더를 신뢰하지 않았으면 하네스가 로드되지 않습니다. 채팅 패널은 Claude Code 확장 2.1.295 이상이어야 합니다."
- 문서 읽기·질문 답변처럼 Org 와 소스를 바꾸지 않는 일은 계속해도 된다.

## 프로젝트 개요

| 항목                  | 내용                                                                                                       |
| --------------------- | ---------------------------------------------------------------------------------------------------------- |
| 고객사                | FKSM                                                                                                       |
| 기간                  | {YYYY-MM-DD ~ YYYY-MM-DD}                                                                                  |
| 범위                  | Sales Cloud (거래처·기회·견적·프로젝트), Service Cloud (Repair/AS), ERP 연동, 리멤버 명함 연동 — 확정 필요 |
| PM / PL / 배포 담당자 | HS / HS / HS                                                                                               |
| 역할·승인 기준        | docs/roles.md                                                                                              |
| 요구사항 목록         | docs/requirements/README.md                                                                                |
| 기준 설계             | docs/design/baseline/                                                                                      |
| 브랜치·커밋·PR        | docs/git-workflow.md (GitHub)                                                                              |

## Org 구성

| alias             | 유형                                                          | 용도        | Claude 쓰기                |
| ----------------- | ------------------------------------------------------------- | ----------- | -------------------------- |
| fksm-harness-dev  | Sandbox (유형 확인 필요)                                      | 개발        | 허용                       |
| fksm-harness-qa   | Sandbox (유형 확인 필요)                                      | 통합 테스트 | 허용                       |
| fksm-harness-uat  | Sandbox (유형 확인 필요)                                      | 고객 검수   | 허용 (배포는 담당자 확인)  |
| fksm-harness-prod | Production (Enterprise Edition, KOR6, Org ID 00DdJ000002WeIv) | 운영        | **차단** (릴리스 절차로만) |

- Org 분류의 원본은 `.claude/clvs.json` 이다. 이 표와 다르면 clvs.json 을 따른다.
- Org를 변경하는 sf 명령에는 항상 `--target-org` 를 명시한다.

## 작업 원칙

- 프로젝트 단계는 `.claude/clvs.json` `phase` 다 (`build` 구축 / `maintenance` 유지보수). 유지보수 인수인계 확인 뒤 PL 이 바꾼다. 유지보수 단계에서는 세션 시작 안내를 따라 고객 문의를 `/clvs-salesforce:inquiry` 로 처리한다.
- 구현 우선순위: 표준 기능 → Flow → Apex. 판단이 애매하면 `sf-architect` subagent 에 묻는다.
- 모든 작업은 REQ-ID에서 시작한다: 원문(`docs/requirements/raw/`) → 분석(`/clvs-salesforce:req-analysis`) → 확정 → 기준 설계(`:design-doc 기준`) → 기능 설계(`:design-doc REQ-...`, 커스텀 화면은 시안 `:screen-design REQ-...` → 고객 리뷰 → `결정`) → 개발 → 테스트(`:apex-test`) → 리뷰(`sf-code-reviewer`) → 점검(`:deploy-check`) → PR(`:pr`) → 이력서(`:release-note`) → 통합·인수 테스트(`:test-scenario`). UAT·운영 배포 전에는 권한·보안 점검(`:security-audit`)을, 반영 뒤에는 배포 후 확인(`:deploy-check 사후`)을 한다. 연동은 인터페이스 정의서(`:design-doc 인터페이스 <IF-ID>`), 첫 오픈은 Cutover 계획(`:release-note 오픈`), 주간 보고는 `:status-report`, 운영 인계는 `:handover`.
- 사용자는 명령 대신 한국어로 요청해도 된다 ("이 미팅 메모로 요구사항 분석해줘", "REQ-SAL-001 설계서 써줘", "PR 만들어줘"). 요청에 맞는 clvs-salesforce skill 이 있으면 그 skill 을 불러 절차대로 한다. `org-onboard`·`core-setup`·`deploy-check`·`security-audit`·`screen-design`·`user-training` 은 명령으로만 실행된다 — "Org 조사해줘", "Core 설치해줘", "배포 전 점검해줘", "배포 후 확인해줘", "보안 점검해줘", "화면 시안 만들어줘", "교육자료 만들어줘" 같은 요청에는 같은 일을 skill 없이 하지 말고 실행할 명령(예: `/clvs-salesforce:deploy-check --target-org <alias>`)을 알려 준다. 상태 변경(`확정`·`승인`·결함 종료 등)은 skill 선택과 별개로 사용자가 분명히 지시할 때만 한다.
- 오픈 후 고객 문의: `/clvs-salesforce:inquiry 접수 <문의>` → 답변 초안 검토 후 사람이 발송. 코드 변경이 필요하면 `전환` 으로 DEF·REQ·CR 을 만든 뒤 그 태그로 커밋한다.
- 요구사항의 현재 상태는 `docs/requirements/README.md` 가 원장이다. 고객 회신은 `req-analysis 회신`, `확정` 이후 바뀌는 요구는 `req-analysis CR` 로 처리한다. `docs/requirements/raw/` 원문은 고치지 않는다.
- Org 구조(객체·필드·Picklist 값·Record Type·자동화 진입점·권한)는 `docs/design/baseline/` 이 원장이다. 메타데이터는 기준 설계의 `확정` 행대로 만들고, 기능 설계서가 기준 설계와 다르면 기준 설계를 먼저 고친다. 구조를 바꾸기 전에는 `:design-doc 추적` 으로 영향 범위를 본다.
- 여러 개발자가 함께 쓰는 문서(기준 설계, 요구사항 목록, ADR, 결함 원장)는 `docs/git-workflow.md` §9 의 수정 창구를 따른다. 기능 브랜치(`feature/*`·`fix/*`)에서는 기준 설계를 고치지 않고 design-doc 이 `docs/design/baseline/requests/<REQ-ID>.md` 에 변경 요청을 남긴다 (PL 이 `cmn/baseline-<요약>` 에서 반영). 요구사항 목록은 자기 REQ 행만 고친다. 다른 REQ 에 영향을 주는 변경은 `:design-doc 추적` 으로 담당을 찾고 PR "다른 REQ 영향" 에 남긴다.
- 기능 브랜치에서 세션을 시작하면 작업 전에 `git fetch origin` 후 `git log --oneline HEAD..origin/develop -- docs/design/baseline docs/requirements/README.md` 를 보고, 있으면 `git merge origin/develop` 을 권한다 (rebase 하지 않는다).
- 화면 시안(`docs/design/screens/`)은 설계 입력이다. 시안 HTML 을 LWC 로 옮기지 않고, 시안 기록의 컴포넌트 분해와 SLDS 2 표준(`clvs-lwc-standards`)대로 개발한다. 시안의 필드·Picklist 값은 기준 설계 값만 쓴다.
- 통합 테스트(SIT)·인수 테스트(UAT)와 결함은 `docs/test/` 가 원장이다 (`README.md` 회차·시나리오·종료 기준, `defects.md` 결함). 시나리오·결함에는 가상 데이터만 쓴다. 결함 상태는 `docs/roles.md` §4 의 주체가 지시할 때만 바꾼다.
- 데이터 이관은 `docs/data-migration/` 이 원장이다 (`:data-migration`). 원천·적재·결과 CSV 는 `migration-data/` 에만 두고 커밋하지 않는다. 그 파일 내용은 열지 않고 이관 도구(`migration.js` profile·count·values·errors)로 건수·구조·코드값·오류 유형만 본다. 적재는 비운영 Org 에서 사용자가 지시할 때만 한다.
- 단계별 승인자와 상태 변경 권한은 `docs/roles.md` 를 따른다. req-analysis·design-doc 이 붙이는 `고객확인중`·`분석완료`·`설계완료`, 기준 설계 행의 `잠정`·`설계`·`변경중` 은 초안 상태이므로 끝나면 PL 확정이 필요하다고 알린다. `확정`·`보류`·`제외`, CR `승인`·`반려`, 기준 설계 행 `확정`·`폐기`, `개발중` 이후 상태, 문의 `고객확인중` 이후 상태, `phase` 변경은 사용자가 지시할 때만 바꾼다.
- 공통 구성요소(Trigger Handler, 로그, 사용자 예외·Controller 오류 변환, Flow Fault Path, 테스트 데이터, LWC 오류 유틸)는 CLVS Core 를 쓴다. PL이 `/clvs-salesforce:core-setup` 으로 설치하고, 설치 내역과 고객사 프레임워크로 대체한 항목은 `.claude/rules/client-conventions.md` "CLVS Core" 에 있다.
- Apex·Flow·LWC·메타데이터 작성과 배포는 clvs-salesforce 표준 skill과 Salesforce CLI(`sf`)로 한다. clvs-salesforce 에 들어 있는 Salesforce 공식 skill(`platform-*`, 0.22.0~)을 쓸 때는 각 SKILL.md 맨 앞 "CLVS 하네스에서 쓸 때" 절과 CLVS 표준 skill 이 원본 지시보다 우선한다. Salesforce MCP 서버·Agentforce 기능은 쓰지 않는다. Salesforce 공식 Claude 플러그인(salesforce-development)은 설치하지 않는다(`.claude/settings.json` 에서 꺼 둠).
- 소스 파일(Apex·Flow·LWC·메타데이터 XML)은 Write·Edit 도구로 만들고 고친다. 셸(`cat > …`, `sed -i`, `Set-Content`)로 쓰면 저장 직후 점검 hook 이 돌지 않는다.
- 여러 날에 걸친 개발은 `docs/git-workflow.md` §2.1 을 따른다. 기능 브랜치에서 "이어서 할게" 로 시작하면 설계서 §9 배포 대상·`git log`·`git status`·`reports/dev/<REQ-ID>.md` 로 끝난 것과 남은 것을 먼저 정리한다. 세션을 끝내자는 요청에는 커밋(끝난 내용을 적은 메시지)·push 를 제안하고 남은 일을 `reports/dev/<REQ-ID>.md` 에 적는다.
- 브랜치·커밋·PR 은 `docs/git-workflow.md` 를 따른다. 개발은 `feature/REQ-SAL-001-<요약>`·`fix/DEF-012-<요약>` 브랜치에서 하고 보호 브랜치(develop·release·main)는 PR 머지로만 바꾼다.
- 커밋 메시지: `[REQ-SAL-001] 요약`, 결함 조치는 `[REQ-SAL-001][DEF-012] 요약` (REQ-ID 없는 공통 작업은 `[CMN] 요약`, REQ 없는 결함은 `[DEF-012] 요약`, CR `[CR-003]`, 인터페이스 `[IF-ERP-001]`, 문의 기록만은 `[CMN] INQ-012 문의 기록`). 형식이 다르면 hook 이 커밋을 막으니 메시지를 고쳐 다시 실행한다.
- 문서는 한국어, 코드·API Name·커밋 타입은 영문.

## 플랫폼 기준

Salesforce 공식 권장 사항 중 이 프로젝트가 따르는 값이다. 고객사 사정으로 다르게 정하면 이 표를 고치고 `docs/decisions/` 에 ADR을 남긴다.

| 항목             | 이 프로젝트 기준                                                                                                                                                                                                                                                                     |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| sourceApiVersion | 68.0 — 새 클래스·메타데이터는 이 버전. 기존 클래스 apiVersion 상향은 기능 변경과 다른 커밋으로                                                                                                                                                                                       |
| Apex 실행 모드   | API 67.0+ 는 SOQL/DML 기본이 user mode. 사용자 데이터는 `WITH USER_MODE`/`as user` 를 명시하고, 시스템 권한이 필요한 처리만 `WITH SYSTEM_MODE`/`AccessLevel.SYSTEM_MODE` + 사유 주석. `WITH SECURITY_ENFORCED` 는 쓰지 않는다                                                        |
| 권한 모델        | 기능 단위 Permission Set + 직무 단위 Permission Set Group. Profile 에는 최소 권한만 (`clvs-security-standards`, 저장 직후 `check-metadata-edit` hook 이 점검). 고객사 정책·예외는 `.claude/rules/security.md`, 관리자용 PS는 `.claude/clvs.json` `security.privilegedPermissionSets` |
| 자동화 진입점    | 객체당 하나. 같은 객체에서 Flow 와 Apex Trigger 를 섞지 않는다 (예외는 ADR). Workflow Rule·Process Builder 신규 금지 (2025-12-31 지원 종료)                                                                                                                                          |
| 연동 인증        | Named Credential + External Credential, 코드에서는 `callout:<이름>`. Legacy Named Credential 신규 금지                                                                                                                                                                               |
| 화면 디자인      | Salesforce 표준 디자인(SLDS 2). Base Component 우선, CSS 는 `--slds-g-*` styling hook. 운영 Org UI 테마와 예외는 `.claude/rules/client-conventions.md` "화면 디자인"                                                                                                                 |
| 정적 분석        | `code-analyzer.yml` (CLVS 설정). 배포 전 High 이상 0건. LWC 변경 시 SLDS Linter 결과 확인                                                                                                                                                                                            |
| 운영 배포        | `sf project deploy validate` → 승인 → Quick Deploy (Job ID는 validate 시작 후 10일 이내) → 배포 후 확인. 테스트 레벨 `RunLocalTests` 기본, `RunSpecifiedTests` 는 배포 대상 Apex 각각 75% 이상이어야 통과                                                                            |

## 자주 쓰는 명령

```bash
sf project retrieve start --manifest manifest/package.xml --target-org fksm-harness-dev
sf project deploy start --source-dir force-app --target-org fksm-harness-dev
sf project deploy start --dry-run --manifest manifest/package.xml --test-level RunLocalTests --target-org fksm-harness-dev   # 저장 없이 검증
sf apex run test --test-level RunLocalTests --code-coverage --result-format human --async --target-org fksm-harness-dev   # → sf apex get test --test-run-id <Id> --code-coverage
sf code-analyzer run --workspace . --target force-app --rule-selector Recommended
sf code-analyzer run --workspace . --target force-app/main/default/flows --rule-selector flow
npm run lint && npm run test:unit && npm run prettier:verify
```

## 디렉터리

- `force-app/main/default/` — Salesforce 소스 (Source format). CLVS Core 파일(`TriggerHandler`, `Logger`, `SystemLog__c` 등)도 여기에 있다
- `manifest/` — package.xml, destructiveChangesPre.xml / destructiveChangesPost.xml
- `docs/requirements/` — 요구사항 목록(README, 원장)·분석 문서 / `docs/requirements/raw/` — 고객 미팅·메일 원문 (수정 금지)
- `docs/design/baseline/` — 기준 설계 (객체 목록·ERD, 데이터 모델, 자동화 인벤토리, 권한·공유, REQ 추적표, §5 변경 요청 처리) / `docs/design/baseline/requests/` — 기능 브랜치의 기준 설계 변경 요청 (REQ 마다 한 파일) / `docs/design/` — 기능 설계서 / `docs/design/screens/` — 화면 시안 brief·기록 / `docs/design/interfaces/` — 인터페이스 정의서 / `docs/release/` — 배포 변경 이력서·오픈(Cutover) 계획
- `docs/git-workflow.md` — 브랜치·커밋·PR·태그 / `.github/` — PR 양식, CI(`workflows/clvs-pr.yml`) / `docs/status/` — 진행 현황 보고 / `docs/handover/` — 운영 매뉴얼·유지보수 인수인계서·정기 점검
- `docs/sm/` — 유지보수 문의 원장(`README.md`), 문의 기록(`inquiries/`), 월간 보고(`reports/`)
- `docs/org/overview.md` — Org 현황 / `docs/decisions/` — 설계 결정 기록(ADR) / `docs/roles.md` — 역할과 승인 기준 / `docs/security/` — 권한·보안 점검 기록
- `docs/test/` — SIT·UAT 시나리오·회차 기록·결함 원장·현황 보고 / `docs/data-migration/` — 이관 원장·객체별 매핑·리허설 기록
- `scripts/migration/` — 이관 변환 스크립트 (데이터 없음) / `migration-data/` — 이관 원천·적재·결과 CSV (고객 실데이터, 커밋하지 않음)
- `docs/harness-pilot/` — 하네스 시범 도입 기록 (사용 로그·개선 요청·내부 보고서, 이 프로젝트만. CLVS 내부용)
- `.claude/rules/` — 고객사 규칙 (`client-conventions.md`, 권한·보안 정책과 예외 `security.md`)
- `.vscode/settings.json` — Salesforce 확장의 저장 시 자동 배포(push-or-deploy-on-save)를 끈다 (켜면 편집기 저장마다 기본 Org 로 배포되어 하네스를 거치지 않는다)
- `scripts/apex/` — 익명 Apex 스크립트 (실행 전 사람 확인)
- `reports/` — Code Analyzer 결과 등 (커밋하지 않음, 폴더만 유지)
- `.claude/skills/clvs-salesforce/` — 회사 공통 플러그인 내장본 (PL이 `scripts/sync-clvs-plugin` 으로만 갱신)

## 고객사 고유 규칙

- API Name 접두어: {없음 / 예: `AC_`}
- 공유 모델: {주요 객체 OWD 요약}
- 연동: {ERP, 그룹웨어 등 — Named Credential 이름}
- CLVS Core·기존 프레임워크: `.claude/rules/client-conventions.md` "CLVS Core" (설치 구성요소, 고객사 Trigger 프레임워크·로그 유틸로 대체한 항목, 로그 보관 기간)
- 상세 규칙은 `.claude/rules/` 에 경로별로 둔다.

## 하네스 시범 기록 (이 프로젝트에만 해당)

FKSM 은 CLVS 하네스 시범 도입 프로젝트다. 하네스 사용 결과를 `docs/harness-pilot/` 에 남겨 내부 보고와 원본 저장소 개선 요청에 쓴다. 양식과 기준은 `docs/harness-pilot/README.md` 를 따른다. 이 절은 다른 고객사 프로젝트 템플릿으로 옮기지 않는다.

- 다음 일이 있으면 그 작업을 마친 뒤 `docs/harness-pilot/log/<오늘 날짜>-<git user.name>.md` 에 항목을 덧붙이고, 응답 끝에 "하네스 기록: <한 줄 요약>" 으로 알린다: clvs-salesforce skill·subagent 실행, hook 차단·확인 창·경고, 하네스가 맞지 않거나 잘못 동작한 일, 사용자가 Claude 산출물을 고친 일.
- 파일이 없으면 새로 만든다. 다른 사람의 로그 파일과 이미 쓴 항목은 고치지 않는다 (사용자가 자기 항목 정정을 요청할 때만).
- hook 반응은 정당·오탐·놓침 중 무엇인지 판단과 이유를 적는다. 판단이 어려우면 "판단 필요" 로 적고 사용자에게 묻는다.
- 수작업 예상 시간은 추정해 넣지 않는다. 큰 작업(skill 실행)이 끝나면 "이 작업을 직접 했으면 얼마나 걸렸을지" 한 번만 묻고, 답이 없으면 "-" 로 둔다.
- 기록에 고객 개인정보·인증정보·고객 원문 내용을 적지 않는다. REQ-ID·파일 경로·API Name 으로 가리킨다.
- "하네스 기록 남겨줘" 는 지금까지의 세션 내용을 위 양식으로 정리하라는 뜻이고, "하네스 보고서 써줘 (기간)" 은 README §5 목차로 `docs/harness-pilot/reports/` 에 초안을 쓰라는 뜻이다. 보고서 수치는 로그에 있는 값만 집계한다.
- `improvements.md` 의 번호(HP-NNN)·상태는 사용자가 지시할 때만 매기고 바꾼다.
- 로그 커밋은 그 작업 커밋에 함께 넣거나, 따로 할 때는 `[CMN] 하네스 시범 기록` 으로 한다.

## 하지 말 것

- 운영 Org에 배포·데이터 변경·익명 Apex 실행 (hook이 차단한다. 우회 시도 금지)
- 고객 개인정보가 담긴 레코드 조회·출력 (건수는 `SELECT COUNT()` 로)
- `migration-data/` 의 이관 파일 내용 열기·출력 (Read·`cat`·`Get-Content` 는 확인 창이 뜬다. 건수·구조·코드값·오류 유형은 이관 도구로), 시나리오·결함·이관·문의 문서에 고객 실데이터 쓰기
- 운영 Org 에 데이터 적재, 적재한 레코드를 삭제해 되돌리기 (배포 담당자가 리허설 기록의 절차로 한다)
- 인증정보 출력: `sf org auth show-access-token` / `show-sfdx-auth-url` / `show-user-password`, `sf org display --verbose`, 인증 URL·토큰 파일 열람 (hook이 차단한다)
- MCP 도구로 고객 Org·고객 시스템에 접근하거나 고객 코드·요구사항을 외부 서비스로 보내기 (개인 범위로 설치한 Salesforce MCP 포함. hook이 확인 창을 띄운다). 계속 써야 하는 MCP 서버는 PL이 `.claude/clvs.json` `security.allowedMcpServers` 에 등록한다
- 기준 설계·설계서에 없는 객체·필드 임의 생성 (기준 설계가 있으면 `확정` 행만 만든다)
- 기능 브랜치에서 기준 설계 파일 직접 수정 (hook 이 확인 창을 띄운다. 변경 요청으로), 다른 개발자의 REQ 행·요청 파일·설계서 수정 (영향이 있으면 변경 요청과 PR "다른 REQ 영향" 으로 알린다)
- CLVS Core 와 같은 역할의 클래스·Subflow·LWC 유틸을 새로 만들기, Core 파일(`TestDataFactory` 제외) 수정 (hook이 확인 창을 띄운다). Core 가 없으면 PL에게 `/clvs-salesforce:core-setup` 을 요청한다
- `docs/requirements/raw/` 원문 수정 (hook이 차단한다. 잘못 받아 적은 것은 맨 아래 "정정" 절에 날짜와 함께 덧붙인다)
- Profile 에 객체·필드 권한 추가 (Permission Set 으로), 업무 Permission Set 에 ModifyAllData·ViewAllData 같은 고위험 시스템 권한 부여 (hook이 차단한다)
- 권한 할당·해제를 Claude가 직접 실행 (운영은 hook이 차단한다. 할당은 릴리스 이력서의 배포 후 수동 작업으로)
- 고객 문의 답변을 Claude 가 직접 발송하기, 운영 Org 데이터 수정·작업 재실행 (답변은 사람이 보내고, 운영 조치는 고객 관리자·배포 담당자에게 요청한다)
- Claude Code 플러그인·skill 설치(`claude plugin install`, `claude plugin marketplace add`, `npx skills add`). Salesforce 공식 플러그인도 포함한다. 필요하면 PL에게 요청한다 (settings.json 이 차단한다)
- 강제 push, 기능 브랜치 rebase 후 push, 보호 브랜치(develop·release·main) 직접 push·커밋, PR 머지 (강제 push 는 hook 이 차단하고 보호 브랜치는 확인 창이 뜬다. 최신화는 `git merge origin/develop`. 머지는 사람이 GitHub 에서 한다)
- `.claude/skills/clvs-salesforce/` 수정 (회사 공통 규칙 변경은 clvs-claude-harness 원본 저장소에 요청한다. 고객사 고유 규칙은 `.claude/rules/` 에 둔다)

## 참고 문서

@docs/org/overview.md

- 요구사항 목록(`docs/requirements/README.md`)은 커지면 매 세션 부담이 되므로 여기서 불러오지 않는다. REQ 상태가 필요한 작업(req-analysis·design-doc·pr·status-report 등)에서 그때 읽는다.
