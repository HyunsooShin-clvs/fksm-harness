# 기준 설계 (Baseline)

| 항목          | 내용                                                                                    |
| ------------- | --------------------------------------------------------------------------------------- |
| 기준 버전     | v0.1 (초안)                                                                             |
| 대상 REQ      | 12건 — 확정 이후 10 · 분석완료 0 · 고객확인중 2 (REQ-SAL-011·012) / 영역 SAL            |
| 구성요소 상태 | 확정 0 · 설계 60 · 잠정 51 · 변경중 0 · 폐기 4 (data-model·automation·security 행 기준) |
| 충돌 · 미결   | 10건 — 결정 4 (#1·2·3·7, ADR 0001~0004) · 미결 6                                        |
| 변경 요청     | 미처리 0행 · 보류 0행 (§5)                                                              |
| 최종 갱신     | 2026-12-08 (`/clvs-salesforce:design-doc 기준 SAL`, 브랜치 `cmn/baseline-improvement`)  |
| 확정          | {PL 이름, YYYY-MM-DD} · 고객 리뷰 {YYYY-MM-DD, 회의록·메일}                             |

> 이 폴더가 Org 구조(객체·필드·Picklist 값·Record Type·자동화 진입점·권한)의 단일 원장이다. 기능 설계서(`docs/design/<REQ-ID>_*.md`)는 여기 행을 가져다 쓰고, 속성이 다르면 이 폴더를 먼저 고친다. 메타데이터는 `확정` 행만 만든다.
> 여러 개발자가 함께 쓰는 원장이다. 이 폴더의 파일(`requests/` 제외)은 PL 이 `cmn/baseline-<요약>` 브랜치에서 고치고 먼저 develop 에 머지한다. 기능 브랜치에서는 `requests/<REQ-ID>.md` 에 변경 요청을 남긴다 (`docs/git-workflow.md` §9).
> 입력: `docs/requirements/2026-12-08_개선요청_작업계획.md` (REQ-SAL-001~012 구성요소 후보), 로컬 소스 `force-app/main/default/` (2026-12-08 대조), `docs/org/overview.md`. 영역 SVC·INT(REQ-SVC-001·002, REQ-INT-001)는 아직 반영하지 않았다.

## 구성

| 파일                   | 내용                                                                          |
| ---------------------- | ----------------------------------------------------------------------------- |
| `README.md`            | 개요, 객체 목록, ERD, 충돌·미결, 버전 이력, 변경 요청 처리                    |
| `data-model.md`        | 객체별 필드, Record Type·화면, Validation Rule, Picklist 값 집합              |
| `automation.md`        | 객체별 자동화 진입점과 처리 순서, 승인, 스케줄·비동기, 연동, 알림             |
| `security.md`          | OWD, Role, Permission Set·PSG, 객체·필드 권한, Sharing Rule, system mode 범위 |
| `traceability.md`      | REQ × 구성요소 추적표, 공유 구성요소                                          |
| `requests/<REQ-ID>.md` | 기능 브랜치에서 남긴 기준 설계 변경 요청 (요청자만 쓴다, 행은 덧붙이기만)     |

## 구성요소 상태

| 상태     | 뜻                                                         | 바꾸는 주체 |
| -------- | ---------------------------------------------------------- | ----------- |
| `잠정`   | 근거 REQ가 모두 확정 전이거나 충돌 미결                    | design-doc  |
| `설계`   | 확정 REQ 근거, 충돌 없음. PL 확정 대기                     | design-doc  |
| `확정`   | PL 기준 확정(G3). 이 행대로 메타데이터를 만든다            | PL 지시     |
| `변경중` | 확정 행을 바꾸는 근거(확정 REQ·승인 CR)가 생겨 재확정 대기 | design-doc  |
| `폐기`   | 근거 REQ가 모두 제외되었거나 다른 행에 병합됨              | PL 지시     |

## 1. 객체 목록

| 객체         | API Name                                         | 구분        | 용도                                              | 주요 관계                                                                              | 예상 건수 | 출처 REQ                             | 상태 |
| ------------ | ------------------------------------------------ | ----------- | ------------------------------------------------- | -------------------------------------------------------------------------------------- | --------- | ------------------------------------ | ---- |
| 견적         | `Quote`                                          | 수정        | 견적. 엑셀업로드 차단 Formula 추가, 화면·PDF 변경 | `Opportunity` (Lookup)                                                                 | 확인 필요 | REQ-SAL-001, 006, 007, 009, 011, 012 | 설계 |
| 견적제품     | `QuoteLineItem`                                  | 수정        | 표준원가 3필드, 기회제품 연결 추가                | `Quote` (Master-Detail), `OpportunityLineItem` (Lookup, 신규), `Asset`·`Case` (Lookup) | 확인 필요 | REQ-SAL-002~006, 009, 011, 012       | 설계 |
| 견적제품상세 | `QuoteLineDetail__c`                             | 기존        | 상세 행 순서                                      | `QuoteLineItem` (Lookup)                                                               | —         | REQ-SAL-005                          | 설계 |
| 기회         | `Opportunity`                                    | 수정        | 마감유형 값 추가, 금액 처리                       | `Package__c`·`Quote`(`SyncedQuote__c`) (Lookup)                                        | —         | REQ-SAL-010, 011, 012                | 설계 |
| 기회제품     | `OpportunityLineItem`                            | 수정        | 삭제 플래그·진행수주 추가                         | `Opportunity`, `OrderProduct__c` (Lookup, 신규)                                        | 확인 필요 | REQ-SAL-011                          | 잠정 |
| 수주품목     | `OrderProduct__c`                                | 수정        | 삭제 플래그 추가                                  | `OpportunityLineItem`·`Opportunity`·`Quote` (Lookup)                                   | 확인 필요 | REQ-SAL-011                          | 잠정 |
| 패키지       | `Package__c`                                     | 수정        | 원본 패키지 Lookup 추가                           | `Package__c` (Lookup, 신규 자기 참조)                                                  | —         | REQ-SAL-010, 012                     | 잠정 |
| Repair/AS    | `Case`                                           | 기존        | AS No 조회                                        | `Asset` (Lookup)                                                                       | —         | REQ-SAL-004                          | 설계 |
| Seal List    | `Asset`                                          | 기존        | Item No 조회                                      | —                                                                                      | —         | REQ-SAL-004                          | 설계 |
| 거래처       | `Account`                                        | 기존        | 거래처코드 검색                                   | —                                                                                      | —         | REQ-SAL-008                          | 설계 |
| 파일 폴더    | `FileUpload__c`                                  | 기존        | 일괄 다운로드 대상                                | `Parent_Record_Id__c` (Text)                                                           | —         | REQ-SAL-001                          | 설계 |
| 승인         | `ProcessInstanceWorkitem`, `ProcessInstanceStep` | 기존 (표준) | 과거 댓글 조회 버튼 배치 화면                     | —                                                                                      | —         | REQ-SAL-009                          | 설계 |

> 구분: 신규 / 수정 / 기존. 이 영역에 신규 객체는 없다. 예상 건수는 기능 설계에서 Org 조회(`SELECT COUNT()`)로 채운다.

## 2. ERD

관계 필드와 External ID만 그린다. 필드 전체는 `data-model.md` 에 있다. 이 영역에서 새로 생기는 관계는 `(신규)` 로 표시했다.

```mermaid
erDiagram
    Account ||--o{ Opportunity : "AccountId"
    Package__c ||--o{ Opportunity : "Package__c"
    Package__c |o--o{ Package__c : "Source_Package__c (신규)"
    Opportunity ||--o{ Quote : "OpportunityId"
    Opportunity |o--o| Quote : "SyncedQuote__c"
    Opportunity ||--o{ OpportunityLineItem : "OpportunityId"
    Quote ||--o{ QuoteLineItem : "QuoteId"
    QuoteLineItem ||--o{ QuoteLineDetail__c : "QuoteLineItem__c"
    OpportunityLineItem |o--o{ QuoteLineItem : "Opportunity_Line_Item__c (신규)"
    OpportunityLineItem |o--o{ OrderProduct__c : "OpportunityLineItem__c"
    OrderProduct__c |o--o{ OpportunityLineItem : "Active_Order__c (신규)"
    Case |o--o{ QuoteLineItem : "Case__c"
    Asset |o--o{ QuoteLineItem : "Equipment_Item_No__c"
    Asset |o--o{ Case : "AssetId"
```

## 3. 충돌 · 미결

| #   | 구분     | 대상                                                               | 관련 REQ                                           | 내용                                                                                                                                                                                                                | 해결안                                                                                                                                                                                                                                                   | 권장                                                                                                                                                                                            | ADR                                                      | 상태 | 결정 (일자·결정자·근거)                                                                                                                                                                                              |
| --- | -------- | ------------------------------------------------------------------ | -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------- | ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | 미결     | 신규 API Name 형식 (필드 8개, Picklist 값 1개)                     | REQ-SAL-002, REQ-SAL-010, REQ-SAL-011, REQ-SAL-012 | CLVS 표준은 필드 PascalCase(`StdDirCost__c`)·Picklist 값 영문 PascalCase. 기존 Org 는 필드 `Snake_Case__c`, `CloseType__c` 값 API 이름이 한글이다. `.claude/rules/client-conventions.md` 의 접두어·형식이 비어 있다 | A) 기존 Org 관례 유지 (`Std_Dir_Cost__c`, 값 `패키지 수주실패`) B) CLVS 표준 (`StdDirCost__c`, 값 `PackageLost`)                                                                                                                                         | A — 같은 객체의 기존 필드와 형식을 맞추고, 기존 Trigger 가 마감유형 값을 한글 문자열로 비교한다. 결정을 client-conventions 에 기록                                                              | `docs/decisions/0001-api-name-convention.md`             | 결정 | 2026-12-08 PL — A 결정. 기존 Org 관례 유지(필드 `Snake_Case__c`, `CloseType__c` 값 API 이름 = 한글 Label). `.claude/rules/client-conventions.md` 기록                                                                |
| 2   | 미결     | 신규 필드 FLS·Apex 클래스 접근 부여 방식, 할당 대상                | REQ-SAL-002, REQ-SAL-009, REQ-SAL-011, REQ-SAL-012 | 현재 영업 Profile 4종이 객체 권한을 Profile 로 받는다(보안 점검 2026-12-08). 원문 REQ-SAL-002 는 "권한 세트·프로필 전체에 FLS". 할당 대상 사용자(직무·Profile)가 원문에 없다                                        | A) 기능 PS 신설(`security.md` §3) + 배포 후 수동 작업으로 대상 사용자에게 할당 B) 영업 Profile 에 FLS 추가                                                                                                                                               | A — CLVS 권한 모델이고 Profile FLS 추가는 hook 이 막는다. 보안 점검 조치 #3(Profile → PS 전환)의 첫 단계. 할당 대상은 PL 이 Profile 목록으로 정한다                                             | `docs/decisions/0002-profile-based-permissions.md`       | 결정 | 2026-12-08 PL — B 결정. 현재 Profile 방식 유지, 영업 Profile 에 FLS·Apex 클래스 접근을 PL 이 직접 설정. 기능 PS 신설 안 함(`security.md` §3 폐기). 작업 목록 `security.md` §5. `.claude/rules/security.md` 예외 기록 |
| 3   | 미결     | 삭제 플래그 기회제품의 기회 금액 제외 (Q#9 회신)                   | REQ-SAL-011                                        | 기회제품이 있는 Opportunity 의 `Amount` 는 기회제품 합계로 계산되고 직접 바꿀 수 없다. 기회제품 행을 남긴 채 금액에서 빼야 한다                                                                                     | A) Roll-Up Summary `Opportunity.Active_Amount__c`(SUM `TotalPrice`, `Is_Deleted__c = false`)를 새 기준 금액으로 하고 보고서·대시보드·Forecast 기준을 바꿈 B) 삭제 플래그 때 그 행의 단가를 0 으로 바꾸고 원래 값은 별도 필드에 보관 (`Amount` 기준 유지) | 미정 — A 는 `Amount` 를 쓰는 기존 보고서·dlrs 롤업·Collaborative Forecast 를 바꿔야 하고, B 는 Forecast 연동(IF-ERP-002)·수주등록(IF-ERP-003)에 0원 행이 실린다. `sf-architect` 검토 후 PL 결정 | `docs/decisions/0003-deleted-opportunity-line-amount.md` | 결정 | 2026-12-08 PL — B 결정. 삭제 플래그 때 기회제품 단가를 0 으로 바꾸고 원래 단가는 `OpportunityLineItem.Original_Unit_Price__c` 에 보관. `Amount` 기준 유지                                                            |
| 4   | 미결     | `OpportunityLineItem.Deleted_Date__c` 유형                         | REQ-SAL-011                                        | 원문에 유형이 없다                                                                                                                                                                                                  | A) Date B) Date/Time                                                                                                                                                                                                                                     | B — 같은 날 여러 번 동기화해도 삭제 표시 순서를 구분할 수 있다                                                                                                                                  |                                                          | 미결 |                                                                                                                                                                                                                      |
| 5   | Org 확인 | 승인 완료 Lightning Page (`ProcessInstanceStep`)                   | REQ-SAL-009                                        | 로컬 소스에 없다. 승인 대기 페이지는 `Approval_Request_Record_Page`                                                                                                                                                 | Org 에서 이름 확인 후 retrieve                                                                                                                                                                                                                           | —                                                                                                                                                                                               |                                                          | 미결 |                                                                                                                                                                                                                      |
| 6   | Org 확인 | 기회제품 관련 목록 숨김 (Q#8 회신)                                 | REQ-SAL-011                                        | 원문의 `oppLineItemRelatedList` LWC 가 로컬에 없다. 표준 관련 목록이면 삭제 플래그 행을 숨길 수 없다                                                                                                                | A) Dynamic Related List 필터 `Is_Deleted__c = false` (기회제품 지원 여부 확인) B) 커스텀 관련 목록 LWC                                                                                                                                                   | A 가 되면 A (표준 우선)                                                                                                                                                                         |                                                          | 미결 |                                                                                                                                                                                                                      |
| 7   | 미결     | 기존 ERP 연동 인증 (`IF-ERP-001`~`004`)                            | REQ-SAL-002, REQ-SAL-011                           | Named Credential 없이 `http://` 엔드포인트를 코드 상수·`FKSM_API_KEY__c` 에서 읽는다. CLAUDE.md 연동 기준(Named Credential + External Credential)과 다르다                                                          | A) 이번 범위는 기존 방식 유지, 전환은 별도 REQ B) 이번 범위에서 `NC_ERP` 로 전환                                                                                                                                                                         | A — 개선요청 범위 밖이고 ERP 쪽 TLS·인증 합의가 필요하다. 유지 근거를 ADR 로 남긴다                                                                                                             | `docs/decisions/0004-erp-integration-auth-keep.md`       | 결정 | 2026-12-08 PL — A 결정. 이번 범위는 기존 인증 방식 유지, Named Credential 전환은 별도 REQ                                                                                                                            |
| 8   | 미결     | `TriggerHandler_Package` 기존 결함 (루프 안 SOQL·재귀 방지 플래그) | REQ-SAL-010                                        | 원문 "이번 범위 밖". REQ-SAL-010 이 같은 파일을 고친다                                                                                                                                                              | A) 결함(DEF) 등록 후 REQ-SAL-010 과 함께 조치 B) 범위 밖 유지                                                                                                                                                                                            | PL 판단                                                                                                                                                                                         |                                                          | 미결 |                                                                                                                                                                                                                      |
| 9   | 미결     | `IF-ERP-003` 수주등록 전송 키                                      | REQ-SAL-011                                        | Q#7(ERP 팀) 미회신. 관련 행은 `잠정`                                                                                                                                                                                | 회신 후 반영                                                                                                                                                                                                                                             | —                                                                                                                                                                                               |                                                          | 미결 |                                                                                                                                                                                                                      |
| 10  | 미결     | OEM 전환 복제 견적의 결재상태                                      | REQ-SAL-012                                        | Q#10(고객) 미회신. 원본 값 '승인'이 그대로 복사되면 승인 이력 없는 '승인' 견적이 생긴다                                                                                                                             | 회신 후 반영                                                                                                                                                                                                                                             | —                                                                                                                                                                                               |                                                          | 미결 |                                                                                                                                                                                                                      |

