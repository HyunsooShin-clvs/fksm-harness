---
name: design-doc
description: Salesforce 설계를 docs/design/ 에 작성한다. `기준` 모드는 요구사항 분석 문서의 구성요소 후보와 기준 설계 변경 요청을 객체 기준으로 모아 기준 설계(객체 목록·ERD, Data Model Master, 자동화 인벤토리, 권한·공유 매트릭스, REQ 추적표)를 만들고 충돌을 정리한다. REQ-ID 모드는 기능별 상세 설계서(데이터 모델, 자동화·승인, 화면·보고서·알림, 권한·공유, 연동, 테스트 시나리오, 배포 대상)를 쓴다. `인터페이스` 모드는 연동 인터페이스 정의서(필드 매핑, 페이로드 예시, 인증, 건수·주기, 오류·재처리·멱등성, 전환)를 쓴다. `추적` 모드는 REQ나 구성요소의 영향 범위와 담당자, 진행 중인 다른 브랜치를 찾는다. 여러 개발자가 기능 브랜치에서 작업하면 기준 설계를 직접 고치지 않고 변경 요청을 남겨 PL이 반영한다. 개발 착수 전 전체 구조 확정, 기능 설계, 연동 상대 시스템과의 합의, 승인된 변경 요청(CR) 반영, 다른 개발자 영역에 영향을 주는 변경 확인, 고객 설계 리뷰 자료 준비에 사용한다.
when_to_use: '"기준 설계 만들어줘", "기준 설계 갱신해줘", "PL 지시야 기준 설계 확정해줘"(기준 확정), "REQ-SAL-001 설계서 써줘", "ERP 인터페이스 정의서 써줘"(인터페이스), "이 필드 바꾸면 영향이 어디까지야", "이 객체 쓰는 REQ 알려줘"(추적) 라고 할 때.'
argument-hint: "[REQ-ID ... | 기준 [영역 ...] | 기준 확정 | 인터페이스 <IF-ID> | 추적 <REQ-ID | API Name | IF-ID>]"
---

# 설계

입력: $ARGUMENTS

## 모드

| 첫 단어 | 모드 | 쓰는 때 |
| --- | --- | --- |
| `REQ-...` (하나 이상) / 없음 | 기능 설계 | `확정` REQ의 상세 설계서를 쓸 때. 없으면 README에서 `확정` 항목을 제안하고 확인받는다 |
| `기준` [영역 코드 ...] | 기준 설계 | 여러 REQ에 흩어진 객체·필드·자동화·권한과 기준 설계 변경 요청을 객체 기준으로 모아 전체 구조를 정할 때. 분석이 영역 단위로 모이거나 변경 요청이 쌓일 때마다 다시 실행한다 |
| `기준 확정` | 기준 확정 | PL이 기준 설계를 확정하라고 지시할 때 (G3) |
| `인터페이스` <IF-ID> | 인터페이스 정의서 | 기준 설계 `automation.md` §5 에 있는 인터페이스의 상세(필드 매핑·페이로드·오류 처리)를 상대 시스템과 합의할 때 (0.15.0) |
| `추적` <REQ-ID · API Name · IF-ID> | 영향 추적 | CR 검토, 필드 변경 전 영향 범위·담당자·진행 중인 다른 브랜치를 볼 때 |

## 기준 설계 공통 규칙

