# 기준 설계 (Baseline)

| 항목          | 내용                                                                                                                      |
| ------------- | ------------------------------------------------------------------------------------------------------------------------- |
| 기준 버전     | v0.3 (초안)                                                                                                               |
| 대상 범위     | 개선요청 1차 — REQ 12건 (REQ-SAL-001~009, REQ-SVC-001·002, REQ-INT-001). 2차(REQ-SAL-010~012)는 1차 머지 후 따로 반영한다 |
| 대상 REQ      | 12건 — 확정 12 · 분석완료 0 · 고객확인중 0 / 영역 SAL·SVC·INT                                                             |
| 구성요소 상태 | 확정 0 · 설계 72 · 잠정 1 · 변경중 0 · 폐기 0 (data-model·automation·security 행 기준)                                    |
| 충돌 · 미결   | 6건 — 결정 3 (#1·2·3, ADR 0001·0002·0004) · 미결 3                                                                        |
| 변경 요청     | 미처리 0행 · 보류 0행 (§5)                                                                                                |
| 최종 갱신     | 2026-12-08 (`/clvs-salesforce:design-doc 기준`, 1차 범위 재작성, 브랜치 `cmn/baseline-improvement`)                       |
| 확정          | {PL 이름, YYYY-MM-DD} · 고객 리뷰 {YYYY-MM-DD, 회의록·메일}                                                               |

> 이 폴더가 Org 구조(객체·필드·Picklist 값·Record Type·자동화 진입점·권한)의 단일 원장이다. 기능 설계서(`docs/design/<REQ-ID>_*.md`)는 여기 행을 가져다 쓰고, 속성이 다르면 이 폴더를 먼저 고친다. 메타데이터는 `확정` 행만 만든다.
> 여러 개발자가 함께 쓰는 원장이다. 이 폴더의 파일(`requests/` 제외)은 PL 이 `cmn/baseline-<요약>` 브랜치에서 고치고 먼저 develop 에 머지한다. 기능 브랜치에서는 `requests/<REQ-ID>.md` 에 변경 요청을 남긴다 (`docs/git-workflow.md` §9).
> 입력: `docs/requirements/2026-12-08_개선요청_작업계획.md` (1차 REQ 12건의 구성요소 후보), 로컬 소스 `force-app/main/default/` (2026-12-08 대조), `docs/org/overview.md`.
> 범위: PL 지시(2026-12-08)로 이번 기준 설계 검토는 1차 항목만 한다. v0.2 까지 넣었던 2차 구성요소(기회제품 삭제 플래그, 수주품목, 패키지 OEM 전환, 마감유형 값)는 이 버전에서 뺐다. 2차를 시작할 때 `design-doc 기준` 으로 다시 넣는다.

## 구성

| 파일                                              | 내용                                                                                                                                                                                             |
| ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `README.md`                                       | 개요, 객체 목록, ERD, 충돌·미결, 버전 이력, 변경 요청 처리                                                                                                                                       |
| `data-model.md`                                   | 객체별 필드, Record Type·화면, Validation Rule, Picklist 값 집합                                                                                                                                 |
| `automation.md`                                   | 객체별 자동화 진입점과 처리 순서, 승인, 스케줄·비동기, 연동, 알림                                                                                                                                |
| `security.md`                                     | OWD, Role, Permission Set·PSG, 객체·필드 권한, Sharing Rule, system mode 범위                                                                                                                    |
| `traceability.md`                                 | REQ × 구성요소 추적표, 공유 구성요소                                                                                                                                                             |
| `requests/<REQ-ID>.md`                            | 기능 브랜치에서 남긴 기준 설계 변경 요청 (요청자만 쓴다, 행은 덧붙이기만)                                                                                                                        |
| `../deliverables/FKSM_기준설계_검토_v<버전>.xlsx` | 사람이 검토·협의하는 검토서. 원장에서 `python scripts/baseline/build_review_xlsx.py` 로 만들고, 검토 의견(노란 칸)은 `scripts/baseline/read_review_xlsx.py` 로 읽어 원장에 반영한 뒤 다시 만든다 |

## 구성요소 상태

| 상태     | 뜻                                                         | 바꾸는 주체 |
| -------- | ---------------------------------------------------------- | ----------- |
| `잠정`   | 근거 REQ가 모두 확정 전이거나 충돌 미결                    | design-doc  |
| `설계`   | 확정 REQ 근거, 충돌 없음. PL 확정 대기                     | design-doc  |
| `확정`   | PL 기준 확정(G3). 이 행대로 메타데이터를 만든다            | PL 지시     |
| `변경중` | 확정 행을 바꾸는 근거(확정 REQ·승인 CR)가 생겨 재확정 대기 | design-doc  |
| `폐기`   | 근거 REQ가 모두 제외되었거나 다른 행에 병합됨              | PL 지시     |

## 1. 객체 목록

| 객체         | API Name                                         | 구분        | 용도                                                        | 주요 관계                                        | 예상 건수 | 출처 REQ                                | 상태 |
| ------------ | ------------------------------------------------ | ----------- | ----------------------------------------------------------- | ------------------------------------------------ | --------- | --------------------------------------- | ---- |
| 견적         | `Quote`                                          | 기존        | 견적. 파일 일괄 다운로드·PDF·새로고침 화면, 과거 승인 댓글  | `Account` (`AccountId`, `Use_Cust__c` Lookup)    | —         | REQ-SAL-001, 006, 007, 009, REQ-INT-001 | 설계 |
| 견적제품     | `QuoteLineItem`                                  | 수정        | 표준원가 3필드 추가, 편집 화면 변경                         | `Quote` (Master-Detail), `Asset`·`Case` (Lookup) | 확인 필요 | REQ-SAL-002~005, 009, REQ-INT-001       | 설계 |
| 견적제품상세 | `QuoteLineDetail__c`                             | 기존        | 상세 행 순서                                                | `QuoteLineItem` (Lookup)                         | —         | REQ-SAL-005                             | 설계 |
| Repair/AS    | `Case`                                           | 수정        | 승인 단계 처리일시 마커 추가, 승인 Comment 처리, AS No 조회 | `Asset` (Lookup)                                 | —         | REQ-SVC-001, REQ-SAL-004                | 설계 |
| Seal List    | `Asset`                                          | 수정        | 거래처 / BoM Formula 추가, Item No 조회                     | `Account` (Lookup)                               | —         | REQ-SVC-002, REQ-SAL-004                | 설계 |
| 거래처       | `Account`                                        | 기존        | 거래처코드 검색·List Price 사용처 코드                      | —                                                | —         | REQ-SAL-008, REQ-INT-001                | 설계 |
| 파일 폴더    | `FileUpload__c`                                  | 기존        | 일괄 다운로드 대상                                          | `Parent_Record_Id__c` (Text)                     | —         | REQ-SAL-001                             | 설계 |
| 승인         | `ProcessInstanceWorkitem`, `ProcessInstanceStep` | 기존 (표준) | 과거 댓글 조회 버튼 배치 화면                               | —                                                | —         | REQ-SAL-009                             | 설계 |

> 구분: 신규 / 수정(필드 추가) / 기존(필드 추가 없이 화면·로직만 바뀜). 1차에 신규 객체는 없다. 예상 건수는 기능 설계에서 Org 조회(`SELECT COUNT()`)로 채운다.

## 2. ERD

관계 필드와 External ID만 그린다. 필드 전체는 `data-model.md` 에 있다. 1차는 새 관계를 만들지 않는다.

```mermaid
erDiagram
    Account ||--o{ Quote : "AccountId"
    Account |o--o{ Quote : "Use_Cust__c"
    Quote ||--o{ QuoteLineItem : "QuoteId"
    QuoteLineItem ||--o{ QuoteLineDetail__c : "QuoteLineItem__c"
    Case |o--o{ QuoteLineItem : "Case__c"
    Asset |o--o{ QuoteLineItem : "Equipment_Item_No__c"
    Account ||--o{ Asset : "AccountId"
    Asset |o--o{ Case : "AssetId"
```

## 3. 충돌 · 미결

| #   | 구분     | 대상                                                | 관련 REQ                                           | 내용                                                                                                                                                                                                                                                      | 해결안                                                                                                                                           | 권장                                                                                | ADR                                                | 상태 | 결정 (일자·결정자·근거)                                                                                                                                                                       |
| --- | -------- | --------------------------------------------------- | -------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------- | -------------------------------------------------- | ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | 미결     | 신규 API Name 형식 (필드 5개)                       | REQ-SAL-002, REQ-SVC-001, REQ-SVC-002              | CLVS 표준은 필드 PascalCase(`StdDirCost__c`). 기존 Org 는 필드 `Snake_Case__c` 이다. `.claude/rules/client-conventions.md` 의 접두어·형식이 비어 있었다                                                                                                   | A) 기존 Org 관례 유지 (`Std_Dir_Cost__c`) B) CLVS 표준 (`StdDirCost__c`)                                                                         | A — 같은 객체의 기존 필드와 형식을 맞춘다. 결정을 client-conventions 에 기록        | `docs/decisions/0001-api-name-convention.md`       | 결정 | 2026-12-08 PL — A 결정. 기존 Org 관례 유지(필드 `Snake_Case__c`, Picklist 값 API 이름 = 한글 Label). `.claude/rules/client-conventions.md` 기록                                               |
| 2   | 미결     | 신규 필드 FLS·Apex 클래스 접근 부여 방식, 할당 대상 | REQ-SAL-002, REQ-SAL-009, REQ-SVC-001, REQ-SVC-002 | 현재 영업 Profile 4종이 객체 권한을 Profile 로 받는다(보안 점검 2026-12-08). 원문 REQ-SAL-002 는 "권한 세트·프로필 전체에 FLS". 할당 대상 사용자(직무·Profile)가 원문에 없다                                                                              | A) 기능 PS 신설 + 배포 후 수동 작업으로 대상 사용자에게 할당 B) 영업 Profile 에 FLS·클래스 접근 추가                                             | A — CLVS 권한 모델이고 Profile FLS 추가는 hook 이 막는다                            | `docs/decisions/0002-profile-based-permissions.md` | 결정 | 2026-12-08 PL — B 결정. 현재 Profile 방식 유지, 영업 Profile 에 FLS·Apex 클래스 접근을 PL 이 직접 설정. 기능 PS 신설 안 함. 작업 목록 `security.md` §5. `.claude/rules/security.md` 예외 기록 |
| 3   | 미결     | 기존 ERP 연동 인증 (`IF-ERP-001`·`002`·`005`)       | REQ-SAL-002, REQ-SVC-001, REQ-INT-001              | Named Credential 없이 `http://` 엔드포인트를 코드 상수·`FKSM_API_KEY__c` 에서 읽는다. CLAUDE.md 연동 기준(Named Credential + External Credential)과 다르다                                                                                                | A) 이번 범위는 기존 방식 유지, 전환은 별도 REQ B) 이번 범위에서 `NC_ERP` 로 전환                                                                 | A — 개선요청 범위 밖이고 ERP 쪽 TLS·인증 합의가 필요하다. 유지 근거를 ADR 로 남긴다 | `docs/decisions/0004-erp-integration-auth-keep.md` | 결정 | 2026-12-08 PL — A 결정. 이번 범위는 기존 인증 방식 유지, Named Credential 전환은 별도 REQ                                                                                                     |
| 4   | Org 확인 | 승인 완료 Lightning Page (`ProcessInstanceStep`)    | REQ-SAL-009                                        | 로컬 소스에 없다. 승인 대기 페이지는 `Approval_Request_Record_Page`                                                                                                                                                                                       | Org 에서 이름 확인 후 retrieve                                                                                                                   | —                                                                                   |                                                    | 미결 |                                                                                                                                                                                               |
| 5   | Org 확인 | `Workflow:Case` 필드 업데이트, 회수 시 결재 상태 값 | REQ-SVC-001                                        | `FieldUpdate_ApprovalStepActionDt` 를 넣을 `Workflow:Case` 가 로컬에 없다(`manifest/retrieve-scope.xml` 범위 밖). 회수 액션 `ActionFieldUpdate_Cancel` 이 `Approval_Status__c` 를 `Rejected` 로 바꾸면 '팀장 반려' 감지와 겹쳐 Comment 없는 회수가 막힌다 | `Workflow:Case` retrieve 후 값 확인. `Rejected` 면 회수·반려 구분 조건(예: 회수 액션 값 분리 또는 Step 상태 `Removed` 확인)을 기능 설계에 넣는다 | 먼저 retrieve                                                                       |                                                    | 미결 |                                                                                                                                                                                               |
| 6   | 미결     | 상신 시점 Comment 읽기                              | REQ-SVC-001                                        | 원문 위험 — 상신 때 `ProcessInstanceStep.Comments` 를 before update 에서 읽지 못하면 Comment 필수화가 안 된다                                                                                                                                             | A) 개발 Org 에서 먼저 검증 후 Trigger 방식 B) 안 되면 '결재 요청' 커스텀 LWC 로 상신                                                             | A 로 검증 — 기능 설계 첫 작업                                                       |                                                    | 미결 |                                                                                                                                                                                               |

