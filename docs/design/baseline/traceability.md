# REQ 추적표

> 기준 버전 v1.1 (개선요청 1차 8건, 영역 SAL·SVC·INT). REQ × 구성요소 한 행. `/clvs-salesforce:design-doc 기준` 이 다시 만들고, 기능 설계(`design-doc REQ-...`)가 "기능 설계서" 열과 추가 행을 채운다.
> 영향 범위는 `/clvs-salesforce:design-doc 추적 <REQ-ID | API Name>` 으로 본다. REQ 상태는 `docs/requirements/README.md` 가 원장이라 여기 적지 않는다.
> 출처: `docs/requirements/2026-12-08_개선요청_작업계획.md` §2 구성요소 후보 (1차 REQ 8건 — REQ-INT-001, REQ-SAL-002·003·004·007·008, REQ-SVC-001·002)와 기준 설계 변경 요청 `requests/REQ-SAL-002·003·004·007, REQ-SVC-001` (README §5). 기능 설계서 열은 `docs/requirements/README.md` 설계서 링크와 요청 파일 §3 으로 채웠다 (2026-12-11).

## 1. REQ × 구성요소

| REQ-ID      | 유형           | 구성요소                                                    | 위치                               | 구분 | 기능 설계서                        | 비고                                                |
| ----------- | -------------- | ----------------------------------------------------------- | ---------------------------------- | ---- | ---------------------------------- | --------------------------------------------------- |
| REQ-INT-001 | Automation     | `Ctr_GetListPrice`                                          | automation.md §2 화면 #8           | 수정 | `REQ-INT-001_ListPriceUseCust.md`  | 파라미터·requestData, 테스트 호출부 9곳             |
| REQ-INT-001 | Field          | `Account.Cust_Cd__c`                                        | data-model.md `Account`            | 참조 | `REQ-INT-001_ListPriceUseCust.md`  |                                                     |
| REQ-INT-001 | Field          | `Quote.Use_Cust__c`                                         | data-model.md `Quote`              | 참조 | `REQ-INT-001_ListPriceUseCust.md`  |                                                     |
| REQ-INT-001 | Integration    | `IF-ERP-001`                                                | automation.md §5                   | 수정 | `REQ-INT-001_ListPriceUseCust.md`  | `UseCustCd` 항상 전송, 없으면 `""`                  |
| REQ-INT-001 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 | `REQ-INT-001_ListPriceUseCust.md`  | `searchPrice` apiParams                             |
| REQ-SAL-002 | Automation     | `Ctr_CreateQuote`                                           | automation.md §2 화면 #1           | 수정 | `REQ-SAL-002_StdCostDisplay.md`    |                                                     |
| REQ-SAL-002 | Automation     | `Ctr_DuplicateRecord`                                       | automation.md §2 화면 #2           | 수정 | `REQ-SAL-002_StdCostDisplay.md`    |                                                     |
| REQ-SAL-002 | Field          | `QuoteLineItem.Std_Cost_Date__c`                            | data-model.md `QuoteLineItem`      | 신규 | `REQ-SAL-002_StdCostDisplay.md`    |                                                     |
| REQ-SAL-002 | Field          | `QuoteLineItem.Std_Dir_Cost__c`                             | data-model.md `QuoteLineItem`      | 신규 | `REQ-SAL-002_StdCostDisplay.md`    |                                                     |
| REQ-SAL-002 | Field          | `QuoteLineItem.Std_Product_Cost__c`                         | data-model.md `QuoteLineItem`      | 신규 | `REQ-SAL-002_StdCostDisplay.md`    |                                                     |
| REQ-SAL-002 | Integration    | `IF-ERP-001`                                                | automation.md §5                   | 참조 | `REQ-SAL-002_StdCostDisplay.md`    | ERP 응답 키 3개 추가, `Ctr_GetListPrice` 변경 없음  |
| REQ-SAL-002 | Permission     | 영업 Profile 4종·시스템 관리자 FLS                          | security.md §5.1 #1–3              | 수정 | `REQ-SAL-002_StdCostDisplay.md`    | PL 직접 (ADR 0002)                                  |
| REQ-SAL-002 | Report         | `Case_QuoteLineItems`                                       | 추적표만 (설계서 §4.2)             | 수정 | `REQ-SAL-002_StdCostDisplay.md`    | Report Type, 3필드 추가·기본 선택 안 함             |
| REQ-SAL-002 | Report         | `Quote_QuoteLineItem_Acocunt`                               | 추적표만 (설계서 §4.2)             | 수정 | `REQ-SAL-002_StdCostDisplay.md`    | Report Type, 3필드 추가·기본 선택 안 함             |
| REQ-SAL-002 | UI             | `QuoteLineItem-Quote Line Item Layout`                      | data-model.md `QuoteLineItem` 화면 | 수정 | `REQ-SAL-002_StdCostDisplay.md`    | List Price 정보 섹션, 3필드 읽기 전용               |
| REQ-SAL-002 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 | `REQ-SAL-002_StdCostDisplay.md`    |                                                     |
| REQ-SAL-003 | Automation     | `Ctr_CreateQuote`                                           | automation.md §2 화면 #3           | 수정 | `REQ-SAL-003_RefLevelDisable.md`   |                                                     |
| REQ-SAL-003 | Field          | `Opportunity.Type`                                          | data-model.md `Opportunity`        | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | `Repair` 이면 New 비활성                            |
| REQ-SAL-003 | Field          | `Quote.Approval_Status__c`                                  | data-model.md `Quote`              | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | 잠긴 견적 판단                                      |
| REQ-SAL-003 | Field          | `Quote.Status`                                              | data-model.md `Quote`              | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | 잠긴 견적 판단                                      |
| REQ-SAL-003 | Field          | `QuoteLineItem.Price_Type__c`                               | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-003_RefLevelDisable.md`   |                                                     |
| REQ-SAL-003 | Field          | `QuoteLineItem.Ref_Level__c`                                | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-003_RefLevelDisable.md`   |                                                     |
| REQ-SAL-003 | Integration    | `IF-ERP-001`                                                | automation.md §5                   | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | Price Type New 행은 `RefLevel` = `""`               |
| REQ-SAL-003 | RecordType     | `Opportunity.UnitPrice_Contract`                            | data-model.md `Opportunity` 화면   | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | 판단 제외 유형                                      |
| REQ-SAL-003 | RecordType     | `Quote.NonQuote_Req`                                        | data-model.md `Quote` 화면         | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | 판단 제외 유형                                      |
| REQ-SAL-003 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 | `REQ-SAL-003_RefLevelDisable.md`   |                                                     |
| REQ-SAL-003 | ValidationRule | `QuoteLineItem.QuoteLineItemValidationRule_01`              | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-003_RefLevelDisable.md`   | 규칙 유지 (PL 확인 2026-12-08)                      |
| REQ-SAL-004 | Automation     | `Ctr_RepairSearch`                                          | automation.md §2 화면 #4           | 수정 | `REQ-SAL-004_AsNoCaseLink.md`      | `Co_Cd__c` 조건 추가                                |
| REQ-SAL-004 | Field          | `Account.Co_Cd__c`                                          | data-model.md `Account`            | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      | 조회 조건 값                                        |
| REQ-SAL-004 | Field          | `Asset.Item_No__c`                                          | data-model.md `Asset`              | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Field          | `Case.AssetId`                                              | data-model.md `Case`               | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Field          | `Case.Co_Cd__c`                                             | data-model.md `Case`               | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      | AS No 조회 조건                                     |
| REQ-SAL-004 | Field          | `Case.Item_Cd__c`                                           | data-model.md `Case`               | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Field          | `Case.Repair_Req_No__c`                                     | data-model.md `Case`               | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      | AS No 조회 키                                       |
| REQ-SAL-004 | Field          | `Case.Req_Qty__c`                                           | data-model.md `Case`               | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Field          | `QuoteLineItem.Case__c`                                     | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      | 기존 동작                                           |
| REQ-SAL-004 | Field          | `QuoteLineItem.Equipment_Item_No_Text__c`                   | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      | First Fit 화면                                      |
| REQ-SAL-004 | Field          | `QuoteLineItem.Equipment_Item_No__c`                        | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Field          | `QuoteLineItem.Product_Code__c`                             | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Field          | `QuoteLineItem.Quantity__c`                                 | data-model.md `QuoteLineItem`      | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-004 | Integration    | `IF-ERP-002`                                                | automation.md §5                   | 참조 | `REQ-SAL-004_AsNoCaseLink.md`      | 바뀐 품목코드·수량이 Forecast 로 전송               |
| REQ-SAL-004 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 | `REQ-SAL-004_AsNoCaseLink.md`      |                                                     |
| REQ-SAL-007 | Automation     | `Lwc_Case.updateCaseItemFields`                             | automation.md §2 화면 #5           | 참조 | `REQ-SAL-007_ItemEditRefresh.md`   | 기존, 변경 없음                                     |
| REQ-SAL-007 | UI             | `quickActionItemSearch`                                     | data-model.md `Case` 화면          | 수정 | `REQ-SAL-007_ItemEditRefresh.md`   | `Quote` 화면에서 이동 (README §3 #6)                |
| REQ-SAL-008 | Field          | `Account.Cust_Cd__c`                                        | data-model.md `Account`            | 참조 | `REQ-SAL-008_AccountCodeSearch.md` | REQ-INT-001 도 사용                                 |
| REQ-SAL-008 | UI             | `createContactModal`                                        | automation.md §2 화면 #6           | 수정 | `REQ-SAL-008_AccountCodeSearch.md` |                                                     |
| REQ-SAL-008 | UI             | `createQuote`                                               | automation.md §2 화면 #6           | 수정 | `REQ-SAL-008_AccountCodeSearch.md` |                                                     |
| REQ-SAL-008 | UI             | `create_Opportunity`                                        | automation.md §2 화면 #6           | 수정 | `REQ-SAL-008_AccountCodeSearch.md` | picker 7개                                          |
| REQ-SAL-008 | UI             | `create_Package`                                            | automation.md §2 화면 #6           | 수정 | `REQ-SAL-008_AccountCodeSearch.md` |                                                     |
| REQ-SVC-001 | Approval       | `Case_ApprovalProcess4`                                     | automation.md §3                   | 수정 | `REQ-SVC-001_ApprovalComment.md`   | 활성 프로세스 — 배포 실패 시 Setup 추가 후 retrieve |
| REQ-SVC-001 | Automation     | `ActionFieldUpdate_Cancel`                                  | automation.md §3                   | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 회수 시 결재 상태 값 Org 확인                       |
| REQ-SVC-001 | Automation     | `FieldUpdate_ApprovalStepActionDt`                          | automation.md §3                   | 신규 | `REQ-SVC-001_ApprovalComment.md`   | `Workflow:Case` retrieve 필요 (README §3 #4)        |
| REQ-SVC-001 | Automation     | `TriggerHandler_Case`                                       | automation.md §2 `Case` #1         | 수정 | `REQ-SVC-001_ApprovalComment.md`   | `handleApprovalComments()`                          |
| REQ-SVC-001 | Field          | `Case.Approval_Status__c`                                   | data-model.md `Case`               | 참조 | `REQ-SVC-001_ApprovalComment.md`   |                                                     |
| REQ-SVC-001 | Field          | `Case.Approval_Step_Action_Dt__c`                           | data-model.md `Case`               | 신규 | `REQ-SVC-001_ApprovalComment.md`   |                                                     |
| REQ-SVC-001 | Field          | `Case.Sales_Mgr_Comment_Dt__c`                              | data-model.md `Case`               | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 자동 입력                                           |
| REQ-SVC-001 | Field          | `Case.Sales_Mgr_Comment__c`                                 | data-model.md `Case`               | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 자동 입력                                           |
| REQ-SVC-001 | Field          | `Case.Sales_Mgr__c`                                         | data-model.md `Case`               | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 자동 입력                                           |
| REQ-SVC-001 | Integration    | `IF-ERP-005`                                                | automation.md §5                   | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 현행 유지, 세 필드 포함 전송                        |
| REQ-SVC-001 | Object         | `ProcessInstanceStep`                                       | data-model.md 승인 이력            | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 읽기 전용                                           |
| REQ-SVC-001 | Object         | `ProcessInstance`                                           | data-model.md 승인 이력            | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 읽기 전용                                           |
| REQ-SVC-001 | Object         | `ProcessNode`                                               | data-model.md 승인 이력            | 참조 | `REQ-SVC-001_ApprovalComment.md`   | 읽기 전용                                           |
| REQ-SVC-001 | Permission     | 시스템 관리자 FLS `Case.Approval_Step_Action_Dt__c`         | security.md §5.1 #5                | 수정 | `REQ-SVC-001_ApprovalComment.md`   | PL 직접 (ADR 0002)                                  |
| REQ-SVC-002 | Field          | `Asset.AccountId`                                           | data-model.md `Asset`              | 참조 | `REQ-SVC-002_SealListBom.md`       |                                                     |
| REQ-SVC-002 | Field          | `Asset.BoM__c`                                              | data-model.md `Asset`              | 참조 | `REQ-SVC-002_SealListBom.md`       | 검색 대상                                           |
| REQ-SVC-002 | Field          | `Asset.F_Account_BoM__c`                                    | data-model.md `Asset`              | 신규 | `REQ-SVC-002_SealListBom.md`       |                                                     |
| REQ-SVC-002 | Permission     | 영업 Profile 4종·시스템 관리자 FLS `Asset.F_Account_BoM__c` | security.md §5.1 #4                | 수정 | `REQ-SVC-002_SealListBom.md`       | PL 직접 (ADR 0002)                                  |
| REQ-SVC-002 | UI             | `createCase`                                                | data-model.md `Case` 화면          | 수정 | `REQ-SVC-002_SealListBom.md`       |                                                     |

> 정렬: REQ-ID → 유형 → 구성요소. 구분: 신규(이 REQ가 만듦) / 수정(이 REQ가 바꿈) / 참조(이 REQ가 씀).

## 2. 공유 구성요소

2개 이상 REQ가 쓰는 구성요소. 바꿀 때 영향이 큰 항목이다.

| 구성요소                | 유형        | REQ 수 | REQ                                                                            | 기준 상태 |
| ----------------------- | ----------- | ------ | ------------------------------------------------------------------------------ | --------- |
| `createQuoteLineItemV2` | UI          | 4      | REQ-INT-001 (수정), REQ-SAL-002 (수정), REQ-SAL-003 (수정), REQ-SAL-004 (수정) | 확정      |
| `Account.Cust_Cd__c`    | Field       | 2      | REQ-INT-001 (참조), REQ-SAL-008 (참조)                                         | 확정      |
| `Ctr_CreateQuote`       | Automation  | 2      | REQ-SAL-002 (수정), REQ-SAL-003 (수정)                                         | 확정      |
| `IF-ERP-001`            | Integration | 3      | REQ-INT-001 (수정), REQ-SAL-002 (참조), REQ-SAL-003 (참조)                     | 확정      |

> `createQuoteLineItemV2`·`Ctr_CreateQuote`·`Ctr_DuplicateRecord` 는 2차(REQ-SAL-011)도 같은 파일을 바꾼다. 2차는 1차 머지 후 시작한다 (원문).
> 1차에서 빠진 REQ-SAL-005(견적제품 순서 변경)도 `createQuoteLineItemV2` 를 바꾸는 REQ 다. 차수를 정해 다시 넣을 때 이 표에 다시 올린다.