- **위치**: `docs/design/baseline/` — `README.md`(개요·객체 목록·ERD·충돌/미결·버전), `data-model.md`, `automation.md`, `security.md`, `traceability.md`, `requests/`(기준 설계 변경 요청, 0.19.0). 처음 만들 때 `templates/baseline/` 의 같은 이름 파일을 양식으로 쓴다.
- **단일 원장**: 객체·필드·Picklist 값·Record Type·자동화 진입점·권한·인터페이스 목록의 기준은 기준 설계다. 기능 설계서와 인터페이스 정의서는 기준 설계 행을 가져다 쓰고 속성을 다르게 쓰지 않는다. 다르게 해야 하면 기준 설계를 먼저 고친다 (기능 브랜치에서는 변경 요청으로).
- **수정 창구** (0.19.0, 템플릿 `docs/git-workflow.md` §9): 기준 설계 파일(`requests/` 제외)은 여러 개발자가 함께 쓰는 원장이고, `traceability.md` 는 이 skill 이 매번 다시 만들기 때문에 두 브랜치에서 각각 고치면 머지 충돌이 크고 서로의 결정을 덮어쓴다.
  - 현재 브랜치는 `git rev-parse --abbrev-ref HEAD` 로 본다.
  - `feature/*`·`fix/*` (기능 브랜치): 기준 설계 파일을 고치지 않는다. 기준 설계에 행을 추가·변경해야 하면 `requests/<REQ-ID 또는 IF-ID>.md` 에 변경 요청을 쓴다 (`templates/baseline/request-template.md`). REQ·IF 마다 한 파일이라 다른 개발자와 충돌하지 않는다. 요청 파일은 요청자만 쓰고 행은 덧붙이기만 한다 (처리된 행을 바꿔야 하면 새 행으로). 처리 결과는 PL 이 기준 설계 README §5 "변경 요청 처리" 에 적고 요청 파일은 고치지 않는다 — 같은 파일을 기능 브랜치와 `cmn/` 브랜치에서 각각 고치면 머지 때 충돌한다.
  - `cmn/*`·`develop`·그 밖의 브랜치, Git 저장소가 아님: 기준 설계 파일을 고칠 수 있다. `기준`·`기준 확정` 은 PL 이 `cmn/baseline-<요약>` 브랜치에서 실행하는 것이 표준이다.
  - 1인 프로젝트에서 이 규칙을 끄려면 `.claude/clvs.json` `hooks.sharedDocCheck: false` (guard-shared-docs hook 과 같은 설정). 꺼져 있으면 브랜치와 관계없이 기준 설계를 고친다.
  - 기능 브랜치에서 기준 설계 파일을 Write·Edit 하면 guard-shared-docs hook 이 확인 창을 띄운다. 이 skill 은 그 창이 뜨지 않게 위 규칙대로 쓴다.
- **구성요소 상태** (각 행의 "상태" 열)

| 상태 | 뜻 | 바꾸는 주체 |
| --- | --- | --- |
| `잠정` | 근거 REQ가 모두 `확정` 전(`고객확인중`·`분석완료`)이거나, 충돌이 미결 | design-doc |
| `설계` | 근거 REQ 중 하나 이상이 `확정` 이후이고 충돌 없음. PL 확정 대기 | design-doc |
| `확정` | PL이 기준 확정(G3)으로 승인. 이 행대로 메타데이터를 만든다 | 사용자 지시(`기준 확정`) |
| `변경중` | `확정` 행을 바꾸는 근거(`확정` REQ, `승인` CR)가 생겨 재확정 대기 | design-doc |
| `폐기` | 근거 REQ가 모두 `제외`되었거나 다른 행에 병합됨 | 사용자 지시 |

- **확정 행 보호**: `확정` 행은 `확정` 이후 상태의 REQ나 `승인` CR 근거로만 바꾼다. 바꿀 때는 값을 덮어쓰지 않고 행을 `변경중` 으로 두고 README §3 에 "변경 전 → 변경 후, 근거"를 적는다. `분석완료`·`고객확인중` REQ나 `검토중` CR 때문에 `확정` 행을 바꾸지 않는다 (README §3 에 미결로만 올린다).
- **표기**: 추적표의 구성요소 열은 아래 형식으로 쓴다.

| 유형 | 표기 | 기준 설계 위치 |
| --- | --- | --- |
| Object | `Quote` | README §1, data-model 객체 절 |
| Field | `Quote.IsFreeOfCharge__c` | data-model 필드 |
| Picklist | `Quote.FreeOfChargeReason__c` 또는 GVS 이름 | data-model Picklist 값 집합 |
| RecordType | `Quote.EducationInstitution` | data-model Record Type·화면 |
| ValidationRule | `Quote.VR_FreeOfChargeReasonRequired` | data-model Validation Rule |
| UI | Layout·FlexiPage·LWC 이름 | data-model Record Type·화면 (LWC 세부는 기능 설계서) |
| Automation | Flow·Trigger·Handler 이름 | automation §1·§2 |
| Approval | Approval Process 이름 | automation §3 |
| Async | Flow·클래스 이름 | automation §4 |
| Integration | `IF-<시스템>-<3자리>` | automation §5, 상세는 `docs/design/interfaces/<IF-ID>.md` |
| Notification | Email Alert·Custom Notification 이름 | automation §6 |
| Permission | `PS_*`, `PSG_*` | security §3–5 |
| Sharing | `OWD:Quote`, Sharing Rule 이름 | security §1·2·6 |
| Report | Report·Dashboard 이름 | 추적표만 (기능 설계서 §4.2 에 상세) |

