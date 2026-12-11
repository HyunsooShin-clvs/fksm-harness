# IF-ERP-001 단가(List Price) 조회 정의서

| 항목          | 내용                                                                                             |
| ------------- | ------------------------------------------------------------------------------------------------ |
| 인터페이스 ID | IF-ERP-001                                                                                       |
| 근거 요구사항 | AS-IS (기존 구축) · 1차 변경: REQ-INT-001 (요청 `UseCustCd`), REQ-SAL-002 (응답 표준원가 3개 키) |
| 방향          | Outbound (Salesforce → ERP)                                                                      |
| 상대 시스템   | FKSM ERP (CRMIF.ksm.co.kr) (담당 확인 필요)                                                      |
| 방식          | REST (HttpRequest, JSON)                                                                         |
| 실행          | 화면 호출 (동기) — 견적제품 입력 화면의 단가조회 버튼                                            |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5      |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                        |
| 버전 · 상태   | v0.2 (2026-12-11) · 검토중                                                                       |

## 1. 개요

견적제품(QuoteLineItem) 입력 화면에서 사용자가 행별로 단가조회를 누르면 ERP 에 품목·거래처·Price Type 등을 보내 List Price·원가·추천판매가·납기 정보를 받아 화면에 채운다. 응답 값은 화면 행에만 들어가고, 사용자가 저장할 때 `QuoteLineItem` 필드에 기록된다 (API 호출 자체는 레코드를 바꾸지 않는다).

