# 자동화 인벤토리

> 기준 버전 v0.3 (개선요청 1차, 영역 SAL·SVC·INT). 객체당 진입점은 하나다 (CLAUDE.md 플랫폼 기준). 같은 객체에 Flow와 Apex Trigger 진입점이 함께 필요하면 `README.md` §3 `진입점` 으로 올리고 ADR로 결정한다.
> 진입점 판단: 표준 기능 → Flow → Apex 순서와 `sf-architect` 의 자동화 밀도 기준(약 15개 미만 Flow / 15–30 Flow + Invocable / 30개 초과 Trigger).
> 1차 대상 객체는 모두 기존 고객사 Trigger 프레임워크(`Tri_<Object>` + `TriggerHandler_<Object>`, `.claude/rules/client-conventions.md`)가 진입점이다. 새 진입점(Flow·Trigger)은 만들지 않는다. 레코드 저장 자동화를 바꾸는 것은 `Case`(REQ-SVC-001) 하나이고, 나머지는 화면(LWC)·Controller 처리다.

## 1. 객체별 진입점

| 객체            | 진입점                         | 이름 (API)                                                    | 처리 수 (이 범위) | 기존 Org 자동화                                                              | 판단 근거                                                                                                                                                                                          | 출처 REQ                              | 상태 |
| --------------- | ------------------------------ | ------------------------------------------------------------- | ----------------- | ---------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------- | ---- |
| `QuoteLineItem` | Apex Trigger (기존, 변경 없음) | `Tri_QuoteLineItem` + `TriggerHandler_QuoteLineItem`          | 0                 | `Tri_QuoteLineItem` (update 시 `Que_QuoteEstimateSync` 실행)                 | 견적제품 처리는 화면 Controller(`Ctr_CreateQuote`)에서 한다. Trigger 는 Forecast 연동 경로로만 영향                                                                                                | REQ-SAL-003, REQ-SAL-004, REQ-SAL-005 | 설계 |
| `Case`          | Apex Trigger (기존)            | `Tri_Case` + `TriggerHandler_Case`                            | 1                 | `Tri_Case` (Record-Triggered Flow 없음. `create_case_to_erp` 는 Screen Flow) | 승인 Comment(`ProcessInstanceStep.Comments`)는 Validation Rule·Flow 로 읽고 막을 수 없다. 승인 중 레코드 잠금으로 after DML·Queueable 불가 → before update 에서 `Trigger.new` 직접 수정·`addError` | REQ-SVC-001                           | 설계 |
| `Asset`         | (변경 없음)                    | `Tri_SealList` + Flow `SealList_RepCustNm_Update` (기존 혼재) | 0                 | 기존 혼재 — `docs/org/overview.md`                                           | REQ-SVC-002 는 Formula 필드만 추가                                                                                                                                                                 | REQ-SVC-002                           | 설계 |

> `Quote` 의 진입점 `Tri_Quote` + `TriggerHandler_Quote`(기존)는 1차에서 바뀌지 않는다. 견적 처리는 §2 "화면·서비스 처리" 에 있다.

## 2. 객체별 처리 목록

### `Case`