## 기준 설계

대상 영역: 인자의 영역 코드. 없으면 전체.

0. **브랜치·최신화** (0.19.0): 기능 브랜치이고 `hooks.sharedDocCheck` 가 꺼져 있지 않으면 실행하지 않고, PL 이 `git checkout -b cmn/baseline-<요약> origin/develop` 에서 실행하도록 안내한다. 기능 브랜치에서 필요한 변경은 기능 설계(`design-doc REQ-...`)가 변경 요청으로 남긴다. 실행할 수 있는 브랜치면 `git fetch origin` 후 `git log --oneline HEAD..origin/develop -- docs/design/baseline docs/requirements/README.md` 에 커밋이 있으면 develop 을 먼저 merge 하라고 알리고 확인받는다 (fetch 가 안 되면 알리고 로컬 기준으로 진행). 이어서 develop 에 아직 머지되지 않은 기능 브랜치의 요청 파일을 찾는다: `git branch -r --no-merged origin/develop` 의 `origin/feature/*`·`origin/fix/*` 마다 `git diff --name-only origin/develop...<브랜치> -- docs/design/baseline/requests/`. 목록(브랜치·파일·작성자)을 보여주고, 사용자가 고른 것을 `git checkout <브랜치> -- <파일>` 로 가져온다 (내용을 바꾸지 않고 그대로 가져와야 나중에 기능 브랜치가 develop 을 merge 할 때 충돌하지 않는다).
1. **대상 REQ**: `docs/requirements/README.md` 목록에서 `고객확인중`·`분석완료`·`확정` 이후 상태인 REQ (`접수`·`보류`·`제외` 는 빼고, 기존 행의 근거가 `제외` 로 바뀐 REQ뿐이면 그 행을 `폐기` 후보로 README §3 에 올린다). README `변경 요청` 표에서 `승인` CR 분석 문서도 읽는다. `requests/` 의 기준 설계 변경 요청 중 README §5 에 처리 기록이 없는 행(새 요청)과 `보류` 행도 읽는다 (0.19.0).
2. **후보 수집**: 각 분석 문서 §2 의 "구성요소 후보" 표를 모은다. 후보 표가 없는 분석 문서(플러그인 0.5.0 이하에서 작성)는 요구 내용·영향 범위에서 뽑고 추적표 비고에 `(추출)` 을 적는다. 분석 문서는 고치지 않는다.
3. **Org 현황 대조**: `docs/org/overview.md`, `force-app/main/default/objects/` 로컬 소스로 기존 객체·필드·자동화를 확인하고, 부족하면 `sf-architect` subagent 에 읽기 전용 조회(`sf sobject describe`, Tooling API)를 맡긴다. 각 행의 구분을 `신규`/`수정`/`기존` 으로 정한다. 기존 자동화(Trigger, Record-Triggered Flow, Process Builder 잔존)는 automation §1 의 "기존 Org 자동화" 열에 적는다.
4. **병합** (객체 → 필드 순)
   - API Name은 `clvs-metadata-naming` 규칙과 고객사 접두어(`.claude/rules/`)로 정한다. 기존 행이 있으면 기존 API Name을 쓴다.
   - 같은 객체·같은 API Name → 한 행으로 합치고 출처 REQ를 모두 적는다.
   - API Name 후보는 다르지만 Label·용도가 같은 항목 → 한 행으로 합치고 README §3 에 `중복 병합` 으로 기록한다.
   - 같은 항목인데 유형·길이·필수·기본값·참조 대상이 다르면 → README §3 에 `충돌` 로 올린다: 각 REQ의 요구, 해결안 2개 이상, 권장안과 근거. 해당 행은 `잠정`.
   - Picklist 값 목록이 REQ마다 다르면 합집합으로 초안을 두고 README §3 에 `충돌` 로 올려 확인받는다.
   - 되돌리기 어려운 결정(객체 신설·분리, Lookup/Master-Detail, OWD, 같은 객체의 자동화 진입점, 대용량 객체 구조)은 README §3 의 "ADR" 열에 `필요` 로 표시한다. ADR 작성은 PL 결정 뒤에 한다 (`docs/decisions/`).
