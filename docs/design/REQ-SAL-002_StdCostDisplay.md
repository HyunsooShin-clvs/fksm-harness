# REQ-SAL-002 ERP 표준원가 단가 노출 설계서

| 항목        | 내용                                                                                                     |
| ----------- | -------------------------------------------------------------------------------------------------------- |
| 요구사항    | REQ-SAL-002 (구 #3, 1차)                                                                                 |
| 작성 / 검토 | Claude / HS (PL)                                                                                         |
| 버전        | v1.0 (2026-12-11)                                                                                        |
| 상태        | 확정 (G3, HS(PL) 2026-12-11)                                                                             |
| 기준 설계   | v1.1 (docs/design/baseline/) · 기준 미확정 구성요소 0건 (`requests/REQ-SAL-002.md` #1~#3 v1.1 반영·확정) |
| 분석        | [2026-12-08_개선요청_작업계획](../requirements/2026-12-08_개선요청_작업계획.md) §2 REQ-SAL-002           |

## 1. 개요

ERP List Price API(IF-ERP-001, `/api/listprice`) 응답에 추가되는 표준원가 3개 값을 견적제품관리 화면(`createQuoteLineItemV2`)의 단가정보 영역에 표시하고, 견적제품(`QuoteLineItem`)에 저장한다.

| ERP 응답 키      | 화면 항목       | 저장 필드                           |
| ---------------- | --------------- | ----------------------------------- |
| `StdDirCost`     | 표준직접비      | `QuoteLineItem.Std_Dir_Cost__c`     |
| `StdProductCost` | 표준제조원가    | `QuoteLineItem.Std_Product_Cost__c` |
| `StdCostDate`    | 표준원가 기준일 | `QuoteLineItem.Std_Cost_Date__c`    |

- 세 항목은 단가정보 영역의 'List Price (조회용)' 바로 다음에 이 순서로 표시한다 (2026-12-11 PL 화면 확인 반영, 처음 설계는 '종전Level' 다음). 금액 2개는 기존 단가정보(기본비용 등)와 같은 방식으로 표시한다 — 천 단위 쉼표, 소수점 이하는 버리고 표시하지 않으며, 값 0 은 빈 값으로 보인다. 저장 값은 소수 2자리다 (§10 #7).
- 값은 다른 단가정보(종전가격·기본비용 등)와 같이 '조회' 결과로 행에 들어가고, 사용자가 저장할 때 견적제품에 기록된다. 저장된 견적제품을 다시 열면 저장된 값을 표시한다.
- 표준원가는 Salesforce 사용자 모두 볼 수 있다 (화면 표시 제한 없음).
- 견적을 복제하면 견적제품의 표준원가 3개 값도 함께 복제한다.

사용자 시나리오: 영업 담당자가 견적제품관리에서 행의 '조회'를 누른다 → 단가정보 영역에 기존 항목과 함께 표준직접비·표준제조원가·표준원가 기준일이 보인다 → 저장하면 견적제품에 기록된다 → 견적 복제 시 새 견적제품에도 같은 값이 들어간다.

## 2. 데이터 모델

| 객체            | 필드 Label      | API Name              | 유형           | 필수 | 설명 / 규칙                                                                                                                                | 기준 |
| --------------- | --------------- | --------------------- | -------------- | ---- | ------------------------------------------------------------------------------------------------------------------------------------------ | ---- |
| `QuoteLineItem` | 표준직접비      | `Std_Dir_Cost__c`     | Currency(16,2) |      | ERP List Price 응답 `StdDirCost`. 견적 복제 시 복제. Help Text "ERP 표준원가 기준 표준직접비". ERP 응답 정밀도는 IF-ERP-001 에서 확인(§10) | 확정 |
| `QuoteLineItem` | 표준제조원가    | `Std_Product_Cost__c` | Currency(16,2) |      | ERP List Price 응답 `StdProductCost`. 견적 복제 시 복제. Help Text "ERP 표준원가 기준 표준제조원가"                                        | 확정 |
| `QuoteLineItem` | 표준원가 기준일 | `Std_Cost_Date__c`    | Date           |      | ERP 응답 `StdCostDate`(`YYYY-MM-DD`). 견적 복제 시 복제. Help Text "표준원가를 산정한 기준일"                                              | 확정 |

- 세 필드 모두 신규다. Description 에는 용도와 `REQ-SAL-002` 를 적는다 (`clvs-metadata-naming`). API Name 은 기존 Org 관례(`Snake_Case__c`, ADR 0001)를 따른다.
- 견적제품 Page Layout 과 견적제품 Custom Report Type 2개에 3개 필드를 추가한다 (PL 결정 2026-12-11, §4.1·§4.2, 기준 설계 변경 요청 `requests/REQ-SAL-002.md`).

## 3. 자동화

레코드 저장 자동화(Trigger·Flow)는 바뀌지 않는다. 견적제품 저장은 지금처럼 `Ctr_CreateQuote.saveQuoteLineItems` 의 DML 이 기존 `Tri_QuoteLineItem` 을 실행한다 (기준 설계 `automation.md` §1, 처리 변경 없음).

| 구분                        | 이름(API)                                                                                | 실행 조건                  | 처리 내용                                                                              | 기준 |
| --------------------------- | ---------------------------------------------------------------------------------------- | -------------------------- | -------------------------------------------------------------------------------------- | ---- |
| Apex Controller (저장)      | `Ctr_CreateQuote.createQuoteLineItemFromData` (`saveQuoteLineItems` 가 호출)             | 화면 '저장'                | `priceInfo` 의 표준원가 3개 키 → 필드                                                  | 확정 |
| Apex Controller (조회)      | `Ctr_CreateQuote.getExistingQuoteLineItems`                                              | 화면 로드                  | 필드 3개 조회 → `priceInfo` 3개 키                                                     | 확정 |
| Apex Controller (복제)      | `Ctr_DuplicateRecord.duplicateQuote`, `Ctr_DuplicateRecord.duplicateOpportunityAndQuote` | 견적 복제 / 기회·견적 복제 | 견적제품 조회에 필드 3개 추가 → `clone()` 으로 복제                                    | 확정 |
| Apex Controller (변경 없음) | `Ctr_GetListPrice.getListPrice`                                                          | 화면 '조회'                | ERP 응답 Map 을 그대로 반환하므로 새 응답 키도 그대로 화면에 전달된다. 수정하지 않는다 | 확정 |
| LWC                         | `createQuoteLineItemV2`                                                                  | '조회', 화면 표시, 초기화  | 응답 매핑·형식 확인·표시·초기화 (§4.1)                                                 | 확정 |

### 3.1 `Ctr_CreateQuote` 변경 (API 64.0, 기존 실행 방식 유지)

1. `createQuoteLineItemFromData` — `if (row.get('priceInfo') != null)` 블록(현재 소스 기준 약 561~608행) 안, 기존 `Reference_Level__c` 매핑 다음에 추가한다. 이 블록의 기존 규칙("priceInfo 가 있으면 빈 값도 null 로 덮어씀")을 그대로 따른다.
   - `Std_Dir_Cost__c`·`Std_Product_Cost__c`: 문자열이 비어 있지 않으면 공백·쉼표를 지우고 `Decimal.valueOf(...)` 후 `setScale(2, System.RoundingMode.HALF_UP)`, 비어 있으면 null.
   - `Std_Cost_Date__c`: 비어 있지 않으면 `Date.valueOf(...)`, 비어 있으면 null (기존 `Base_Date__c` 와 같은 방식).
2. `getExistingQuoteLineItems` — SOQL 에 `Std_Dir_Cost__c, Std_Product_Cost__c, Std_Cost_Date__c` 를 추가하고, `priceInfo` Map 에 세 키를 넣는다 (금액은 `toString()` 또는 `''`, 날짜는 값 또는 null — 기존 `Base_Cost__c`·`Base_Date__c` 와 같은 방식).
3. apiVersion 은 64.0 그대로 둔다 (기준 설계 `security.md` §7). SOQL·DML 은 기존과 같이 `with sharing` 시스템 모드로 실행된다.

### 3.2 `Ctr_DuplicateRecord` 변경 (API 64.0)

`duplicateOpportunityAndQuote` 와 `duplicateQuote` 두 메서드의 `QuoteLineItems` 하위 조회(각 메서드의 Quote SOQL 안)에 `Std_Dir_Cost__c, Std_Product_Cost__c, Std_Cost_Date__c` 를 추가한다. 두 메서드는 `qli.clone(false, false, false, false)` 로 조회한 필드를 그대로 복사하므로 복제 로직은 바꾸지 않는다.

## 4. 화면 · 보고서 · 알림

### 4.1 화면 (Lightning Page / LWC)

| 화면                                                           | 구현 방식                     | 구성                                                                                                                                                                                                            | 컴포넌트                | 시안                            |
| -------------------------------------------------------------- | ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- | ------------------------------- |
| 견적제품관리 (탭 `Create_QuoteLineItemV2`)                     | 커스텀 (LWC, 기존 수정)       | 행별 단가정보 영역(`price-info-grid`)에 'List Price (조회용)' 다음 3항목 추가 (읽기 전용), 레이블·값 세로 정렬 보정                                                                                             | `createQuoteLineItemV2` | 해당 없음(기존 화면 수정)       |
| 견적제품 레코드 상세 (`QuoteLineItem_RecordPage` 의 상세 패널) | 표준 (Page Layout, 기존 수정) | `QuoteLineItem-Quote Line Item Layout` 'List Price 정보' 섹션 — 왼쪽 열 `Base_Cost__c` 다음 `Std_Dir_Cost__c`·`Std_Product_Cost__c`, 오른쪽 열 `Reference_Level__c` 다음 `Std_Cost_Date__c`. 3개 모두 읽기 전용 | Layout                  | 해당 없음 (기준 설계 v1.1 확정) |

- Lightning Page `QuoteLineItem_RecordPage` 는 `force:detailPanel`(Page Layout 표시)을 쓰므로 FlexiPage 는 바꾸지 않는다.
- Layout 에서 읽기 전용으로 두는 이유: ERP 가 준 값을 그대로 보관하는 필드라 표준 화면에서 손으로 고치지 않게 한다. 저장은 `Ctr_CreateQuote`(시스템 모드)가 하므로 FLS 편집(§5)은 그대로 둔다.

`createQuoteLineItemV2` 변경 위치 (현재 소스 기준 행 번호는 참고용)

| 위치                                                                      | 변경                                                                                                                                                                                                                                                                                                              |
| ------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `.js` import · `label` 객체 (약 20~39행)                                  | Custom Label 5개 import, `label` 객체에 추가                                                                                                                                                                                                                                                                      |
| `.js` 첫 행 생성(약 1164행)·`addRow()`(약 1287행)의 `priceInfo` 초기값    | `Std_Dir_Cost__c: ""`, `Std_Product_Cost__c: ""`, `Std_Cost_Date__c: ""` 추가                                                                                                                                                                                                                                     |
| `.js` `searchPrice()` 응답 매핑 `priceInfo` (약 1961행)                   | `Std_Dir_Cost__c` ← `StdDirCost`, `Std_Product_Cost__c` ← `StdProductCost`, `Std_Cost_Date__c` ← `StdCostDate`. 금액은 쉼표·공백을 지운 숫자 문자열로 넣는다. 응답에 키가 없으면 `""`. 형식이 맞지 않는 값은 `""` 로 두고 경고 토스트를 한 번 띄운다 (§7). 요청 파라미터(`apiParams`)는 이 REQ 에서 바꾸지 않는다 |
| `.js` `handlePriceInputChange()` 의 단가정보 초기화 (약 1570행)           | 초기화 키 목록에 3개 키 추가 — 조회 조건(Price Type·Reference·재질변경)이 바뀌면 이전 조회 결과와 함께 비운다                                                                                                                                                                                                     |
| `.js` `resetPriceInputs()` 의 단가정보 초기화 (약 1843행)                 | 위와 같이 3개 키 추가                                                                                                                                                                                                                                                                                             |
| `.js` `processedData` getter 의 포맷팅 (약 141~145행)                     | `Std_Dir_Cost__c_Formatted`·`Std_Product_Cost__c_Formatted` 를 기존 `formatPrice()` 로 만든다 (기본비용과 같은 표시: 천 단위 쉼표, 소수점 이하 표시 안 함)                                                                                                                                                        |
| `.html` 단가정보 영역 `price-info-grid` ('List Price (조회용)' 항목 다음) | `price-info-item` 3개 추가: `{label.stdDirCost}:` → `{row.priceInfo.Std_Dir_Cost__c_Formatted}`, `{label.stdProductCost}:` → `{row.priceInfo.Std_Product_Cost__c_Formatted}`, `{label.stdCostDate}:` → `{row.priceInfo.Std_Cost_Date__c}`                                                                         |
| `.css` `.price-info-item`, `.price-info-item label`                       | 단가정보 항목 전체의 레이블·값 세로 정렬 보정: 항목에 `align-items: center`, 레이블 `margin-bottom: 0` (레이블이 값보다 위에 붙어 보이던 기존 화면 보정, 2026-12-11 PL 화면 확인)                                                                                                                                 |

- CSS 는 바꾸지 않는다. `price-info-grid` 는 `auto-fill` 그리드라 항목 3개가 늘어도 기존 규칙대로 줄바꿈된다.
- 단가정보 영역은 화면 모드(`shouldShowPriceInfo`)와 관계없이 같은 템플릿 한 곳이다.
- 기존 항목의 하드코딩 문구는 이 REQ 범위에서 바꾸지 않는다. 새 문구만 Custom Label 로 둔다.

화면 문구 (Custom Label, 신규)

| API Name                            | 값 (한국어)                                                            | 용도                       |
| ----------------------------------- | ---------------------------------------------------------------------- | -------------------------- |
| `QuoteLineItem_StdDirCost`          | 표준직접비                                                             | 단가정보 항목 이름         |
| `QuoteLineItem_StdProductCost`      | 표준제조원가                                                           | 단가정보 항목 이름         |
| `QuoteLineItem_StdCostDate`         | 표준원가 기준일                                                        | 단가정보 항목 이름         |
| `QuoteLineItem_StdCostInvalid`      | ERP 표준원가 값의 형식이 올바르지 않아 표준원가를 표시하지 않았습니다. | 형식 오류 경고 토스트      |
| `QuoteLineItem_StdCostInvalidTitle` | 경고                                                                   | 형식 오류 경고 토스트 제목 |

### 4.2 보고서 · 대시보드

PL 결정(2026-12-11)으로 견적제품을 포함하는 기존 Custom Report Type 2개에 3개 필드를 추가한다 (기준 요청 #2·#3). 새 보고서·대시보드는 만들지 않는다.

| Report Type (API)             | Label                        | 섹션 (경로)                                                      | 변경                           |
| ----------------------------- | ---------------------------- | ---------------------------------------------------------------- | ------------------------------ |
| `Quote_QuoteLineItem_Acocunt` | 견적과 견적제품 있는 거래처  | 견적서 행 아이템 (`Account.Opportunities.Quotes.QuoteLineItems`) | 3개 필드 추가, 기본 선택 안 함 |
| `Case_QuoteLineItems`         | 고객불만 및 견적제품(커스텀) | 견적제품 (`Case.QuoteLineItem__r`)                               | 3개 필드 추가, 기본 선택 안 함 |

- 표준 Report Type(견적과 견적제품)은 새 필드를 자동으로 포함한다. 보고서에서 보려면 FLS 읽기(§5)가 필요하다.
- 기존 보고서에 열을 추가하는 것은 범위 밖이다. 사용자가 보고서 편집에서 필드를 추가한다.
- 두 Report Type 은 로컬 소스에 없다. 개발 착수 때 비운영 Org 에서 `force-app/main/default/reportTypes/` 로 retrieve 한 뒤 수정한다.

### 4.3 알림

해당 없음.

## 5. 권한 · 공유

기준 설계 `security.md` §5.1 #1~3 행을 쓴다. Permission Set 은 만들지 않고 PL 이 Setup 에서 Profile 에 직접 설정한다 (ADR 0002). 필드 배포 **뒤에** Org 마다(dev → qa → uat → 운영) 설정하고, 운영은 릴리스 이력서 "배포 후 수동 작업" 에 넣는다.

| 대상(Profile / Permission Set)                                                  | 객체·필드 권한                                                                     | 레코드 접근                                                      | 비고                                                                                                                                                                            | 기준 |
| ------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- | ---------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---- |
| 영업 Profile 4종 (`FKSM 사용자`, `(팀장)`, `(부서장/본부장)`, `(대표)`)         | `QuoteLineItem.Std_Dir_Cost__c`·`Std_Product_Cost__c`·`Std_Cost_Date__c` 읽기·편집 | `QuoteLineItem` Controlled by Parent (`Quote` Public Read/Write) | PL 직접 설정 (security.md §5.1 #1~3). 객체 권한(CRUD)은 바꾸지 않는다                                                                                                           | 확정 |
| 시스템 관리자                                                                   | 위 3개 필드 읽기·편집                                                              | 기존                                                             | PL 직접 설정                                                                                                                                                                    | 확정 |
| Apex 클래스 접근 (`Ctr_CreateQuote`, `Ctr_DuplicateRecord`, `Ctr_GetListPrice`) | 변경 없음                                                                          | —                                                                | 기존 Profile 접근 그대로 (security.md §5.2). 세 클래스는 API 64.0 시스템 모드라 화면 표시·저장·복제는 필드 FLS 와 무관하게 동작한다. FLS 는 표준 레코드 화면·보고서·목록 보기용 | 확정 |

## 6. 연동

| 인터페이스 ID | 방향     | 시스템   | 방식(REST/SOAP/Platform Event)                   | 인증(Named Credential)                                   | 주기              | 정의서                                                |
| ------------- | -------- | -------- | ------------------------------------------------ | -------------------------------------------------------- | ----------------- | ----------------------------------------------------- |
| IF-ERP-001    | Outbound | FKSM ERP | REST `/api/listprice` (동기, `Ctr_GetListPrice`) | 없음 — 기존 방식 유지 (ADR 0004, 기준 설계 README §3 #3) | 화면 단가 조회 시 | [IF-ERP-001](interfaces/IF-ERP-001.md) (v0.2, 검토중) |

- 정의서 반영 사항 (이 REQ): 응답 키 3개 추가 — `StdDirCost` → `QuoteLineItem.Std_Dir_Cost__c` (금액, 쉼표 제거 후 Decimal, 소수 2자리), `StdProductCost` → `QuoteLineItem.Std_Product_Cost__c` (같음), `StdCostDate` → `QuoteLineItem.Std_Cost_Date__c` (`YYYY-MM-DD`, `Date.valueOf`). 저장은 다른 응답 값과 같이 사용자가 저장할 때.

## 7. 예외 처리

| 상황                                                                                                    | 처리                                                                                                                                                      | 사용자 메시지(Custom Label)                                                     |
| ------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| ERP 응답에 표준원가 키가 없음 (ERP 반영 전 등)                                                          | 3개 항목을 빈 값으로 두고 나머지 단가정보는 정상 표시. 저장 시 3개 필드 null                                                                              | 없음                                                                            |
| `StdDirCost`·`StdProductCost` 가 숫자가 아님 (쉼표·공백 제거 후), `StdCostDate` 가 `YYYY-MM-DD` 가 아님 | 형식이 맞지 않는 항목만 빈 값으로 두고 나머지는 정상 반영. 저장 시 그 필드는 null. 저장 단계 `Decimal.valueOf`·`Date.valueOf` 예외를 화면에서 미리 막는다 | `QuoteLineItem_StdCostInvalid` (경고, 제목 `QuoteLineItem_StdCostInvalidTitle`) |
| 금액 소수 3자리 이상                                                                                    | 저장 시 소수 2자리로 반올림 (`HALF_UP`)                                                                                                                   | 없음                                                                            |
| 조회 조건 변경(Price Type·Reference·재질변경) / 단가정보 초기화 버튼                                    | 기존 단가정보와 함께 3개 항목도 비운다                                                                                                                    | 기존 문구                                                                       |
| 이 기능 배포 전에 저장된 견적제품                                                                       | 3개 항목 빈 값 표시. 다시 '조회' 후 저장하면 채워진다 (기존 데이터 일괄 채움 없음)                                                                        | 없음                                                                            |
| ERP 오류(401·4xx·5xx), 토큰·엔드포인트 없음                                                             | 기존 처리 그대로 (정의서 IF-ERP-001 §7)                                                                                                                   | 기존 문구                                                                       |
| 저장 실패 (그 밖의 DML 오류)                                                                            | 기존 처리 그대로 — `saveQuoteLineItems` 가 `AuraHandledException` 으로 반환, 화면 오류 토스트                                                             | 기존 문구                                                                       |

## 8. 테스트 시나리오

Apex 는 `Ctr_CreateQuote_Test`·`Ctr_DuplicateRecord_Test` 를 보강한다 (고객사 `TestDataFactory`, 가상 데이터). 이 REQ 는 콜아웃 코드를 바꾸지 않으므로 Apex 단위 테스트에서 ERP 를 부르지 않는다. 화면의 '조회' 응답 매핑은 ERP 응답 예시(가상 값)를 쓰는 SIT 또는 개발 Org 화면 테스트로 확인한다.

| #   | 구분        | 사전 조건                                                           | 수행                                                                                                                                                                 | 기대 결과                                                                                                        |
| --- | ----------- | ------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| 1   | 정상        | 견적·견적제품 테스트 데이터                                         | `saveQuoteLineItems` 에 `priceInfo` = {`Std_Dir_Cost__c`: `"1,234.50"`, `Std_Product_Cost__c`: `"2000"`, `Std_Cost_Date__c`: `"2026-01-15"`} 행 1건 (생성·수정 각각) | 저장된 필드 값 1234.50 / 2000.00 / 2026-01-15 (Assert)                                                           |
| 2   | 정상        | #1 로 저장된 견적제품                                               | `getExistingQuoteLineItems(quoteId)`                                                                                                                                 | 반환 행 `priceInfo` 에 3개 키와 저장 값                                                                          |
| 3   | 정상        | 표준원가 3개 값이 있는 견적제품                                     | `duplicateQuote`, `duplicateOpportunityAndQuote`                                                                                                                     | 복제된 견적제품의 3개 필드가 원본과 같다                                                                         |
| 4   | 정상 (화면) | ERP 테스트 환경 또는 응답 키 3개가 있는 응답                        | 견적제품관리에서 행 '조회' → 저장 → 다시 열기                                                                                                                        | 'List Price (조회용)' 다음에 3항목 표시(금액 천 단위 쉼표), 저장 후 다시 열어도 같은 값                          |
| 5   | 예외        | 견적제품 테스트 데이터                                              | `priceInfo` 3개 키를 `""` 로 저장 / 키 없이 저장                                                                                                                     | 3개 필드 null. 다른 단가정보 필드는 기존 규칙대로 저장                                                           |
| 6   | 예외 (화면) | 응답에 표준원가 키 없음 / `StdCostDate` = `"20260115"` 등 형식 오류 | 행 '조회'                                                                                                                                                            | 키 없음: 빈 값, 경고 없음. 형식 오류: 그 항목만 빈 값 + `QuoteLineItem_StdCostInvalid` 경고, 저장 성공           |
| 7   | 예외 (화면) | 표준원가가 표시된 행                                                | Price Type 변경 / 단가정보 초기화                                                                                                                                    | 3항목이 다른 조회 결과와 함께 비워진다                                                                           |
| 8   | 권한        | 영업 Profile 테스트 사용자 (`TestDataFactory.createUser()`)         | `System.runAs` 로 #1·#2·#3 수행                                                                                                                                      | 결과 동일. Profile FLS(§5) 설정 후 SIT 에서 영업 사용자로 견적제품 레코드 상세·보고서에 3개 필드가 보이는지 확인 |
| 9   | 대량(200건) | 견적 1건                                                            | 표준원가가 있는 `priceInfo` 행 200건 `saveQuoteLineItems` → `getExistingQuoteLineItems` → `duplicateQuote`                                                           | 200건 저장·조회·복제 모두 성공, 값 일치. 거버너 한도 내 (DML·SOQL 은 행 수와 무관하게 기존 횟수)                 |
| 10  | 대량(200건) | 견적제품 200건, 일부에 견적제품상세(`QuoteLineDetail__c`)           | `duplicateQuote`, `duplicateOpportunityAndQuote` 각각                                                                                                                | 200건 복제, 견적제품상세가 복제된 대응 견적제품에 붙는다. 견적제품 200건 이상 복제 보완(§10 #8) 확인             |

- 커버리지: `Ctr_CreateQuote`·`Ctr_DuplicateRecord` 각 85% 이상, 의미 있는 Assert (`clvs-apex-standards`). 기존 `testSaveQuoteLineItemsWithPriceInfo`·`testGetExistingQuoteLineItems`·`test_duplicateQuote`·`test_duplicateOpportunityAndQuote` 에 Assert 를 더하고, #5·#9 는 새 테스트 메서드로 둔다.
- SIT: ERP 가 응답 키를 추가한 뒤 실제 응답으로 #4 확인 (`/clvs-salesforce:test-scenario`).

## 9. 배포 대상 메타데이터

| 유형                     | API Name                               | 신규/수정/삭제 |
| ------------------------ | -------------------------------------- | -------------- |
| CustomField              | `QuoteLineItem.Std_Dir_Cost__c`        | 신규           |
| CustomField              | `QuoteLineItem.Std_Product_Cost__c`    | 신규           |
| CustomField              | `QuoteLineItem.Std_Cost_Date__c`       | 신규           |
| CustomLabel              | `QuoteLineItem_StdDirCost`             | 신규           |
| CustomLabel              | `QuoteLineItem_StdProductCost`         | 신규           |
| CustomLabel              | `QuoteLineItem_StdCostDate`            | 신규           |
| CustomLabel              | `QuoteLineItem_StdCostInvalid`         | 신규           |
| CustomLabel              | `QuoteLineItem_StdCostInvalidTitle`    | 신규           |
| ApexClass                | `Ctr_CreateQuote`                      | 수정           |
| ApexClass                | `Ctr_CreateQuote_Test`                 | 수정           |
| ApexClass                | `Ctr_DuplicateRecord`                  | 수정           |
| ApexClass                | `Ctr_DuplicateRecord_Test`             | 수정           |
| LightningComponentBundle | `createQuoteLineItemV2`                | 수정           |
| Layout                   | `QuoteLineItem-Quote Line Item Layout` | 수정           |
| ReportType               | `Quote_QuoteLineItem_Acocunt`          | 수정           |
| ReportType               | `Case_QuoteLineItems`                  | 수정           |

비고

- 필드 3개는 Apex·LWC 보다 먼저(또는 같은 배포에) 배포해야 Apex 컴파일이 된다. Profile FLS 는 배포 대상이 아니다 — 배포 후 PL 이 Setup 에서 설정한다 (§5, ADR 0002).
- Custom Label 5개는 `labels/CustomLabels.labels-meta.xml` 에 추가한다.
- `createQuoteLineItemV2` 는 REQ-INT-001, REQ-SAL-002, REQ-SAL-003, REQ-SAL-004 가 모두 수정한다. 이 REQ 는 `searchPrice` 의 응답 매핑(`priceInfo`), 단가정보 초기값·초기화(`handlePriceInputChange`·`resetPriceInputs`), 표시 포맷(`processedData`), 단가정보 영역 HTML 을 바꾼다. 같은 `searchPrice` 의 요청 파라미터(`apiParams`)는 REQ-INT-001 이 바꾼다.
- `Ctr_CreateQuote` 는 REQ-SAL-002 와 REQ-SAL-003 이 수정한다. 이 REQ 는 `createQuoteLineItemFromData` 의 `priceInfo` 블록과 `getExistingQuoteLineItems` 를 바꾸고, REQ-SAL-003 은 같은 `createQuoteLineItemFromData` 의 Price Type·Refurbish Level 저장 부분을 바꾼다.
- `Ctr_GetListPrice`·`Ctr_GetListPrice_Test` 는 이 REQ 에서 수정하지 않는다 (REQ-INT-001 이 수정).
- `Ctr_DuplicateRecord`·`Ctr_CreateQuote`·`createQuoteLineItemV2` 는 2차 REQ-SAL-011 도 수정할 예정이다 (1차 머지 후 시작).

## 10. 확인 필요

| #   | 내용                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                | 담당      | 기한         |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------- | ------------ |
| 1   | IF-ERP-001 정의서 갱신 — 응답 키 `StdDirCost`·`StdProductCost`·`StdCostDate` 추가 (`/clvs-salesforce:design-doc 인터페이스 IF-ERP-001`). REQ-INT-001 의 요청 필드 `UseCustCd` 와 함께 반영 → **해소 (2026-12-11)**: IF-ERP-001 정의서 v0.2 에 응답 #13~#15 로 반영 (`feature/REQ-INT-001-listprice-usecust` 에서 두 REQ 함께 갱신). ERP 응답 형식은 정의서 §10 #11                                                                                                                                                                                                  | PL        | 개발 착수 전 |
| 2   | ERP 응답 값 형식 — 금액의 쉼표 포함 여부·소수 자리(필드는 소수 2자리), `StdCostDate` 형식(`YYYY-MM-DD`), 값이 없을 때 키 생략인지 빈 문자열인지. ERP 테스트 환경 반영 일정                                                                                                                                                                                                                                                                                                                                                                                          | PL · ERP  | SIT 전       |
| 3   | 외화 견적(`Quote.Currency__c` ≠ KRW)에서 표준원가 통화 — ERP 표준원가가 원화 금액이면 견적 통화와 다를 수 있다. 기존 기본비용(`Base_Cost__c`)과 같이 받은 값을 그대로 저장하는 것으로 설계했다 → **해소 (2026-12-11, PL 결정)**: ERP 가 준 값을 견적 통화와 관계없이 그대로 저장한다 (통화 변환 없음)                                                                                                                                                                                                                                                               | PL · 고객 | 개발 착수 전 |
| 4   | 견적제품 표준 레코드 화면(Page Layout)·보고서에 3개 필드를 둘지 — 기준 설계에 Layout 변경이 없어 이번 설계는 커스텀 화면 표시만 한다. 필요하면 기준 설계 변경 요청으로 추가한다 → **해소 (2026-12-11, PL 결정)**: Page Layout·Custom Report Type 2개에 추가한다 (§4.1·§4.2·§9). 기준 설계 변경 요청 `requests/REQ-SAL-002.md` #1~#3 — PL 이 기준 설계에 반영한 뒤 개발                                                                                                                                                                                              | PL        | 개발 착수 전 |
| 5   | 영업 Profile 4종의 `Ctr_CreateQuote`·`Ctr_DuplicateRecord` Apex 클래스 접근 여부 (기준 설계 `security.md` §5.2 — 로컬 소스로 확인 불가, Org 확인) → **해소 (2026-12-11)**: fksm-harness-prod `SetupEntityAccess` 조회 결과 두 클래스 모두 영업 Profile 4종·`FKSM 사용자(팀장/부서장)`·시스템 관리자에 접근 있음. 권한 작업 없음                                                                                                                                                                                                                                     | PL        | 개발 착수 전 |
| 6   | 같은 파일 동시 수정 — `createQuoteLineItemV2`(REQ-INT-001·SAL-002·SAL-003·SAL-004), `Ctr_CreateQuote`(REQ-SAL-002·SAL-003). REQ-SAL-004 의 "품목코드 변경 시 이전 List Price 조회 결과 초기화" 와 REQ-SAL-003 의 Price Type 제어가 단가정보를 비우는 경우에도 표준원가 3개 키를 함께 비워야 한다. 머지 순서와 나중에 머지하는 쪽의 반영 책임을 정한다 → **정리 (2026-12-11)**: REQ-INT-001 이 먼저 머지됨(PR #19). 이 REQ 를 다음으로 머지하고, 나중에 머지하는 REQ-SAL-003·004 가 develop 을 merge 할 때 단가정보를 비우는 새 경로에 표준원가 3개 키를 함께 넣는다 | PL        | 첫 PR 전     |
| 7   | 표준원가 금액 화면 표시 정밀도 — 저장은 소수 2자리, 기존 `formatPrice` 는 소수점 이하를 버린다 (코드 리뷰 2026-12-11) → **해소 (2026-12-11, PL 결정)**: 기존 단가정보와 같이 소수점 이하 버림·천 단위 쉼표로 표시한다 (§1)                                                                                                                                                                                                                                                                                                                                          | PL        | 첫 PR 전     |
| 8   | 견적 복제 대량 처리 보완 — 기존 `duplicateQuote`·`duplicateOpportunityAndQuote` 가 견적제품 200건 이상인 견적에서 실패했다(하위 쿼리 결과 직접 접근). 표준원가 복제를 위해 `Ctr_DuplicateRecord` 를 수정하면서 함께 보완했다 (§8 #10) → **정리 (2026-12-11, PL 결정)**: 결함 원장에 등록하지 않고 이 REQ 변경에 포함한다. PR 설명에 명시                                                                                                                                                                                                                            | HS        | 첫 PR 전     |
