# 데이터 모델 (Data Model Master)

> 기준 버전 v1.0 (개선요청 1차 8건, 영역 SAL·SVC·INT). 필드 하나당 한 행. 객체 순서는 `README.md` 객체 목록과 같게 둔다.
> 구분: 신규 / 수정 / 기존. 상태: 잠정 / 설계 / 확정 / 변경중 / 폐기 (`README.md` 참고).
> 모든 Custom Object·Field는 Description(용도, REQ-ID)과 Help Text를 둔다 (`clvs-metadata-naming`).
> 신규 API Name 은 기존 Org 관례(`Snake_Case__c`, Picklist 값 API 이름 = 한글 Label)를 따른다 (README §3 #1 결정, ADR 0001).
> 신규 필드의 권한은 영업 Profile 에 PL 이 직접 준다 (README §3 #2 결정, ADR 0002). 작업 목록은 `security.md` §5.
> `기존` 행은 이 범위의 REQ 가 값을 읽거나 쓰는 필드다 (로컬 소스 `force-app/main/default/objects/` 확인 2026-12-08). 속성은 바꾸지 않는다.
> 1차 신규 필드는 5개다: `QuoteLineItem.Std_Dir_Cost__c`·`Std_Product_Cost__c`·`Std_Cost_Date__c`, `Case.Approval_Step_Action_Dt__c`, `Asset.F_Account_BoM__c`.

## 견적 (`Quote`)

- 구분: 기존 · OWD: `security.md` §1
- 용도: 견적. List Price 조회 사용처(REQ-INT-001), 견적제품 저장 가드의 잠긴 견적 판단(REQ-SAL-003). ~~품목수정 후 새로고침(REQ-SAL-007)~~ → `Case` 로 이동 (변경중, README §3 #6)

### 필드

| Label     | API Name             | 유형                             | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                                    | Help Text | 구분 | 출처 REQ    | 상태 |
| --------- | -------------------- | -------------------------------- | ----------- | ---- | ------ | ---------------- | ---------------------------------------------------------------------------------------------------------------------------- | --------- | ---- | ----------- | ---- |
| 사용처    | `Use_Cust__c`        | Lookup(Account)                  |             |      |        |                  | List Price 조회 요청 `UseCustCd` = `Use_Cust__r.Cust_Cd__c`. assignYn 과 무관하게 항상 전송, 값이 없으면 `""`                |           | 기존 | REQ-INT-001 | 확정 |
| 상태      | `Status`             | Picklist (표준)                  |             |      |        |                  | 잠긴 견적 판단 — 값 `마감`·`고객 제출완료` (`QuoteLineItemValidationRule_01` 과 같은 조건). 견적제품 저장 가드가 읽기만 한다 |           | 기존 | REQ-SAL-003 | 설계 |
| 결재 상태 | `Approval_Status__c` | Picklist (GVS `Approval_Status`) |             |      |        |                  | 잠긴 견적 판단 — 값 `승인`. 읽기만 한다                                                                                      |           | 기존 | REQ-SAL-003 | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                  | Page Layout / Lightning Page                                                                     | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태   |
| --------------------------- | ----- | --------------------- | ------------------------------------------------------------------------------------------------ | ---------------------------------- | ----------- | ------ |
| (전체)                      |       | 품목수정 Quick Action | `quickActionItemSearch` 저장 후 레코드 새로고침 (LWC 수정) → `Case` 화면으로 이동 (README §3 #6) | 기존                               | REQ-SAL-007 | 변경중 |
| `NonQuote_Req` (기존)       |       | 잠긴 견적 판단 제외   | 변경 없음 — 견적제품 저장 가드가 이 유형을 잠긴 견적 판단에서 뺀다 (확인 규칙과 같은 조건)       | 기존                               | REQ-SAL-003 | 설계   |

### Validation Rule

변경 없음. `QuoteLineItemValidationRule_01`(QuoteLineItem)은 아래 견적제품 절 참고.

## 견적제품 (`QuoteLineItem`)

- 구분: 수정 · 예상 건수: 확인 필요 · OWD: Controlled by Parent (`Quote`)
- 용도: 견적제품. 편집 화면은 커스텀 LWC `createQuoteLineItemV2`, 저장은 `Ctr_CreateQuote`

### 필드

| Label                  | API Name                    | 유형                        | 길이·정밀도                                                       | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                             | Help Text                      | 구분 | 출처 REQ    | 상태 |
| ---------------------- | --------------------------- | --------------------------- | ----------------------------------------------------------------- | ---- | ------ | ---------------- | ----------------------------------------------------------------------------------------------------- | ------------------------------ | ---- | ----------- | ---- |
| 표준직접비             | `Std_Dir_Cost__c`           | Currency                    | (16,2) — ERP 응답 정밀도는 인터페이스 정의서 IF-ERP-001 에서 확인 |      |        |                  | ERP List Price 응답 `StdDirCost`. 견적 복제 시 복제                                                   | ERP 표준원가 기준 표준직접비   | 신규 | REQ-SAL-002 | 확정 |
| 표준제조원가           | `Std_Product_Cost__c`       | Currency                    | (16,2) — 위와 같음                                                |      |        |                  | ERP List Price 응답 `StdProductCost`. 견적 복제 시 복제                                               | ERP 표준원가 기준 표준제조원가 | 신규 | REQ-SAL-002 | 확정 |
| 표준원가 기준일        | `Std_Cost_Date__c`          | Date                        |                                                                   |      |        |                  | ERP 응답 `StdCostDate`(`YYYY-MM-DD`). 견적 복제 시 복제                                               | 표준원가를 산정한 기준일       | 신규 | REQ-SAL-002 | 확정 |
| Refurbish Level        | `Ref_Level__c`              | Picklist                    |                                                                   |      |        |                  | Price Type = New 이면 저장 시 비움 (잠긴 견적은 `QuoteLineItemValidationRule_01` 에 따라 비우지 않음) |                                | 기존 | REQ-SAL-003 | 확정 |
| Price Type             | `Price_Type__c`             | Picklist (GVS `Price_Type`) |                                                                   |      |        |                  | New → Refurbish Level 비활성, Repair 기회 → New 비활성                                                |                                | 기존 | REQ-SAL-003 | 확정 |
| 품목코드               | `Product_Code__c`           | Text                        |                                                                   |      |        |                  | AS No 적용 시 Case `Item_Cd__c` 로 덮어씀                                                             |                                | 기존 | REQ-SAL-004 | 확정 |
| Equip Item No          | `Equipment_Item_No__c`      | Lookup(Asset)               |                                                                   |      |        |                  | AS No 적용 시 Case `AssetId` 로 덮어씀                                                                |                                | 기존 | REQ-SAL-004 | 확정 |
| Equip Item No (텍스트) | `Equipment_Item_No_Text__c` | Text                        |                                                                   |      |        |                  | First Fit 기회 화면의 Equip Item No 입력 필드. AS No 적용 시 Case Seal List 의 `Item_No__c` 로 덮어씀 |                                | 기존 | REQ-SAL-004 | 설계 |
| 수량                   | `Quantity__c`               | Number                      |                                                                   |      |        |                  | AS No 적용 시 Case `Req_Qty__c` 로 덮어씀 (표준 `Quantity` 는 기존대로 1 고정)                        |                                | 기존 | REQ-SAL-004 | 설계 |
| Repair/AS              | `Case__c`                   | Lookup(Case)                |                                                                   |      |        |                  | AS No 적용 시 찾은 Case 연결 — 기존 동작, 변경 없음 (README §2 ERD 관계)                              |                                | 기존 | REQ-SAL-004 | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                   | Page Layout / Lightning Page                                                                                                                                                                                                                       | 할당 대상 (Permission Set·Profile) | 출처 REQ                                           | 상태 |
| --------------------------- | ----- | ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- | -------------------------------------------------- | ---- |
| (없음)                      |       | 견적제품관리 편집 화면 | LWC `createQuoteLineItemV2` 수정 — 표준원가 3항목('종전Level' 다음), Price Type·Refurbish Level 제어, AS No 적용(품목코드·Equip Item No·수량), 단가 조회 `UseCustCd` 전달                                                                          | 기존                               | REQ-SAL-002, REQ-SAL-003, REQ-SAL-004, REQ-INT-001 | 확정 |
| (없음)                      |       | 견적제품 레코드 화면   | Page Layout `QuoteLineItem-Quote Line Item Layout` 수정 — 'List Price 정보' 섹션 왼쪽 열 `Base_Cost__c` 다음에 `Std_Dir_Cost__c`·`Std_Product_Cost__c`, 오른쪽 열 `Reference_Level__c` 다음에 `Std_Cost_Date__c`. 3개 모두 읽기 전용 (ERP 값 보관) | 기존                               | REQ-SAL-002                                        | 설계 |

### Validation Rule

| 이름                                               | 조건 요약                                                                            | 오류 메시지 (Custom Label) | 오류 위치 | 출처 REQ    | 상태 |
| -------------------------------------------------- | ------------------------------------------------------------------------------------ | -------------------------- | --------- | ----------- | ---- |
| `QuoteLineItemValidationRule_01` (기존, 변경 없음) | 견적 마감·고객 제출완료 + 결재 승인이면 `Ref_Level__c` 변경 차단(시스템 관리자 제외) | 기존                       | 기존      | REQ-SAL-003 | 확정 |

## Repair/AS (`Case`)

- 구분: 수정 · OWD: Public Read/Write/Transfer (`docs/org/overview.md`)
- 용도: Repair/AS. AS 고객불만 승인 Comment 필수화와 영업팀장 의견 자동 입력(REQ-SVC-001), 견적제품 AS No 조회(REQ-SAL-004), 품목 수정 후 새로고침(REQ-SAL-007 — `Quote` 에서 이동, 변경중, README §3 #6)
- 조회(REQ-SAL-004): `Ctr_RepairSearch.searchCaseByRepairReqNo` 에 `Item_Cd__c`·`Req_Qty__c`·`AssetId` 와 `Co_Cd__c` 조건 추가

### 필드

| Label              | API Name                     | 유형                   | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                                                  | Help Text                             | 구분 | 출처 REQ    | 상태 |
| ------------------ | ---------------------------- | ---------------------- | ----------- | ---- | ------ | ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------- | ---- | ----------- | ---- |
| 결재 단계 처리일시 | `Approval_Step_Action_Dt__c` | Date/Time              |             |      |        |                  | 승인 프로세스 필드 업데이트가 `NOW()` 로 찍는 마커. Trigger 가 이 값의 변경으로 '팀장 단계 승인'·'최종 승인' 을 감지한다. 레이아웃 미배치  | 승인 단계가 처리된 시각 (시스템 설정) | 신규 | REQ-SVC-001 | 확정 |
| 영업팀장의견       | `Sales_Mgr_Comment__c`       | Long Text Area         |             |      |        |                  | 최종 승인 때 이번 차수 팀장 Step Comment(팀장 단계 없으면 제출자 Comment)로 덮어씀                                                         |                                       | 기존 | REQ-SVC-001 | 확정 |
| 의견등록자         | `Sales_Mgr__c`               | Lookup(User)           |             |      |        |                  | 최종 승인 때 그 Step 의 `ActorId` 로 덮어씀                                                                                                |                                       | 기존 | REQ-SVC-001 | 확정 |
| 의견등록일         | `Sales_Mgr_Comment_Dt__c`    | Date                   |             |      |        |                  | 최종 승인일로 덮어씀                                                                                                                       |                                       | 기존 | REQ-SVC-001 | 확정 |
| 결재 상태          | `Approval_Status__c`         | Picklist               |             |      |        |                  | 값 `Submitted`(결재 상신)·`Approved`(결재 완료)·`Rejected`(반려). 회수 액션 `ActionFieldUpdate_Cancel` 이 넣는 값은 Org 확인(README §3 #4) |                                       | 기존 | REQ-SVC-001 | 확정 |
| 품목코드           | `Item_Cd__c`                 | Text                   |             |      |        |                  | → 견적제품 품목코드                                                                                                                        |                                       | 기존 | REQ-SAL-004 | 확정 |
| 수량               | `Req_Qty__c`                 | Number                 |             |      |        |                  | → 견적제품 수량                                                                                                                            |                                       | 기존 | REQ-SAL-004 | 확정 |
| Seal List          | `AssetId`                    | Lookup(Asset)          |             |      |        |                  | → 견적제품 Equip Item No                                                                                                                   |                                       | 기존 | REQ-SAL-004 | 확정 |
| 법인코드           | `Co_Cd__c`                   | Picklist (GVS `Co_Cd`) |             |      |        |                  | AS No 조회 조건 — 견적 거래처 법인코드(`Account.Co_Cd__c`)와 같은 Case 만 (`Ctr_RepairSearch.searchCaseByRepairReqNo`)                     |                                       | 기존 | REQ-SAL-004 | 설계 |
| 요청서번호         | `Repair_Req_No__c`           | Text                   |             |      |        |                  | AS No 조회 키 (화면 입력 요청서번호)                                                                                                       |                                       | 기존 | REQ-SAL-004 | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                            | Page Layout / Lightning Page                                                                                                                                                                                                 | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태 |
| --------------------------- | ----- | ------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- | ----------- | ---- |
| (없음)                      |       | Case 생성 화면 Seal List picker | LWC `createCase` 수정 — 보조 줄을 `Asset.F_Account_BoM__c` 로, `BoM__c` 검색 추가                                                                                                                                            | 기존                               | REQ-SVC-002 | 확정 |
| (없음)                      |       | 영업팀장 섹션                   | `createCase` 화면 '영업팀장' 섹션 현행 유지                                                                                                                                                                                  | 기존                               | REQ-SVC-001 | 확정 |
| (없음)                      |       | 품목 수정 Quick Action          | `Case.editCaseItem` → `button_ItemSearch` → `itemSearchModal` / LWC `quickActionItemSearch` 저장(`Lwc_Case.updateCaseItemFields`, 기존) 후 `notifyRecordUpdateAvailable` (LWC 수정). `Quote` 화면 행에서 이동 (README §3 #6) | 기존                               | REQ-SAL-007 | 설계 |

## Seal List (`Asset`)

- 구분: 수정 · OWD: Public Read/Write (`docs/org/overview.md`)
- 용도: Seal List. Case 생성 picker 표시용 Formula 추가(REQ-SVC-002). Trigger(`Tri_SealList`)·Flow(`SealList_RepCustNm_Update`) 혼재 객체지만 Formula 필드라 자동화 영향 없음

### 필드

| Label        | API Name           | 유형            | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                            | Help Text                   | 구분 | 출처 REQ    | 상태 |
| ------------ | ------------------ | --------------- | ----------- | ---- | ------ | ---------------- | -------------------------------------------------------------------------------------------------------------------- | --------------------------- | ---- | ----------- | ---- |
| 거래처 / BoM | `F_Account_BoM__c` | Formula(Text)   |             |      |        |                  | `Account.Name & " / " & BoM__c`. 기존 `F_PK_Label__c`(Item No + 도면번호 + 거래처코드)는 내용이 달라 재사용하지 않음 | Seal List 의 거래처명과 BoM | 신규 | REQ-SVC-002 | 확정 |
| BoM          | `BoM__c`           | Text            |             |      |        |                  | picker 검색 대상 추가                                                                                                |                             | 기존 | REQ-SVC-002 | 확정 |
| 거래처       | `AccountId`        | Lookup(Account) |             |      |        |                  | Formula 원천                                                                                                         |                             | 기존 | REQ-SVC-002 | 확정 |
| Item No      | `Item_No__c`       | Text            |             |      |        |                  | AS No 적용 결과 표시                                                                                                 |                             | 기존 | REQ-SAL-004 | 확정 |

## 거래처 (`Account`)

- 구분: 기존

| Label          | API Name     | 유형                   | 설명·규칙                                                                                                                                                                | 구분 | 출처 REQ                 | 상태 |
| -------------- | ------------ | ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---- | ------------------------ | ---- |
| ERP 거래처코드 | `Cust_Cd__c` | Text                   | 거래처 검색 picker 4곳 표시·검색 (`create_Opportunity`, `createQuote`, `create_Package`, `createContactModal`). 견적 사용처의 코드로 List Price 조회 `UseCustCd` 에 전송 | 기존 | REQ-SAL-008, REQ-INT-001 | 확정 |
| 법인코드       | `Co_Cd__c`   | Picklist (GVS `Co_Cd`) | AS No 조회 조건 값 — 견적 거래처의 법인코드 (`Ctr_CreateQuote.getQuoteAccountOpportunityInfo` 기존 반환 `coCd`)                                                          | 기존 | REQ-SAL-004              | 설계 |

## 기회 (`Opportunity`)

- 구분: 기존 · OWD: Public Read/Write (`docs/org/overview.md`)
- 용도: 견적제품 화면 제어의 조건 값만 읽는다(REQ-SAL-003). 필드·자동화 변경 없음. 진입점(`Tri_Opportunity`, `dlrs_OpportunityTrigger`)은 바뀌지 않는다

### 필드

| Label     | API Name | 유형            | 설명·규칙                                                                                                                                       | 구분 | 출처 REQ    | 상태 |
| --------- | -------- | --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | ---- | ----------- | ---- |
| 기회 유형 | `Type`   | Picklist (표준) | 값 `Repair` 이면 견적제품 Price Type `Refurbish` 고정·`New` 선택 비활성 (`Ctr_CreateQuote.getQuoteAccountOpportunityInfo` 기존 반환 `optyType`) | 기존 | REQ-SAL-003 | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                | Page Layout / Lightning Page                                         | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태 |
| --------------------------- | ----- | ------------------- | -------------------------------------------------------------------- | ---------------------------------- | ----------- | ---- |
| `UnitPrice_Contract` (기존) |       | 잠긴 견적 판단 제외 | 변경 없음 — 견적제품 저장 가드가 이 기회 유형의 견적을 판단에서 뺀다 | 기존                               | REQ-SAL-003 | 설계 |

## 승인 이력 (`ProcessInstance`, `ProcessInstanceStep`, `ProcessNode`)

- 구분: 기존 (표준, 읽기 전용) · 필드·권한 변경 없음
- 용도: 승인 이력 조회 — Case 승인 Comment 검증·영업팀장 의견 입력(REQ-SVC-001, `TriggerHandler_Case.handleApprovalComments()`, system mode 조회 — `automation.md` §2 `Case` #1). 상태 `설계`

## Picklist 값 집합

1차 범위에 추가·변경하는 Picklist 값은 없다.