5. **변경 요청 반영** (0.19.0): 1단계에서 읽은 요청 행을 분석 문서 후보와 같은 규칙(4단계)으로 병합한다.
   - `추가`·`참조` 는 근거 REQ 상태 규칙대로 `설계`/`잠정` 행이 된다. `변경` 이 `확정` 행을 바꾸면 "확정 행 보호" 대로 `변경중` + README §3. 근거가 `확정` REQ·`승인` CR 이 아니면 반영하지 않고 README §3 에 미결로 올린다.
   - 두 요청이 같은 구성요소를 다르게 요구하면(다른 개발자의 요청끼리 포함) README §3 에 `충돌` 로 올리고 두 요청 파일을 관련 REQ 에 적는다.
   - 요청 §2 영향 표에 다른 REQ 가 있으면 README §3 해당 행 "관련 REQ" 에 넣는다.
6. **자동화 인벤토리**: 객체별로 이벤트(before/after insert·update·delete, 화면, 스케줄, 플랫폼 이벤트)마다 처리를 모은다. 진입점은 `sf-architect` 의 자동화 밀도 기준과 `clvs-flow-standards` 경계로 정하고, 같은 객체에 Flow와 Apex Trigger 진입점이 함께 생기면 README §3 에 `진입점` 으로 올린다. 같은 레코드 필드 갱신은 before-save로 둔다. 인터페이스는 §5 에 한 줄씩 두고(IF-ID, 방향, 방식, 인증, 주기, 키), 상세는 인터페이스 정의서로 넘긴다.
7. **권한·공유**: OWD, Permission Set / PSG 목록, 객체 권한 매트릭스, 기본과 다른 필드 권한, Sharing Rule, system mode 사용 범위를 채운다. 연동 사용자(Integration User)와 그 PS 도 넣는다. 권한 주체가 원문에 없으면 `잠정` 으로 두고 README §3 에 `미결` 로 올린다.
8. **추적표**: REQ × 구성요소 한 행씩 `traceability.md` 를 다시 만든다. 반영한 요청 파일 §3 의 행을 넣고, "기능 설계서" 열은 `docs/requirements/README.md` 의 설계서 링크와 요청 파일로 채운다 (기능 브랜치에서는 추적표를 고치지 않으므로 여기서 채운다). 2개 이상 REQ가 쓰는 구성요소는 "공유 구성요소" 표에도 넣는다.
9. **README**: 객체 목록, ERD(Mermaid `erDiagram`, 관계 필드와 External ID만), §3 충돌·미결, §5 변경 요청 처리(0.18.0 이하에서 만든 README 에 §5 가 없으면 양식대로 추가), 상단 요약(대상 REQ 수·상태별 행 수·미처리 변경 요청 행 수)을 갱신한다. 버전은 기준 확정 전이면 `v0.<n+1>` 로 올리고, 확정 후면 버전은 그대로 두고 §4 에 "변경 후보" 행을 추가한다 (번호는 다음 `기준 확정` 때 붙인다).
10. **상태 반영**: 행 상태를 `잠정`/`설계`/`변경중` 규칙대로 붙인다. REQ 목록의 상태는 바꾸지 않는다. 처리한 요청 행은 README §5 "변경 요청 처리" 에 한 행씩 적는다: 요청 파일, 행 번호, 요청자, 결과(`반영`·`병합`(→ 대상 행)·`보류`(근거 미확정·충돌 미결)·`반려`), 반영 버전, 처리일, 사유. `반려` 는 사용자 지시로만 붙인다. `보류` 행은 다음 실행 때 다시 본다. 요청 파일은 고치지 않는다.

설계서와 마찬가지로 고객에게 공유되는 문서이므로 내부 메모·추측은 넣지 않는다. 추정은 `잠정` 행과 README §3 으로만 남긴다.