> 구분: `충돌`(속성 불일치) · `중복 병합`(이름만 다른 같은 항목) · `진입점`(같은 객체의 Flow·Trigger 혼재) · `변경`(확정 행 변경 전 → 후) · `폐기 후보` · `Org 확인` · `미결`(권한 주체 등 원문에 없음)
> ADR: `필요` / ADR 파일명. 상태: `미결` / `결정`. 1차 범위에 고객 결정이 필요한 미결은 없다 (#4·#5 는 Org 확인, #6 은 개발 Org 검증).
> 1차 REQ 사이 속성 충돌·중복 병합·진입점 혼재는 없다. 같은 구성요소는 `traceability.md` §2 에 모았다.
> 2차 결정 ADR 0003(삭제 플래그 기회제품 단가 0)과 v0.2 의 2차 미결(삭제일 유형, 기회제품 관련 목록, `TriggerHandler_Package` 결함, Q#7·Q#10)은 2차 기준 설계 때 다시 올린다.

## 4. 버전 이력

| 버전 | 일자       | 내용                                                                                                                                                                                                                                      | 근거 (REQ · CR · 변경 요청)                   | 확정자 |
| ---- | ---------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------- | ------ |
| v0.3 | 2026-12-08 | 1차 범위로 다시 작성 (PL 지시). v0.1·v0.2(1·2차 15건, git 이력)를 초기화하고 1차 12건만 반영. PL 결정 중 1차에 해당하는 API Name 기존 관례(ADR 0001), Profile 권한 유지(ADR 0002), ERP 인증 유지(ADR 0004)를 유지하고 §3 번호를 새로 매김 | REQ-SAL-001~009, REQ-SVC-001·002, REQ-INT-001 | —      |

## 5. 변경 요청 처리

`requests/` 의 요청 행을 처리한 기록이다. design-doc `기준` 이 처리할 때 한 행씩 덧붙인다. 여기에 없는 요청 행은 미처리다.

| 요청 파일 | 행  | 요청자 | 결과 | 반영 버전 | 처리일 | 사유 · 대상 행 |
| --------- | --- | ------ | ---- | --------- | ------ | -------------- |

> 결과: `반영`(기준 설계에 들어감) · `병합`(같은 뜻의 다른 행으로, 사유에 대상 행) · `보류`(근거 REQ·CR 미확정, 충돌 미결 — 다음 실행 때 다시 본다) · `반려`(PL 지시로만, 사유 필수). 같은 행이 `보류` 뒤 `반영` 되면 새 행을 덧붙인다.
