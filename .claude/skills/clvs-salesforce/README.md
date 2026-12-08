# clvs-salesforce

CLVS 회사 공통 Salesforce 개발 하네스 플러그인. Claude Code와 Salesforce CLI(`sf`) 위에 CLVS 고유의 코딩 표준, 공통 구성요소(CLVS Core), 산출물 양식, 리뷰·테스트 subagent, 운영 Org 보호 hook을 더한다. Salesforce 공식 Claude 플러그인 없이 동작하며, 공식 skill 라이브러리(forcedotcom/sf-skills)의 skill 16개를 CLVS 기준으로 고쳐 포함한다 (0.22.0, 아래 "Salesforce 공식 skill").

## 구성

| 구분 | 이름 | 설명 |
| --- | --- | --- |
| Skill (자동) | clvs-apex-standards | .cls/.trigger 작업 시 로드. Trigger Handler, Bulk, Queueable Chain, CLVS Core(Logger·BusinessException·TestDataFactory) 사용, 테스트 85% |
| Skill (자동) | clvs-lwc-standards | lwc/** 작업 시 로드. `ControllerErrorHandler` + `c/ldsUtils` 오류 처리. 0.21.0: 화면 디자인 SLDS 2 — Base Component 우선, blueprint 마크업 금지, `--slds-g-*` styling hook(+ SLDS 1 fallback), 화면 시안 기록 §5 컴포넌트 분해대로 개발 |
| Skill (자동) | clvs-flow-standards | flows/** 작업 시 로드. Flow↔Apex 경계, 명명 규칙, Fault Path → `Common_AL_LogError` |
| Skill (자동) | clvs-metadata-naming | objects/** 등 작업 시 로드. 한글 Label + 영문 PascalCase API Name |
| Skill (자동) | clvs-security-standards | permissionsets/** · profiles/** · sharingRules/** 등 작업 시 로드. 기능 PS + 직무 PSG, 최소 권한, FLS, 공유 모델, 연동·Guest 사용자 |
| Skill (명령) | `/clvs-salesforce:req-analysis` | 원문 → REQ-ID, 구현 방식 판단, 구성요소 후보 태깅. 모드: 신규 / `회신` / `CR` / `이관` / `질문지` |
| Skill (명령) | `/clvs-salesforce:design-doc` | 기준 설계(객체 목록·ERD·데이터 모델·자동화·권한·추적표), 기능 설계서, 인터페이스 정의서, 영향 추적. 0.19.0: 기능 브랜치에서는 기준 설계 대신 변경 요청(`docs/design/baseline/requests/`), PL 이 `cmn/baseline-…` 에서 반영하고 README §5 에 기록, 추적에 담당·열린 요청·진행 중 브랜치 |
| Skill (명령) | `/clvs-salesforce:screen-design` | 커스텀 화면 시안 (0.21.0). Salesforce 표준 디자인(SLDS 2, Cosmos) brief → Claude Code `/design` → Design artifact(안 2~3개) → 시안 기록. 모드: `<REQ-ID>` / `결정 <REQ-ID> <안>`(Base Component 분해·설계서 §4.1) / `시스템`(SLDS 2 Design System artifact) |
| Skill (명령) | `/clvs-salesforce:core-setup` | CLVS Core 점검·설치·갱신 (PL). 모드: `점검` / `설치` / `갱신`. 원본 `skills/core-setup/assets/`, 스크립트 `scripts/core.js` |
| Skill (명령) | `/clvs-salesforce:apex-test` | 테스트 작성·실행, 커버리지 85% |
| Skill (명령) | `/clvs-salesforce:deploy-check` | 배포 전 점검(매니페스트, Code Analyzer, 권한·공유 변경, 테스트·커버리지, 테스트 현황, Org 직접 변경 확인, validate). 0.20.0: `사후` 모드 — 반영 뒤 조회만으로 배포 결과·반영 일치·Flow/Trigger 활성 상태·수동 작업·배포 후 오류 건수를 이력서 §7 에 기록 |
| Skill (명령) | `/clvs-salesforce:security-audit` | Org 권한·보안 읽기 전용 점검 → docs/security/. 기준 설계 대조, 고위험 권한, Profile 권한, Guest, Health Check |
| Skill (명령) | `/clvs-salesforce:release-note` | 배포 변경 이력서. 커밋의 `[REQ-…]` 는 요구사항별 변경, `[DEF-…]` 는 결함 조치 표로. `오픈 <날짜>` 는 첫 오픈 Cutover 계획(일정표·Go/No-go·롤백, 0.15.0). 릴리스 태그 `release-YYYY-MM-DD` |
| Skill (명령) | `/clvs-salesforce:pr` | PR 전 점검(브랜치·커밋 형식·게이트 체크리스트·연결 정보·배포 대상)과 PR 설명 초안, `gh` 로 생성. 0.19.0: develop 최신화, 다른 REQ 영향(공유 구성요소·같은 파일을 바꾸는 진행 중 브랜치·기준 설계 변경 요청 반영 여부), 알릴 사람 |
| Skill (명령) | `/clvs-salesforce:status-report` | 진행 현황 보고(주간 고객용·내부) → docs/status/. 문서·git 이력만 읽는다 (0.15.0) |
| Skill (명령) | `/clvs-salesforce:handover` | 운영 매뉴얼(`매뉴얼`, 고객 운영팀용), 유지보수 인수인계서와 구축 인력 계정·실행 사용자 읽기 전용 점검(`인수인계 [--target-org]`, CLVS 유지보수 담당자용, 0.16.0), 정기 릴리스·분기 읽기 전용 점검(`점검`) → docs/handover/ (0.15.0) |
| Skill (명령) | `/clvs-salesforce:inquiry` | 유지보수 문의 → docs/sm/. 모드: `접수`(근거 조사·판단·고객 답변 초안) / `갱신` / `전환`(결함 DEF 등록, REQ·CR 은 req-analysis 입력 준비) / `상태` / `현황`(월간 유지보수 보고) (0.17.0) |
| Skill (명령) | `/clvs-salesforce:user-training` | 고객 전달용 사용자 교육자료(PPT, 회사 양식) → docs/training/. 모드: `구성` / `캡쳐`(Sandbox, Playwright) / `생성` / `갱신` |
| Skill (명령) | `/clvs-salesforce:test-scenario` | SIT·UAT 시나리오·회차 기록·결함 원장·현황 보고 → docs/test/. 모드: `작성` / `회차`(재테스트·회귀 포함) / `결과` / `결함` / `현황`(종료 기준 G5·G6 판단 초안) (0.14.0) |
| Skill (명령) | `/clvs-salesforce:data-migration` | 데이터 이관 계획·매핑·대사·리허설 기록 → docs/data-migration/, 변환 스크립트 → scripts/migration/. 이관 도구 `scripts/migration.js`(값을 출력하지 않는 CSV 프로파일·코드값·오류 유형). 모드: `계획` / `매핑` / `검증` / `리허설` (0.14.0) |
| Skill (명령) | `/clvs-salesforce:org-onboard` | 신규 고객사 Org 조사 → docs/org/overview.md. 기존 공통 프레임워크·CLVS Core 이름 충돌 확인, UI 테마(SLDS 2 Cosmos / SLDS 1)·Dark mode (사람 확인) |
| Subagent | sf-architect | 설계 판단. Architect Decision Guide(자동화 밀도·진입점), Permission Set 중심 권한, Named Credential, API 버전 영향. 표준 skill 4개(flow·apex·metadata-naming·security)를 미리 넣는다(`skills`, 0.22.0) |
| Subagent | sf-code-reviewer | 코드 리뷰. CLVS 표준 + CLVS Core 사용 + API 67.0 실행 모드, 연동 보안, Code Analyzer 결과 반영. 표준 skill 5개를 모두 미리 넣는다(`skills`, 0.22.0) |
| Subagent | sf-test-engineer | 테스트 작성·실행. 권한 시나리오(System.runAs + Permission Set), 배포 테스트 레벨별 커버리지. 표준 skill 2개(apex·lwc)를 미리 넣고 `apex-test/references/testing-patterns.md` 를 읽는다(0.22.0) |
| Hook | session-context | 세션 시작 시 플러그인 버전·로드 위치, 기본 Org·운영 분류, sourceApiVersion 기준 Apex 실행 모드, **개발 전 표준 skill 로드** 안내. 0.15.0: Node 20 미만·sf 없음 경고, CLVS Core 설치 상태, 저장 시 자동 배포, git 브랜치·커밋 형식. 0.18.0: 프로젝트 단계(`phase`) — 유지보수면 inquiry·hotfix 안내, 미결·긴급·기한 지난 문의, 인수인계서 §10 만료, 정기 릴리스 점검 시기. 0.21.1: 안내를 만들다 오류가 나면 최소 안내와 오류 한 줄을 내고 세션은 계속된다. 0.21.2: 권한 모드가 `bypassPermissions` 면 확인 창 기반 보호가 꺼진다고 경고(compact 때도) |
| Hook | guard-sf-org | Bash·PowerShell 명령 실행 전. 운영 Org 쓰기 차단, --target-org 강제, 미분류 Org·오등록 alias 차단, 인증정보 출력·인증 파일·교육 캡쳐 세션 파일 접근 차단, 비운영 삭제 배포·하네스 설정 변경·개인정보 Org 레코드 조회·이관 데이터 파일 읽기·보호 브랜치 push 는 사람 확인, 운영 레코드 내보내기·커밋 메시지 형식 위반·강제 push 차단. 셸 래핑·스크립트 파일 내용·대상 Org 환경변수까지 해석, 검사 실패 시 통과시키지 않음 (아래 "Org 보호") |
| Hook | guard-config-edit | Write·Edit 전. 플러그인 내장본 편집 차단, `.claude/clvs.json` 의 Org 분류·보안·hook 설정 변경과 `.claude/settings*.json` 편집은 사람 확인. 요구사항 원문(raw/) 본문 변경 차단, 설치된 CLVS Core 파일·삭제 배포 목록·저장 시 자동 배포 켜기는 사람 확인 (0.13.0) |
| Hook | guard-shared-docs | 0.19.0: `feature/*`·`fix/*` 브랜치에서 기준 설계 파일(`requests/` 제외)을 Write·Edit 하면 사람 확인. `hooks.sharedDocCheck: false` 로 끈다 |
| Hook | guard-mcp | MCP 도구 실행 전. `.claude/clvs.json` `security.allowedMcpServers` 에 없는 MCP 서버의 도구는 사람 확인 — Salesforce MCP 는 guard-sf-org 를 거치지 않는다 (0.13.0) |
| Hook | check-apex-edit | Apex 저장 직후 표준 점검. **수정 필요**(작업 차단)와 **확인 권장**(안내만) 두 단계 |
| Hook | check-metadata-edit | 권한·공유 메타데이터 저장 직후 점검 (바뀐 블록만). Profile 권한 추가·고위험 시스템 권한은 차단, OWD 변경·전체 공유는 확인 권장 |
| Hook | check-flow-edit | Flow 저장 직후 점검 (Edit 는 바뀐 요소만). Fault Path 누락·Loop 안 Get/DML·하드코딩 Id·Process Builder 는 차단, Common_AL_LogError 미연결·Entry Condition·명명·Description 은 확인 권장 |
| Hook | check-lwc-edit | LWC 저장 직후 점검 (Edit 는 바뀐 줄만). 하드코딩 Id·Org URL·eval 은 차단, console.log·한글 문구·Apex 오류 처리·c/ldsUtils 미사용·innerHTML·접근성·Experience Cloud 노출·SLDS 2(CSS 고정 색상·크기, SLDS 1 token 단독, `.slds-*` 덮어쓰기, `!important`, 인라인 style, blueprint 마크업)는 확인 권장 |

### 한국어로 요청하기 (0.21.3)

명령(`/clvs-salesforce:…`)을 외우지 않아도 된다. 아래 skill 은 Claude 가 요청 문장과 SKILL.md 의 `description`·`when_to_use` 를 보고 스스로 불러온다. 명령은 특정 skill 을 확실히 쓰고 싶을 때만 쓴다.

| 이렇게 말하면 | 실행되는 skill |
| --- | --- |
| "이 미팅 메모로 요구사항 분석해줘", "고객 회신 반영해줘", "변경 요청 영향 분석해줘", "다음 미팅 질문지 만들어줘" | req-analysis |
| "기준 설계 만들어줘", "REQ-SAL-001 설계서 써줘", "ERP 인터페이스 정의서 써줘", "이 필드 바꾸면 영향 어디까지야" | design-doc |
| "테스트 클래스 만들고 돌려줘", "커버리지 85% 넘겨줘" | apex-test |
| "PR 만들어줘", "PR 올리기 전에 점검해줘" | pr |
| "배포 이력서 만들어줘", "오픈(Cutover) 계획 세워줘" | release-note |
| "SIT 시나리오 써줘", "결함 등록해줘", "테스트 현황 알려줘" | test-scenario |
| "이관 계획 세워줘", "이 CSV 매핑해줘", "적재 건수 대사해줘" | data-migration |
| "주간 보고 만들어줘" | status-report |
| "운영 매뉴얼 만들어줘", "유지보수 인수인계서 써줘" | handover |
| "고객 문의 들어왔어 접수해줘", "월간 유지보수 보고 만들어줘" | inquiry |

**명령으로만 실행하는 skill** (`disable-model-invocation: true` — Org 를 조사·변경하거나 결과물이 크다): `org-onboard`, `core-setup`, `deploy-check`, `security-audit`, `screen-design`, `user-training`. 이 skill 의 설명은 Claude 컨텍스트에 들어가지 않으므로, 자연어로 요청하면 Claude 가 명령을 안내한다(템플릿 0.22.6 CLAUDE.md "작업 원칙").

- 상태를 바꾸는 지시(`확정`, CR `승인`, 결함 종료 등)는 skill 이 아니라 사람의 결정이다. "PL 지시야, … 확정으로 바꿔줘" 처럼 분명히 말한다.
- 접두어 없이 `/req-analysis` 처럼 짧게 불러도 되는지는 Claude Code 버전에 따라 다를 수 있다 (파일럿 확인).
- `when_to_use` 를 넣을 때는 `description` 과 합쳐 1,536자 이하로 쓴다 (`scripts/validate.sh` 가 확인). 값은 작은따옴표로 감싼 한 줄로 쓴다.

### 요구사항 관리 흐름

고객사 프로젝트 템플릿 0.6.0 이상의 `docs/requirements/` 구조(원문 `raw/`, 목록 README의 상태·CR 표)를 전제로 한다. 기준 설계는 템플릿 0.7.0 의 `docs/design/README.md` 안내를 따른다.

| 시점 | 명령 | 결과 |
| --- | --- | --- |
| 미팅 전 | `/clvs-salesforce:req-analysis 질문지 [영역]` | 미회신 질문·검토중 CR·보류 항목·기준 설계 미결을 REQ별로 정리 |
| 미팅 당일 | 원문을 `docs/requirements/raw/` 에 저장 → `/clvs-salesforce:req-analysis <원문>` | 분석 문서(구성요소 후보 포함), README 행(`고객확인중`/`분석완료`) |
| 고객 회신 | `/clvs-salesforce:req-analysis 회신 <분석 문서 또는 REQ-ID>` | 같은 분석 문서 갱신, 회신이 끝나면 `분석완료` |
| PL 확정(G2) | 사용자 지시로 상태 `확정` | 설계 착수 가능 |
| 구조 정리 | `/clvs-salesforce:design-doc 기준 [영역]` | `docs/design/baseline/` — 객체 목록·ERD, Data Model Master, 자동화 인벤토리, 권한 매트릭스, REQ 추적표, 충돌·미결 |
| 기준 확정(G3) | PL 지시 → `/clvs-salesforce:design-doc 기준 확정` | 행 상태 `확정`, 기준 버전 v1.0 |
| 기능 설계 | `/clvs-salesforce:design-doc REQ-...` | `확정` 인 REQ만 설계 (`설계완료`). 기준 설계 행을 가져다 쓰고, 없는 구성요소는 기준 설계에 추가 |
| 커스텀 화면 | `/clvs-salesforce:screen-design REQ-...` → 고객 리뷰 → PL 지시 `screen-design 결정 REQ-... <안>` | `docs/design/screens/<REQ-ID>/` brief·시안 기록, Design artifact, 설계서 §4.1 컴포넌트 분해 |
| 범위 합의 후 변경 | `/clvs-salesforce:req-analysis CR <원문>` | CR 분석 문서(추적표 기준 영향 REQ 포함), CR 표 `검토중`. 승인되면 대상 REQ `확정` → 기준 설계·설계서 갱신 |
| 영향 확인 | `/clvs-salesforce:design-doc 추적 <REQ-ID 또는 API Name>` | 구성요소를 같이 쓰는 REQ, 설계서, 메타데이터, 개발 이력 |
| 처음 도입 | `/clvs-salesforce:req-analysis 이관 <csv>` | 매핑 확인 후 기존 목록을 REQ로 이관 |

- 모든 REQ와 확인 질문에는 원문 파일과 위치를 출처로 단다. 원문에 없는 조건은 "가정"으로 적고 확인 질문으로 돌린다.
- skill이 붙이는 상태는 REQ `고객확인중`·`분석완료`·`설계완료`, CR `검토중`, 기준 설계 행 `잠정`·`설계`·`변경중` 뿐이다. 나머지는 사용자 지시로만 바꾼다 (템플릿 `docs/roles.md` §4).
- 기준 설계가 객체·필드·자동화 진입점·권한의 단일 원장이다. 요구사항 문서는 "무엇을 원하는가" 순서로 두고, 구조는 REQ-ID로 연결된 기준 설계에서 객체 기준으로 본다.

### 표준 skill 적용 방식

| 시점 | 동작 |
| --- | --- |
| 세션 시작 | session-context 가 표준 skill(`user-invocable: false` + `paths`)의 이름·경로·SKILL.md 위치를 Claude에게 알리고, 해당 경로의 파일을 만들거나 고치기 **전에** 먼저 불러오게 한다 |
| 파일 작업 | `paths` 에 맞는 파일을 다루면 Claude Code가 skill을 자동 로드한다 |
| 저장 직후 | check-apex-edit · check-flow-edit · check-lwc-edit · check-metadata-edit 가 표준 위반을 돌려줘 바로 고치게 한다 |

- 세션 시작 안내가 필요한 이유: `paths` 자동 로드는 매칭 파일을 다룰 때 일어나므로, 아직 없는 파일을 새로 만드는 첫 작성에는 표준이 늦게 들어올 수 있다.
- 표준 skill은 사람이 `/` 명령으로 부를 수 없다. 개발자는 "REQ-SAL-001 설계서대로 개발해줘" 처럼 요청하면 된다.
- 새 표준 skill을 추가할 때 frontmatter 에 `user-invocable: false` 와 `paths` 를 넣으면 session-context 안내에 자동으로 포함된다.

### CLVS Core

거의 모든 프로젝트에서 같은 방식으로 써야 하는 공통 Apex·Flow·LWC 구성요소다. 표준 skill이 이 이름들을 전제로 쓰여 있어, 프로젝트마다 Claude가 즉석에서 다시 만들면 프로젝트·세션마다 구현이 달라진다. 검증된 원본을 플러그인에 두고 PL이 `/clvs-salesforce:core-setup` 으로 고객사 프로젝트 `force-app/` 에 복사한다. 복사한 뒤에는 그 프로젝트의 소스다 (고객사 Org에 배포되는 납품물).

| id | 구성 | 필요 |
| --- | --- | --- |
| `trigger-handler` | `TriggerHandler`(+Test) — 이벤트 분기, Handler별·전체 우회, 재귀 깊이 한도, `isChanged()` / Custom Permission `Bypass_Triggers` / `PS_TriggerBypass` | — |
| `logger` | `Logger`(+Test) → `SystemLogEvent__e`(Publish Immediately, 롤백돼도 남음) → `SystemLogEventTrigger` → `SystemLog__c` / `SystemLogPurgeBatch`(+Test) / `PS_LogViewer` | — |
| `error-handling` | `BusinessException`, `ControllerErrorHandler`(+Test), Label `Core_UnexpectedError`·`Core_NoAccess` | logger |
| `flow-logging` | `FlowLogAction`(+Test), Subflow `Common_AL_LogError` | logger |
| `test-data` | `TestDataFactory`(+Test) — 설치 후 프로젝트 소유, 갱신 때 덮어쓰지 않음 | — |
| `lwc-utils` | `c/ldsUtils` — `reduceErrors`, `showErrorToast`, `showSuccessToast` + Jest, Label `Core_ErrorTitle`·`Core_SuccessTitle` | — |

- Core 버전은 플러그인 버전과 따로 간다(`skills/core-setup/assets/manifest.json` 의 `version`, 현재 1.0.0). 고객사 프로젝트에 설치한 버전과 구성요소는 `.claude/clvs.json` 의 `core` 에 기록된다.
- 복사·비교는 `scripts/core.js` 가 한다 (Claude가 코드를 옮겨 적지 않는다). 프로젝트에 다른 내용의 같은 파일이 있으면 그 구성요소를 통째로 건너뛰고, 공백·CRLF 차이는 같음으로 본다. Custom Label 은 없는 것만 추가한다.
- 고객사가 같은 역할의 프레임워크(Kevin O'Hara TriggerHandler, fflib, Nebula Logger 등)를 이미 쓰면 그 구성요소는 설치하지 않고 `client-conventions.md` 에 매핑을 적는다. `org-onboard` 와 `core-setup 점검` 이 Org에서 같은 이름·비슷한 프레임워크를 찾는다.
- 자산은 `.template` 접미사(LWC Jest 테스트) 덕분에 내장본(`.claude/skills/`) 안에서 고객사 `npm run test:unit` 에 잡히지 않는다. Code Analyzer 는 `code-analyzer.yml` 의 `.claude/**` 제외로 내장본을 분석하지 않는다.
- Core 를 바꿀 때: 자산 수정 → `manifest.json` version 올림(PATCH: 버그 수정 / MINOR: 기능·구성요소 추가 / MAJOR: 사용 코드가 바뀌어야 하는 변경) → `tests/core.test.js` → Org 검증(아래) → 플러그인 버전·CHANGELOG 의 "CLVS Core" 항목.
- Org 검증(하네스 오너, Core 변경 시): 빈 Developer Edition 또는 Sandbox 에 `install all` → `deploy` 출력 명령으로 배포 → Core 테스트 전부 통과·클래스별 85% → `sf code-analyzer run` High 0건.

### check-apex-edit 점검 항목

| 단계 | 항목 |
| --- | --- |
| 수정 필요 | Trigger 안 로직, 루프 안 SOQL/DML, 하드코딩 Record Id · Org URL · setEndpoint URL, sharing 선언 누락, 빈 catch, API 67.0+ 의 `WITH SECURITY_ENFORCED`, `testMethod`, SeeAllData, Assert 없는 테스트, -meta.xml 누락 |
| 확인 권장 | API 66.0 이하의 `WITH SECURITY_ENFORCED`, API 67.0+ system mode 사유 주석 누락, `without sharing` 사유 주석 누락, `@future`, `System.debug`, 문자열 연결 동적 SOQL |

- apiVersion 은 `<파일>-meta.xml` → `sfdx-project.json` 의 `sourceApiVersion` 순으로 판단한다.
- `.claude/clvs.json` 의 `hooks.apexCheck: false` 는 hook 전체, `hooks.apexWarnings: false` 는 확인 권장만 끈다.
- 정식 검사는 프로젝트 템플릿의 `code-analyzer.yml`(같은 기준을 PMD·regex 규칙으로 구현)로 `sf code-analyzer run` 한다.

### check-flow-edit · check-lwc-edit 점검 항목

| Hook | 단계 | 항목 |
| --- | --- | --- |
| check-flow-edit | 수정 필요 | DML(Create/Update/Delete Records)·Get Records·Action 요소의 Fault Path 누락, Loop 안 Get/Create/Update/Delete Records, 하드코딩 Record Id(`stringValue`·수식), Process Builder(`processType` Workflow) 신규·수정 |
| check-flow-edit | 확인 권장 | Fault Path 가 `Common_AL_LogError`(또는 `FlowLogAction`)로 3단계 안에 이어지지 않음, Record-Triggered Flow 의 Entry Condition 없음, API Name `<Object>_<Type>_<Purpose>` 위반·Type 코드(BS·AS·SCR·SCH·AL)와 Flow 종류 불일치, Flow·DML/Action 요소 Description 없음 |
| check-lwc-edit | 수정 필요 | JS 문자열의 하드코딩 Record Id·Salesforce Org URL, `eval()`·`new Function()` |
| check-lwc-edit | 확인 권장 | `console.log/debug/info/trace`, 화면 문구 한글 하드코딩(JS 문자열·HTML 텍스트·속성 → Custom Label), imperative Apex 호출에 catch 없음, `error.body.message`·`ShowToastEvent` 직접 사용(→ `c/ldsUtils`), `innerHTML`·`insertAdjacentHTML`·`lwc:dom="manual"`, HTML 기본 입력 요소(→ Base Components), `lightning-input` 류 `label`·아이콘 `alternative-text` 누락, js-meta.xml 의 Experience Cloud(`lightningCommunity__*`) 노출, 0.21.0 SLDS 2 — `.css` 의 고정 색상(#hex·rgb·hsl·색 이름)·고정 크기(font-size·margin·padding·gap·border-radius·box-shadow 의 px/rem, font-family), `var(--lwc-*)` 단독 사용, `.slds-*` 선택자, `!important`, HTML 인라인 style 고정 값, blueprint 클래스(`slds-card`·`slds-button`·`slds-table`·`slds-modal` 등 → Base Component). `var(--slds-…, <fallback>)` 의 fallback 은 지적하지 않는다 |

- Edit·MultiEdit 는 바뀐 부분만 본다 (Flow 는 `new_string` 과 겹치는 요소, LWC 는 바뀐 줄). Org 에서 retrieve 한 기존 Flow·컴포넌트를 매번 지적하지 않기 위해서다. Flow 의 Description·명명·Entry Condition·Process Builder 는 Write(새로 쓰기) 때만 본다.
- 제외: LWC Jest 테스트(`__tests__/`, `*.test.js`), CLVS Core `c/ldsUtils`. Core Subflow `Common_AL_LogError` 는 Fault Path 연결 확인과 Flow 전체 항목을 보지 않는다.
- `.claude/clvs.json`: `hooks.flowCheck`·`hooks.lwcCheck: false` 는 hook 전체, `hooks.flowWarnings`·`hooks.lwcWarnings: false` 는 확인 권장만 끈다.
- 정식 검사는 `sf code-analyzer run --rule-selector flow`(Flow Scanner)와 `npm run lint`·`npm run test:unit` 이다.

### 권한·보안

| 단계 | 구성 | 하는 일 |
| --- | --- | --- |
| 설계 | `design-doc 기준` → `baseline/security.md` | OWD, Role, PS·PSG, 객체·필드 권한, Sharing Rule 결정 (G3) |
| 개발 | `clvs-security-standards` (자동) | 기준 설계대로 PS·PSG·Sharing Rule 메타데이터 작성 |
| 저장 직후 | `check-metadata-edit` | 아래 점검 항목 |
| 배포 전 | `deploy-check` 3단계 | 권한·공유 변경 목록, 신규 필드 FLS 누락, OWD 재계산 |
| 점검 | `security-audit` | 기준 설계와 Org 대조, 고위험 권한, Guest, Health Check (운영 배포 전 G6, 정기 점검) |

check-metadata-edit 점검 항목 — Edit·MultiEdit 는 바뀐 XML 블록만, Write 는 파일 전체를 본다. Org에서 retrieve 한 Profile 의 기존 권한은 지적하지 않는다.

| 단계 | 항목 |
| --- | --- |
| 수정 필요 | Profile 에 객체 권한·필드 권한 추가, Permission Set 에 고위험 시스템 권한(`ModifyAllData`, `ViewAllData`, `ManageUsers`, `AuthorApex`, `CustomizeApplication`, `ModifyMetadata` 등) — `security.privilegedPermissionSets` 에 등록된 PS 제외 |
| 확인 권장 | Profile 시스템 권한, PS 주의 권한(`ApiEnabled`, `ViewSetup`, `ExportReport` 등), 객체 View All/Modify All, OWD 변경, 신규 객체 Public Read/Write, 전체 내부 사용자·Guest·포털 대상 Sharing Rule |

- `.claude/clvs.json`: `hooks.metadataCheck: false` 는 hook 전체, `hooks.metadataWarnings: false` 는 확인 권장만 끈다. `security.privilegedPermissionSets` 는 고위험 권한을 허용할 관리자 PS, `security.allowProfilePermissions: true` 는 Profile 객체·필드 권한을 확인 권장으로 낮춘다(레거시 Profile 중심 Org, ADR 필요).

### 사용자 교육자료

개발이 끝난 기능(REQ `테스트완료`·`배포완료`)을 기준 설계·설계서·변경 이력서로 정리해 고객 전달용 PPT를 만든다. 회사 교육자료 양식(표지 → 목차 → 섹션 속지 → 화면 캡쳐 + 오른쪽 사용 방법 상자 → Thank you)은 `skills/user-training/templates/training-template.pptx` 에 있다.

| 시점 | 명령 | 결과 |
| --- | --- | --- |
| UAT 준비 | `/clvs-salesforce:user-training 구성 [영역 / 역할]` | `docs/training/<deck>/outline.yaml` — 역할 × 업무 프로세스 단위 슬라이드, 설명 문구, 캡쳐 목록(자동/수동) |
| 캡쳐 | 개발자가 `capture_shots.py --login <역할>` 1회 → `/clvs-salesforce:user-training 캡쳐` | Sandbox 화면 `shots/*.png`, 강조 위치 `*.marks.json`, 수동 캡쳐 목록 |
| 생성 | `/clvs-salesforce:user-training 생성 [--role 역할]` | `.pptx` (강조 박스·번호는 PPT 도형으로 올라가 직접 고칠 수 있다), 캡쳐 필요 목록 |
| CR·재배포 후 | `/clvs-salesforce:user-training 갱신 <REQ-ID / CR-ID>` | 해당 슬라이드만 다시 구성·캡쳐, 버전·이력 |

- outline.yaml 이 원본이고 PPT는 생성물이다. 문구는 화면 Label 그대로, REQ-ID는 슬라이드 노트에만 넣는다.
- 캡쳐는 `.claude/clvs.json` `training.org`(비운영 등록 필수)와 Sandbox 도메인 `training.baseUrl` 에서만 한다. 로그인·MFA는 사람이 브라우저 창에서 직접 하고, 세션은 `reports/training-auth/` 에만 저장된다. 이 세션 파일(Salesforce 세션 쿠키)은 Claude 세션에서 읽을 수 없다 — Bash·PowerShell 은 guard-sf-org 가, Read 도구는 템플릿 0.13.0 의 settings deny 가 막는다. 저장·삭제·제출·승인·발송 버튼 클릭은 스크립트가 거부한다.
- 로그인·MFA·메일·외부 시스템 화면처럼 자동 캡쳐가 어려운 화면은 `manual: true` 로 두고 사람이 캡쳐한다. 이미지가 없으면 PPT에 "캡쳐 필요" 자리표시가 들어가고, 고객 전달본은 `--strict` 로 0건을 확인한다.

### 통합·인수 테스트와 결함 (0.14.0)

기능 설계가 확정(G3)된 영역부터 업무 흐름 단위 시나리오를 만들고, 회차마다 결과·결함을 `docs/test/` 에 남긴다. SIT 종료는 UAT 반영(G5), UAT 종료는 운영 배포(G6)의 조건이다 (기준 기본값은 템플릿 `docs/test/README.md` §2).

| 시점 | 명령 | 결과 |
| --- | --- | --- |
| 기능 설계 확정 후 | `/clvs-salesforce:test-scenario 작성 <영역 / REQ-ID>` | `scenarios/<영역>.md` — 설계서 §8·자동화 인벤토리·권한 매트릭스로 만든 업무 흐름 시나리오(정상·예외·권한, SIT 는 대량·배치·연동·알림), 테스트 데이터(가상)·수행 역할, 미커버 REQ |
| 회차 시작 | `/clvs-salesforce:test-scenario 회차 <SIT / UAT> [재테스트]` | `runs/<날짜>_<단계>-<회차>.md` — 배포 기준, 범위(재테스트는 조치완료 결함 + DEF 커밋이 바꾼 구성요소의 REQ 시나리오) |
| 수행 중 | `/clvs-salesforce:test-scenario 결과 <회차 파일>` | Step 결과 반영, Fail → 결함 `등록` 초안, 재테스트 Pass/Fail → 종료·재오픈 제안 |
| 결함 | `/clvs-salesforce:test-scenario 결함 [내용 / DEF-ID 상태]` | `defects.md` — 심각도 제안, 재현 절차, 원인 분석 초안, 지시받은 상태 변경 이력 |
| 매일·게이트 전 | `/clvs-salesforce:test-scenario 현황 [SIT / UAT]` | `status/<날짜>_<단계>.md` — 수행률·통과율, 심각도 × 상태, 미종료 치명·높음, REQ 커버리지, 종료 기준 판단 초안 |

- Claude 가 붙이는 상태는 시나리오 `작성중`, 결함 `등록`, 회차 `진행중` 뿐이다. 심각도 확정·결함 종결·종료 판단은 사람(PL, UAT 는 PM·고객)이 한다. REQ 상태는 바꾸지 않는다.
- 시나리오·결함에는 가상 데이터만 쓰고, 증적은 위치만 남긴다.
- 결함 조치 커밋 `[REQ-SAL-001][DEF-012] 요약` → release-note 의 "결함 조치" 표, deploy-check 의 "테스트 현황" 행으로 이어진다.

### 데이터 이관 (0.14.0)

| 시점 | 명령 | 결과 |
| --- | --- | --- |
| 기준 설계 후 | `/clvs-salesforce:data-migration 계획` | `docs/data-migration/README.md` — 대상 객체, 로드 순서(부모→자식, 자기 참조 2차 update), 자동화·설정 영향과 조치(`PS_TriggerBypass`, Flow·Validation Rule 은 우회되지 않음, Duplicate Rule, 이메일, 공유 계산, 감사 필드), 사전·사후 작업, 회차·통과 기준 |
| 원천 추출 수령 | `/clvs-salesforce:data-migration 매핑 <Object> [원천 csv]` | `mapping/<순번>_<Object>.md` — 값 없는 프로파일, 필드 매핑(길이 초과·추정 표시), 코드값 매핑, 관계·Owner·Record Type, 집계 대사 쿼리 / `scripts/migration/<순번>_<Object>.js` 변환 스크립트 |
| 리허설 | `/clvs-salesforce:data-migration 리허설 [회차] --target-org <alias>` | `rehearsals/<날짜>_<회차>.md` — 사전 작업 → 적재(`upsert bulk --line-ending LF`) → 대사 → 거부·실패 유형 → 사후 작업 → 소요 시간·운영 예상 |
| 적재 후 | `/clvs-salesforce:data-migration 검증 <Object / 전체> --target-org <alias>` | 원천 건수 대 `COUNT()`·`SUM()`·`GROUP BY` 집계, 실패 파일 오류 유형 |

- 원천·적재·결과 CSV 는 `migration-data/`(커밋하지 않음)에 둔다. Claude 는 그 내용을 열지 않는다 — Read 는 템플릿 0.15.0 settings 의 ask, 셸 명령은 guard-sf-org 가 확인 창으로 돌리고, 이관 도구(`node .claude/skills/clvs-salesforce/skills/data-migration/scripts/migration.js profile|count|values|errors`)만 확인 없이 통과시킨다.
- `migration.js`: CSV 를 스트리밍으로 읽고(따옴표 안 줄바꿈, BOM, CRLF, `--encoding euc-kr`·`cp949`), 컬럼별 채움률·고유값 수·최대 길이·값 형태(정수·날짜·YYYYMMDD·전화번호·이메일 등)·코드성·개인정보 추정만 출력한다. `values` 는 고유값 50개 이하 코드 컬럼만, 개인정보로 추정되는 이름의 컬럼은 `--allow-flagged` 없이 거부하고 이메일·전화·주민번호 형태 값은 가린다. `errors` 는 실패 메시지의 값·이메일·Id 를 가리고 유형별로 센다. 변환 스크립트는 이 파일을 모듈로 불러 `readCsv`·`createCsvWriter`(UTF-8, LF)·`fmt.date/datetime/bool/number`·`mapCode` 를 쓴다.
- 적재는 비운영 Org 에서 사용자가 지시할 때만 (템플릿 settings 의 `sf data upsert/import` ask). 운영 Org 적재는 guard 가 차단하고, 운영 이관은 배포 담당자가 최종 리허설 기록의 절차대로 한다. 대상 필드는 기준 설계가 원장이며 External ID(`LegacyId__c`)가 없으면 "기준 설계 반영 필요"로 올린다.

### 형상 관리 · 오픈 · 연동 · 운영 (0.15.0)

| 시점 | 명령 | 결과 |
| --- | --- | --- |
| 연동 상대와 협의 | `/clvs-salesforce:design-doc 인터페이스 IF-ERP-001` | `docs/design/interfaces/IF-ERP-001.md` — 필드·코드 매핑(기준 설계 API Name), 페이로드 예시(가상), 오류·재처리·멱등성, 전환 절차 |
| 개발 중 커밋 | (guard-sf-org) | `[REQ-SAL-001] 요약` 형식이 아니면 차단, 강제 push 차단, 보호 브랜치 push·커밋은 확인 |
| PR 전 | `/clvs-salesforce:pr` | `reports/pr/<브랜치>.md` — 커밋 형식, REQ·DEF 연결, 게이트 체크리스트. GitHub CI(템플릿 `.github/workflows/clvs-pr.yml`)가 같은 커밋 검사·Code Analyzer·(설정 시) validate |
| 첫 오픈 준비 | `/clvs-salesforce:release-note 오픈 2026-12-01` | `docs/release/cutover-2026-12-01.md` — Go/No-go 기준과 근거, D-14~D+3 일정표, Point of no return, 롤백 |
| 매주 | `/clvs-salesforce:status-report 주간` | `docs/status/<날짜>_주간.md` — 고객 결정·회신 필요, 상태별 건수, 결함·이관, 리스크 |
| 안정화 종료 · 정기 릴리스 전 | `/clvs-salesforce:handover 매뉴얼` / `인수인계 --target-org <운영 alias>` / `점검 --target-org <alias>` | 운영 매뉴얼, 유지보수 인수인계서(미결 사항·결정 이력·예상 문의·계정 회수 계획), 읽기 전용 점검 결과 |
| 고객 문의 · 매월 | `/clvs-salesforce:inquiry 접수 <문의>` / `전환 INQ-012 결함` / `현황 2026-12` | `docs/sm/inquiries/INQ-012.md`(근거·판단·답변 초안), 결함 원장 등록, 월간 보고 `docs/sm/reports/` |

- 브랜치 전략·커밋 형식·태그 규칙은 템플릿 `docs/git-workflow.md`, 보호 브랜치·브랜치별 Org·커밋 정규식은 `.claude/clvs.json` `git`(바꾸면 guard-config-edit 확인 창). `hooks.gitCheck: false` 로 Git 규칙을 끈다.
- PR 머지·GitHub 보호 설정은 사람이 한다. pr skill 은 `gh pr merge` 를 실행하지 않는다.

## 설치 (프로젝트 내장)

마켓플레이스에 올리지 않고 **고객사 프로젝트에 이 폴더를 그대로 넣어** 쓴다. Claude Code는 `.claude/skills/` 아래에서 `.claude-plugin/plugin.json` 이 있는 폴더를 플러그인(`clvs-salesforce@skills-dir`)으로 자동 로드한다.

```
<고객사 SFDX 프로젝트>/.claude/skills/clvs-salesforce/   ← 이 폴더 내용 (tests/ 제외)
```

- 넣는 방법: 프로젝트 템플릿의 `scripts/sync-clvs-plugin.ps1` (또는 `.sh`) 을 PL이 실행하고 커밋한다. 개발자는 git pull 만 하면 된다. 템플릿 0.16.0 부터 sync 가 원본 버전·커밋 SHA 를 `.claude/skills/clvs-salesforce/SOURCE` 에 남기고, 낮은 버전으로 덮어쓰거나 원본에 커밋하지 않은 변경이 있으면 확인을 받는다.
- 로드 조건: VS Code에서 **SFDX 프로젝트 루트**를 열고 폴더 신뢰(trust)를 승인해야 한다. 하위 폴더에서 세션을 시작하면 로드되지 않는다.
- 확인: 세션 시작 시 `[CLVS Salesforce Harness] clvs-salesforce <버전> (프로젝트 내장)` 메시지가 보이면 정상이다. 다른 위치(마켓플레이스 설치본, `~/.claude/skills/` 복사본)의 다른 버전이 로드되면 같은 자리에 경고가 뜬다.
- 내장본(`.claude/skills/clvs-salesforce/`)은 직접 고치지 않는다. 수정은 이 저장소에서 하고 버전을 올린 뒤 sync 로 반영한다. Claude 세션의 편집은 guard-config-edit 가 막는다.
- 플러그인을 sync 해도 프로젝트 `force-app/` 의 CLVS Core 는 바뀌지 않는다. Core 버전이 올라갔으면 PL이 `/clvs-salesforce:core-setup 갱신` 으로 반영 여부를 정한다.

## 요구 사항

- Claude Code **2.1.295 이상** (0.12.0 — guard hook 의 `onFailure: "block"`. 이보다 낮으면 hook 이 실패했을 때 명령이 그대로 실행된다), Salesforce CLI(`sf`) 최신 버전, Node.js 20 이상 (sf CLI npm 설치 요구 사항. hook 스크립트는 Node.js 표준 모듈만 쓴다. `node` 가 PATH 에 없으면 guard hook 이 실행되지 못해 Bash·PowerShell 명령이 모두 막힌다)
- Windows: Git for Windows(Git Bash)를 권장한다. 없으면 Claude Code 가 셸 명령을 PowerShell 도구로 실행한다. guard-sf-org 는 0.12.0 부터 두 도구를 모두 보지만, 템플릿 `.claude/settings.json` 의 권한 규칙은 0.13.0 부터 `PowerShell(...)` 도 들어 있다
- Code Analyzer v5(`sf plugins install @salesforce/plugin-code-analyzer`): PMD·CPD 엔진은 **JDK 11+**, Flow Scanner 엔진은 **Python 3.10+**
- 고객사 프로젝트에 `.claude/clvs.json` (Org 분류). 프로젝트 템플릿에 포함되어 있다. 0.10.0 의 운영 Org 식별자(`orgs.productionDomains`·`productionOrgIds`)와 `hooks.verifyOrgs` 는 템플릿 0.11.0, 0.11.0 의 `orgs.personalData`·`security.nonPersonalObjects`·`hooks.personalDataCheck`·`flowCheck`·`flowWarnings`·`lwcCheck`·`lwcWarnings` 는 템플릿 0.12.0 에 있다 (없어도 동작한다. 운영 Org 는 personalData 에 넣지 않아도 대상이다). 0.12.0 은 템플릿 0.13.0 의 settings.json(PowerShell 권한 규칙, 캡쳐 세션 Read 차단)과 함께 쓴다. 0.13.0 의 `security.allowedMcpServers`·`hooks.mcpCheck`·`hooks.protectedFiles` 와 `.vscode/settings.json` 은 템플릿 0.14.0 에 있다 (없으면 모든 MCP 도구에 확인 창이 뜨고, 보호 파일 점검은 켜진 채 동작한다).
- req-analysis·design-doc 은 템플릿 0.6.0 의 `docs/requirements/README.md`(상태·CR 표)와 `docs/requirements/raw/` 를 전제로 한다. design-doc 기준 모드는 `docs/design/baseline/` 이 없으면 `templates/baseline/` 양식으로 새로 만든다.
- security-audit 은 템플릿 0.8.0 의 `docs/security/`, `.claude/rules/security.md`, `.claude/clvs.json` `security` 항목을 쓴다. 없어도 동작하지만 예외·관리자 PS 판단이 빠진다.
- user-training 은 Python 3.10+ 와 `python-pptx`·`pyyaml`·`pillow` 가 필요하다. 자동 캡쳐까지 하면 `playwright` 와 `python -m playwright install chromium`. 템플릿 0.9.0 의 `docs/training/README.md` 와 `.claude/clvs.json` `training` 항목을 쓴다 (없으면 생성만 가능하고 캡쳐는 안 된다).
- core-setup 은 템플릿 0.10.0 의 `.claude/clvs.json` `core` 항목과 `client-conventions.md` "CLVS Core" 줄을 쓴다. 없어도 설치는 되고 `core` 항목은 스크립트가 추가한다. Core 자산의 apiVersion 은 67.0 이다.
- pr·status-report·handover 와 guard 의 Git 규칙, release-note `오픈`, design-doc `인터페이스` 는 템플릿 0.16.0 의 `docs/git-workflow.md`·`.github/`·`.claude/clvs.json` `git`·`docs/release/README.md`·`docs/design/README.md` 를 쓴다. `git` 항목이 없으면 기본값(보호 브랜치 main·master·release·develop, 기본 커밋 형식)으로 동작한다. pr `생성` 은 GitHub CLI(`gh`) 로그인이 필요하다.
- test-scenario·data-migration 은 템플릿 0.15.0 의 `docs/test/`(README·defects.md)·`docs/data-migration/README.md`·`scripts/migration/`·`migration-data/` 와 `.gitignore`·settings(이관 데이터 Read ask)를 쓴다. 원장 파일이 없으면 skill 이 같은 형식으로 만들지만, `migration-data/` 를 `.gitignore` 에 넣는 것과 settings 의 Read ask 는 템플릿을 반영해야 생긴다. data-migration 의 자동화 우회는 CLVS Core `trigger-handler`(`PS_TriggerBypass`)를 전제로 하고, 고객사 프레임워크면 `client-conventions.md` 의 우회 방법을 쓴다.
- 단계 안내(0.18.0)는 템플릿 0.19.0 의 `.claude/clvs.json` `phase` 를 쓴다. 없으면 안내를 넣지 않는다. 유지보수 알림은 `docs/sm/README.md`(템플릿 0.18.0)와 `docs/handover/sm-handover.md`(handover `인수인계`) 표를 읽는다.
- screen-design 은 Claude Code 내장 `/design`(v2.1.265 이상 또는 desktop app 1.13576.0 이상), claude.ai Pro·Max·Team·Enterprise 계정(Enterprise 는 Owner 가 Design 템플릿을 켬)이 필요하다. 템플릿 0.22.0 의 `docs/design/screens/README.md`·`client-conventions.md` "화면 디자인" 을 쓴다 (없으면 skill 이 같은 양식으로 만들고, 시안 artifact 허용 여부를 처음 한 번 묻는다). deploy-check 의 SLDS Linter 는 npm 레지스트리 접근(`npx @salesforce-ux/slds-linter`)이 필요하다.

## Salesforce 공식 skill (0.22.0)

Salesforce 공식 skill 라이브러리(forcedotcom/sf-skills, Apache 2.0)의 skill 16개를 원래 이름으로 이 플러그인에 넣었다. 공식 Claude 플러그인(salesforce-development)은 설치하지 않는다 — 호스팅 MCP 서버를 기본으로 켜고, 사용 통계와 저장 시 자동 배포 hook 을 함께 가져오기 때문이다 (템플릿 `.claude/settings.json` 이 계속 꺼 둔다).

- 근거: Salesforce MCP 를 쓰지 않고 Agentforce 개발을 하지 않으면 추가 과금 요소가 없다는 확인(2026-11-30, 계획서 §3.1). 그래서 가져온 skill 은 MCP·`/headless/*` API·Agentforce 부분을 지우거나 sf CLI 절차로 바꿨다.
- 각 SKILL.md 맨 앞의 "CLVS 하네스에서 쓸 때" 절이 원본 지시보다 우선한다: CLVS 표준 skill(`clvs-*-standards`, `clvs-metadata-naming`)과 기준 설계, `--target-org <비운영 alias>`, 배포 점검은 `deploy-check`.
- frontmatter `description` 은 한국어 요약으로 바꿨다(skill 목록 예산 — 원본은 "CLVS 하네스에서 쓸 때" 절의 "원본 description" 줄). `allowed-tools`·`hooks` 는 지웠다(원본 platform-flexipage-generate 의 `allowed-tools: Bash Read Write` 는 그 turn 동안 모든 셸 명령·파일 쓰기를 확인 없이 허용한다). `scripts/validate.sh` 가 범위 없는 `allowed-tools`·공식 skill `hooks` 를 막는다.
- 출처·원본 커밋·CLVS 가 바꾼 내용은 skill 폴더의 `UPSTREAM.md`, 라이선스는 `LICENSE.txt` 에 있다. 원본이 바뀌면 저장소의 GitHub Actions `sf-skills-sync` 가 매주 다시 가져와 PR 을 연다. 원본 문구가 바뀌어 CLVS 수정을 적용하지 못하면 이슈로 알린다 (`docs/official-skill-gaps.md` §3.1).

| 영역 | skill | 함께 적용되는 CLVS 표준 |
| --- | --- | --- |
| 객체·필드 | platform-custom-object-generate, platform-custom-field-generate, platform-value-set-generate, platform-validation-rule-generate | clvs-metadata-naming, 기준 설계 `확정` 행 |
| 설정 데이터 구조 | platform-custom-metadata-type-generate, platform-custom-setting-generate | clvs-metadata-naming |
| 화면·앱 | platform-flexipage-generate, platform-custom-application-generate, platform-custom-tab-generate, platform-list-view-generate | clvs-metadata-naming, 커스텀 화면은 screen-design 시안 먼저 |
| 보고서 | platform-custom-report-type-generate, platform-report-generate | clvs-metadata-naming |
| 공유 | platform-sharing-owd-configure, platform-sharing-rules-generate | clvs-security-standards (OWD·공유 확장 순서, 삭제는 deploy-check 삭제 목록) |
| 디버그 로그 | platform-apex-logs-debug | clvs-apex-standards, 비운영 Org 에서만, 로그 파일을 저장소에 남기지 않음 |
| SOQL | platform-soql-query | clvs-apex-standards (`WITH USER_MODE`), 고객 레코드 대신 `SELECT COUNT()` |

**중복이라 가져오지 않은 것** (CLVS 쪽이 회사 표준이다): platform-apex-generate → `clvs-apex-standards`, platform-apex-test-generate·platform-apex-test-run → `apex-test`(모킹·비동기 패턴은 `apex-test/references/testing-patterns.md`), platform-permission-set-generate → `clvs-security-standards`(탭·앱 표시는 `references/permission-set-examples.md`), platform-manifest-generate → `deploy-check`.

**그 밖에 가져오지 않은 것**: `automation-flow-generate`(Flow XML 을 호스팅 MCP 파이프라인으로만 만들게 되어 있다 — Flow 는 clvs-flow-standards), MCP 의존 skill(metadata-grounding·discovery·lsp·headless-360), Org 를 직접 바꾸는 skill(data-manage·metadata-deploy·destructive-deploy·apex-anonymous-run), 환경·탐색용 skill. LWC 는 clvs-lwc-standards 를 쓴다.

파일럿에서 Claude 가 반복해서 틀리는 영역은 계속 `docs/official-skill-gaps.md` 에 기록한다.

## Org 보호 (guard-sf-org · guard-config-edit · guard-mcp)

운영 Org 판단은 권한 규칙(settings.json)이 아니라 hook 이 한다. 셸 권한 패턴은 인자 순서를 가리지 못해 `--target-org` 값으로 막을 수 없기 때문이다. guard-sf-org 는 Bash 도구와 PowerShell 도구(Git Bash 가 없는 Windows)를 같은 규칙으로 본다.

| 판단 | 대상 | 결과 |
| --- | --- | --- |
| 운영 Org 쓰기 | `deploy start/quick`, 데이터 변경, 권한 할당, 패키지 설치, 사용자·Sandbox 생성, Sandbox refresh, Agentforce 에이전트 생성·활성화, `sf api request rest`(GET 외)·`graphql`(mutation), 레거시 `force:*` 같은 명령 | 차단 (배포 담당자 `CLVS_PROD_WRITE=ask` 면 사람 확인) |
| 익명 Apex | `sf apex run` | 운영 차단, 비운영 사람 확인 |
| 대상 Org 누락·미분류 | Org 쓰기 명령에 `--target-org` 없음(환경변수 `SF_TARGET_ORG` 로 정해도 마찬가지) / clvs.json 미등록이고 `sf org list` 로도 판별 불가 | 차단 |
| alias 오등록 | clvs.json 에 비운영으로 등록된 alias 가 이 PC에서 sandbox 가 아닌 Org(또는 `productionDomains`·`productionOrgIds` 의 Org)를 가리킴 | 쓰기 차단, 레코드 조회는 운영 Org 기준 (0.12.0) |
| 대상 Org 가 변수 | `-o $ORG`, `--target-org %ORG%` (스크립트 안 포함) | 사람 확인 |
| 비운영 삭제 배포 | `--pre/--post-destructive-changes`, `--purge-on-delete` | 사람 확인 |
| 인증정보 | `sf org auth show-*`, `org display --verbose`, `org login sfdx-url`, `org generate password`, `org open --url-only`(`-r`), 홈 폴더 `~/.sf`·`~/.sfdx` 를 읽거나 복사하는 명령 | 차단 |
| 교육 캡쳐 세션 | `reports/training-auth/` 를 읽거나 옮기는 명령 (목록·존재 확인은 통과) | 차단 (0.12.0) |
| 하네스 설정 (Bash) | `.claude/clvs.json`·`.claude/settings*.json`·`.claude/skills/clvs-salesforce/` 를 리다이렉트·`sed -i`·`rm`·`Set-Content`·`writeFileSync` 등으로 바꾸는 명령 | 사람 확인 |
| 하네스 설정 (Write·Edit) | 플러그인 내장본 / clvs.json 의 `orgs`·`security`·`hooks` 변경 또는 새로 만들기 / `settings.json`·`settings.local.json` | 차단 / 사람 확인(바뀐 키 표시) / 사람 확인 |
| 개인정보 조회 | 운영 Org·`orgs.personalData`(Full Sandbox 등)에서 레코드 값을 가져오는 `sf data query`·`search`·`get record`, `sf api request rest`(GET 레코드·query)·`graphql`(query) | 사람 확인 |
| 레코드 내보내기 | `sf data export tree`·`bulk`, `data query --output-file` | 운영 차단, personalData Org 사람 확인 |
| MCP 도구 | `.claude/clvs.json` `security.allowedMcpServers` 에 없는 서버의 `mcp__<server>__<tool>` 도구 (기본 허용 `ide__getDiagnostics`) | 사람 확인 (0.13.0, `hooks.mcpCheck`) |
| 요구사항 원문 | `docs/requirements/raw/**` 기존 내용 변경 (새 파일·맨 아래 "정정" 덧붙이기는 통과) / 셸로 바꾸는 명령 | 차단 / 사람 확인 (0.13.0, `hooks.protectedFiles`) |
| CLVS Core 파일 | 설치된 구성요소 파일 편집(TestDataFactory 등 프로젝트 소유·Label 파일 제외) / 설치하지 않은 구성요소와 같은 이름의 새 파일 | 사람 확인 / 사람 확인 (0.13.0) |
| 삭제 목록·저장 시 배포 | `destructiveChanges*.xml` 편집·셸 변경 / `.vscode/settings.json` 의 `push-or-deploy-on-save.enabled` 를 `true` 로 | 사람 확인 (0.13.0) |
| 이관 데이터 파일 | `migration-data/` 의 파일 내용을 읽을 수 있는 셸 명령(`cat`·`head`·`grep`·`Get-Content`·`Import-Csv`·임의 python/node, `cd migration-data` 뒤의 명령 포함). 목록·`wc`·폴더 정리·sf 명령·플러그인 이관 도구는 통과 | 사람 확인 (0.14.0, `hooks.personalDataCheck` 로 함께 끈다) |
| Git (0.15.0) | `git commit -m` 메시지 첫 줄이 `[REQ-…]`·`[DEF-…]`·`[CR-…]`·`[IF-…]`·`[CMN]` 형식이 아님 / 강제 push(`--force`·`-f`·`--force-with-lease`·`--mirror`·`+refspec`) / 보호 브랜치 push·삭제·직접 커밋 | 차단(Claude 가 고쳐 다시 실행) / 차단 / 사람 확인 (`hooks.gitCheck`) |
| guard 검사 실패 | hook 이 검사 중 오류를 냄 (예: 형식이 깨진 clvs.json) / 출력 단계 오류 / hook 이 실행되지 못함·timeout(60초)·잘못된 출력 | 사람 확인 / 차단 (exit 2, 0.21.2) / 차단 (`onFailure: "block"`, 0.12.0) |

- 해석 범위: `&&` `||` `;` `|` `&` 개행, `( )`·`{ }` 묶음, `$( )`·`` ` ` ``·`<( )` 치환, 줄 이음(`\`, PowerShell `` ` ``), `bash/sh -c`, `pwsh/powershell -Command`·`-File`, `cmd /c`, `eval`, `env`·`sudo`·`xargs`·`time` 접두어, `npx @salesforce/cli`, `if`·`then`·`do` 구문, 실행하는 스크립트 파일(`.sh`·`.ps1`·`.cmd`·`.bat`, `source`)의 내용(256KB 이하, 4단계 중첩까지), 대상 Org 환경변수(`SF_TARGET_ORG`·`SFDX_DEFAULTUSERNAME`)의 `X=v 명령`·`export`·`$env:X = 'v'`·cmd `set`·`unset`.
- 해석하지 못한 명령(읽을 수 없는 스크립트, PowerShell `-EncodedCommand`, `node -e` 안의 sf 처럼 구조를 모르는 형태)에 sf 와 운영 alias 가 함께 보이면 사람 확인으로 돌린다.
- 검증 전용인 `sf project deploy validate` 와 `sf project deploy start --dry-run` 은 운영 Org에도 허용한다. 개인정보가 없는 조회(`retrieve`, `org display` 비 verbose, 아래 집계·설정 객체 조회)는 관여하지 않는다.
- 개인정보 조회 판단 (0.11.0, 0.12.0 보강): 대상은 clvs.json 운영 Org, `sf org list` 상 운영으로 보이는 Org(미등록 alias 와 비운영으로 등록된 alias 모두), `orgs.personalData` 다. 대상 Org 는 `-o` → 같은 명령의 `SF_TARGET_ORG` 대입·export·`$env:`·`set` → hook 프로세스 환경변수(settings `env`·사용자 환경변수) → `.sf/config.json` 순으로 정한다 (sf CLI 와 같은 순서). 그대로 통과하는 조회는 집계만 꺼내는 쿼리(`COUNT()`·`COUNT(Id)`·`COUNT_DISTINCT`·`SUM`·`AVG`, GROUP BY 는 RecordType·Profile·Industry·StageName·Status 같은 코드성 필드와 날짜 함수만), `--use-tooling-api`, 설정·메타데이터 객체(`PermissionSet`, `PermissionSetAssignment`, `ObjectPermissions`, `EntityDefinition`, `FlowDefinitionView`, `ApexClass`, `Profile` 등. `User` 는 넣지 않았다 — 목록은 `lib/common.js` `SETUP_OBJECTS`), clvs.json `security.nonPersonalObjects`. security-audit·org-onboard·core-setup 의 조회는 이 범위 안이다. `hooks.personalDataCheck: false` 로 끈다.
- alias 오등록 확인: clvs.json 의 비운영 alias 로 Org 쓰기나 레코드 조회(0.12.0)를 할 때 `sf org list` 를 한 번 실행해 실제 Org 를 본다(명령마다 1~3초). Developer Edition·Scratch·Trial 은 비운영으로 본다. 끄려면 `hooks.verifyOrgs: false` (clvs.json 변경은 사람 확인 대상).
- 검사 실패 (0.12.0): guard 스크립트가 검사 중 오류를 내면 통과시키지 않고 사람 확인으로 돌린다 (메시지를 PL에게 알린다). hook 자체가 실행되지 못하거나(`node` 없음 등) 60초를 넘기면 `hooks.json` 의 `onFailure: "block"` 으로 명령이 막힌다. guard-config-edit 도 같다. 0.21.2: 결과를 출력하다 예외가 나면 exit 2 로 끝낸다 — Claude Code 버전과 상관없이 막힌다(2.1.295 미만 PC 의 이중 안전장치). guard-config-edit·guard-mcp 도 같다. `lib/common.js` 를 불러오지 못하는 오류는 `onFailure` 에만 기댄다.
- 배포 담당자는 본인 PC의 `.claude/settings.local.json` 에 `"env": {"CLVS_PROD_WRITE": "ask"}` 를 넣으면 배포 명령에 한해 **사람 확인** 후 실행할 수 있다. 익명 Apex는 계속 차단된다.
- MCP 도구 (0.13.0): MCP 도구는 셸 명령이 아니어서 guard-sf-org 의 Org 판단이 적용되지 않는다. guard-mcp 는 도구 이름만 보고 허용 목록 밖이면 확인 창을 띄운다(읽기·쓰기를 가리지 않는다). 계속 쓸 서버(문서 검색 등)는 PL이 `security.allowedMcpServers` 에 넣는다. Salesforce Org 작업은 sf CLI 로 하는 것이 원칙이다.
- 보호 파일 (0.13.0): 원문·Core 파일의 "수정 금지" 를 문서 규칙에서 hook 으로 옮겼다. Core 파일 목록은 `skills/core-setup/assets/manifest.json`, 설치 여부는 `.claude/clvs.json` `core.components` 로 판단한다. Core 를 고쳐야 하면 PL 승인 후 `client-conventions.md` "CLVS Core" 의 "Core 파일 수정" 에 적는다.
- 한계: Claude가 직접 만든 프로그램 파일(예: `deploy.js`)을 실행해 그 안에서 sf 를 호출하는 경우처럼 셸 밖의 실행 경로는 hook 이 보지 못한다. Core 파일을 셸(`sed -i`)로 고치는 경우도 보지 않는다. VS Code 의 저장 시 자동 배포(Salesforce Extension Pack)는 hook 을 거치지 않으므로 템플릿 `.vscode/settings.json` 이 끈다. 운영 Org 의 최종 방어선은 릴리스 절차와 운영 Org 사용자 권한이다.
- 이관 데이터 (0.14.0): 고객 실데이터가 대화 기록에 남지 않게 하는 확인이다. 플러그인 이관 도구는 Claude 가 고칠 수 없는 내장본 경로(`.claude/skills/clvs-salesforce/…/migration.js`)일 때만 통과시키고, 프로젝트 변환 스크립트(`scripts/migration/`)는 Claude 가 고칠 수 있으므로 실행마다 확인한다. 다른 폴더로 복사한 뒤 읽는 경우는 보지 못한다.
- user-training 캡쳐 스크립트는 `sf` 명령을 쓰지 않는다. 운영 Org 차단은 스크립트 자체 검사(`training.org` 의 운영 분류, Sandbox 도메인)로 한다.
- core-setup 은 비운영 Org 배포 명령만 출력한다. 운영 반영은 릴리스 절차로 하고, `PS_LogViewer` 할당과 `SystemLogPurgeBatch` 예약은 릴리스 이력서의 배포 후 수동 작업으로 남긴다.

## 개발 · 테스트

```bash
node --test tests/*.test.js            # hook·Core·이관 도구 단위 테스트 (hooks, guard, guard-ps-env, guard-mcp-files, metadata, flow-lwc, lwc-css, core, migration, git, session-env, fixes-0211, fixes-0212)
claude plugin validate .               # 매니페스트·hooks.json 검증 (onFailure 값 포함)
claude --plugin-dir .                  # 설치 없이 로컬 플러그인으로 실행
../../scripts/validate.sh              # 머지 전 필수: 위 두 가지 + 버전·CHANGELOG 일치, SKILL.md name 확인
```

`--plugin-dir` 로 띄운 플러그인은 프로젝트 내장본보다 우선 로드된다. 테스트용 SFDX 프로젝트에서 실행하면 session-context 가 "로드 위치" 경고를 띄우는데, 개발 중에는 정상이다.

`tests/guard.test.js` 는 셸 래핑·스크립트 파일 해석, 분류 명령, alias 오등록, 인증 파일, 하네스 설정 보호, 개인정보 조회를 확인한다. `tests/guard-ps-env.test.js` 는 PowerShell 도구 입력, hooks.json 의 matcher·`onFailure`, 검사 오류 시 사람 확인, 환경변수로 정한 대상 Org, 비운영 alias 조회 확인, 교육 캡쳐 세션 파일을 확인한다. `tests/guard-mcp-files.test.js` 는 MCP 도구 확인과 보호 파일(원문·Core·삭제 목록·저장 시 배포 설정)을 확인한다. `tests/flow-lwc.test.js` 는 Flow·LWC 점검 항목과 Edit 시 바뀐 부분만 보는 동작을 확인한다. `tests/lwc-css.test.js` 는 check-lwc-edit 의 SLDS 2 점검(CSS·인라인 style·blueprint, hook fallback 통과)을 확인한다. `tests/migration.test.js` 는 이관 도구(CSV 파서, 값 없는 출력, EUC-KR, 코드값 거부·가림, 오류 유형 가림, 값 변환)와 변환 스크립트 템플릿, guard 의 migration-data 확인(통과·확인 입력)을 확인한다. `tests/git.test.js` 는 커밋 메시지 형식(heredoc·here-string 포함)·강제 push·보호 브랜치와 `check-commits.js`, `tests/session-env.test.js` 는 session-context 실행 환경 점검을 확인한다. guard 를 바꿀 때는 차단해야 할 입력과 통과해야 할 입력(오탐 방지)을 함께 추가한다. `tests/fixes-0211.test.js` 는 사용자 커밋 정규식의 대소문자 처리와 session-context 오류 시 최소 안내를 확인한다. `tests/fixes-0212.test.js` 는 guard 출력 단계 오류의 exit 2, session-context 의 `bypassPermissions` 경고, 최대 구성 안내 길이(8,000자 이하, Claude Code 상한 10,000자)를 확인한다.

`tests/core.test.js` 는 Core 자산이 manifest 와 맞는지, Apex 가 check-apex-edit 를, 권한·객체 메타데이터가 check-metadata-edit 를 통과하는지, `core.js` 의 설치·충돌·Label 병합 동작을 확인한다. Apex 컴파일과 Apex 테스트는 Org 에서만 확인할 수 있다 (위 "Org 검증").