## 기준 확정

사용자가 명시적으로 지시할 때만 한다 (PL, G3). 지시 없이 다른 모드에서 `확정` 을 붙이지 않는다. 기능 브랜치에서는 기준 설계와 같이 실행하지 않는다 (0단계).

1. 점검해서 보여준다: README §3 `미결` 건수, `잠정` 행 수(유형별), `ADR 필요` 인데 `docs/decisions/` 에 ADR이 없는 항목, `requests/` 에서 README §5 에 처리 기록이 없는 요청 행 (0.19.0 — 있으면 `기준` 을 먼저 실행할지 묻는다. develop 에 아직 머지되지 않은 기능 브랜치의 요청은 0단계 방법으로 찾는다).
2. 남은 항목이 있으면 그대로 확정할지 묻는다. 사용자가 진행하라고 하면 `잠정` 행은 그대로 두고(확정 범위에서 제외) `설계`·`변경중` 행만 확정한다.
3. 대상 행 상태를 `확정` 으로, README 상단에 확정자·확정일, §4 에 버전 행을 추가한다. 첫 확정은 `v1.0`, 이후 `v1.<n+1>`. 고객 리뷰 근거(일자, 회의록·메일)를 사용자에게 받아 함께 적는다.
4. 확정으로 바뀐 행 목록과, 이미 작성된 기능 설계서·인터페이스 정의서 중 다시 봐야 하는 것(`변경중` 이었던 행을 쓰는 문서)을 요약한다. 0.19.0: 그 문서의 REQ 담당(`docs/requirements/README.md` "담당" 열)을 함께 적는다 — PR 설명이나 팀 채널로 알릴 대상이다.

## 인터페이스 정의서

대상: IF-ID 하나 (`IF-<상대 시스템 코드>-<3자리>`, 예 `IF-ERP-001`). 결과: `docs/design/interfaces/<IF-ID>.md`.

### 착수 조건

- 기준 설계 `automation.md` §5 에 그 IF-ID 행이 있어야 한다. 없으면 근거 REQ 를 묻고, `기준` 모드로 §5 에 행을 먼저 추가한다 (상태 규칙 그대로). 기능 브랜치면 `requests/<IF-ID>.md` 에 §5 행 `추가` 요청을 쓰고, 정의서 머리말에 "기준 설계 반영 대기 — requests/<IF-ID>.md" 를 적고 진행한다 (0.19.0).
- 근거 REQ 가 모두 `확정` 전이면 정의서 머리말에 "분석 미확정 — {상태}" 를 적고 진행한다 (상대 시스템과 협의 자료로 일찍 필요하기 때문). REQ 상태는 바꾸지 않는다.

### 절차

1. 근거 REQ 의 분석 문서·기능 설계서 §6, 기준 설계 §5 행·`data-model.md`(대상 객체·필드·External ID)·`security.md`(연동 사용자·PS)를 읽는다. 상대 시스템이 준 명세(API 문서·파일 레이아웃)가 `docs/requirements/raw/` 에 있으면 출처로 단다.
2. `templates/interface-template.md` 양식으로 쓴다.
   - **필드 매핑**: Salesforce 쪽은 기준 설계에 있는 API Name 만 쓴다. 없는 필드가 필요하면 기준 설계에 행을 추가하고(`설계`/`변경중`) 매핑 표 "기준" 열에 `추가` 를 적는다. 기능 브랜치면 기준 설계 대신 `requests/<IF-ID>.md` 에 `추가` 행을 쓰고 "기준" 열에 `요청` 을 적는다 (0.19.0). 길이·유형이 상대 시스템과 다르면 변환 규칙과 초과 시 처리를 적는다. 코드값은 코드 매핑 표로 (`data-migration` 의 코드 매핑과 같은 값이면 그 문서를 링크).
   - **페이로드 예시**: 가상 데이터로만 쓴다 (실제 고객·직원 이름, 연락처, 계정·토큰 금지). 인증 헤더는 `{Named Credential 이 붙임}` 처럼 적는다.
   - **인증·보안**: Outbound 는 Named Credential + External Credential(`NC_<시스템>`), Inbound 는 Connected App(또는 External Client App)·연동 사용자·최소 권한 PS. 비밀값은 문서에 적지 않는다.
   - **오류·재처리**: HTTP·응답 코드별 처리, 재시도 횟수·간격, 멱등성 키(External ID upsert, 요청 ID), 실패 기록(CLVS Core `Logger` 또는 고객사 로그 객체), 재처리 방법(배치·수동)을 적는다. 비동기는 Queueable Chain 기준(`clvs-apex-standards`).
   - **건수·주기·한도**: 1회·1일 예상 건수, 피크, API 호출 수·Bulk 사용 여부, 타임아웃(Callout 120초 한도), 거버너 한도 판단.
   - **테스트**: 단위(`HttpCalloutMock`, 응답 코드별), SIT 연동 시나리오(`test-scenario` 가 쓰는 시나리오 ID 후보), 상대 시스템 테스트 환경.
   - **전환**: 오픈 때 활성화 순서, 최초 동기화(이관과 겹치는 데이터), Named Credential 운영 값 설정 담당 — `release-note 오픈` 이 이 절을 가져간다.
