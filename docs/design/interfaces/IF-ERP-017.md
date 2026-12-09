# IF-ERP-017 수리 이력 조회 정의서

| 항목          | 내용                                                                                      |
| ------------- | ----------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-017                                                                                |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                               |
| 방향          | Outbound (Salesforce → ERP, 조회)                                                         |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)                                      |
| 방식          | REST (JSON, `HttpRequest`, 동기)                                                          |
| 실행          | 화면 호출 — LWC `createQuoteLineItemV2` → `@AuraEnabled Ctr_RepairSearch.getRepairSearch` |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                             |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                 |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                |

## 1. 개요

견적 품목 편집 화면에서 REPAIR NO(수리 요청서 번호)를 입력하면 ERP 에서 그 수리 건의 부품 목록(품목·수량·단위)을 조회한다. 사용자가 고른 부품은 견적 품목의 견적상세(`QuoteLineDetail__c`) 행으로 추가되고, 입력한 REPAIR NO 가 견적 품목 행에 남는다. 같은 화면이 Salesforce 내부 조회 `Ctr_RepairSearch.searchCaseByRepairReqNo`(Case `Repair_Req_No__c` 일치 건)를 동시에 실행하지만 그것은 연동이 아니다.

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자 (createQuoteLineItemV2)
  participant SF as Ctr_RepairSearch
  participant ERP as FKSM ERP
  par 병렬 (Promise.allSettled)
    U->>SF: searchCaseByRepairReqNo(repairReqNo) — SF 내부 Case 조회
  and
    U->>SF: getRepairSearch("1000", repairReqNo)
    SF->>ERP: GET {endpoint}/api/repairsearch (JSON body, Bearer)
    ERP-->>SF: { status, success, message, data[] }
    SF->>SF: Log__c (Outbound API)
    SF-->>U: 응답 Map 그대로
  end
  U->>U: 부품 선택 → 견적상세 행 추가 (저장은 화면 저장 시)
```

| 단계 | 처리                                                                                                                                                                                    | 구현 위치 (Salesforce)                       |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------- |
| 1    | REPAIR NO 입력 후 조회 (`coCd` 화면 상수 `'1000'`)                                                                                                                                      | LWC `createQuoteLineItemV2.searchRepairNo()` |
| 2    | `FKSM_API_KEY__c.endpoint__c` + `/api/repairsearch`, 토큰 조회 (없으면 `AuraHandledException`)                                                                                          | `Ctr_RepairSearch.getRepairSearch()`         |
| 3    | GET 에 JSON 본문 `{CoCd, RepairReqNo}` 를 실어 호출                                                                                                                                     | 〃                                           |
| 4    | 200·4xx·5xx 응답 본문 `Map` 반환, 그 밖은 `null`                                                                                                                                        | 〃                                           |
| 5    | `status === '401'` 이면 `refreshAccessTokenViaLwc`(IF-ERP-018) 후 재시도 안내, `success === true` 이면 `data` 를 부품 표로 표시, 그 밖은 `message` 또는 "유효하지 않은 REPAIR NO입니다" | LWC                                          |
| 6    | 선택한 부품마다 견적상세 행 생성, 견적 품목 행에 `repairNo` 반영 (`applyRepairNo()`) → 화면 저장 시 저장                                                                                | LWC `applyRepairNo()`                        |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                 |
| ------------------ | -------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/repairsearch` (Named Credential 없음)                        |
| HTTP 메서드        | GET — 요청 본문(JSON) 포함                                                                         |
| Content-Type       | `application/json`                                                                                 |
| 인증               | `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (IF-ERP-018, 값은 문서에 적지 않음) |
| 타임아웃           | 120,000 ms                                                                                         |
| 연동 사용자 · 권한 | 없음 — 화면 사용자 권한 (`with sharing`)                                                           |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`, **TLS 없음**)                         |

## 4. 필드 매핑

요청

