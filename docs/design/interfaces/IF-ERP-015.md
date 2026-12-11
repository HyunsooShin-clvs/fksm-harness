# IF-ERP-015 품목 검색 정의서

| 항목          | 내용                                                          |
| ------------- | ------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-015                                                    |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                   |
| 방향          | Outbound (Salesforce → ERP, 조회)                             |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)          |
| 방식          | REST (JSON, `HttpRequest`, 동기)                              |
| 실행          | 화면 호출 — LWC → `@AuraEnabled Ctr_ItemVerify.getItemSearch` |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                     |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                    |

## 1. 개요

사용자가 화면에서 품목코드 또는 도면번호를 입력하면 ERP 품목 마스터를 조회해 목록(배열)으로 보여 주고, 사용자가 고른 행의 값을 Case(Repair/AS)·Asset(Seal List)·견적 품목 입력란에 채운다. Apex 는 ERP 응답을 가공하지 않고 `Map` 그대로 화면에 돌려준다. Salesforce 레코드 저장은 화면의 별도 저장 동작에서 일어난다.

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자 (LWC)
  participant SF as Ctr_ItemVerify.getItemSearch
  participant ERP as FKSM ERP
  U->>SF: getItemSearch(coCd, searchType, itemCd)
  SF->>ERP: GET {endpoint}/api/itemsearch (JSON body, Bearer)
  ERP-->>SF: { status, success, message, data[] }
  SF->>SF: Log__c (Outbound API)
  SF-->>U: 응답 Map 그대로
  alt 응답 status = "401"
    U->>SF: Ctr_GetAccessToken.refreshAccessTokenViaLwc (IF-ERP-018)
    U->>U: "인증오류입니다. 다시 한번 시도해주세요." (사용자가 재조회)
  end
```

| 단계 | 처리                                                                                                                                   | 구현 위치 (Salesforce)                                                                                                                                                                                                   |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1    | 사용자가 품목코드/도면번호 입력 후 조회. `coCd` 는 화면 상수 `'1000'`                                                                  | LWC `quickActionItemSearch`(Case 품목 변경, `lightning__RecordAction`), `createCase`(Repair/AS 등록), `sealNewRecord`(Seal List 신규, `lightning__RecordAction`), `createQuoteLineItemV2`(견적 품목 편집 `searchItem()`) |
| 2    | `FKSM_API_KEY__c.endpoint__c` + `/api/itemsearch`, 토큰 조회 (없으면 `AuraHandledException`)                                           | `Ctr_ItemVerify.getItemSearch()`                                                                                                                                                                                         |
| 3    | GET 요청에 JSON 본문을 실어 호출                                                                                                       | 〃                                                                                                                                                                                                                       |
| 4    | 200·4xx·5xx 모두 응답 본문을 `Map` 으로 반환, 그 밖은 `null`                                                                           | 〃                                                                                                                                                                                                                       |
| 5    | 화면이 `result.status === '401'` 이면 토큰 재발급 후 사용자에게 재시도 안내, `result.success === true` 이면 `result.data` 를 표로 표시 | 각 LWC                                                                                                                                                                                                                   |
| 6    | 사용자가 행 선택 → 화면 입력값에 반영 → 저장                                                                                           | `Lwc_Case.updateCaseItemFields()`(quickActionItemSearch), 각 화면 저장 로직                                                                                                                                              |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                 |
| ------------------ | -------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/itemsearch` (Named Credential 없음)                          |
| HTTP 메서드        | GET — **요청 본문(JSON)을 GET 에 실어 보냄** (쿼리 문자열 아님)                                    |
| Content-Type       | `application/json`                                                                                 |
| 인증               | `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (IF-ERP-018, 값은 문서에 적지 않음) |
| 타임아웃           | 120,000 ms                                                                                         |
| 연동 사용자 · 권한 | 없음 — 화면 사용자 권한 (`with sharing`). Apex 클래스 접근 권한은 Profile/PS 확인 필요             |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`, **TLS 없음**)                         |

## 4. 필드 매핑

요청

| #   | 상대 필드    | 유형·길이 | 필수      | Salesforce 필드 (API Name) | 유형·길이 | 변환 규칙                                                                                  | 기준 |
| --- | ------------ | --------- | --------- | -------------------------- | --------- | ------------------------------------------------------------------------------------------ | ---- |
| 1   | `CoCd`       | 확인 필요 | 확인 필요 | (화면 상수)                | Text      | 모든 화면이 `'1000'` 고정                                                                  | 운영 |
| 2   | `SearchType` | 확인 필요 | 확인 필요 | (화면 값)                  | Text      | `I` = 품목코드 조회, `D` = 도면번호 조회 (`createQuoteLineItemV2`). 나머지 화면은 `I` 고정 | 운영 |
| 3   | `SearchKey`  | 확인 필요 | 확인 필요 | (사용자 입력)              | Text      | 앞뒤 공백 제거 (LWC `trim()`)                                                              | 운영 |