3. 상대 시스템과 합의할 항목은 "확인 필요" 표에 모은다 (상대 담당·기한). 합의 전 값은 `잠정` 으로 표시한다.
4. 기준 설계 §5 행의 "정의서" 열에 링크를 달고, 추적표의 Integration 행 "기능 설계서" 열에도 정의서를 적는다. 기능 브랜치면 이 링크는 요청 파일 §3 에 적고 PL 이 `기준` 실행 때 반영한다. 정의서의 상태(작성중·검토중·합의)는 사용자 지시로만 `합의` 로 바꾼다.

## 영향 추적

결과는 대화에 출력하고 파일을 만들지 않는다.

- **REQ-ID**: 그 REQ의 구성요소(추적표) → 각 구성요소를 쓰는 다른 REQ와 그 상태·담당 → 기능 설계서 → `force-app/` 메타데이터 파일(Grep으로 API Name 검색) → 개발 이력(`git log --oneline --grep "\[<REQ-ID>\]"`).
- **API Name** (`Quote.IsFreeOfCharge__c`, `PS_QuoteApprover` 등): 추적표의 REQ 목록과 담당 → 기준 설계 행과 상태 → 그 이름을 참조하는 Flow·Apex·LWC·Layout·Report (`force-app/` Grep) → 기능 설계서 → 그 필드를 매핑하는 인터페이스 정의서(`docs/design/interfaces/` Grep).
- **IF-ID**: 기준 설계 §5 행 → 정의서 → 매핑 필드 → 근거 REQ와 담당 → 관련 Apex·Named Credential(`force-app/` Grep) → 개발 이력(`git log --grep "\[<IF-ID>\]"`).
- **담당** (0.19.0): REQ 마다 `docs/requirements/README.md` "담당" 열을 함께 적는다. 비어 있으면 "담당 미지정" 으로 둔다.
- **열린 변경 요청** (0.19.0): `docs/design/baseline/requests/` 에서 같은 구성요소를 다루면서 README §5 에 처리 기록이 없거나 `보류` 인 요청 행 (파일·행·요청자). 아직 develop 에 없는 요청은 아래 "진행 중인 다른 브랜치" 에서 요청 파일 변경으로 나온다.
- **진행 중인 다른 브랜치** (0.19.0, 읽기 전용): `git fetch origin` 후 `git branch -r --no-merged origin/develop` 의 `origin/feature/*`·`origin/fix/*` 마다 `git diff --name-only origin/develop...<브랜치>` 에서 그 구성요소의 메타데이터 파일(`force-app/` Grep 결과 경로)·기능 설계서·요청 파일이 바뀌었는지 본다. 현재 브랜치는 뺀다. 브랜치가 많으면(20개 초과) 이름에 대상 REQ 가 있는 것과 최근 30일 커밋이 있는 것만 본다. fetch 가 안 되면 로컬에 있는 원격 추적 브랜치로 보고 그렇다고 알린다.
- 기준 설계가 없으면 분석 문서의 구성요소 후보와 `force-app/` 검색만으로 찾고, 그렇다고 알린다.
- 마지막에 "알릴 사람" 을 정리한다: 영향받는 REQ 의 담당, 같은 파일을 바꾸는 브랜치의 작성자(`git log -1 --format=%an <브랜치>`). 연락·리뷰어 지정은 사람이 한다.