| #   | 상대 필드     | 유형·길이 | 필수      | Salesforce 필드 (API Name) | 유형·길이 | 변환 규칙                                      | 기준 |
| --- | ------------- | --------- | --------- | -------------------------- | --------- | ---------------------------------------------- | ---- |
| 1   | `CoCd`        | 확인 필요 | 확인 필요 | (화면 상수)                | Text      | `'1000'` 고정                                  | 운영 |
| 2   | `RepairReqNo` | 확인 필요 | 확인 필요 | (사용자 입력 REPAIR NO)    | Text      | 앞뒤 공백 제거. 빈 값이면 화면이 호출하지 않음 | 운영 |

응답 (`data[]` 항목 → 견적상세 행)

| #   | 응답 키                          | 유형                      | 필수      | Salesforce 필드 (API Name)                                     | 유형·길이             | 변환 규칙                                                                 | 기준 |
| --- | -------------------------------- | ------------------------- | --------- | -------------------------------------------------------------- | --------------------- | ------------------------------------------------------------------------- | ---- |
| 1   | `ItemCd`                         | 확인 필요                 | 확인 필요 | `QuoteLineDetail__c.Detail_Product_Code__c`                    | Text(255)             | 그대로                                                                    | 운영 |
| 2   | `ItemNm`                         | 확인 필요                 | 확인 필요 | `QuoteLineDetail__c.Detail_Name__c`                            | Long Text(500)        | 그대로                                                                    | 운영 |
| 3   | `Qty`                            | 확인 필요 (문자열로 보임) | 확인 필요 | `QuoteLineDetail__c.Quantity__c`                               | Number(18,0)          | `parseFloat` 후 소수점 버림, 숫자가 아니면 빈 값                          | 운영 |
| 4   | `ItemUnit`                       | 확인 필요                 | 확인 필요 | `QuoteLineDetail__c.Unit__c`                                   | Picklist (GVS `Unit`) | 그대로 — GVS 에 없는 단위면 저장 오류 가능                                | 운영 |
| 5   | (요청값 REPAIR NO)               | —                         | —         | 견적 품목 행 `repairNo` (`QuoteLineItem.Repair_No__c` 로 보임) | 확인 필요             | 입력값 그대로                                                             | 운영 |
| 6   | `status` / `success` / `message` | 문자열 / Boolean / 문자열 | —         | —                                                              | —                     | `"401"` 이면 토큰 재발급, `success` 일 때만 `data` 사용, 실패 메시지 표시 | 운영 |

견적상세 행 저장 시 위 필드 매핑은 화면 상태값(`productCode`·`productName`·`quantity`·`unit`) 주석과 객체 필드 이름으로 대응시킨 것이다 — 저장 로직의 정확한 매핑은 확인 필요.

### 4.1 코드 매핑

| 상대 코드     | 의미     | Salesforce 값 (API) | 비고                                       |
| ------------- | -------- | ------------------- | ------------------------------------------ |
| `CoCd = 1000` | 법인코드 | GVS `Co_Cd` `1000`  | 화면 상수                                  |
| `ItemUnit`    | 단위     | GVS `Unit` 값       | ERP 단위 코드와 GVS 값 일치 여부 확인 필요 |

## 5. 페이로드 예시 (가상 데이터)

요청 (GET 본문)

```json
{ "CoCd": "1000", "RepairReqNo": "RR-2026-0001" }
```

응답