응답 (`data[]` 항목 → 화면이 채우는 Salesforce 필드)

| #   | 응답 키                                                                   | 유형                | 화면                              | Salesforce 필드 (API Name)                                                                                                                     | 유형·길이             | 변환 규칙                                                             | 기준 |
| --- | ------------------------------------------------------------------------- | ------------------- | --------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- | --------------------- | --------------------------------------------------------------------- | ---- |
| 1   | `ItemCd`                                                                  | 확인 필요           | quickActionItemSearch, createCase | `Case.Item_Cd__c`                                                                                                                              | Text(255)             | 그대로                                                                | 운영 |
| 2   | `ItemNm`                                                                  | 확인 필요           | quickActionItemSearch, createCase | `Case.Item_Name__c`                                                                                                                            | Text(255)             | 그대로                                                                | 운영 |
| 3   | `SaleItemGroup`                                                           | 확인 필요           | quickActionItemSearch, createCase | `Case.Sale_Item_Group__c`                                                                                                                      | Picklist (GVS `B039`) | Picklist value 또는 label 과 일치하는 값의 API 값, 없으면 원문        | 운영 |
| 4   | `ItemCd`                                                                  | 확인 필요           | sealNewRecord                     | `Asset.BoM__c`                                                                                                                                 | Text(255)             | 그대로                                                                | 운영 |
| 5   | `DrawNo`                                                                  | 확인 필요           | sealNewRecord                     | `Asset.Dwg_No__c`                                                                                                                              | Text(255)             | 그대로                                                                | 운영 |
| 6   | `DrawRev`                                                                 | 확인 필요           | sealNewRecord                     | `Asset.Dwg_Rev__c`                                                                                                                             | Text(255)             | 그대로                                                                | 운영 |
| 7   | `EquipItemCd`                                                             | 확인 필요           | sealNewRecord                     | `Asset.Name`                                                                                                                                   | Name                  | 그대로                                                                | 운영 |
| 8   | `ItemCd`·`ItemNm`·`DrawNo`·`DrawSheetNo`·`DrawRev`·`EquipItemCd`·`CustCd` | 확인 필요           | createQuoteLineItemV2             | 견적 품목 행 (`QuoteLineItem.Product_Code__c`·`DWG_No__c`·`DWG_Sheet_No__c`(Text 10)·`DWG_Rev__c`(Text 5)·`Equipment_Item_No_Text__c` 로 보임) | —                     | 화면 상태값에 넣은 뒤 저장 로직에서 매핑 — 정확한 저장 필드 확인 필요 | 운영 |
| 9   | `status`                                                                  | 문자열 (`"401"` 등) | 전 화면                           | —                                                                                                                                              | —                     | `"401"` 이면 토큰 재발급                                              | 운영 |
| 10  | `success`                                                                 | Boolean             | 전 화면                           | —                                                                                                                                              | —                     | `true` 일 때만 `data` 사용                                            | 운영 |
| 11  | `message`                                                                 | 문자열              | 전 화면                           | —                                                                                                                                              | —                     | 실패 시 토스트로 표시                                                 | 운영 |

### 4.1 코드 매핑

| 상대 코드        | 의미            | Salesforce 값 (API) | 비고                                                                         |
| ---------------- | --------------- | ------------------- | ---------------------------------------------------------------------------- |
| `SearchType = I` | 품목코드로 검색 | —                   | 코드 주석 일부가 반대로 적혀 있음(`'D': 품목코드`). 호출부 기준 `I`=품목코드 |
| `SearchType = D` | 도면번호로 검색 | —                   | `createQuoteLineItemV2` 만 사용                                              |
| `CoCd = 1000`    | 법인코드        | GVS `Co_Cd` `1000`  | 화면 상수                                                                    |
| `SaleItemGroup`  | 영업품목그룹    | GVS `B039` 값       | 불일치 시 원문 그대로 저장 시도 → Picklist 제한 여부에 따라 저장 오류 가능   |

## 5. 페이로드 예시 (가상 데이터)

요청 (GET 본문)

```json
{ "CoCd": "1000", "SearchType": "I", "SearchKey": "TEST-ITEM-001" }
```

응답