- 1차 변경(v0.2 반영, 표의 "기준" 열 `1차`): REQ-INT-001 요청 `UseCustCd` 추가 (요청 #11), REQ-SAL-002 응답 표준원가 3개 키 추가 (응답 #13~#15). 설계서: [REQ-INT-001](../REQ-INT-001_ListPriceUseCust.md), REQ-SAL-002 `docs/design/REQ-SAL-002_StdCostDisplay.md` (`feature/REQ-SAL-002-std-cost`). `Ctr_GetListPrice` 는 응답 Map 을 그대로 돌려주므로 REQ-SAL-002 는 Apex 호출부를 바꾸지 않는다.
- 1차 변경 ERP 반영 여부: `UseCustCd` 수신 가능 (원문 2026-11-18). 표준원가 응답 키의 형식·반영 일정은 §10 #10·#11.

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자 (LWC createQuoteLineItemV2)
  participant SF as Salesforce (Ctr_GetListPrice)
  participant ERP as FKSM ERP
  U->>SF: getListPrice(coCd, custCd, itemCd, ...)
  SF->>SF: FKSM_API_KEY__c.endpoint__c, FKSM_ACCESS_TOKEN__c 조회
  SF->>ERP: POST {endpoint__c}/api/listprice (Bearer)
  ERP-->>SF: JSON (status, ListPrice, ...)
  SF->>SF: Log__c (Outbound API) 생성
  SF-->>U: 응답 Map 그대로 반환
  U->>U: priceInfo 로 행 갱신 (저장 전)
  U->>SF: 저장 시 Ctr_CreateQuote.saveQuoteLineItems → QuoteLineItem 필드 기록
```

| 단계 | 처리                                                                                                 | 구현 위치 (Salesforce)                                                |
| ---- | ---------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| 1    | 행 입력값 검증 (품목코드·참조 BOM·도면번호 중 1개 필수, Refurbish 면 Level 필수), 요청 파라미터 조립 | LWC `createQuoteLineItemV2.searchPrice` (탭 `Create_QuoteLineItemV2`) |
| 2    | 견적 거래처의 법인코드·거래처코드·사용여부, 견적 사용처의 거래처코드 조회 (화면 로드 시)             | `Ctr_CreateQuote.getQuoteAccountOpportunityInfo`                      |
| 3    | 엔드포인트·토큰 조회, 코드 변환(Price Type·Refurbish Level), POST 호출                               | `Ctr_GetListPrice.getListPrice` (`@AuraEnabled`, 동기)                |
| 4    | 호출 결과 로그                                                                                       | `Log.createLog` → `Log__c` (Record Type `OutboundAPI`)                |
| 5    | 응답 body 의 `status` 값으로 화면 분기, 401 이면 토큰 재발급 호출 후 재시도 안내                     | LWC `searchPrice` → `Ctr_GetAccessToken.refreshAccessTokenViaLwc`     |
| 6    | 저장 시 priceInfo → QuoteLineItem 필드 기록                                                          | `Ctr_CreateQuote.saveQuoteLineItems` → `createQuoteLineItemFromData`  |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                                                                                                                               |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/listprice` (Hierarchy Custom Setting, `LIMIT 1` 로 첫 레코드). 값은 소스에 없음 — Remote Site 가 `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 하나뿐이라 같은 호스트로 추정 (확인 필요)                                                                                |
| HTTP 메서드        | POST                                                                                                                                                                                                                                                                                                             |
| 헤더               | `Content-Type: application/json`, `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>`                                                                                                                                                                                                                 |
| 인증               | Named Credential 없음. OAuth 2.0 Client Credentials 로 받은 토큰을 Custom Setting `FKSM_ACCESS_TOKEN__c` 에 저장해 사용. 토큰 발급: `Ctr_GetAccessToken` → `{endpoint__c}/auth/token` (client_id·client_secret 은 `FKSM_API_KEY__c`, 문서에 적지 않음). 주기 재발급: `Scheduler_AccessToken` (주석상 10시간마다) |
| 타임아웃           | 120초 (`req.setTimeout(120000)`)                                                                                                                                                                                                                                                                                 |
| 연동 사용자 · 권한 | 화면을 연 사용자 본인 (`with sharing`). 전용 연동 사용자·Permission Set 없음                                                                                                                                                                                                                                     |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, 평문). TLS 없음 — 토큰·단가 정보가 평문 전송됨                                                                                                                                                                                                                          |

비밀값(client_id/secret, 토큰)은 문서에 적지 않는다.

## 4. 필드 매핑

요청 (Salesforce → ERP). LWC 가 화면 행 값으로 만든다 (저장 전 값일 수 있음).

| #   | 상대 필드        | 유형·길이           | 필수         | Salesforce 필드 (API Name)                                                   | 유형·길이                     | 변환 규칙                                                                                                                                                                                                  | 기준              |
| --- | ---------------- | ------------------- | ------------ | ---------------------------------------------------------------------------- | ----------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- |
| 1   | `CoCd`           | 확인 필요           | 확인 필요    | `Quote.Account.Co_Cd__c`                                                     | Picklist (전역 `Co_Cd`: 1000) | 값 없으면 `"1000"` (LWC)                                                                                                                                                                                   | 운영              |
| 2   | `CustCd`         | 확인 필요           | 확인 필요    | `Quote.Account.Cust_Cd__c`                                                   | Text(255), External ID        | `Account.Assign_Yn__c = 'Y'` 일 때만, 아니면 `""`                                                                                                                                                          | 운영              |
| 3   | `ItemCd`         | 확인 필요           | 확인 필요    | `QuoteLineItem.Product_Code__c` → 없거나 `TBD` 면 `QuoteLineItem.Ref_BOM__c` | Text(255) / Text(255)         | 앞뒤 공백 제거, 둘 다 없으면 `""` (도면번호 조회)                                                                                                                                                          | 운영              |
| 4   | `DwgNo`          | 확인 필요           | 확인 필요    | `QuoteLineItem.DWG_No__c`                                                    | Text(255)                     | 없으면 `""`                                                                                                                                                                                                | 운영              |
| 5   | `PriceType`      | 확인 필요           | 확인 필요    | `QuoteLineItem.Price_Type__c`                                                | Picklist (전역 `Price_Type`)  | §4.1                                                                                                                                                                                                       | 운영              |
| 6   | `RefLevel`       | 확인 필요           | 확인 필요    | `QuoteLineItem.Ref_Level__c`                                                 | Picklist (Level1~Level5)      | §4.1                                                                                                                                                                                                       | 운영              |
| 7   | `Reference`      | 확인 필요           | 확인 필요    | `QuoteLineItem.Reference_Flag__c`                                            | Picklist (Y/N)                | 그대로, 없으면 `""`                                                                                                                                                                                        | 운영              |
| 8   | `SurchargeOring` | 확인 필요           | 확인 필요    | `QuoteLineItem.Material_Change_Oring__c`                                     | Number(18,0)                  | 문자열, 없으면 `"0"`                                                                                                                                                                                       | 운영              |
| 9   | `SurchargeFace`  | 확인 필요           | 확인 필요    | `QuoteLineItem.Material_Change_Face__c`                                      | Number(18,0)                  | 문자열, 없으면 `"0"`                                                                                                                                                                                       | 운영              |
| 10  | `SurchargeMatl`  | 확인 필요           | 확인 필요    | `QuoteLineItem.Material_Change_Metal__c`                                     | Number(18,0)                  | 문자열, 없으면 `"0"`                                                                                                                                                                                       | 운영              |
| 11  | `UseCustCd`      | 확인 필요 (§10 #10) | 키 항상 포함 | `Quote.Use_Cust__r.Cust_Cd__c` (견적 사용처의 ERP 거래처코드)                | Text(255)                     | 항상 전송. 사용처가 없거나 코드가 비면 `""` (키 생략·null 아님). `Account.Assign_Yn__c` 조건 없음, `Rep_Cust_Cd__c` 우선 없음. LWC 가 `""` 로 보내고 `Ctr_GetListPrice` 가 null 을 한 번 더 `""` 로 바꾼다 | 1차 (REQ-INT-001) |

### 응답 매핑

API 응답은 화면 행(`priceInfo`)에만 들어가고, 저장 시 `Ctr_CreateQuote.createQuoteLineItemFromData` 가 기록한다. 저장하면 빈 값도 null 로 덮어쓴다.

| #   | 응답 키          | Salesforce 필드 (API Name)                                                                    | 유형·길이                           | 변환 규칙                                                                                                                                                                                                                      | 기준              |
| --- | ---------------- | --------------------------------------------------------------------------------------------- | ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------- |
| 1   | `status`         | —                                                                                             | —                                   | `"200"` 성공 / `"401"` 토큰 재발급 / `"400"` `message` 토스트 / 그 밖 오류 토스트 (body 안의 문자열 값으로 분기)                                                                                                               | 운영              |
| 2   | `message`        | —                                                                                             | —                                   | 400 시 토스트 문구                                                                                                                                                                                                             | 운영              |
| 3   | `PrePrice`       | `QuoteLineItem.Previous_Price__c`                                                             | Currency(18,0)                      | 공백·쉼표 제거 후 Decimal                                                                                                                                                                                                      | 운영              |
| 4   | `BaseCost`       | `QuoteLineItem.Base_Cost__c`                                                                  | Currency(18,0)                      | 동일                                                                                                                                                                                                                           | 운영              |
| 5   | `SalesPrice`     | `QuoteLineItem.Sales_Price__c`                                                                | Currency(18,0)                      | 동일                                                                                                                                                                                                                           | 운영              |
| 6   | `ListPrice`      | `QuoteLineItem.List_Price_API__c` (조회값) / 화면 `listPrice` → `QuoteLineItem.List_Price__c` | Currency(18,0) / Currency(18,0)     | `List_Price_API__c` 는 소수점 버림. `List_Price__c` 는 화면 자동 입력 후 사용자 수정 가능. 수량×ListPrice 로 합계·할인율 화면 계산                                                                                             | 운영              |
| 7   | `PriceKu`        | `QuoteLineItem.Price_Ku__c`                                                                   | Picklist (미등록/일반단가/계약단가) | 그대로. `미등록` 이면 "List Price 없음" 경고                                                                                                                                                                                   | 운영              |
| 8   | `BaseDate`       | `QuoteLineItem.Base_Date__c`                                                                  | Date                                | `Date.valueOf` (yyyy-MM-dd 가정, 확인 필요)                                                                                                                                                                                    | 운영              |
| 9   | `EXPDelivery`    | `QuoteLineItem.EXP_Delivery__c`                                                               | Date                                | 동일                                                                                                                                                                                                                           | 운영              |
| 10  | `LeadTime`       | `QuoteLineItem.Lead_Time__c`                                                                  | Text(255)                           | 그대로                                                                                                                                                                                                                         | 운영              |
| 11  | `RefLevel`       | `QuoteLineItem.Reference_Level__c`                                                            | Picklist (Level1~Level5)            | `"Level" + RefLevel`                                                                                                                                                                                                           | 운영              |
| 12  | `NoReplyReason`  | —                                                                                             | —                                   | 값이 있으면 경고 토스트만                                                                                                                                                                                                      | 운영              |
| 13  | `StdDirCost`     | `QuoteLineItem.Std_Dir_Cost__c` (표준직접비)                                                  | Currency(16,2)                      | 쉼표·공백 제거 후 숫자. 소수 3자리 이상은 저장 시 소수 2자리 반올림(`HALF_UP`). 숫자가 아니면 빈 값 + 경고. 키가 없으면 빈 값(경고 없음). ERP 가 준 값을 견적 통화와 관계없이 그대로 저장 (통화 변환 없음, PL 결정 2026-12-11) | 1차 (REQ-SAL-002) |
| 14  | `StdProductCost` | `QuoteLineItem.Std_Product_Cost__c` (표준제조원가)                                            | Currency(16,2)                      | #13 과 같음                                                                                                                                                                                                                    | 1차 (REQ-SAL-002) |
| 15  | `StdCostDate`    | `QuoteLineItem.Std_Cost_Date__c` (표준원가 기준일)                                            | Date                                | `YYYY-MM-DD` 를 `Date.valueOf`. 형식이 다르면 빈 값 + 경고 (저장 시 `Date.valueOf` 예외를 화면에서 미리 막음). 키가 없으면 빈 값                                                                                               | 1차 (REQ-SAL-002) |

- 응답 #13~#15 는 화면 '조회' 조건 변경·단가정보 초기화 때 다른 단가정보와 함께 비운다. 견적 복제(`Ctr_DuplicateRecord`) 때 함께 복제한다 (REQ-SAL-002 설계서 §3).

### 4.1 코드 매핑

| 상대 코드             | 의미             | Salesforce 값 (API)              | 비고                       |
| --------------------- | ---------------- | -------------------------------- | -------------------------- |
| `PriceType` = `R`     | Refurbish        | `Price_Type__c = Refurbish`      | `Ctr_GetListPrice` 81~86행 |
| `PriceType` = `N`     | New (그 밖 전부) | `Price_Type__c = New` 또는 빈 값 | 빈 값도 `N` 으로 전송      |
| `RefLevel` = `1`~`5`  | Refurbish Level  | `Ref_Level__c = Level1`~`Level5` | `Ctr_GetListPrice` 66~79행 |
| `RefLevel` = `""`     | 미지정           | (그 밖)                          |                            |
| 응답 `RefLevel` = `n` | 참조 Level       | `Reference_Level__c = Level<n>`  | LWC 에서 변환              |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
{
  "CoCd": "1000",
  "CustCd": "C900001",
  "ItemCd": "TEST-ITEM-0001",
  "DwgNo": "DWG-TEST-01",
  "PriceType": "N",
  "RefLevel": "",
  "Reference": "N",
  "SurchargeOring": "0",
  "SurchargeFace": "0",
  "SurchargeMatl": "0",
  "UseCustCd": "C900002"
}
```

응답 (키는 LWC 가 읽는 것 기준, 실제 전체 구조는 확인 필요. 표준원가 3개 키의 형식은 §10 #11 합의 전 `잠정`)

```json
{
  "status": "200",
  "message": "OK",
  "PrePrice": "1,000,000",
  "BaseCost": "600,000",
  "SalesPrice": "950,000",
  "ListPrice": "1,200,000",
  "PriceKu": "일반단가",
  "BaseDate": "2026-01-01",
  "EXPDelivery": "2026-03-01",
  "LeadTime": "8W",
  "RefLevel": "",
  "NoReplyReason": "",
  "StdDirCost": "450,000",
  "StdProductCost": "520,000",
  "StdCostDate": "2026-01-01"
}
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                 | 근거                 |
| -------------------------- | ------------------------------------------------------------------ | -------------------- |
| 1회 건수 / 1일 건수 / 피크 | 1회 1행(견적제품 1건). 1일 건수 확인 필요                          | 행별 버튼 호출       |
| 호출 수 (일)               | 확인 필요 (`Log__c` ClassName=`Ctr_GetListPrice` 건수로 산출 가능) |                      |
| 응답 시간 · 타임아웃       | 타임아웃 120초. 실제 응답 시간 확인 필요                           | `setTimeout(120000)` |
| 대량 처리                  | 없음 (동기 1건)                                                    |                      |

## 7. 오류 처리 · 재처리

| 상황                                 | 감지                                | 처리                                                            | 재시도                                | 기록                                          | 사용자·운영 알림                                            |
| ------------------------------------ | ----------------------------------- | --------------------------------------------------------------- | ------------------------------------- | --------------------------------------------- | ----------------------------------------------------------- |
| Endpoint 설정 없음                   | `FKSM_API_KEY__c` 0건               | `AuraHandledException`                                          | 없음                                  | `Log__c` Error "Endpoint를 찾을 수 없습니다." | 오류 토스트                                                 |
| 토큰 없음                            | `FKSM_ACCESS_TOKEN__c` 없음/값 null | `AuraHandledException`                                          | 없음                                  | `Log__c` Error                                | 오류 토스트                                                 |
| 200                                  | HTTP 상태                           | 응답 Map 반환 → 화면 반영                                       | —                                     | `Log__c` Success (요청·응답 body 전체)        | 성공/경고 토스트                                            |
| 401                                  | HTTP 상태                           | 응답 Map 반환, LWC 가 `refreshAccessTokenViaLwc` 로 토큰 재발급 | 자동 재시도 없음 — 사용자가 다시 누름 | `Log__c` Error                                | "인증오류입니다. 다시 한번 시도해주세요."                   |
| 4xx / 5xx                            | HTTP 상태                           | 응답 body 를 JSON 으로 파싱해 반환                              | 없음                                  | `Log__c` Error                                | 400 은 `message`, 그 밖은 응답 JSON 을 토스트에 그대로 표시 |
| 응답 body 가 JSON 아님 / 타임아웃    | `Exception`                         | `AuraHandledException("가격 조회 중 오류...")`                  | 없음                                  | `Log__c` Error (예외 메시지)                  | 오류 토스트                                                 |
| 그 밖 상태(1xx·3xx)                  | HTTP 상태                           | `null` 반환                                                     | 없음                                  | `Log__c` Error                                | 오류 토스트                                                 |
| 200 인데 표준원가 키 없음 (1차)      | LWC 응답 매핑                       | 3개 항목 빈 값, 나머지 단가정보 정상 반영                       | —                                     | `Log__c` Success                              | 없음                                                        |
| 200 인데 표준원가 값 형식 오류 (1차) | LWC 응답 매핑                       | 형식이 맞지 않는 항목만 빈 값, 나머지 정상 반영                 | —                                     | `Log__c` Success (응답 body 그대로)           | 경고 토스트 `QuoteLineItem_StdCostInvalid`                  |

- 멱등성 키: 해당 없음 (조회).
- 재처리 방법: 사용자가 단가조회를 다시 누른다.
- 관찰 사항: `Log__c` 에 요청·응답 body 전체가 남는다 (거래처코드·단가·원가 포함). `Log.createLog` 는 insert 실패를 삼킨다(`System.debug` 만).

## 8. 테스트

| 구분             | 내용                                                                                                                                            | 위치                    |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| 단위             | 내부 `ListPriceHttpCalloutMock` — API KEY 없음, 토큰 없음, 200, 401, 400, 404, 500, 502, 503 (9개 메서드). **Assert 0건** (실행 커버리지만)     | `Ctr_GetListPrice_Test` |
| 단위 (공통 Mock) | `TestAPIMockFactory` 는 이 인터페이스에서 쓰지 않음                                                                                             | —                       |
| 단위 (1차)       | REQ-INT-001: Mock 이 받은 요청 본문을 보관해 `UseCustCd` 값(값 있음·null·`""`)을 Assert. 기존 9개 메서드 호출에 11번째 인자 추가                | `Ctr_GetListPrice_Test` |
| 단위 (1차)       | REQ-SAL-002: 표준원가 3개 값의 저장·복제 (`Ctr_CreateQuote`·`Ctr_DuplicateRecord` 테스트), 응답 매핑·형식 오류는 LWC Jest                       | REQ-SAL-002 설계서 §8   |
| SIT 연동         | 1차: 사용처가 있는 견적·없는 견적에서 조회 → `Log__c` RequestBody 의 `UseCustCd` 확인, 표준원가 3개 값 표시·저장 확인 (ERP 테스트 환경 반영 후) | `docs/test/`            |
| 상대 테스트 환경 | 확인 필요                                                                                                                                       |                         |

## 9. 전환 (오픈)

AS-IS 운영 중이므로 현행 운영 설정을 적는다.

| 순서 | 작업                                                                                                                             | 담당      | 시점      |
| ---- | -------------------------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                                              | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): `FKSM_API_KEY__c` 레코드 (endpoint__c·client_id__c·client_secret__c)                                           | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `FKSM_ACCESS_TOKEN__c` 레코드 1건 존재 (`Ctr_GetAccessToken` 은 update 만 하므로 최초 레코드는 수동 생성 필요) | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): `Scheduler_AccessToken` 스케줄 등록 (주기 확인 필요)                                                           | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                                                                                                      | 상대 | 담당      | 기한   |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---- | --------- | ------ |
| 1   | ERP 쪽 요청·응답 필드 유형·길이·필수 여부, 응답 전체 구조                                                                                                                                                                 | ERP  | 확인 필요 |        |
| 2   | `FKSM_API_KEY__c.endpoint__c` 운영·Sandbox 값 (Sandbox 가 운영 ERP 를 부르는지)                                                                                                                                           | PL   | 확인 필요 |        |
| 3   | 1일 호출 건수·응답 시간 (`Log__c` 집계)                                                                                                                                                                                   | PL   | 확인 필요 |        |
| 4   | `http://` 평문 전송 (토큰·단가·원가) — TLS 전환 여부                                                                                                                                                                      | ERP  | 확인 필요 |        |
| 5   | 토큰 발급(`Ctr_GetAccessToken`)이 요청 body(client_secret 포함)와 응답(토큰)을 `Log__c.RequestBody__c`/`ResponseBody__c` 에 그대로 기록함 — 로그 열람 권한·보관 기간 점검 필요                                            | PL   | 확인 필요 |        |
| 6   | LWC `Reference_Level__c` 계산식 (`response.RefLevel !== "" \|\| response.RefLevel === undefined ? "Level"+...`) — `RefLevel` 이 없으면 `"Levelundefined"` 가 들어갈 수 있음 (`createQuoteLineItemV2.js` priceInfo 생성부) | 개발 | 확인 필요 |        |
| 7   | `BaseDate`·`EXPDelivery` 형식이 `yyyy-MM-dd` 가 아니면 저장 시 `Date.valueOf` 예외                                                                                                                                        | ERP  | 확인 필요 |        |
| 8   | Custom Setting 을 `LIMIT 1` 로 읽음 — Hierarchy 에 사용자·프로필 레벨 레코드가 생기면 어느 값을 쓸지 불확정                                                                                                               | 개발 | 확인 필요 |        |
| 9   | 테스트에 Assert 가 없음                                                                                                                                                                                                   | 개발 | 확인 필요 |        |
| 10  | (1차) `UseCustCd` 수신 길이·형식 (Salesforce `Cust_Cd__c` 는 Text(255)), ERP 테스트 환경 수신 확인 일정                                                                                                                   | ERP  | PL        | SIT 전 |
| 11  | (1차) 표준원가 응답 형식 — 금액의 쉼표 포함 여부·소수 자리(필드는 소수 2자리), `StdCostDate` 형식(`YYYY-MM-DD`), 값이 없을 때 키 생략인지 `""` 인지. ERP 테스트 환경 반영 일정                                            | ERP  | PL        | SIT 전 |

## 11. 변경 이력

| 버전 | 일자       | 내용                                                                                                                                                                                                         | 작성   |
| ---- | ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성                                                                                                                                                                              | Claude |
| v0.2 | 2026-12-11 | 1차 변경 반영 — 요청 `UseCustCd`(REQ-INT-001), 응답 `StdDirCost`·`StdProductCost`·`StdCostDate`(REQ-SAL-002), 오류 처리·테스트·확인 필요 #10·#11 추가. 표준원가는 통화 변환 없이 ERP 값 그대로 저장(PL 결정) | Claude |