## 기능 설계

대상: REQ-ID 하나 이상.

### 착수 조건

- 대상 REQ의 상태는 `확정` 이어야 한다 (PL이 G2에서 확정, `docs/roles.md`).
- `분석완료`·`고객확인중`·`접수`·`보류` 이면 설계하지 않고, 상태와 남은 확인 질문을 알려준다. 사용자가 그래도 진행하라고 명시하면 설계서 맨 위에 "분석 미확정 상태에서 작성 — {상태}, 미회신 질문 {n}건"을 적고 진행한다. 이때 README 상태는 바꾸지 않는다.
- `제외` 상태는 설계하지 않는다.
- **최신화** (0.19.0): `git fetch origin develop` 후 `git log --oneline HEAD..origin/develop -- docs/design/baseline docs/requirements/README.md` 에 커밋이 있으면, 다른 개발자나 PL 이 바꾼 기준 설계가 아직 이 브랜치에 없다는 뜻이다. 목록을 보여주고 `git merge origin/develop` 을 먼저 하라고 권한다 (rebase 는 push 한 브랜치에 강제 push 가 필요해 쓰지 않는다). 사용자가 그대로 진행하라고 하면 진행하고 설계서 머리말 기준 버전에 "(develop 미반영 변경 있음)" 을 적는다.

### 절차

1. `docs/requirements/` 에서 해당 REQ의 분석 문서를 읽는다. README 변경 요청 표에 이 REQ의 `승인` CR이 있으면 CR 분석 문서도 읽는다. `docs/org/overview.md` 에서 Org 현황을 읽는다.
2. **기준 설계 대조** (`docs/design/baseline/` 이 있을 때)
   - 설계서의 데이터 모델·자동화·권한 절은 기준 설계 행을 가져와 쓰고, "기준" 열에 기준 설계 상태(`확정`/`설계`/`잠정`/`변경중`)를 적는다.
   - 기준 설계에 없는 구성요소가 필요하면 기준 설계에 행을 추가하고(기준 확정 전이면 `설계`, 후면 `변경중`) 추적표에도 행을 추가한다. 설계서 "기준" 열에는 `추가` 를 적는다.
   - 기준 설계의 `확정` 행과 다르게 해야 하면 설계서에서 바꾸지 않는다. 기준 설계 공통 규칙의 "확정 행 보호"대로 기준 설계 행을 `변경중` 으로 두고 README §3 에 올린다.
   - **기능 브랜치** (0.19.0, "수정 창구"): 위 두 경우 기준 설계·추적표를 고치지 않고 `requests/<REQ-ID>.md` 를 쓴다. 이미 있으면 새 행을 덧붙인다 — README §5 에 처리 기록이 있는 행은 고치지 않고, 바꿔야 하면 새 행으로 쓴다. 행마다 구분(`추가`/`변경`/`참조`), 현재 값과 기준 상태, 요청 값, 근거(분석 문서 절·CR)를 적는다. `변경` 행은 `추적` 모드와 같은 방법으로 같은 구성요소를 쓰는 다른 REQ·담당·진행 중 브랜치를 찾아 §2 영향 표를 채운다. 설계서 "기준" 열에는 `요청` 을 적는다.
   - 설계서 머리말에 기준 설계 버전과 "기준 미확정 구성요소 {n}건"(요청 대기 행 포함)을 적는다.
   - 기준 설계가 없으면 이 단계를 건너뛰고, 마지막 요약에 `/clvs-salesforce:design-doc 기준` 을 먼저 만들 것을 권한다 (REQ가 3건 이상이거나 같은 객체를 여러 REQ가 쓸 때).
