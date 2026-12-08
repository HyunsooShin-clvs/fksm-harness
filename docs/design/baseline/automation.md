# 자동화 인벤토리

> 기준 버전 v0.1 (영역 SAL). 객체당 진입점은 하나다 (CLAUDE.md 플랫폼 기준). 같은 객체에 Flow와 Apex Trigger 진입점이 함께 필요하면 `README.md` §3 `진입점` 으로 올리고 ADR로 결정한다.
> 진입점 판단: 표준 기능 → Flow → Apex 순서와 `sf-architect` 의 자동화 밀도 기준(약 15개 미만 Flow / 15–30 Flow + Invocable / 30개 초과 Trigger).
> 이 영역의 대상 객체는 모두 기존 고객사 Trigger 프레임워크(`Tri_<Object>` + `TriggerHandler_<Object>`, `.claude/rules/client-conventions.md`)가 진입점이다. 새 진입점(Flow·Trigger)은 만들지 않고 기존 Handler 에 추가한다.

## 1. 객체별 진입점

| 객체              | 진입점                         | 이름 (API)                                           | 처리 수 (이 영역) | 기존 Org 자동화                                                   | 판단 근거                                                                                                     | 출처 REQ                                                        | 상태 |
| ----------------- | ------------------------------ | ---------------------------------------------------- | ----------------- | ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- | ---- |
| `Opportunity`     | Apex Trigger (기존)            | `Tri_Opportunity` + `TriggerHandler_Opportunity`     | 1                 | `Tri_Opportunity`, `dlrs_OpportunityTrigger`(패키지) — 진입점 2개 | Record-Triggered Flow 없음. 기존 Handler 의 OEM 분기 로직 수정이라 같은 진입점에 둔다                         | REQ-SAL-010                                                     | 설계 |
| `Package__c`      | Apex Trigger (기존)            | `Tri_Package` + `TriggerHandler_Package`             | 1                 | `Tri_Package`                                                     | 기존 Handler 의 OEM 패키지 수주실패 로직 수정                                                                 | REQ-SAL-010                                                     | 설계 |
| `OrderProduct__c` | Apex Trigger (기존)            | `Tri_OrderProduct` + `TriggerHandler_OrderProduct`   | 3                 | `Tri_OrderProduct`                                                | 다건 매칭(수주번호·순번·Rev)과 진행수주 계산이라 Flow 경계 밖                                                 | REQ-SAL-011                                                     | 잠정 |
| `QuoteLineItem`   | Apex Trigger (기존, 변경 없음) | `Tri_QuoteLineItem` + `TriggerHandler_QuoteLineItem` | 0                 | `Tri_QuoteLineItem` (update 시 `Que_QuoteEstimateSync` 실행)      | 이 영역의 견적제품 처리는 화면 Controller(`Ctr_CreateQuote`)에서 한다. Trigger 는 Forecast 연동 경로로만 영향 | REQ-SAL-003, REQ-SAL-004, REQ-SAL-005, REQ-SAL-011, REQ-SAL-012 | 설계 |

> `Quote` 의 진입점 `Tri_Quote` + `TriggerHandler_Quote`(기존)는 이 영역에서 바뀌지 않는다. 견적 처리는 §2 "화면·서비스 처리" 에 있다.
> Opportunity 의 진입점 2개(고객사 Trigger + dlrs)는 기존 상태다 (`docs/org/overview.md`). 이 영역에서 새로 늘리지 않는다.

## 2. 객체별 처리 목록

### `Opportunity`

| 순서 | 이벤트                                                          | 처리                                                                                                                                         | 구현 위치                           | 실행 모드      | 출처 REQ    | 상태 |
| ---- | --------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------- | -------------- | ----------- | ---- |
| 1    | before insert, update (기존 OEM 분기 시점 — 기능 설계에서 확인) | OEM 분기 수주실패 시 `CloseType__c = '패키지 수주실패'`. 사용자가 이 값을 직접 넣으면 `addError` (Trigger 실행 중이면 허용). 리터럴을 상수로 | `TriggerHandler_Opportunity`        | 기존(API 64.0) | REQ-SAL-010 | 설계 |
| 2    | after update (기존)                                             | 단계 `수주검토` 변경 시 Forecast 연동 1회 — OEM 전환 복제 후 실행됨                                                                          | 기존 처리 (`Que_QuoteEstimateSync`) | 기존           | REQ-SAL-012 | 잠정 |

### `Package__c`