> 구분: `충돌`(속성 불일치) · `중복 병합`(이름만 다른 같은 항목) · `진입점`(같은 객체의 Flow·Trigger 혼재) · `변경`(확정 행 변경 전 → 후) · `폐기 후보` · `Org 확인` · `미결`(권한 주체 등 원문에 없음)
> ADR: `필요` / ADR 파일명. 상태: `미결` / `결정`. 고객 결정이 필요한 미결(#9·#10)은 `req-analysis 질문지` 에 함께 나온다.
> 이 영역에서 REQ 사이 속성 충돌·중복 병합·진입점 혼재는 없다. 같은 구성요소는 `traceability.md` §2 에 모았다.

## 4. 버전 이력

| 버전 | 일자       | 내용                                                                                                                                                                                                                    | 근거 (REQ · CR · 변경 요청) | 확정자 |
| ---- | ---------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------- | ------ |
| v0.1 | 2026-12-08 | 최초 작성 (영역 SAL). PL 결정 반영 — §3 #1 API Name 기존 관례, #2 Profile 권한 유지(기능 PS 후보 4개 폐기, `security.md` §5 작업 목록), #3 삭제 플래그 기회제품 단가 0(`Original_Unit_Price__c` 추가), #7 ERP 인증 유지 | REQ-SAL-001~012             | —      |

## 5. 변경 요청 처리

`requests/` 의 요청 행을 처리한 기록이다. design-doc `기준` 이 처리할 때 한 행씩 덧붙인다. 여기에 없는 요청 행은 미처리다.

| 요청 파일 | 행  | 요청자 | 결과 | 반영 버전 | 처리일 | 사유 · 대상 행 |
| --------- | --- | ------ | ---- | --------- | ------ | -------------- |

> 결과: `반영`(기준 설계에 들어감) · `병합`(같은 뜻의 다른 행으로, 사유에 대상 행) · `보류`(근거 REQ·CR 미확정, 충돌 미결 — 다음 실행 때 다시 본다) · `반려`(PL 지시로만, 사유 필수). 같은 행이 `보류` 뒤 `반영` 되면 새 행을 덧붙인다.