```json
{
  "status": "200",
  "success": true,
  "message": "",
  "data": [
    {
      "ItemCd": "TEST-ITEM-001",
      "ItemNm": "테스트 씰 카트리지",
      "SaleItemGroup": "G01",
      "DrawNo": "DWG-0001",
      "DrawSheetNo": "1",
      "DrawRev": "A",
      "CustCd": "C000000001",
      "EquipItemCd": "EQ-0001"
    }
  ]
}
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                    | 근거                 |
| -------------------------- | --------------------------------------------------------------------- | -------------------- |
| 1회 건수 / 1일 건수 / 피크 | 조회 1회 = 호출 1회, 결과 건수 제한 없음(ERP 결정). 일 건수 확인 필요 | 코드                 |
| 호출 수 (일)               | 화면 조회 수                                                          |                      |
| 응답 시간 · 타임아웃       | 120초 (화면이 최대 2분 대기)                                          | `setTimeout(120000)` |
| 대량 처리                  | 해당 없음 (단건 조회)                                                 |                      |

## 7. 오류 처리 · 재처리

| 상황                       | 감지      | 처리                                                          | 재시도                               | 기록                                                                               | 사용자·운영 알림                                 |
| -------------------------- | --------- | ------------------------------------------------------------- | ------------------------------------ | ---------------------------------------------------------------------------------- | ------------------------------------------------ |
| API 키 행 없음 / 토큰 없음 | 조회 결과 | `AuraHandledException`                                        | 없음                                 | `Log__c` 생성 후 예외 — 트랜잭션 롤백으로 로그가 남지 않을 것으로 보임 (확인 필요) | 토스트 "Endpoint를 찾을 수 없습니다." 등         |
| 200                        | 상태코드  | 응답 반환                                                     | —                                    | `Log__c` Success (요청·응답 본문 전체)                                             | 결과 표                                          |
| 401                        | 상태코드  | 응답 반환 → 화면이 `refreshAccessTokenViaLwc` 호출            | 자동 재조회 없음, 사용자가 다시 조회 | `Log__c` Error                                                                     | 토스트 "인증오류입니다. 다시 한번 시도해주세요." |
| 4xx / 5xx                  | 상태코드  | 응답 본문 반환                                                | 없음                                 | `Log__c` Error                                                                     | 응답 `message` 토스트                            |
| 그 밖 상태코드             | 상태코드  | `null` 반환                                                   | 없음                                 | `Log__c` Error                                                                     | 결과 없음 (메시지 없음)                          |
| 비 JSON 응답 / 타임아웃    | 예외      | `AuraHandledException('품목 조회 중 오류가 발생했습니다: …')` | 없음                                 | 롤백으로 로그 미보존 추정                                                          | 토스트                                           |

- 조회 전용이라 멱등성 문제 없음.
- `Log__c.RelatedObject__c` 가 호출 화면과 관계없이 `QuoteLineItem` 으로 고정 기록된다.

## 8. 테스트

| 구분             | 내용                                                                       | 위치                                           |
| ---------------- | -------------------------------------------------------------------------- | ---------------------------------------------- |
| 단위             | API 키 없음, 토큰 없음, 200, 401, 400/404/500/502/503 (`testItemSearch_*`) | `Ctr_ItemVerify_Test` (자체 `HttpCalloutMock`) |
| LWC Jest         | 확인 필요                                                                  | `lwc/*/__tests__`                              |
| SIT 연동         | 확인 필요                                                                  | `docs/test/`                                   |
| 상대 테스트 환경 | 확인 필요                                                                  |                                                |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                        | 담당      | 시점      |
| ---- | --------------------------------------------------------------------------- | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` 활성                                           | 확인 필요 | 확인 필요 |
| 2    | `FKSM_API_KEY__c.endpoint__c`, `FKSM_ACCESS_TOKEN__c` 행 (IF-ERP-018)       | 확인 필요 | 확인 필요 |
| 3    | 사용자 Profile/PS 에 `Ctr_ItemVerify`·`Ctr_GetAccessToken` Apex 클래스 접근 | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                | 상대 | 담당      | 기한      |
| --- | ----------------------------------------------------------------------------------- | ---- | --------- | --------- |
| 1   | 응답 구조 전체 (`data[]` 키, `status` 문자열 여부) — 화면 코드에서 역추정           | ERP  | 확인 필요 | 확인 필요 |
| 2   | GET 요청 본문 사용 — ERP/중계서버가 계속 지원하는지 (표준 외)                       | ERP  | 확인 필요 | 확인 필요 |
| 3   | `CoCd` 화면 상수 `1000` — 다른 법인 사용 계획                                       | 고객 | 확인 필요 | 확인 필요 |
| 4   | `createQuoteLineItemV2` 저장 시 응답 값 → `QuoteLineItem` 필드 매핑 확정            | PL   | 확인 필요 | 확인 필요 |
| 5   | 위험: `http://` 평문, 오류 경로 로그가 롤백으로 사라짐, 401 시 사용자가 수동 재조회 | PL   | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