| 순서 | 이벤트                   | 처리                                                                     | 구현 위치                | 실행 모드      | 출처 REQ    | 상태 |
| ---- | ------------------------ | ------------------------------------------------------------------------ | ------------------------ | -------------- | ----------- | ---- |
| 1    | after update (기존 시점) | OEM 패키지 직접 수주실패 시 하위 기회 `CloseType__c = '패키지 수주실패'` | `TriggerHandler_Package` | 기존(API 64.0) | REQ-SAL-010 | 설계 |

> 같은 파일의 루프 안 SOQL·재귀 방지 플래그 결함은 범위 밖이다 (원문). 결함 등록 여부는 README §3 #8.

### `OrderProduct__c`

| 순서 | 이벤트               | 처리                                                                                                                     | 구현 위치                     | 실행 모드      | 출처 REQ    | 상태 |
| ---- | -------------------- | ------------------------------------------------------------------------------------------------------------------------ | ----------------------------- | -------------- | ----------- | ---- |
| 1    | before insert        | ERP 리비전 수신 행(기회제품 Id 없음)이면 같은 `So_No__c` + `So_Seq__c` 행에서 `OpportunityLineItem__c` 상속              | `TriggerHandler_OrderProduct` | 기존(API 66.0) | REQ-SAL-011 | 잠정 |
| 2    | after insert, update | 진행수주(`OpportunityLineItem.Active_Order__c`) 갱신 — 삭제 표시 없는 행 중 Rev 최대. 삭제 표시면 이전 리비전으로 되돌림 | `TriggerHandler_OrderProduct` | 기존           | REQ-SAL-011 | 잠정 |
| 3    | after insert, update | 수주완료 재계산 (진행수주 있음)                                                                                          | `TriggerHandler_OrderProduct` | 기존           | REQ-SAL-011 | 잠정 |

> 진행수주 매핑 update 는 기회제품 Trigger 경로의 Forecast 연동을 일으키지 않도록 `TriggerHandler.bypass` 로 감싼다 (원문).

### 화면·서비스 처리 (Trigger 밖)

레코드 저장 이벤트가 아니라 화면(LWC)·Quick Action 에서 호출하는 처리다.

