# 데이터 모델 (Data Model Master)

> 기준 버전 v0.2 (영역 SAL·SVC·INT). 필드 하나당 한 행. 객체 순서는 `README.md` 객체 목록과 같게 둔다.
> 구분: 신규 / 수정 / 기존. 상태: 잠정 / 설계 / 확정 / 변경중 / 폐기 (`README.md` 참고).
> 모든 Custom Object·Field는 Description(용도, REQ-ID)과 Help Text를 둔다 (`clvs-metadata-naming`).
> 신규 API Name 은 기존 Org 관례(`Snake_Case__c`, Picklist 값 API 이름 = 한글 Label)를 따른다 (README §3 #1 결정, ADR 0001).
> 신규 필드의 권한은 영업 Profile 에 직접 준다 (README §3 #2 결정, ADR 0002). 작업 목록은 `security.md` §5.
> `기존` 행은 이 범위의 REQ 가 값을 읽거나 쓰는 필드다 (로컬 소스 `force-app/main/default/objects/` 확인 2026-12-08). 속성은 바꾸지 않는다.

## 견적 (`Quote`)

- 구분: 수정 · 예상 건수: 확인 필요 · OWD: `security.md` §1
- 용도: 견적. 엑셀 업로드 차단 조건(REQ-SAL-011), 과거 승인 Comment 조회 대상(REQ-SAL-009), List Price 조회 사용처(REQ-INT-001)

### 필드

| Label           | API Name                    | 유형                             | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                                                                                                                     | Help Text                                                 | 구분 | 출처 REQ                 | 상태 |
| --------------- | --------------------------- | -------------------------------- | ----------- | ---- | ------ | ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------- | ---- | ------------------------ | ---- |
| 엑셀업로드 차단 | `F_Excel_Upload_Blocked__c` | Formula(Checkbox)                |             |      |        |                  | `AND(OR(ISPICKVAL(Opportunity.StageName,'수주검토'),ISPICKVAL(Opportunity.StageName,'수주')),NOT(ISBLANK(Opportunity.SyncedQuote__c)))`. 엑셀업로드 버튼 표시 조건과 서버 차단(`Ctr_ExcelUpload`)에 같이 쓴다 | 기회가 수주검토·수주 단계이고 동기화 견적이 있으면 선택됨 | 신규 | REQ-SAL-011              | 잠정 |
| 동기화          | `CustomIsSyncing__c`        | Checkbox                         |             |      |        |                  | 과거 댓글 조회 대상 조건                                                                                                                                                                                      |                                                           | 기존 | REQ-SAL-009              | 설계 |
| 결재상태        | `Approval_Status__c`        | Picklist (GVS `Approval_Status`) |             |      |        |                  | 과거 댓글 조회 대상 조건(`승인`). OEM 전환 복제 시 값 처리는 Q#10 미회신                                                                                                                                      |                                                           | 기존 | REQ-SAL-009, REQ-SAL-012 | 설계 |
| 견적번호        | `F_Quote_No__c`             | Text                             |             |      |        |                  | 과거 댓글 팝업 표시                                                                                                                                                                                           |                                                           | 기존 | REQ-SAL-009              | 설계 |
| 거래처          | `AccountId`                 | Lookup(Account)                  |             |      |        |                  | 과거 댓글 팝업 표시(Q#4 회신)                                                                                                                                                                                 |                                                           | 기존 | REQ-SAL-009              | 설계 |
| 소유자          | `OwnerId`                   | Lookup(User)                     |             |      |        |                  | 과거 댓글 팝업 표시(Q#4 회신)                                                                                                                                                                                 |                                                           | 기존 | REQ-SAL-009              | 설계 |
| 사용처          | `Use_Cust__c`               | Lookup(Account)                  |             |      |        |                  | List Price 조회 요청 `UseCustCd` = `Use_Cust__r.Cust_Cd__c`. assignYn 과 무관하게 항상 전송, 값이 없으면 `""`                                                                                                 |                                                           | 기존 | REQ-INT-001              | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                  | Page Layout / Lightning Page                                                                          | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태 |
| --------------------------- | ----- | --------------------- | ----------------------------------------------------------------------------------------------------- | ---------------------------------- | ----------- | ---- |
| (전체)                      |       | 견적 레코드 화면      | `Quote_RecordPage` — 엑셀업로드 버튼 Dynamic Actions 조건 `F_Excel_Upload_Blocked__c = false`         | 기존                               | REQ-SAL-011 | 잠정 |
| (전체)                      |       | 견적 레코드 화면      | `Quote_RecordPage` — 파일 관리 카드 `fileFolderingManager` '전체 다운로드' (LWC 수정, 배치 변경 없음) | 기존                               | REQ-SAL-001 | 설계 |
| (전체)                      |       | 품목수정 Quick Action | `quickActionItemSearch` 저장 후 레코드 새로고침 (LWC 수정)                                            | 기존                               | REQ-SAL-007 | 설계 |
| (전체)                      |       | 견적 PDF              | `MakeQuotePdf` (Visualforce) — 품명/규격 개행, 컬럼 너비 합계 100%                                    | 기존                               | REQ-SAL-006 | 설계 |

### Validation Rule

변경 없음. `QuoteLineItemValidationRule_01`(QuoteLineItem)은 아래 견적제품 절 참고.

## 견적제품 (`QuoteLineItem`)

- 구분: 수정 · 예상 건수: 확인 필요 · OWD: Controlled by Parent (`Quote`)
- 용도: 견적제품. 편집 화면은 커스텀 LWC `createQuoteLineItemV2`, 저장은 `Ctr_CreateQuote`

### 필드

| Label           | API Name                   | 유형                        | 길이·정밀도                                                       | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                             | Help Text                      | 구분 | 출처 REQ                 | 상태 |
| --------------- | -------------------------- | --------------------------- | ----------------------------------------------------------------- | ---- | ------ | ---------------- | ----------------------------------------------------------------------------------------------------- | ------------------------------ | ---- | ------------------------ | ---- |
| 표준직접비      | `Std_Dir_Cost__c`          | Currency                    | (16,2) — ERP 응답 정밀도는 인터페이스 정의서 IF-ERP-001 에서 확인 |      |        |                  | ERP List Price 응답 `StdDirCost`. 견적 복제 시 복제                                                   | ERP 표준원가 기준 표준직접비   | 신규 | REQ-SAL-002              | 설계 |
| 표준제조원가    | `Std_Product_Cost__c`      | Currency                    | (16,2) — 위와 같음                                                |      |        |                  | ERP List Price 응답 `StdProductCost`. 견적 복제 시 복제                                               | ERP 표준원가 기준 표준제조원가 | 신규 | REQ-SAL-002              | 설계 |
| 표준원가 기준일 | `Std_Cost_Date__c`         | Date                        |                                                                   |      |        |                  | ERP 응답 `StdCostDate`(`YYYY-MM-DD`). 견적 복제 시 복제                                               | 표준원가를 산정한 기준일       | 신규 | REQ-SAL-002              | 설계 |
| 기회제품        | `Opportunity_Line_Item__c` | Lookup(OpportunityLineItem) |                                                                   |      |        |                  | 견적 동기화 때 연결된 기회제품. 같은 기회 견적 복제는 유지, 기회+견적 복제는 승계하지 않음            | 이 견적제품과 연결된 기회제품  | 신규 | REQ-SAL-011              | 잠정 |
| Refurbish Level | `Ref_Level__c`             | Picklist                    |                                                                   |      |        |                  | Price Type = New 이면 저장 시 비움 (잠긴 견적은 `QuoteLineItemValidationRule_01` 에 따라 비우지 않음) |                                | 기존 | REQ-SAL-003              | 설계 |
| Price Type      | `Price_Type__c`            | Picklist (GVS `Price_Type`) |                                                                   |      |        |                  | New → Refurbish Level 비활성, Repair 기회 → New 비활성                                                |                                | 기존 | REQ-SAL-003              | 설계 |
| 품목코드        | `Product_Code__c`          | Text                        |                                                                   |      |        |                  | AS No 적용 시 Case `Item_Cd__c` 로 덮어씀. 과거 댓글 조회 연결 키                                     |                                | 기존 | REQ-SAL-004, REQ-SAL-009 | 설계 |
| 품목명(상세)    | `Product_Name__c`          | Long Text Area              |                                                                   |      |        |                  | PDF 개행 대상                                                                                         |                                | 기존 | REQ-SAL-006              | 설계 |
| Equip Item No   | `Equipment_Item_No__c`     | Lookup(Asset)               |                                                                   |      |        |                  | AS No 적용 시 Case `AssetId` 로 덮어씀                                                                |                                | 기존 | REQ-SAL-004              | 설계 |
| Repair/AS       | `Case__c`                  | Lookup(Case)                |                                                                   |      |        |                  | OEM 전환 복제 시 함께 복제됨 → Case ERP 연동 큐 실행 가능                                             |                                | 기존 | REQ-SAL-012              | 잠정 |
| 정렬순서        | `SortOrder`                | Number (표준)               |                                                                   |      |        |                  | ▲/▼ 순서 변경 저장, 과거 댓글 팝업 정렬                                                               |                                | 기존 | REQ-SAL-005, REQ-SAL-009 | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                   | Page Layout / Lightning Page                                                                                                                                                                          | 할당 대상 (Permission Set·Profile) | 출처 REQ                                                                     | 상태 |
| --------------------------- | ----- | ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- | ---------------------------------------------------------------------------- | ---- |
| (없음)                      |       | 견적제품관리 편집 화면 | LWC `createQuoteLineItemV2` 수정 — 표준원가 3항목('종전Level' 다음), Price Type·Refurbish Level 제어, AS No 적용(품목코드·Equip Item No·수량), 행 순서 ▲/▼, 진행수주 표시, 단가 조회 `UseCustCd` 전달 | 기존                               | REQ-SAL-002, REQ-SAL-003, REQ-SAL-004, REQ-SAL-005, REQ-SAL-011, REQ-INT-001 | 설계 |

### Validation Rule

| 이름                                               | 조건 요약                                                                            | 오류 메시지 (Custom Label) | 오류 위치 | 출처 REQ    | 상태 |
| -------------------------------------------------- | ------------------------------------------------------------------------------------ | -------------------------- | --------- | ----------- | ---- |
| `QuoteLineItemValidationRule_01` (기존, 변경 없음) | 견적 마감·고객 제출완료 + 결재 승인이면 `Ref_Level__c` 변경 차단(시스템 관리자 제외) | 기존                       | 기존      | REQ-SAL-003 | 설계 |

## 견적제품상세 (`QuoteLineDetail__c`)

- 구분: 기존 · OWD: Public Read/Write (로컬 `sharingModel`)
- 용도: 견적제품 상세 행. 부모 `QuoteLineItem__c` (Lookup)

### 필드

| Label | API Name        | 유형   | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                            | Help Text | 구분 | 출처 REQ    | 상태 |
| ----- | --------------- | ------ | ----------- | ---- | ------ | ---------------- | ---------------------------------------------------- | --------- | ---- | ----------- | ---- |
| 순서  | `Sort_Order__c` | Number |             |      |        |                  | ▲/▼ 순서 변경 저장, 조회 정렬(`Ctr_QuoteLineDetail`) |           | 기존 | REQ-SAL-005 | 설계 |

## 기회 (`Opportunity`)

- 구분: 수정 · OWD: `security.md` §1
- 용도: 기회. 마감유형 값 추가(REQ-SAL-010), 수주 후 Revision 금액 처리(REQ-SAL-011), OEM 전환 복제 대상(REQ-SAL-012)

### 필드

| Label       | API Name         | 유형                  | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                                                                                          | Help Text | 구분 | 출처 REQ                 | 상태 |
| ----------- | ---------------- | --------------------- | ----------- | ---- | ------ | ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------- | ---- | ------------------------ | ---- |
| 마감 유형   | `CloseType__c`   | Picklist (restricted) |             |      |        |                  | 값 `패키지 수주실패` 추가 — 아래 Picklist 값 집합. 사용자 직접 입력 차단(Trigger 실행 중 허용)                                                                                     |           | 수정 | REQ-SAL-010              | 설계 |
| 금액        | `Amount`         | Currency (표준)       |             |      |        |                  | 삭제 플래그 기회제품을 금액에서 제외(Q#9). 표준 Amount 는 기회제품 합계라 직접 바꾸지 않고, 삭제 플래그 행의 단가를 0 으로 바꿔 합계에서 빠지게 한다 (README §3 #3 결정, ADR 0003) |           | 기존 | REQ-SAL-011              | 잠정 |
| 연결된 견적 | `SyncedQuote__c` | Lookup(Quote)         |             |      |        |                  | 엑셀업로드 차단 조건                                                                                                                                                               |           | 기존 | REQ-SAL-011              | 잠정 |
| 단계        | `StageName`      | Picklist (표준)       |             |      |        |                  | API 값 = 한글 값(검토, 예산견적, 실행견적, 네고, 수주검토, 수주, 수주실패). OEM 전환 실행 조건·복제 후 `수주검토`                                                                  |           | 기존 | REQ-SAL-011, REQ-SAL-012 | 잠정 |
| 패키지      | `Package__c`     | Lookup(Package__c)    |             |      |        |                  | OEM 전환 대상 기회 조회                                                                                                                                                            |           | 기존 | REQ-SAL-012              | 잠정 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                                          | Page Layout / Lightning Page                                                                                 | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태 |
| --------------------------- | ----- | --------------------------------------------- | ------------------------------------------------------------------------------------------------------------ | ---------------------------------- | ----------- | ---- |
| `First_Fit` (기존)          |       | `CloseType__c` 값 `패키지 수주실패` 할당      | 변경 없음                                                                                                    | 기존                               | REQ-SAL-010 | 설계 |
| (전체)                      |       | 기회제품 관련 목록 — 삭제 플래그 행 숨김(Q#8) | `Opportunity_Record_Page_*` — Dynamic Related List 필터 `Is_Deleted__c = false` 가능 여부 확인(README §3 #6) | 기존                               | REQ-SAL-011 | 잠정 |

### Validation Rule

| 이름                                             | 조건 요약                                        | 오류 메시지 (Custom Label) | 오류 위치 | 출처 REQ    | 상태 |
| ------------------------------------------------ | ------------------------------------------------ | -------------------------- | --------- | ----------- | ---- |
| `OpportunityValidationRule_10` (기존, 변경 없음) | 새 값 `패키지 수주실패` 를 막지 않음 (분석 확인) | 기존                       | 기존      | REQ-SAL-010 | 설계 |

## 기회제품 (`OpportunityLineItem`)

- 구분: 수정 · OWD: Controlled by Parent (`Opportunity`)
- 용도: 기회제품. 견적 동기화 때 지우지 않고 삭제 플래그로 남겨 수주품목과의 연결을 유지(REQ-SAL-011)

### 필드

| Label        | API Name                 | 유형                    | 길이·정밀도                       | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                                                       | Help Text                                     | 구분 | 출처 REQ    | 상태 |
| ------------ | ------------------------ | ----------------------- | --------------------------------- | ---- | ------ | ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------- | ---- | ----------- | ---- |
| 삭제여부     | `Is_Deleted__c`          | Checkbox                |                                   |      | false  |                  | 동기화에서 빠진 행·품목분류 변경 행. 관련 목록 숨김(Q#8), 금액 제외(Q#9), 경쟁사 Seal 등록 등 조회에서 제외(수주등록 화면은 표시)               | 견적 동기화로 삭제 표시된 기회제품이면 선택됨 | 신규 | REQ-SAL-011 | 잠정 |
| 삭제일       | `Deleted_Date__c`        | Date 또는 Date/Time     |                                   |      |        |                  | 삭제 표시 시점. 유형 미정(README §3 #4)                                                                                                         | 삭제 표시된 날짜                              | 신규 | REQ-SAL-011 | 잠정 |
| 진행수주     | `Active_Order__c`        | Lookup(OrderProduct__c) |                                   |      |        |                  | 삭제 표시 없는 수주품목 중 Rev 최대. 수주품목 삭제 시 값 비움(Lookup 삭제 옵션 Clear)                                                           | 현재 유효한 수주품목                          | 신규 | REQ-SAL-011 | 잠정 |
| 삭제 전 단가 | `Original_Unit_Price__c` | Currency                | (16,2) — 표준 `UnitPrice` 와 같게 |      |        |                  | 삭제 플래그 때 `UnitPrice` 를 0 으로 바꾸기 전 값을 보관 (README §3 #3 결정). 삭제 플래그가 없으면 비어 있음                                    | 삭제 표시 전 판매 단가                        | 신규 | REQ-SAL-011 | 잠정 |
| 판매가격     | `UnitPrice`              | Currency (표준)         |                                   |      |        |                  | 삭제 플래그 때 0 → 기회 `Amount` 에서 빠짐. 같은 행의 커스텀 금액 필드(`Unit_Price__c`, `Total_Price__c` 등)도 0 으로 할지는 기능 설계에서 확인 |                                               | 기존 | REQ-SAL-011 | 잠정 |
| 수주완료     | `Is_Order_Completed__c`  | 확인 필요               |                                   |      |        |                  | 원문 "수주완료 = 진행수주 있음" — 이 기존 필드를 재계산 대상으로 쓰는지 기능 설계에서 확인                                                      |                                               | 기존 | REQ-SAL-011 | 잠정 |

## 수주품목 (`OrderProduct__c`)

- 구분: 수정 · OWD: Public Read/Write (로컬 `sharingModel`)
- 용도: ERP 수주품목. ERP 수신(`/order/update`)으로 생성·갱신

### 필드

| Label     | API Name                 | 유형                        | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                             | Help Text                           | 구분 | 출처 REQ    | 상태 |
| --------- | ------------------------ | --------------------------- | ----------- | ---- | ------ | ---------------- | ----------------------------------------------------- | ----------------------------------- | ---- | ----------- | ---- |
| 삭제여부  | `Is_Deleted__c`          | Checkbox                    |             |      | false  |                  | ERP DELETE 수신 시 실제 삭제 대신 삭제 표시(Q#6 회신) | ERP 에서 삭제된 수주품목이면 선택됨 | 신규 | REQ-SAL-011 | 잠정 |
| 기회 제품 | `OpportunityLineItem__c` | Lookup(OpportunityLineItem) |             |      |        |                  | ERP 리비전 수신 시 같은 수주번호·순번 행에서 상속     |                                     | 기존 | REQ-SAL-011 | 잠정 |
| 수주번호  | `So_No__c`               | Text                        |             |      |        |                  | 진행수주 키                                           |                                     | 기존 | REQ-SAL-011 | 잠정 |
| 수주순번  | `So_Seq__c`              | Number                      |             |      |        |                  | 진행수주 키                                           |                                     | 기존 | REQ-SAL-011 | 잠정 |
| Rev 순번  | `Rev__c`                 | Number                      |             |      |        |                  | 진행수주 = Rev 최대                                   |                                     | 기존 | REQ-SAL-011 | 잠정 |

## 패키지 (`Package__c`)

- 구분: 수정 · OWD: Public Read/Write (로컬 `sharingModel`)
- 용도: EPC·OEM Bidding 패키지. OEM 전환 복제(REQ-SAL-012), 수주실패 마감유형(REQ-SAL-010)

### 필드

| Label       | API Name            | 유형               | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                     | Help Text                   | 구분 | 출처 REQ    | 상태 |
| ----------- | ------------------- | ------------------ | ----------- | ---- | ------ | ---------------- | --------------------------------------------------------------------------------------------- | --------------------------- | ---- | ----------- | ---- |
| 원본 패키지 | `Source_Package__c` | Lookup(Package__c) |             |      |        |                  | OEM 전환으로 만든 패키지의 원본 EPC 패키지. "이 EPC 로 만든 OEM 패키지 없음" 실행 조건에 사용 | OEM 전환 복제의 원본 패키지 | 신규 | REQ-SAL-012 | 잠정 |
| 유형        | `Type__c`           | Picklist           |             |      |        |                  | `EPC Bidding`·`OEM Bidding` 사용                                                              |                             | 기존 | REQ-SAL-012 | 잠정 |
| 단계        | `Stage__c`          | Picklist           |             |      |        |                  | `Bidding` 사용                                                                                |                             | 기존 | REQ-SAL-012 | 잠정 |
| 패키지 번호 | `Package_No__c`     | 확인 필요          |             |      |        |                  | 번호 생성 로직을 `Ctr_CreateRecord` 에서 분리해 복제에도 사용                                 |                             | 기존 | REQ-SAL-012 | 잠정 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도          | Page Layout / Lightning Page                                          | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태 |
| --------------------------- | ----- | ------------- | --------------------------------------------------------------------- | ---------------------------------- | ----------- | ---- |
| (없음)                      |       | OEM 전환 버튼 | `Package_Record_Page` 에 LWC `button_ConvertPackageToOEM` 배치 (신규) | `security.md` §3                   | REQ-SAL-012 | 잠정 |

## Repair/AS (`Case`)

- 구분: 수정 · OWD: Public Read/Write/Transfer (`docs/org/overview.md`)
- 용도: Repair/AS. AS 고객불만 승인 Comment 필수화와 영업팀장 의견 자동 입력(REQ-SVC-001), 견적제품 AS No 조회(REQ-SAL-004)
- 조회(REQ-SAL-004): `Ctr_RepairSearch.searchCaseByRepairReqNo` 에 `Item_Cd__c`·`Req_Qty__c`·`AssetId` 와 `Co_Cd__c` 조건 추가

### 필드

| Label              | API Name                     | 유형           | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                                                   | Help Text                             | 구분 | 출처 REQ    | 상태 |
| ------------------ | ---------------------------- | -------------- | ----------- | ---- | ------ | ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------- | ---- | ----------- | ---- |
| 결재 단계 처리일시 | `Approval_Step_Action_Dt__c` | Date/Time      |             |      |        |                  | 승인 프로세스 필드 업데이트가 `NOW()` 로 찍는 마커. Trigger 가 이 값의 변경으로 '팀장 단계 승인'·'최종 승인' 을 감지한다. 레이아웃 미배치   | 승인 단계가 처리된 시각 (시스템 설정) | 신규 | REQ-SVC-001 | 설계 |
| 영업팀장의견       | `Sales_Mgr_Comment__c`       | Long Text Area |             |      |        |                  | 최종 승인 때 이번 차수 팀장 Step Comment(팀장 단계 없으면 제출자 Comment)로 덮어씀                                                          |                                       | 기존 | REQ-SVC-001 | 설계 |
| 의견등록자         | `Sales_Mgr__c`               | Lookup(User)   |             |      |        |                  | 최종 승인 때 그 Step 의 `ActorId` 로 덮어씀                                                                                                 |                                       | 기존 | REQ-SVC-001 | 설계 |
| 의견등록일         | `Sales_Mgr_Comment_Dt__c`    | Date           |             |      |        |                  | 최종 승인일로 덮어씀                                                                                                                        |                                       | 기존 | REQ-SVC-001 | 설계 |
| 결재 상태          | `Approval_Status__c`         | Picklist       |             |      |        |                  | 값 `Submitted`(결재 상신)·`Approved`(결재 완료)·`Rejected`(반려). 회수 액션 `ActionFieldUpdate_Cancel` 이 넣는 값은 Org 확인(README §3 #11) |                                       | 기존 | REQ-SVC-001 | 설계 |
| 품목코드           | `Item_Cd__c`                 | Text           |             |      |        |                  | → 견적제품 품목코드                                                                                                                         |                                       | 기존 | REQ-SAL-004 | 설계 |
| 수량               | `Req_Qty__c`                 | Number         |             |      |        |                  | → 견적제품 수량                                                                                                                             |                                       | 기존 | REQ-SAL-004 | 설계 |
| Seal List          | `AssetId`                    | Lookup(Asset)  |             |      |        |                  | → 견적제품 Equip Item No                                                                                                                    |                                       | 기존 | REQ-SAL-004 | 설계 |

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도                            | Page Layout / Lightning Page                                                      | 할당 대상 (Permission Set·Profile) | 출처 REQ    | 상태 |
| --------------------------- | ----- | ------------------------------- | --------------------------------------------------------------------------------- | ---------------------------------- | ----------- | ---- |
| (없음)                      |       | Case 생성 화면 Seal List picker | LWC `createCase` 수정 — 보조 줄을 `Asset.F_Account_BoM__c` 로, `BoM__c` 검색 추가 | 기존                               | REQ-SVC-002 | 설계 |
| (없음)                      |       | 영업팀장 섹션                   | `createCase` 화면 '영업팀장' 섹션 현행 유지                                       | 기존                               | REQ-SVC-001 | 설계 |

## Seal List (`Asset`)

- 구분: 수정 · OWD: Public Read/Write (`docs/org/overview.md`)
- 용도: Seal List. Case 생성 picker 표시용 Formula 추가(REQ-SVC-002). Trigger(`Tri_SealList`)·Flow(`SealList_RepCustNm_Update`) 혼재 객체지만 Formula 필드라 자동화 영향 없음

### 필드

| Label        | API Name           | 유형            | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙                                                                                                            | Help Text                   | 구분 | 출처 REQ    | 상태 |
| ------------ | ------------------ | --------------- | ----------- | ---- | ------ | ---------------- | -------------------------------------------------------------------------------------------------------------------- | --------------------------- | ---- | ----------- | ---- |
| 거래처 / BoM | `F_Account_BoM__c` | Formula(Text)   |             |      |        |                  | `Account.Name & " / " & BoM__c`. 기존 `F_PK_Label__c`(Item No + 도면번호 + 거래처코드)는 내용이 달라 재사용하지 않음 | Seal List 의 거래처명과 BoM | 신규 | REQ-SVC-002 | 설계 |
| BoM          | `BoM__c`           | Text            |             |      |        |                  | picker 검색 대상 추가                                                                                                |                             | 기존 | REQ-SVC-002 | 설계 |
| 거래처       | `AccountId`        | Lookup(Account) |             |      |        |                  | Formula 원천                                                                                                         |                             | 기존 | REQ-SVC-002 | 설계 |
| Item No      | `Item_No__c`       | Text            |             |      |        |                  | AS No 적용 결과 표시                                                                                                 |                             | 기존 | REQ-SAL-004 | 설계 |

## 거래처 (`Account`)

- 구분: 기존

| Label          | API Name     | 유형 | 설명·규칙                                                                                                                                                                | 구분 | 출처 REQ                 | 상태 |
| -------------- | ------------ | ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---- | ------------------------ | ---- |
| ERP 거래처코드 | `Cust_Cd__c` | Text | 거래처 검색 picker 4곳 표시·검색 (`create_Opportunity`, `createQuote`, `create_Package`, `createContactModal`). 견적 사용처의 코드로 List Price 조회 `UseCustCd` 에 전송 | 기존 | REQ-SAL-008, REQ-INT-001 | 설계 |

## 파일 폴더 (`FileUpload__c`)

- 구분: 기존 · OWD: Public Read/Write (로컬 `sharingModel`)
- 용도: 견적 '파일 관리' 카드의 파일 묶음. 부모는 Lookup 이 아니라 `Parent_Record_Id__c`(Text, 상위 레코드 Id). 일괄 다운로드 대상(REQ-SAL-001)

## 승인 (`ProcessInstanceWorkitem` · `ProcessInstanceStep`)

- 구분: 기존 (표준). 과거 댓글 조회 버튼 배치 화면(REQ-SAL-009)

| Lightning Page                   | 대상                                  | 변경                                                          | 출처 REQ    | 상태 |
| -------------------------------- | ------------------------------------- | ------------------------------------------------------------- | ----------- | ---- |
| `Approval_Request_Record_Page`   | 승인 대기 (`ProcessInstanceWorkitem`) | LWC `pastApprovalComment` 배치                                | REQ-SAL-009 | 설계 |
| 승인 완료 페이지 (이름 Org 확인) | 승인 완료 (`ProcessInstanceStep`)     | LWC `pastApprovalComment` 배치. 로컬 소스 없음 — README §3 #5 | REQ-SAL-009 | 잠정 |

## Picklist 값 집합

| 객체.필드 또는 Global Value Set | 값 API Name           | Label           | 순서          | 기본 | Record Type 제한 | 출처 REQ    | 상태 |
| ------------------------------- | --------------------- | --------------- | ------------- | ---- | ---------------- | ----------- | ---- |
| `Opportunity.CloseType__c`      | `패키지 수주실패`     | 패키지 수주실패 | 기존 값 뒤(9) |      | `First_Fit`      | REQ-SAL-010 | 설계 |
| `Opportunity.CloseType__c`      | `OEM 수주실패` (기존) | OEM 수주실패    | 기존          |      | 기존             | REQ-SAL-010 | 설계 |

> `CloseType__c` 기존 값의 API 값은 한글 Label 과 같다(수주성공, 우회수주, OEM 전환, 수주실패, OEM 수주실패, EPC 수주실패, No-Bid, 견적 요청 후 종료). 기존 Trigger 가 값을 문자열로 비교하므로 새 값도 같은 형식으로 둔다 (README §3 #1).
> `OEM 수주실패` 는 비활성화하지 않고 계속 선택할 수 있게 둔다 (Q#5 회신).