3. 실제 Org 구조가 필요하면 `sf-architect` subagent 로 확인한다 (`sf sobject describe`, `sf data query` 읽기 전용).
4. `templates/design-template.md` 양식으로 `docs/design/<REQ-ID>_<영문요약>.md` 를 작성한다. 이미 있으면 갱신한다.
   - 새 객체·필드는 `clvs-metadata-naming` 규칙으로 API Name을 정한다 (기준 설계가 있으면 그 API Name).
   - Flow는 `clvs-flow-standards`, Apex는 `clvs-apex-standards` 기준으로 구성 요소를 나눈다.
   - 승인 프로세스(§3.1), 보고서·대시보드(§4.2), 알림(§4.3)은 분석 문서의 구성요소 후보에 Approval·Report·Notification 이 있으면 채우고, 없으면 "해당 없음" 으로 둔다.
   - 화면(§4.1): 화면마다 표준(Record Page·Dynamic Forms·Quick Action)/커스텀(LWC·Screen Flow)을 나눈다. `docs/design/screens/<REQ-ID>/README.md` 가 있으면 "시안" 열에 그 링크와 상태·결정 안을 적고, 상태가 `결정` 이면 §5 컴포넌트 분해를 §4.1 "컴포넌트 분해" 표로 가져온다 (0.21.0). 커스텀 화면인데 시안이 없고 화면이 복잡하면(입력 단계 여럿, 표와 폼이 함께, 모달 흐름) "확인 필요" 에 `/clvs-salesforce:screen-design <REQ-ID>` 를 올린다. 시안의 필드가 기준 설계와 다르면 설계서를 시안에 맞추지 않고 기준 설계 규칙대로 처리한다.
   - 연동(§6)은 인터페이스 한 줄과 정의서 링크만 둔다. 정의서가 없으면 "확인 필요" 에 `/clvs-salesforce:design-doc 인터페이스 <IF-ID>` 를 올린다.
   - 테스트 시나리오는 정상 / 예외 / 권한 / 대량(200건) 을 최소 1개씩.
   - CR 반영이면 설계서 맨 위에 CR-ID와 변경 요약을 적고, 바뀐 절을 표시한다. 이미 개발된 메타데이터 중 바꾸거나 지울 것은 배포 대상 표에 수정/삭제로 넣는다.
5. 배포 대상 메타데이터 목록을 표로 남긴다 (나중에 `deploy-check` 와 `release-note`·`pr` 이 사용).
6. `docs/requirements/README.md` 의 상태를 `설계완료` 로 바꾸고 설계서 링크를 단다 (이 REQ 행만 고친다). 추적표의 "기능 설계서" 열도 채운다 — 기능 브랜치면 추적표 대신 요청 파일 §3 에 적는다 (요청할 행이 없어도 §3 만 있는 요청 파일을 만들지 않는다. PL 의 `기준` 실행이 README 설계서 링크로 채운다). `설계완료` 는 Claude 초안 완료 상태이므로 PL 확정(G3)이 필요하다고 알린다. 기준 설계에 `추가`·`변경중` 이 생겼거나 요청 파일을 썼으면 함께 알린다.

설계서는 고객에게도 공유되는 문서이므로 내부 메모·추측은 넣지 않고, 미확정 사항은 "확인 필요" 표에 모은다.

## 마지막 요약

- 기준 설계: 대상 REQ 수, 객체 수(신규/수정/기존), 행 상태별 건수, README §3 충돌·미결 건수와 ADR 필요 건수, 버전, 처리한 변경 요청(반영·보류·반려 건수와 요청자)
- 기능 설계: 작성·갱신한 설계서, 기준 설계에 추가·변경중으로 올린 행, 또는 기능 브랜치에서 쓴 요청 파일과 요청 행 수·영향받는 다른 REQ와 담당
- 인터페이스 정의서: 매핑 필드 수(기준 설계에 추가·요청한 필드), 상대 시스템 확인 필요 건수, 정의서 상태
- 다음 할 일: 충돌·미결 → PL 결정(고객 결정이 필요하면 `req-analysis 질문지` 에 포함됨) / PL 검토 후 `기준 확정` 지시 / `설계완료` → PL 확정(G3) / 인터페이스 → 상대 시스템 합의 / 요청 파일 → 커밋·push 후 PL 에게 알리고 (PR 전에), PL 이 `cmn/baseline-<요약>` 에서 `기준` 으로 반영해 develop 에 머지한 뒤 이 브랜치에 merge (`docs/git-workflow.md` §9) / 커스텀 화면 → `screen-design <REQ-ID>` 로 시안·고객 리뷰 후 `결정`