| 순서 | 이벤트                         | 처리                                                                                                                                                                                                      | 구현 위치                                                                                                            | 실행 모드                                           | 출처 REQ                 | 상태 |
| ---- | ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- | ------------------------ | ---- |
| 1    | 화면 — 파일 관리 카드          | 파일 전체 zip 다운로드 (표준 서블릿 URL, Apex 없음)                                                                                                                                                       | LWC `fileFolderingManager`                                                                                           | —                                                   | REQ-SAL-001              | 설계 |
| 2    | 화면 — 견적제품 저장·조회      | ERP 표준원가 3항목 ↔ 필드 매핑                                                                                                                                                                            | `Ctr_CreateQuote`                                                                                                    | 기존(API 64.0)                                      | REQ-SAL-002              | 설계 |
| 3    | 화면 — 견적 복제               | 표준원가 3항목 복제. 기회제품 연결: 같은 기회 복제는 유지, 기회+견적 복제는 승계하지 않고 삭제 플래그 행 미복제                                                                                           | `Ctr_DuplicateRecord`                                                                                                | 기존(API 64.0)                                      | REQ-SAL-002, REQ-SAL-011 | 설계 |
| 4    | 화면 — 견적제품 저장           | Price Type = New 이면 `Ref_Level__c = null` (잠긴 견적은 확인 규칙대로 변경하지 않음)                                                                                                                     | `Ctr_CreateQuote`                                                                                                    | 기존                                                | REQ-SAL-003              | 설계 |
| 5    | 화면 — AS No 적용              | Case 품목코드·Asset·수량 조회(`Co_Cd__c` 조건 추가) → 견적제품에 덮어씀, 빈 값 미매핑, 품목코드 변경 시 단가 초기화                                                                                       | `Ctr_RepairSearch.searchCaseByRepairReqNo` + LWC `createQuoteLineItemV2`                                             | 기존(API 65.0)                                      | REQ-SAL-004              | 설계 |
| 6    | 화면 — 행 순서                 | `SortOrder`·`Sort_Order__c` 저장, 상세 조회 정렬                                                                                                                                                          | LWC `createQuoteLineItemV2`, `Ctr_QuoteLineDetail`                                                                   | 기존(API 61.0)                                      | REQ-SAL-005              | 설계 |
| 7    | 화면 — 견적 PDF                | 품명/규격 HTML escape 후 줄바꿈 지점 삽입 (A안 U+200B, 안 되면 B안 구분자 뒤 공백 — Q#2 회신)                                                                                                             | `Ctr_QuotePdfInfo`, `MakeQuotePdf.page`                                                                              | 기존(API 64.0)                                      | REQ-SAL-006              | 설계 |
| 8    | 화면 — 품목수정 저장           | 저장 후 `notifyRecordUpdateAvailable`                                                                                                                                                                     | LWC `quickActionItemSearch`                                                                                          | —                                                   | REQ-SAL-007              | 설계 |
| 9    | 화면 — 거래처 picker           | `Cust_Cd__c` 표시·검색                                                                                                                                                                                    | LWC `create_Opportunity`, `createQuote`, `create_Package`, `createContactModal`                                      | —                                                   | REQ-SAL-008              | 설계 |
| 10   | 화면 — 승인 레코드             | 과거 승인 Comment 조회 (SOQL 3회, DTO). 비교 기준 안내 없음(Q#3), 거래처·소유자 표시(Q#4)                                                                                                                 | `Lwc_PastApprovalComment` (신규) + LWC `pastApprovalComment` (신규)                                                  | user (`WITH USER_MODE`)                             | REQ-SAL-009              | 설계 |
| 11   | 화면 — 견적 동기화             | 연결 행 update, 신규 insert, 빠진 행·품목분류 변경 행 삭제 플래그 (전체 삭제 제거). 삭제 플래그 때 `UnitPrice` 를 `Original_Unit_Price__c` 에 보관하고 0 으로 바꿔 기회 금액에서 뺀다 (README §3 #3 결정) | `QuoteSyncService` (신규), `Ctr_CopyQuoteToOpportunity`                                                              | 기능 설계에서 (신규 클래스 API 68.0 user mode 기본) | REQ-SAL-011, REQ-SAL-012 | 잠정 |
| 12   | 화면 — 엑셀 업로드             | `F_Excel_Upload_Blocked__c` 이면 서버 차단                                                                                                                                                                | `Ctr_ExcelUpload`                                                                                                    | 기존(API 64.0)                                      | REQ-SAL-011              | 잠정 |
| 13   | 화면 — 수주등록                | 기회제품 Id·진행수주 키·`DelYn` 추가 전송 (IF-ERP-003). 삭제 플래그 행은 단가 0 으로 실린다 — 금액 필드 처리는 인터페이스 정의서에서 ERP 와 합의                                                          | `Ctr_CreateOrder`, LWC `create_Order`                                                                                | 기존(API 64.0)                                      | REQ-SAL-011              | 잠정 |
| 14   | 화면·서비스 — 삭제 플래그 필터 | 삭제 플래그 행 제외 (수주등록 화면은 표시)                                                                                                                                                                | `Ctr_RegisterCompetitorSealV2` 등 — 대상 목록은 기능 설계에서                                                        | 기존                                                | REQ-SAL-011              | 잠정 |
| 15   | 화면 — OEM 전환                | 실행 조건 5개 검증 → OEM 패키지·기회(`실행견적`)·견적(`마감`, R0)·하위 생성 → 동기화 → 기회 `수주검토` → 파일 비동기 복제. 필드는 describe 동적 복제                                                      | `Ctr_ConvertPackageToOEM` (신규), `Ctr_CreateRecord`(패키지 번호 로직 분리), LWC `button_ConvertPackageToOEM` (신규) | 기능 설계에서                                       | REQ-SAL-012              | 잠정 |

## 3. 승인 프로세스

이 영역은 승인 프로세스를 바꾸지 않는다. 과거 댓글 조회(REQ-SAL-009)가 기존 견적 승인 이력(`ProcessInstance`·`ProcessInstanceStep`)을 읽는다.

| 객체    | 이름 (API)                                                                                                                       | 진입 조건 | 결재 단계 | 승인·반려 시 처리            | 출처 REQ    | 상태 |
| ------- | -------------------------------------------------------------------------------------------------------------------------------- | --------- | --------- | ---------------------------- | ----------- | ---- |
| `Quote` | 기존 (`FirstFit_ApprovalProcess`, `AM_ApprovalProcess`, `AM_ApprovalProcess_team_leader`, `AM_ApprovalProcess_team_leader_2` 등) | 기존      | 기존      | 변경 없음 — 승인 이력 조회만 | REQ-SAL-009 | 설계 |

## 4. 스케줄 · 배치 · 비동기

| 이름 (API)                                | 유형      | 주기·트리거                                                    | 대상·처리                                                                               | 실행 사용자 (Permission Set)            | 예상 건수      | 출처 REQ                                           | 상태 |
| ----------------------------------------- | --------- | -------------------------------------------------------------- | --------------------------------------------------------------------------------------- | --------------------------------------- | -------------- | -------------------------------------------------- | ---- |
| `Que_CopyQuoteFiles` (신규)               | Queueable | OEM 전환 실행 시 파일 1건당 1개                                | 원본 견적 파일(ContentVersion) 복제, 실패 시 `Log__c` (최대 8.9MB, 비동기 힙 12MB 이내) | OEM 전환 실행 사용자 — `security.md` §3 | 견적당 파일 수 | REQ-SAL-012                                        | 잠정 |
| `Que_QuoteEstimateSync` (기존, 변경 없음) | Queueable | 견적제품 update(기회 네고/수주검토 단계), 기회 `수주검토` 변경 | ERP Forecast 전송 (IF-ERP-002)                                                          | 실행 사용자                             | —              | REQ-SAL-004, REQ-SAL-005, REQ-SAL-011, REQ-SAL-012 | 설계 |

## 5. 연동 인터페이스

기존 ERP 연동은 Named Credential 없이 엔드포인트를 코드 상수 또는 `FKSM_API_KEY__c` 에서 읽고 `http://` 로 호출한다 (`docs/org/overview.md`). 이 영역은 인증 방식을 바꾸지 않는다 (README §3 #7 결정, ADR 0004).

| ID           | 방향     | 시스템   | 대상 객체                                | 방식                                                      | Named Credential                     | 주기                                            | 키 필드 (External ID)                                                                | 오류 처리            | 정의서 | 출처 REQ                                                                     | 상태 |
| ------------ | -------- | -------- | ---------------------------------------- | --------------------------------------------------------- | ------------------------------------ | ----------------------------------------------- | ------------------------------------------------------------------------------------ | -------------------- | ------ | ---------------------------------------------------------------------------- | ---- |
| `IF-ERP-001` | Outbound | FKSM ERP | `QuoteLineItem`                          | REST `/api/listprice` (`Ctr_GetListPrice`, 동기)          | 없음 (기존, §3 #7)                   | 화면 단가 조회 시                               | 품목코드                                                                             | `Log__c` OutboundAPI | 미작성 | REQ-SAL-002 (응답 3개 키 추가)                                               | 설계 |
| `IF-ERP-002` | Outbound | FKSM ERP | `QuoteLineItem`                          | REST `/api/forecast` (`Que_QuoteEstimateSync`, Queueable) | 없음 (기존, 코드 상수)               | 견적제품 update(네고/수주검토), 기회 `수주검토` | `QuoteLineItemSeq` 등                                                                | `Log__c` OutboundAPI | 미작성 | REQ-SAL-004, REQ-SAL-005, REQ-SAL-011, REQ-SAL-012 (변경 없음, 전송 값 영향) | 설계 |
| `IF-ERP-003` | Outbound | FKSM ERP | `OpportunityLineItem`, `OrderProduct__c` | REST `/api/salesorder` (`Ctr_CreateOrder`)                | 없음 (기존, 코드 상수)               | 수주등록 시                                     | `OpportunityLineItemID`, `CRMSoProdID`, `SoNo`, `SoSeq`, `Rev`, `DelYn` — Q#7 미회신 | `Log__c` OutboundAPI | 미작성 | REQ-SAL-011                                                                  | 잠정 |
| `IF-ERP-004` | Inbound  | FKSM ERP | `OrderProduct__c`                        | Apex REST `/order/update` (`Ctr_UpdateOrderProduct`)      | — (연동 사용자 `API_Permission_Set`) | ERP 수주 변경 시                                | `So_No__c` + `So_Seq__c` + `Rev__c`                                                  | `Log__c` InboundAPI  | 미작성 | REQ-SAL-011 (리비전 상속, DELETE → 삭제 표시 Q#6)                            | 잠정 |

> REQ-INT-001(List Price 요청에 `UseCustCd` 추가)도 `IF-ERP-001` 을 바꾼다. 영역 INT 기준 설계 때 이 행에 출처를 더한다.

## 6. 알림 · 이메일

이 영역에 신규 알림 없음.