| 순서 | 이벤트              | 처리                                                                                                                                                                                                                                                                                                                                                                                                                              | 구현 위치                                      | 실행 모드                                                              | 출처 REQ    | 상태 |
| ---- | ------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------- | ---------------------------------------------------------------------- | ----------- | ---- |
| 1    | before update       | 승인 Comment 처리 — 상신(제출자)·팀장 단계(`ApprovalProcess_1`) 승인·반려 때 Comment 가 없으면 `addError`(부서장 단계 `ApprovalProcess_2` 는 선택). 최종 승인으로 끝날 때만 `Sales_Mgr_Comment__c`·`Sales_Mgr__c`·`Sales_Mgr_Comment_Dt__c` 덮어씀(이번 차수 팀장 Step, 없으면 제출자). 최신 ProcessInstance 의 Step 만 사용. 회수는 검증·갱신하지 않음(반려와 구분 — README §3 #5). 감지 마커: `Approval_Step_Action_Dt__c` 변경 | `TriggerHandler_Case.handleApprovalComments()` | 기존(API 66.0, system mode) — `ProcessInstanceStep`·`ProcessNode` 조회 | REQ-SVC-001 | 설계 |
| 2    | after update (기존) | 최종 승인 때 Case ERP 연동(IF-ERP-005) — 세 필드가 함께 실림, 현행 유지                                                                                                                                                                                                                                                                                                                                                           | 기존 (`Client_Case`)                           | 기존                                                                   | REQ-SVC-001 | 설계 |

> 배포 전 진행 중인 결재 건은 Comment 가 비면 그대로 둔다 (원문). 상신 시점에 Comment 를 읽지 못하면 '결재 요청' 커스텀 LWC 방식으로 바꾼다 (원문 위험, README §3 #6).

### 화면·서비스 처리 (Trigger 밖)

레코드 저장 이벤트가 아니라 화면(LWC)·Quick Action 에서 호출하는 처리다.

| 순서 | 이벤트                            | 처리                                                                                                                                                               | 구현 위치                                                                         | 실행 모드               | 출처 REQ    | 상태 |
| ---- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------- | ----------------------- | ----------- | ---- |
| 1    | 화면 — 파일 관리 카드             | 파일 전체 zip 다운로드 (표준 서블릿 URL, Apex 없음)                                                                                                                | LWC `fileFolderingManager`                                                        | —                       | REQ-SAL-001 | 설계 |
| 2    | 화면 — 견적제품 저장·조회         | ERP 표준원가 3항목 ↔ 필드 매핑                                                                                                                                     | `Ctr_CreateQuote`                                                                 | 기존(API 64.0)          | REQ-SAL-002 | 설계 |
| 3    | 화면 — 견적 복제                  | 표준원가 3항목 복제                                                                                                                                                | `Ctr_DuplicateRecord`                                                             | 기존(API 64.0)          | REQ-SAL-002 | 설계 |
| 4    | 화면 — 견적제품 저장              | Price Type = New 이면 `Ref_Level__c = null` (잠긴 견적은 확인 규칙대로 변경하지 않음)                                                                              | `Ctr_CreateQuote`                                                                 | 기존                    | REQ-SAL-003 | 설계 |
| 5    | 화면 — AS No 적용                 | Case 품목코드·Asset·수량 조회(`Co_Cd__c` 조건 추가) → 견적제품에 덮어씀, 빈 값 미매핑, 품목코드 변경 시 단가 초기화                                                | `Ctr_RepairSearch.searchCaseByRepairReqNo` + LWC `createQuoteLineItemV2`          | 기존(API 65.0)          | REQ-SAL-004 | 설계 |
| 6    | 화면 — 행 순서                    | `SortOrder`·`Sort_Order__c` 저장, 상세 조회 정렬                                                                                                                   | LWC `createQuoteLineItemV2`, `Ctr_QuoteLineDetail`                                | 기존(API 61.0)          | REQ-SAL-005 | 설계 |
| 7    | 화면 — 견적 PDF                   | 품명/규격 HTML escape 후 줄바꿈 지점 삽입 (A안 U+200B, 안 되면 B안 구분자 뒤 공백 — Q#2 회신)                                                                      | `Ctr_QuotePdfInfo`, `MakeQuotePdf.page`                                           | 기존(API 64.0)          | REQ-SAL-006 | 설계 |
| 8    | 화면 — 품목수정 저장              | 저장 후 `notifyRecordUpdateAvailable`                                                                                                                              | LWC `quickActionItemSearch`                                                       | —                       | REQ-SAL-007 | 설계 |
| 9    | 화면 — 거래처 picker              | `Cust_Cd__c` 표시·검색                                                                                                                                             | LWC `create_Opportunity`, `createQuote`, `create_Package`, `createContactModal`   | —                       | REQ-SAL-008 | 설계 |
| 10   | 화면 — 승인 레코드                | 과거 승인 Comment 조회 (SOQL 3회, DTO). 비교 기준 안내 없음(Q#3), 거래처·소유자 표시(Q#4)                                                                          | `Lwc_PastApprovalComment` (신규) + LWC `pastApprovalComment` (신규)               | user (`WITH USER_MODE`) | REQ-SAL-009 | 설계 |
| 11   | 화면 — Case 생성 Seal List picker | 보조 줄을 `Asset.F_Account_BoM__c` 로, `BoM__c` 검색 추가                                                                                                          | LWC `createCase`                                                                  | —                       | REQ-SVC-002 | 설계 |
| 12   | 화면 — 단가 조회                  | List Price 조회 요청에 `UseCustCd` = `Quote.Use_Cust__r.Cust_Cd__c` (없으면 `""`, 항상 전송). 값은 `Ctr_CreateQuote.getQuoteAccountOpportunityInfo` 가 이미 내려줌 | `Ctr_GetListPrice`(파라미터·requestData), LWC `createQuoteLineItemV2.searchPrice` | 기존(API 64.0)          | REQ-INT-001 | 설계 |

## 3. 승인 프로세스

견적 승인 프로세스는 바꾸지 않고 과거 댓글 조회(REQ-SAL-009)가 승인 이력(`ProcessInstance`·`ProcessInstanceStep`)을 읽는다. Case 승인 프로세스는 REQ-SVC-001 이 액션을 더한다.

> `FieldUpdate_ApprovalStepActionDt` 는 승인 프로세스 액션으로 쓰는 필드 업데이트(Workflow 메타데이터 `Workflow:Case` 의 fieldUpdates)다. Workflow Rule 을 새로 만드는 것이 아니다. `Workflow:Case` 는 로컬 소스에 없어 먼저 retrieve 한다 (README §3 #5). 활성 프로세스라 배포가 막히면 Setup 에서 추가한 뒤 retrieve 한다 (원문).

| 객체    | 이름 (API)                                                                                                                       | 진입 조건 | 결재 단계                                                 | 승인·반려 시 처리                                                                                                                                                                                                            | 출처 REQ    | 상태 |
| ------- | -------------------------------------------------------------------------------------------------------------------------------- | --------- | --------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- | ---- |
| `Quote` | 기존 (`FirstFit_ApprovalProcess`, `AM_ApprovalProcess`, `AM_ApprovalProcess_team_leader`, `AM_ApprovalProcess_team_leader_2` 등) | 기존      | 기존                                                      | 변경 없음 — 승인 이력 조회만                                                                                                                                                                                                 | REQ-SAL-009 | 설계 |
| `Case`  | `Case_ApprovalProcess4` (AS 고객불만 승인, 활성)                                                                                 | 기존      | 1) 팀장 `ApprovalProcess_1` 2) 부서장 `ApprovalProcess_2` | `ApprovalProcess_1` 승인 액션과 `finalApprovalActions` 에 필드 업데이트 `FieldUpdate_ApprovalStepActionDt`(`Approval_Step_Action_Dt__c = NOW()`) 추가. 회수 `allowRecall = true`, 회수 액션 `ActionFieldUpdate_Cancel`(기존) | REQ-SVC-001 | 설계 |

## 4. 스케줄 · 배치 · 비동기

1차에 새로 만드는 비동기 처리는 없다. 아래 기존 처리가 1차 변경의 영향을 받는다.

| 이름 (API)                                | 유형      | 주기·트리거                                                    | 대상·처리                      | 실행 사용자 (Permission Set) | 예상 건수 | 출처 REQ                 | 상태 |
| ----------------------------------------- | --------- | -------------------------------------------------------------- | ------------------------------ | ---------------------------- | --------- | ------------------------ | ---- |
| `Que_QuoteEstimateSync` (기존, 변경 없음) | Queueable | 견적제품 update(기회 네고/수주검토 단계), 기회 `수주검토` 변경 | ERP Forecast 전송 (IF-ERP-002) | 실행 사용자                  | —         | REQ-SAL-004, REQ-SAL-005 | 설계 |

## 5. 연동 인터페이스

기존 ERP 연동은 Named Credential 없이 엔드포인트를 코드 상수 또는 `FKSM_API_KEY__c` 에서 읽고 `http://` 로 호출한다 (`docs/org/overview.md`). 1차는 인증 방식을 바꾸지 않는다 (README §3 #3 결정, ADR 0004). `IF-ERP-003`(수주등록)·`IF-ERP-004`(수주품목 수신)는 2차(REQ-SAL-011)에서 쓰는 번호라 이 표에 없다.

| ID           | 방향     | 시스템   | 대상 객체                | 방식                                                      | Named Credential             | 주기                                            | 키 필드 (External ID) | 오류 처리            | 정의서 | 출처 REQ                                                              | 상태 |
| ------------ | -------- | -------- | ------------------------ | --------------------------------------------------------- | ---------------------------- | ----------------------------------------------- | --------------------- | -------------------- | ------ | --------------------------------------------------------------------- | ---- |
| `IF-ERP-001` | Outbound | FKSM ERP | `QuoteLineItem`, `Quote` | REST `/api/listprice` (`Ctr_GetListPrice`, 동기)          | 없음 (기존, §3 #3)           | 화면 단가 조회 시                               | 품목코드              | `Log__c` OutboundAPI | 미작성 | REQ-SAL-002 (응답 3개 키 추가), REQ-INT-001 (요청에 `UseCustCd` 추가) | 설계 |
| `IF-ERP-002` | Outbound | FKSM ERP | `QuoteLineItem`          | REST `/api/forecast` (`Que_QuoteEstimateSync`, Queueable) | 없음 (기존, 코드 상수)       | 견적제품 update(네고/수주검토), 기회 `수주검토` | `QuoteLineItemSeq` 등 | `Log__c` OutboundAPI | 미작성 | REQ-SAL-004, REQ-SAL-005 (변경 없음, 전송 값 영향)                    | 설계 |
| `IF-ERP-005` | Outbound | FKSM ERP | `Case`                   | REST `/api/custclaim` (`Client_Case`)                     | 없음 (기존 유지, §3 #3 결정) | 최종 승인 시                                    | 기존                  | `Log__c` OutboundAPI | 미작성 | REQ-SVC-001 (변경 없음, 영업팀장 의견 3필드가 함께 실림)              | 설계 |

## 6. 알림 · 이메일

1차에 신규 알림 없음.
