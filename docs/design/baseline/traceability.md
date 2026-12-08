# REQ 추적표

> 기준 버전 v0.3 (개선요청 1차, 영역 SAL·SVC·INT). REQ × 구성요소 한 행. `/clvs-salesforce:design-doc 기준` 이 다시 만들고, 기능 설계(`design-doc REQ-...`)가 "기능 설계서" 열과 추가 행을 채운다.
> 영향 범위는 `/clvs-salesforce:design-doc 추적 <REQ-ID | API Name>` 으로 본다. REQ 상태는 `docs/requirements/README.md` 가 원장이라 여기 적지 않는다.
> 출처: `docs/requirements/2026-12-08_개선요청_작업계획.md` §2 구성요소 후보 (1차 REQ 12건). 기능 설계서는 아직 없다.

## 1. REQ × 구성요소

| REQ-ID      | 유형           | 구성요소                                                    | 위치                               | 구분 | 기능 설계서 | 비고                                                |
| ----------- | -------------- | ----------------------------------------------------------- | ---------------------------------- | ---- | ----------- | --------------------------------------------------- |
| REQ-INT-001 | Automation     | `Ctr_GetListPrice`                                          | automation.md §2 화면 #12          | 수정 |             | 파라미터·requestData, 테스트 호출부 9곳             |
| REQ-INT-001 | Field          | `Account.Cust_Cd__c`                                        | data-model.md `Account`            | 참조 |             |                                                     |
| REQ-INT-001 | Field          | `Quote.Use_Cust__c`                                         | data-model.md `Quote`              | 참조 |             |                                                     |
| REQ-INT-001 | Integration    | `IF-ERP-001`                                                | automation.md §5                   | 수정 |             | `UseCustCd` 항상 전송, 없으면 `""`                  |
| REQ-INT-001 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 |             | `searchPrice` apiParams                             |
| REQ-SAL-001 | Object         | `FileUpload__c`                                             | data-model.md `FileUpload__c`      | 참조 |             | 다운로드 대상 파일의 부모                           |
| REQ-SAL-001 | UI             | `fileFolderingManager`                                      | data-model.md `Quote` 화면         | 수정 |             |                                                     |
| REQ-SAL-002 | Automation     | `Ctr_CreateQuote`                                           | automation.md §2 화면 #2           | 수정 |             |                                                     |
| REQ-SAL-002 | Automation     | `Ctr_DuplicateRecord`                                       | automation.md §2 화면 #3           | 수정 |             |                                                     |
| REQ-SAL-002 | Field          | `QuoteLineItem.Std_Cost_Date__c`                            | data-model.md `QuoteLineItem`      | 신규 |             |                                                     |
| REQ-SAL-002 | Field          | `QuoteLineItem.Std_Dir_Cost__c`                             | data-model.md `QuoteLineItem`      | 신규 |             |                                                     |
| REQ-SAL-002 | Field          | `QuoteLineItem.Std_Product_Cost__c`                         | data-model.md `QuoteLineItem`      | 신규 |             |                                                     |
| REQ-SAL-002 | Integration    | `IF-ERP-001`                                                | automation.md §5                   | 참조 |             | ERP 응답 키 3개 추가, `Ctr_GetListPrice` 변경 없음  |
| REQ-SAL-002 | Permission     | 영업 Profile 4종·시스템 관리자 FLS                          | security.md §5.1 #1–3              | 수정 |             | PL 직접 (ADR 0002)                                  |
| REQ-SAL-002 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 |             |                                                     |
| REQ-SAL-003 | Automation     | `Ctr_CreateQuote`                                           | automation.md §2 화면 #4           | 수정 |             |                                                     |
| REQ-SAL-003 | Field          | `QuoteLineItem.Price_Type__c`                               | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-003 | Field          | `QuoteLineItem.Ref_Level__c`                                | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-003 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 |             |                                                     |
| REQ-SAL-003 | ValidationRule | `QuoteLineItem.QuoteLineItemValidationRule_01`              | data-model.md `QuoteLineItem`      | 참조 |             | 규칙 유지 (PL 확인 2026-12-08)                      |
| REQ-SAL-004 | Automation     | `Ctr_RepairSearch`                                          | automation.md §2 화면 #5           | 수정 |             | `Co_Cd__c` 조건 추가                                |
| REQ-SAL-004 | Field          | `Asset.Item_No__c`                                          | data-model.md `Asset`              | 참조 |             |                                                     |
| REQ-SAL-004 | Field          | `Case.AssetId`                                              | data-model.md `Case`               | 참조 |             |                                                     |
| REQ-SAL-004 | Field          | `Case.Item_Cd__c`                                           | data-model.md `Case`               | 참조 |             |                                                     |
| REQ-SAL-004 | Field          | `Case.Req_Qty__c`                                           | data-model.md `Case`               | 참조 |             |                                                     |
| REQ-SAL-004 | Field          | `QuoteLineItem.Equipment_Item_No__c`                        | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-004 | Field          | `QuoteLineItem.Product_Code__c`                             | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-004 | Integration    | `IF-ERP-002`                                                | automation.md §5                   | 참조 |             | 바뀐 품목코드·수량이 Forecast 로 전송               |
| REQ-SAL-004 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 |             |                                                     |
| REQ-SAL-005 | Automation     | `Ctr_QuoteLineDetail`                                       | automation.md §2 화면 #6           | 수정 |             |                                                     |
| REQ-SAL-005 | Field          | `QuoteLineDetail__c.Sort_Order__c`                          | data-model.md `QuoteLineDetail__c` | 참조 |             |                                                     |
| REQ-SAL-005 | Field          | `QuoteLineItem.SortOrder`                                   | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-005 | Integration    | `IF-ERP-002`                                                | automation.md §5                   | 참조 |             | 순번이 `QuoteLineItemSeq` 로 전송                   |
| REQ-SAL-005 | UI             | `createQuoteLineItemV2`                                     | data-model.md `QuoteLineItem` 화면 | 수정 |             |                                                     |
| REQ-SAL-006 | Automation     | `Ctr_QuotePdfInfo`                                          | automation.md §2 화면 #7           | 수정 |             |                                                     |
| REQ-SAL-006 | Field          | `QuoteLineItem.Product_Name__c`                             | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-006 | UI             | `MakeQuotePdf`                                              | data-model.md `Quote` 화면         | 수정 |             | 컬럼 너비 100%                                      |
| REQ-SAL-007 | UI             | `quickActionItemSearch`                                     | data-model.md `Quote` 화면         | 수정 |             |                                                     |
| REQ-SAL-008 | Field          | `Account.Cust_Cd__c`                                        | data-model.md `Account`            | 참조 |             | REQ-INT-001 도 사용                                 |
| REQ-SAL-008 | UI             | `createContactModal`                                        | automation.md §2 화면 #9           | 수정 |             |                                                     |
| REQ-SAL-008 | UI             | `createQuote`                                               | automation.md §2 화면 #9           | 수정 |             |                                                     |
| REQ-SAL-008 | UI             | `create_Opportunity`                                        | automation.md §2 화면 #9           | 수정 |             | picker 7개                                          |
| REQ-SAL-008 | UI             | `create_Package`                                            | automation.md §2 화면 #9           | 수정 |             |                                                     |
| REQ-SAL-009 | Approval       | 견적 승인 프로세스 (기존)                                   | automation.md §3                   | 참조 |             | 승인 이력 조회만                                    |
| REQ-SAL-009 | Automation     | `Lwc_PastApprovalComment`                                   | automation.md §2 화면 #10          | 신규 |             |                                                     |
| REQ-SAL-009 | Field          | `Quote.AccountId`                                           | data-model.md `Quote`              | 참조 |             | Q#4                                                 |
| REQ-SAL-009 | Field          | `Quote.Approval_Status__c`                                  | data-model.md `Quote`              | 참조 |             |                                                     |
| REQ-SAL-009 | Field          | `Quote.CustomIsSyncing__c`                                  | data-model.md `Quote`              | 참조 |             |                                                     |
| REQ-SAL-009 | Field          | `Quote.F_Quote_No__c`                                       | data-model.md `Quote`              | 참조 |             |                                                     |
| REQ-SAL-009 | Field          | `Quote.OwnerId`                                             | data-model.md `Quote`              | 참조 |             | Q#4                                                 |
| REQ-SAL-009 | Field          | `QuoteLineItem.Product_Code__c`                             | data-model.md `QuoteLineItem`      | 참조 |             | 연결 키                                             |
| REQ-SAL-009 | Field          | `QuoteLineItem.SortOrder`                                   | data-model.md `QuoteLineItem`      | 참조 |             |                                                     |
| REQ-SAL-009 | Permission     | Profile Apex 접근 `Lwc_PastApprovalComment`                 | security.md §5.2 #1                | 수정 |             | PL 직접 (ADR 0002)                                  |
| REQ-SAL-009 | UI             | `Approval_Request_Record_Page`                              | data-model.md 승인                 | 수정 |             | 승인 대기                                           |
| REQ-SAL-009 | UI             | 승인 완료 Lightning Page (이름 Org 확인)                    | data-model.md 승인                 | 수정 |             | README §3 #4                                        |
| REQ-SAL-009 | UI             | `pastApprovalComment`                                       | automation.md §2 화면 #10          | 신규 |             |                                                     |
| REQ-SVC-001 | Approval       | `Case_ApprovalProcess4`                                     | automation.md §3                   | 수정 |             | 활성 프로세스 — 배포 실패 시 Setup 추가 후 retrieve |
| REQ-SVC-001 | Automation     | `FieldUpdate_ApprovalStepActionDt`                          | automation.md §3                   | 신규 |             | `Workflow:Case` retrieve 필요 (README §3 #5)        |
| REQ-SVC-001 | Automation     | `ActionFieldUpdate_Cancel`                                  | automation.md §3                   | 참조 |             | 회수 시 결재 상태 값 Org 확인                       |
| REQ-SVC-001 | Automation     | `TriggerHandler_Case`                                       | automation.md §2 `Case` #1         | 수정 |             | `handleApprovalComments()`                          |
| REQ-SVC-001 | Field          | `Case.Approval_Status__c`                                   | data-model.md `Case`               | 참조 |             |                                                     |
| REQ-SVC-001 | Field          | `Case.Approval_Step_Action_Dt__c`                           | data-model.md `Case`               | 신규 |             |                                                     |
| REQ-SVC-001 | Field          | `Case.Sales_Mgr_Comment_Dt__c`                              | data-model.md `Case`               | 참조 |             | 자동 입력                                           |
| REQ-SVC-001 | Field          | `Case.Sales_Mgr_Comment__c`                                 | data-model.md `Case`               | 참조 |             | 자동 입력                                           |
| REQ-SVC-001 | Field          | `Case.Sales_Mgr__c`                                         | data-model.md `Case`               | 참조 |             | 자동 입력                                           |
| REQ-SVC-001 | Integration    | `IF-ERP-005`                                                | automation.md §5                   | 참조 |             | 현행 유지, 세 필드 포함 전송                        |
| REQ-SVC-001 | Permission     | 시스템 관리자 FLS `Case.Approval_Step_Action_Dt__c`         | security.md §5.1 #5                | 수정 |             | PL 직접 (ADR 0002)                                  |
| REQ-SVC-002 | Field          | `Asset.AccountId`                                           | data-model.md `Asset`              | 참조 |             |                                                     |
| REQ-SVC-002 | Field          | `Asset.BoM__c`                                              | data-model.md `Asset`              | 참조 |             | 검색 대상                                           |
| REQ-SVC-002 | Field          | `Asset.F_Account_BoM__c`                                    | data-model.md `Asset`              | 신규 |             |                                                     |
| REQ-SVC-002 | Permission     | 영업 Profile 4종·시스템 관리자 FLS `Asset.F_Account_BoM__c` | security.md §5.1 #4                | 수정 |             | PL 직접 (ADR 0002)                                  |
| REQ-SVC-002 | UI             | `createCase`                                                | data-model.md `Case` 화면          | 수정 |             |                                                     |

> 정렬: REQ-ID → 유형 → 구성요소. 구분: 신규(이 REQ가 만듦) / 수정(이 REQ가 바꿈) / 참조(이 REQ가 씀).

## 2. 공유 구성요소

2개 이상 REQ가 쓰는 구성요소. 바꿀 때 영향이 큰 항목이다.

| 구성요소                        | 유형        | REQ 수 | REQ                                                                                                | 기준 상태 |
| ------------------------------- | ----------- | ------ | -------------------------------------------------------------------------------------------------- | --------- |
| `createQuoteLineItemV2`         | UI          | 5      | REQ-INT-001 (수정), REQ-SAL-002 (수정), REQ-SAL-003 (수정), REQ-SAL-004 (수정), REQ-SAL-005 (수정) | 설계      |
| `Account.Cust_Cd__c`            | Field       | 2      | REQ-INT-001 (참조), REQ-SAL-008 (참조)                                                             | 설계      |
| `Ctr_CreateQuote`               | Automation  | 2      | REQ-SAL-002 (수정), REQ-SAL-003 (수정)                                                             | 설계      |
| `IF-ERP-001`                    | Integration | 2      | REQ-INT-001 (수정), REQ-SAL-002 (참조)                                                             | 설계      |
| `IF-ERP-002`                    | Integration | 2      | REQ-SAL-004 (참조), REQ-SAL-005 (참조)                                                             | 설계      |
| `QuoteLineItem.Product_Code__c` | Field       | 2      | REQ-SAL-004 (참조), REQ-SAL-009 (참조)                                                             | 설계      |
| `QuoteLineItem.SortOrder`       | Field       | 2      | REQ-SAL-005 (참조), REQ-SAL-009 (참조)                                                             | 설계      |

> `createQuoteLineItemV2`·`Ctr_CreateQuote`·`Ctr_DuplicateRecord` 는 2차(REQ-SAL-011)도 같은 파일을 바꾼다. 2차는 1차 머지 후 시작한다 (원문).