```json
{
  "status": "200",
  "success": true,
  "message": "",
  "data": [
    {
      "ItemCd": "TEST-PART-001",
      "ItemNm": "테스트 O-Ring",
      "Qty": "2.0",
      "ItemUnit": "EA"
    },
    {
      "ItemCd": "TEST-PART-002",
      "ItemNm": "테스트 Face",
      "Qty": "1.0",
      "ItemUnit": "EA"
    }
  ]
}
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                     | 근거                 |
| -------------------------- | -------------------------------------- | -------------------- |
| 1회 건수 / 1일 건수 / 피크 | 조회 1회 = 호출 1회. 일 건수 확인 필요 | 코드                 |
| 응답 시간 · 타임아웃       | 120초                                  | `setTimeout(120000)` |
| 대량 처리                  | 해당 없음 (단건 조회)                  |                      |

## 7. 오류 처리 · 재처리

| 상황                       | 감지      | 처리                                                               | 재시도           | 기록                                         | 사용자·운영 알림                                    |
| -------------------------- | --------- | ------------------------------------------------------------------ | ---------------- | -------------------------------------------- | --------------------------------------------------- |
| API 키 행 없음 / 토큰 없음 | 조회 결과 | `AuraHandledException`                                             | 없음             | `Log__c` 생성 후 예외 (롤백으로 미보존 추정) | 화면 오류 메시지                                    |
| 200                        | 상태코드  | 응답 반환                                                          | —                | `Log__c` Success (요청·응답 본문 전체)       | 부품 표                                             |
| 401                        | 상태코드  | 응답 반환 → 화면이 토큰 재발급                                     | 자동 재조회 없음 | `Log__c` Error                               | 토스트 "인증오류입니다. 다시 한번 시도해주세요."    |
| 4xx / 5xx                  | 상태코드  | 응답 본문 반환                                                     | 없음             | `Log__c` Error                               | 응답 `message` 또는 "유효하지 않은 REPAIR NO입니다" |
| 그 밖 상태코드             | 상태코드  | `null`                                                             | 없음             | `Log__c` Error                               | "유효하지 않은 REPAIR NO입니다"                     |
| 비 JSON 응답 / 타임아웃    | 예외      | `AuraHandledException('Repair No 조회 중 오류가 발생했습니다: …')` | 없음             | 롤백으로 미보존 추정                         | 화면 오류 메시지                                    |

- 조회 전용이라 멱등성 문제 없음.
- `Log__c.RelatedObject__c` = `QuoteLineItem` 고정.

## 8. 테스트

| 구분             | 내용                                                                 | 위치                                             |
| ---------------- | -------------------------------------------------------------------- | ------------------------------------------------ |
| 단위             | API 키 없음, 토큰 없음, 200, 401, 400/404/500/502/503, Case 조회 3건 | `Ctr_RepairSearch_Test` (자체 `HttpCalloutMock`) |
| LWC Jest         | 확인 필요                                                            |                                                  |
| SIT 연동         | 확인 필요                                                            | `docs/test/`                                     |
| 상대 테스트 환경 | 확인 필요                                                            |                                                  |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                          | 담당      | 시점      |
| ---- | ----------------------------------------------------------------------------- | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` 활성                                             | 확인 필요 | 확인 필요 |
| 2    | `FKSM_API_KEY__c.endpoint__c`, `FKSM_ACCESS_TOKEN__c` 행 (IF-ERP-018)         | 확인 필요 | 확인 필요 |
| 3    | 사용자 Profile/PS 에 `Ctr_RepairSearch`·`Ctr_GetAccessToken` Apex 클래스 접근 | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                          | 상대 | 담당      | 기한      |
| --- | --------------------------------------------------------------------------------------------- | ---- | --------- | --------- |
| 1   | 응답 `data[]` 전체 키·유형 (`Qty` 문자열/숫자) — 화면 코드에서 역추정                         | ERP  | 확인 필요 | 확인 필요 |
| 2   | `ItemUnit` 값과 GVS `Unit` 일치                                                               | ERP  | 확인 필요 | 확인 필요 |
| 3   | 견적 품목 `repairNo` 의 저장 필드 (`Repair_No__c` / `Repair_Req_No__c`) 와 견적상세 저장 매핑 | PL   | 확인 필요 | 확인 필요 |
| 4   | 위험: `http://` 평문, GET 본문 사용, 오류 경로 로그 롤백                                      | PL   | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
