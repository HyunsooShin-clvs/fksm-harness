# REQ-INT-001 List Price 조회 시 사용처(UseCustCd) 전송 설계서

| 항목        | 내용                                                                                 |
| ----------- | ------------------------------------------------------------------------------------ |
| 요구사항    | REQ-INT-001 (구 #12, 1차)                                                            |
| 작성 / 검토 | Claude / HS (PL)                                                                     |
| 버전        | v0.1 (2026-12-09)                                                                    |
| 상태        | 작성중                                                                               |
| 기준 설계   | v1.0 (docs/design/baseline/) · 기준 미확정 구성요소 0건(요청 대기 포함)              |
| 분석        | [2026-12-08_개선요청_작업계획](../requirements/2026-12-08_개선요청_작업계획.md) §2 REQ-INT-001 |

## 1. 개요

견적제품관리 화면(`createQuoteLineItemV2`)에서 행별 단가 '조회'를 누르면 ERP List Price API(IF-ERP-001, `/api/listprice`)를 호출한다. 이 요청 본문에 견적 사용처의 ERP 거래처코드 `UseCustCd` 를 추가한다.

- 값: `Quote.Use_Cust__r.Cust_Cd__c` (견적 사용처 거래처의 ERP 거래처코드). 대표거래처코드(`Rep_Cust_Cd__c`)를 우선하는 로직은 없다.
- 거래처 사용여부(`Account.Assign_Yn__c`)와 무관하게 항상 전송한다. 기존 `CustCd` 의 사용여부 조건은 그대로 둔다.
- 사용처가 없거나 사용처의 거래처코드가 비어 있으면 `""` 를 보낸다 (키 생략·null 아님).
- ERP 는 이 값을 받을 수 있다 (원문 2026-11-18 확인). 응답 처리와 화면 표시는 바뀌지 않는다.

사용자 시나리오: 영업 담당자가 사용처가 지정된 견적에서 견적제품관리를 열고 행의 '조회'를 누른다 → Salesforce 가 기존 요청 값과 함께 사용처 코드를 ERP 에 보낸다 → 응답 단가가 지금과 같이 행에 채워진다.

## 2. 데이터 모델

이 기능은 필드를 새로 만들지 않는다. 읽기만 하는 기존 필드다.

| 객체      | 필드 Label     | API Name      | 유형                             | 필수 | 설명 / 규칙                                                                                                   | 기준 |
| --------- | -------------- | ------------- | -------------------------------- | ---- | ------------------------------------------------------------------------------------------------------------- | ---- |
| `Quote`   | 사용처         | `Use_Cust__c` | Lookup(Account)                  |      | List Price 조회 요청 `UseCustCd` = `Use_Cust__r.Cust_Cd__c`. assignYn 과 무관하게 항상 전송, 값이 없으면 `""` | 확정 |
| `Account` | ERP 거래처코드 | `Cust_Cd__c`  | Text                             |      | 견적 사용처의 코드로 List Price 조회 `UseCustCd` 에 전송                                                      | 확정 |

## 3. 자동화

레코드 저장 자동화(Trigger·Flow)는 바뀌지 않는다. 화면에서 부르는 Apex Controller 만 바뀐다 (기준 설계 `automation.md` §2 "화면·서비스 처리" #8).

| 구분                     | 이름(API)                                                   | 실행 조건                      | 처리 내용                                                                      | 기준 |
| ------------------------ | ----------------------------------------------------------- | ------------------------------ | ------------------------------------------------------------------------------ | ---- |
| Apex Controller (동기)   | `Ctr_GetListPrice.getListPrice`                             | 화면 '조회' 버튼 (행 1건)      | 파라미터 `useCustCd` 추가, 요청 본문에 `UseCustCd` 추가                        | 확정 |
| Apex Controller (변경 없음) | `Ctr_CreateQuote.getQuoteAccountOpportunityInfo`          | 화면 로드 시 1회               | 이미 `useCustCustCd`(= `Use_Cust__r.Cust_Cd__c`)를 내려준다. 수정하지 않는다    | 확정 |
| LWC                      | `createQuoteLineItemV2.searchPrice`                         | '조회' 클릭                    | `apiParams` 에 `useCustCd` 추가                                                | 확정 |

### 3.1 `Ctr_GetListPrice.getListPrice` 변경

1. 메서드 시그니처 맨 뒤에 `String useCustCd` 를 추가한다 (11번째 파라미터). 기존 10개 파라미터의 이름·순서는 바꾸지 않는다. `@AuraEnabled` 메서드는 LWC 가 파라미터 이름으로 호출하므로 이름은 `useCustCd` 로 고정한다.
2. `requestData` Map 에 `'UseCustCd' => (useCustCd == null ? '' : useCustCd)` 를 추가한다. 화면이 `""` 를 보내더라도 서버에서 한 번 더 null 을 `""` 로 바꿔 키가 항상 문자열로 실리게 한다.
3. 그 밖의 처리(엔드포인트·토큰 조회, Price Type·Refurbish Level 코드 변환, 상태 코드별 분기, `Log__c` 기록)는 바꾸지 않는다. `Log__c.RequestBody__c` 에는 `UseCustCd` 가 포함된 요청 본문이 그대로 남는다.
4. 실행 모드: 기존 클래스(API 64.0, `with sharing`)를 그대로 쓴다. apiVersion 은 올리지 않는다 (기준 설계 `security.md` §7).

### 3.2 `createQuoteLineItemV2.searchPrice` 변경

`searchPrice(event)` 의 `apiParams` 객체(현재 소스 기준 약 1941행)에 한 줄을 추가한다.

```js
useCustCd: this.accountOpportunityInfo.useCustCustCd || "", // 사용처 거래처코드, assignYn 과 무관
```

- 값은 화면 로드 때 `loadAccountOpportunityInfo()` 가 받아 둔 `accountOpportunityInfo.useCustCustCd` 를 쓴다. 추가 Apex 호출은 없다.
- `getQuoteAccountOpportunityInfo` 는 견적을 찾지 못하면 `useCustCustCd` 에 null 을 넣으므로 `|| ""` 로 빈 문자열을 보장한다.
- 기존 `custCd`(assignYn = 'Y' 일 때만 거래처코드) 계산은 그대로 둔다.
- `searchPrice` 의 응답 처리부(`priceInfo` 매핑, 약 1961행 이후)는 이 REQ 에서 바꾸지 않는다. 같은 메서드의 응답 매핑에는 REQ-SAL-002 가 표준원가 3개 키를 더한다 (§9 비고).

## 4. 화면 · 보고서 · 알림

### 4.1 화면 (Lightning Page / LWC)

| 화면                                        | 구현 방식              | 구성                                                       | 컴포넌트                | 시안                       |
| ------------------------------------------- | ---------------------- | ---------------------------------------------------------- | ----------------------- | -------------------------- |
| 견적제품관리 (탭 `Create_QuoteLineItemV2`)  | 커스텀 (LWC, 기존 수정) | 화면 모양·문구 변경 없음. '조회' 요청 파라미터만 추가      | `createQuoteLineItemV2` | 해당 없음(기존 화면 수정) |

- 새 화면 문구가 없어 Custom Label 을 추가하지 않는다.

### 4.2 보고서 · 대시보드

해당 없음.

### 4.3 알림

해당 없음.

## 5. 권한 · 공유

새 필드·클래스가 없어 Profile 작업이 없다 (기준 설계 `security.md` §5.1 에 이 REQ 행 없음).

| 대상(Profile / Permission Set)         | 객체·필드 권한                                                                                                                                              | 레코드 접근                                         | 비고                                                                          | 기준 |
| -------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- | ----------------------------------------------------------------------------- | ---- |
| 영업 Profile 4종, 시스템 관리자        | 변경 없음. `Use_Cust__c`·`Cust_Cd__c` 는 `getQuoteAccountOpportunityInfo`(API 64.0, SOQL 에 `WITH USER_MODE` 없음)가 읽어 사용자 FLS 와 무관하게 값이 내려온다 | `Quote` OWD Public Read/Write (`with sharing` 유지) | Apex 클래스 접근(`Ctr_GetListPrice`·`Ctr_CreateQuote`)은 기존 Profile 권한 사용 | 확정 |

## 6. 연동

| 인터페이스 ID | 방향     | 시스템   | 방식(REST/SOAP/Platform Event)          | 인증(Named Credential)                              | 주기             | 정의서                                                          |
| ------------- | -------- | -------- | --------------------------------------- | --------------------------------------------------- | ---------------- | --------------------------------------------------------------- |
| IF-ERP-001    | Outbound | FKSM ERP | REST `/api/listprice` (동기, `Ctr_GetListPrice`) | 없음 — 기존 방식 유지 (ADR 0004, 기준 설계 README §3 #3) | 화면 단가 조회 시 | [IF-ERP-001](interfaces/IF-ERP-001.md) (AS-IS v0.1, 검토중) |

- 정의서 반영 사항 (이 REQ): 요청 필드 `UseCustCd` 추가 — Salesforce `Quote.Use_Cust__r.Cust_Cd__c`, Text(255), 항상 전송, 값이 없으면 `""`, assignYn 조건 없음.

## 7. 예외 처리

| 상황                                                | 처리                                                                                                                     | 사용자 메시지(Custom Label) |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | --------------------------- |
| 견적에 사용처가 없음 / 사용처의 거래처코드가 비어 있음 | `UseCustCd` = `""` 로 전송하고 조회를 계속한다                                                                           | 없음 (정상 처리)            |
| 화면이 `useCustCd` 를 null 로 넘김                  | Apex 가 `""` 로 바꿔 전송                                                                                               | 없음                        |
| 화면을 연 뒤 다른 화면에서 견적 사용처를 바꿈       | 화면 로드 때 읽은 값으로 전송한다 (기존 `CustCd`·`CoCd` 와 같은 동작). 화면을 다시 열면 바뀐 값이 실린다                 | 없음                        |
| ERP 오류(401·4xx·5xx), 토큰·엔드포인트 없음, 타임아웃 | 기존 처리 그대로 (정의서 IF-ERP-001 §7)                                                                                 | 기존 문구 (변경 없음)       |

## 8. 테스트 시나리오

Apex 단위 테스트는 `Ctr_GetListPrice_Test` 에서 `HttpCalloutMock`(기존 내부 클래스 `ListPriceHttpCalloutMock`)으로 한다. Mock 이 받은 요청 본문을 테스트에서 읽을 수 있게 저장하도록 고치고(예: static 변수에 마지막 `req.getBody()` 보관), 본문의 `UseCustCd` 값을 Assert 한다. 기존 9개 테스트 메서드의 `getListPrice(...)` 호출 9곳에는 11번째 인자를 추가한다.

| #   | 구분        | 사전 조건                                                                                    | 수행                                                                                         | 기대 결과                                                                                                                           |
| --- | ----------- | -------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| 1   | 정상        | `FKSM_API_KEY__c`·`FKSM_ACCESS_TOKEN__c` 테스트 레코드, Mock 200 응답                        | `getListPrice(..., useCustCd = 'TEST_USECUST_01')`                                           | 요청 본문 `UseCustCd` = `TEST_USECUST_01`, 기존 10개 키 유지. 반환 Map `status` = 200. `Log__c` 1건(Success)                        |
| 2   | 정상 (화면) | 사용처 거래처코드가 있고 견적 거래처 `Assign_Yn__c` ≠ `Y` 인 견적                            | 견적제품관리에서 행 '조회'                                                                   | `CustCd` = `""`, `UseCustCd` = 사용처 코드 (Log__c RequestBody 로 확인)                                                             |
| 3   | 예외        | 테스트 #1 과 같음                                                                            | `getListPrice(..., useCustCd = null)` / `''`                                                 | 두 경우 모두 요청 본문에 `"UseCustCd":""` 가 있다 (키 생략·null 아님)                                                               |
| 4   | 예외        | Mock 400 / 500 응답                                                                          | `getListPrice(..., 'TEST_USECUST_01')`                                                       | 기존과 같이 응답 Map 반환, `Log__c` Error. 요청 본문에 `UseCustCd` 포함                                                            |
| 5   | 예외 (화면) | 사용처가 없는 견적                                                                           | 행 '조회'                                                                                    | 조회가 정상 진행되고 `UseCustCd` = `""`                                                                                            |
| 6   | 권한        | 영업 Profile(`FKSM 사용자`) 테스트 사용자 (`TestDataFactory` 로 생성)                        | `System.runAs` 로 테스트 #1 수행                                                             | 결과 동일 (요청 본문 `UseCustCd` 값, 반환 Map). Profile 의 Apex 클래스 접근은 SIT 에서 영업 사용자로 확인                          |
| 7   | 대량(200건) | 견적제품 200행인 견적 (가상 데이터)                                                          | 견적제품관리 로드 후 여러 행에서 '조회'                                                      | `getQuoteAccountOpportunityInfo` 는 로드 때 1회만 호출되고(행 수와 무관), 모든 조회 요청에 같은 `UseCustCd` 가 실린다. 조회는 행 단위 동기 1건이라 콜아웃 한도 영향 없음 |

- 커버리지: `Ctr_GetListPrice` 85% 이상, 테스트마다 의미 있는 Assert (`clvs-apex-standards`).
- SIT: ERP 테스트 환경에서 사용처 있음·없음 견적 각 1건으로 ERP 수신 값 확인 (`/clvs-salesforce:test-scenario`).

## 9. 배포 대상 메타데이터

| 유형                    | API Name                  | 신규/수정/삭제 |
| ----------------------- | ------------------------- | -------------- |
| ApexClass               | `Ctr_GetListPrice`        | 수정           |
| ApexClass               | `Ctr_GetListPrice_Test`   | 수정           |
| LightningComponentBundle | `createQuoteLineItemV2`  | 수정           |

비고

- `Ctr_GetListPrice` 시그니처가 바뀌므로 `Ctr_GetListPrice`·`Ctr_GetListPrice_Test`·`createQuoteLineItemV2` 를 한 배포 단위로 함께 배포한다.
- `createQuoteLineItemV2` 는 REQ-INT-001, REQ-SAL-002, REQ-SAL-003, REQ-SAL-004 가 모두 수정한다. 이 REQ 는 `searchPrice` 의 `apiParams`(요청 파라미터) 한 줄만 바꾼다. 같은 `searchPrice` 의 응답 매핑(`priceInfo`)과 단가정보 표시 영역은 REQ-SAL-002 가 바꾼다.
- `Ctr_GetListPrice`·`Ctr_GetListPrice_Test` 는 이 REQ 만 수정한다. REQ-SAL-002 는 응답 키를 쓰지만 `Ctr_GetListPrice` 가 응답 Map 을 그대로 반환하므로 이 클래스를 고치지 않는다.
- `Ctr_CreateQuote` 는 수정하지 않는다 (REQ-SAL-002·003 이 수정).

## 10. 확인 필요

| #   | 내용                                                                                                                                                                                                                         | 담당       | 기한               |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------- | ------------------ |
| 1   | IF-ERP-001 정의서 갱신 — 요청 필드 `UseCustCd` 추가 (`/clvs-salesforce:design-doc 인터페이스 IF-ERP-001`). REQ-SAL-002 의 응답 키 3개와 함께 반영                                                                           | PL         | 개발 착수 전       |
| 2   | ERP 쪽 `UseCustCd` 수신 길이·형식 (Salesforce `Cust_Cd__c` 는 Text(255)), ERP 테스트 환경에서 수신 확인 일정                                                                                                                 | PL · ERP   | SIT 전             |
| 3   | 영업 Profile 4종의 `Ctr_GetListPrice`·`Ctr_CreateQuote` Apex 클래스 접근 여부 (기준 설계 `security.md` §5.2 — 로컬 소스로 확인 불가, Org 확인)                                                                                | PL         | 개발 착수 전       |
| 4   | 같은 파일 동시 수정 — `createQuoteLineItemV2` 를 REQ-INT-001·SAL-002·SAL-003·SAL-004 가 함께 고친다. 특히 `searchPrice` 는 이 REQ(요청 파라미터)와 REQ-SAL-002(응답 매핑)가 같은 메서드의 다른 블록을 바꾼다. 머지 순서와 충돌 해결 담당을 정한다 | PL         | 첫 PR 전           |
