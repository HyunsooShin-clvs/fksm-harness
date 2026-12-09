# IF-ERP-002 견적 Forecast 전송 정의서

| 항목          | 내용                                                                                        |
| ------------- | ------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-002                                                                                  |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                 |
| 방향          | Outbound (Salesforce → ERP)                                                                 |
| 상대 시스템   | FKSM ERP (CRMIF.ksm.co.kr) (담당 확인 필요)                                                 |
| 방식          | REST (HttpRequest, JSON 배열)                                                               |
| 실행          | 실시간(이벤트) — Trigger → Queueable (`Que_QuoteEstimateSync`)                              |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                   |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                  |

## 1. 개요

기회가 `네고`·`수주검토` 단계일 때 그 기회의 모든 견적·견적제품을 ERP Forecast 로 보낸다 (`CRMIFFlag = C`). 전송 성공한 견적제품은 `Is_ERP_Synced__c = true` 가 되고, 이 플래그가 이후 삭제 전송(IF-ERP-006)의 대상 조건이 된다.

- 업무 시점: 기회 단계가 `네고`/`수주검토` 로 바뀔 때, 또는 그 단계의 기회 아래 견적제품이 생성·수정될 때 (비동기, 수 초~수 분).
- 1차 REQ-SAL-004 는 이 인터페이스를 바꾸지 않는다 (바뀐 품목코드·수량이 그대로 실림, `automation.md` §5).

## 2. 흐름

```mermaid
sequenceDiagram
  participant T as Trigger (Opportunity / QuoteLineItem)
  participant Q as Que_QuoteEstimateSync
  participant ERP as FKSM ERP
  T->>Q: System.enqueueJob(oppIds)
  Q->>Q: 기회 하위 QuoteLineItem 전체 조회 (USER_MODE)
  Q->>ERP: POST /api/forecast [견적제품 배열]
  ERP-->>Q: HTTP 상태
  Q->>Q: 2xx → Is_ERP_Synced__c = true / 401 → 토큰 재발급
  Q->>Q: Log__c (OutboundAPI)
```

| 단계 | 처리                                                                                                                                            | 구현 위치 (Salesforce)                                                                     |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| 1a   | 기회 `StageName` 이 바뀌고 새 값이 `네고`/`수주검토` 이면 기회 Id 수집 (모든 레코드 유형)                                                       | `Tri_Opportunity` → `TriggerHandler_Opportunity.afterUpdate` (282행 enqueue)               |
| 1b   | 견적제품 insert/update 시 상위 기회 단계가 `네고`/`수주검토` 이면 기회 Id 수집. 단 `Is_ERP_Synced__c` false→true 변경(전송 성공 후 갱신)은 제외 | `Tri_QuoteLineItem` → `TriggerHandler_QuoteLineItem.syncErpOnInsertUpdate` (151행 enqueue) |
| 2    | 기회 하위 모든 견적의 견적제품 조회 (`ORDER BY QuoteId, SortOrder`), 0건이면 종료                                                               | `Que_QuoteEstimateSync.execute`                                                            |
| 3    | 견적제품 1건당 1개 JSON 객체 생성, 할인율 계산                                                                                                  | `Que_QuoteEstimateSync.buildRequestBody`                                                   |
| 4    | 1회 POST (전체 배열)                                                                                                                            | `Que_QuoteEstimateSync.sendRequest`                                                        |
| 5    | 2xx → `Is_ERP_Synced__c = false` 인 행만 true 로 update                                                                                         | `Que_QuoteEstimateSync.updateSyncedFlag`                                                   |
| 6    | 401 → 토큰 재발급 (재전송 없음)                                                                                                                 | `Ctr_GetAccessToken.getAccessToken`                                                        |
| 7    | 로그                                                                                                                                            | `Log.createLog` → `Log__c` (Record Type `OutboundAPI`)                                     |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                        |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | 코드 상수 `http://CRMIF.ksm.co.kr:8080/api/forecast` (`Que_QuoteEstimateSync.ENDPOINT`). `FKSM_API_KEY__c` 를 쓰지 않음 → Sandbox 에서도 같은 주소를 호출 |
| HTTP 메서드        | POST                                                                                                                                                      |
| 헤더               | `Content-Type: application/json`, `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (토큰 레코드가 없으면 `Bearer null` 로 호출)             |
| 인증               | Named Credential 없음. Custom Setting `FKSM_ACCESS_TOKEN__c` 토큰 (발급·갱신 `Ctr_GetAccessToken`, `Scheduler_AccessToken`). 비밀값은 문서에 적지 않음    |
| 타임아웃           | 지정 안 함 (Apex 기본 10초)                                                                                                                               |
| 연동 사용자 · 권한 | Trigger 를 일으킨 사용자 (Queueable 은 enqueue 한 사용자로 실행). SOQL·update 는 `WITH USER_MODE` / 기본 모드. 전용 연동 사용자 없음                      |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, 평문)                                                                                                            |

## 4. 필드 매핑

요청 배열의 원소 1개 = `QuoteLineItem` 1건.

| #   | 상대 필드          | 유형·길이 | 필수      | Salesforce 필드 (API Name)              | 유형·길이              | 변환 규칙                                                                                                          | 기준 |
| --- | ------------------ | --------- | --------- | --------------------------------------- | ---------------------- | ------------------------------------------------------------------------------------------------------------------ | ---- |
| 1   | `CoCd`             | 확인 필요 | 확인 필요 | (상수)                                  | —                      | `"1000"` 고정                                                                                                      | 운영 |
| 2   | `CRMIFFlag`        | 확인 필요 | 확인 필요 | (상수)                                  | —                      | `"C"` 고정 (삭제는 IF-ERP-006 `"D"`)                                                                               | 운영 |
| 3   | `QuoteLineItemID`  | 확인 필요 | 확인 필요 | `QuoteLineItem.Id`                      | Id(18)                 | 그대로                                                                                                             | 운영 |
| 4   | `QuoteLineItemSeq` | 확인 필요 | 확인 필요 | `QuoteLineItem.SortOrder`               | Number                 | 그대로                                                                                                             | 운영 |
| 5   | `OpportunityID`    | 확인 필요 | 확인 필요 | `Quote.OpportunityId`                   | Id(18)                 | 그대로                                                                                                             | 운영 |
| 6   | `OpportunityNo`    | 확인 필요 | 확인 필요 | `Opportunity.Opportunity_No__c`         | AutoNumber             | 그대로                                                                                                             | 운영 |
| 7   | `OpptyStatus`      | 확인 필요 | 확인 필요 | `Opportunity.StageName`                 | Picklist               | API 값 그대로 (`네고`/`수주검토` 등)                                                                               | 운영 |
| 8   | `OpptyRecordType`  | 확인 필요 | 확인 필요 | `Opportunity.RecordType.Name`           | Text                   | Record Type **Label** (사용자 언어 영향 가능)                                                                      | 운영 |
| 9   | `OpptyType`        | 확인 필요 | 확인 필요 | `Opportunity.Type`                      | Picklist               | 그대로                                                                                                             | 운영 |
| 10  | `QuoteId`          | 확인 필요 | 확인 필요 | `QuoteLineItem.QuoteId`                 | Id(18)                 | 그대로                                                                                                             | 운영 |
| 11  | `QuoteNo`          | 확인 필요 | 확인 필요 | `Quote.Est_Reg_No__c`                   | Text(100)              | 그대로                                                                                                             | 운영 |
| 12  | `QuoteStatus`      | 확인 필요 | 확인 필요 | `Quote.Status`                          | Picklist               | 그대로                                                                                                             | 운영 |
| 13  | `QuoteSyncYn`      | 확인 필요 | 확인 필요 | `Quote.CustomIsSyncing__c`              | Checkbox               | true→`Y`, 그 밖 `N`                                                                                                | 운영 |
| 14  | `ItemType`         | 확인 필요 | 확인 필요 | `QuoteLineItem.Product2.Name`           | Text                   | 그대로                                                                                                             | 운영 |
| 15  | `ItemCd`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Product_Code__c`         | Text(255)              | 그대로                                                                                                             | 운영 |
| 16  | `RefBom`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Ref_BOM__c`              | Text(255)              | 그대로                                                                                                             | 운영 |
| 17  | `DwgNo`            | 확인 필요 | 확인 필요 | `QuoteLineItem.DWG_No__c`               | Text(255)              | 그대로                                                                                                             | 운영 |
| 18  | `DwgRev`           | 확인 필요 | 확인 필요 | `QuoteLineItem.DWG_Rev__c`              | Text(5)                | 그대로                                                                                                             | 운영 |
| 19  | `DwgSheetNo`       | 확인 필요 | 확인 필요 | `QuoteLineItem.DWG_Sheet_No__c`         | Text(10)               | 그대로                                                                                                             | 운영 |
| 20  | `ItemNm`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Product_Name__c`         | LongTextArea(500)      | 그대로                                                                                                             | 운영 |
| 21  | `EquipItemNo`      | 확인 필요 | 확인 필요 | `QuoteLineItem.F_Equipment_Item_No__c`  | Formula(Text)          | 그대로                                                                                                             | 운영 |
| 22  | `CustMatNo`        | 확인 필요 | 확인 필요 | `QuoteLineItem.Cust_Item_No__c`         | Text(255)              | 그대로                                                                                                             | 운영 |
| 23  | `RepairNo`         | 확인 필요 | 확인 필요 | `QuoteLineItem.F_Repair_No__c`          | Formula(Text)          | 그대로                                                                                                             | 운영 |
| 24  | `EstUnit`          | 확인 필요 | 확인 필요 | `QuoteLineItem.Est_Unit__c`             | Picklist               | 그대로                                                                                                             | 운영 |
| 25  | `EstQty`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Quantity__c`             | Number(18,0)           | 그대로                                                                                                             | 운영 |
| 26  | `EstPriceLoc`      | 확인 필요 | 확인 필요 | `QuoteLineItem.Unit_Price__c`           | Number(18,0)           | 그대로 (원화)                                                                                                      | 운영 |
| 27  | `EstAmtLoc`        | 확인 필요 | 확인 필요 | `QuoteLineItem.Total_Price__c`          | Number(18,0)           | 그대로 (원화)                                                                                                      | 운영 |
| 28  | `EstPrice`         | 확인 필요 | 확인 필요 | `QuoteLineItem.Unit_Price_Foreign__c`   | Number(18,2)           | 그대로 (외화)                                                                                                      | 운영 |
| 29  | `EstAmt`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Total_Price_Foreign__c`  | Number(18,2)           | 그대로 (외화)                                                                                                      | 운영 |
| 30  | `Remark`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Remark__c`               | LongTextArea(500)      | 그대로                                                                                                             | 운영 |
| 31  | `ListPricePrice`   | 확인 필요 | 확인 필요 | `QuoteLineItem.List_Price__c`           | Currency(18,0)         | 그대로                                                                                                             | 운영 |
| 32  | `ListPriceAmt`     | 확인 필요 | 확인 필요 | `QuoteLineItem.List_Price_Total__c`     | Currency(18,0)         | 그대로                                                                                                             | 운영 |
| 33  | `DirPrice`         | 확인 필요 | 확인 필요 | `QuoteLineItem.Direct_Cost__c`          | Currency(18,0)         | 그대로                                                                                                             | 운영 |
| 34  | `DirAmt`           | 확인 필요 | 확인 필요 | `QuoteLineItem.Direct_Cost_Total__c`    | Currency(18,0)         | 그대로                                                                                                             | 운영 |
| 35  | `DiscountRate`     | 확인 필요 | 확인 필요 | (계산) `Unit_Price__c`, `List_Price__c` | —                      | `100 - (Unit_Price__c / List_Price__c × 100)`, 소수 2자리 HALF_UP. List Price 가 null/0 이거나 단가 null 이면 null | 운영 |
| 36  | `DeNde`            | 확인 필요 | 확인 필요 | `QuoteLineItem.DE_NDE__c`               | Text(255)              | 그대로                                                                                                             | 운영 |
| 37  | `EquipType`        | 확인 필요 | 확인 필요 | `QuoteLineItem.Equipment_Type__c`       | Text(255)              | 그대로                                                                                                             | 운영 |
| 38  | `EquipQty`         | 확인 필요 | 확인 필요 | `QuoteLineItem.Equipment_Quantity__c`   | Number(18,0)           | 그대로                                                                                                             | 운영 |
| 39  | `EquipNm`          | 확인 필요 | 확인 필요 | `QuoteLineItem.Service__c`              | Text(255)              | 그대로                                                                                                             | 운영 |
| 40  | `FluidNm`          | 확인 필요 | 확인 필요 | `QuoteLineItem.Product__c`              | LongTextArea(32768)    | 그대로                                                                                                             | 운영 |
| 41  | `ApiPlan`          | 확인 필요 | 확인 필요 | `QuoteLineItem.API_Plan__c`             | Text(255)              | 그대로                                                                                                             | 운영 |
| 42  | `CostPrice`        | 확인 필요 | 확인 필요 | `QuoteLineItem.F_Cost__c`               | Formula(Currency 18,2) | 그대로                                                                                                             | 운영 |
| 43  | `CostAmt`          | 확인 필요 | 확인 필요 | `QuoteLineItem.Total_Cost__c`           | Currency(18,0)         | 그대로                                                                                                             | 운영 |

### 응답 매핑

응답 body 는 읽지 않는다 (HTTP 상태만 사용). 2xx 이면 전송한 견적제품 중 `Is_ERP_Synced__c = false` 인 행을 `true` 로 바꾼다 (`QuoteLineItem.Is_ERP_Synced__c`, Checkbox "연동완료").

### 4.1 코드 매핑

| 상대 코드               | 의미                                           | Salesforce 값 (API)                   | 비고                                |
| ----------------------- | ---------------------------------------------- | ------------------------------------- | ----------------------------------- |
| `CRMIFFlag` = `C`       | 생성·수정                                      | (항상)                                |                                     |
| `QuoteSyncYn` = `Y`/`N` | 기회 동기화 견적 여부                          | `Quote.CustomIsSyncing__c` true/false |                                     |
| (그 밖)                 | Picklist 는 API 값 그대로 전송, 코드 변환 없음 |                                       | ERP 코드 체계와 일치 여부 확인 필요 |

## 5. 페이로드 예시 (가상 데이터)

요청 (배열, 견적제품마다 1개)

```json
[
  {
    "CoCd": "1000",
    "CRMIFFlag": "C",
    "QuoteLineItemID": "0QLxx0000000001AAA",
    "QuoteLineItemSeq": 1,
    "OpportunityID": "006xx0000000001AAA",
    "OpportunityNo": "OPP-000001",
    "OpptyStatus": "네고",
    "OpptyRecordType": "First Fit",
    "OpptyType": "신규",
    "QuoteId": "0Q0xx0000000001AAA",
    "QuoteNo": "Q-TEST-0001",
    "QuoteStatus": "Draft",
    "QuoteSyncYn": "Y",
    "ItemType": "TEST PRODUCT",
    "ItemCd": "TEST-ITEM-0001",
    "RefBom": null,
    "DwgNo": "DWG-TEST-01",
    "DwgRev": "A",
    "DwgSheetNo": "1",
    "ItemNm": "테스트 품목",
    "EquipItemNo": "EQ-TEST-01",
    "CustMatNo": "CM-0001",
    "RepairNo": null,
    "EstUnit": "EA",
    "EstQty": 2,
    "EstPriceLoc": 1000000,
    "EstAmtLoc": 2000000,
    "EstPrice": null,
    "EstAmt": null,
    "Remark": "가상 비고",
    "ListPricePrice": 1200000,
    "ListPriceAmt": 2400000,
    "DirPrice": 500000,
    "DirAmt": 1000000,
    "DiscountRate": 16.67,
    "DeNde": "DE",
    "EquipType": "PUMP",
    "EquipQty": 1,
    "EquipNm": "TEST PUMP",
    "FluidNm": "WATER",
    "ApiPlan": "11",
    "CostPrice": 600000.0,
    "CostAmt": 1200000
  }
]
```

응답 — 코드가 body 를 읽지 않아 구조 확인 필요. HTTP 2xx 를 성공으로 본다.

## 6. 건수 · 주기 · 한도

| 항목                 | 값                                                                                                                                       | 근거                                                                            |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| 1회 건수             | 해당 기회(들)의 **모든 견적 × 모든 견적제품**을 한 번에 전송 (동기화 견적만이 아님)                                                      | `Que_QuoteEstimateSync.execute` SOQL                                            |
| 1일 건수 / 피크      | 확인 필요 (`Log__c` ClassName=`Que_QuoteEstimateSync` 집계)                                                                              |                                                                                 |
| 호출 수              | Trigger 트랜잭션당 Queueable 1건, Queueable 당 callout 1회. 견적제품을 저장할 때마다(ERP 와 무관한 필드 변경 포함) 기회 전체를 다시 전송 | `TriggerHandler_QuoteLineItem.syncErpOnInsertUpdate` 는 변경 필드를 가리지 않음 |
| 응답 시간 · 타임아웃 | 타임아웃 미지정 (기본 10초)                                                                                                              |                                                                                 |
| 대량 처리            | 분할 없음. 견적제품이 많으면 요청 body 크기·heap(비동기 12MB) 한도에 걸릴 수 있음 (확인 필요)                                            |                                                                                 |

## 7. 오류 처리 · 재처리

| 상황               | 감지        | 처리                                                 | 재시도                                                       | 기록                                                                  | 사용자·운영 알림 |
| ------------------ | ----------- | ---------------------------------------------------- | ------------------------------------------------------------ | --------------------------------------------------------------------- | ---------------- |
| 2xx                | HTTP 상태   | `Is_ERP_Synced__c = true` 갱신                       | —                                                            | `Log__c` Success (요청 body 전체, 관련 Id = 기회 Id)                  | 없음             |
| 401                | HTTP 상태   | `Ctr_GetAccessToken.getAccessToken()` 로 토큰 재발급 | **재전송 없음** — 다음 견적제품 변경·단계 변경 때까지 미전송 | `Log__c` Error "401 Unauthorized - Access Token 갱신"                 | 없음             |
| 400 / 4xx / 5xx    | HTTP 상태   | 플래그 갱신 안 함                                    | 없음                                                         | `Log__c` Error ("Validation Error" / "Client Error" / "Server Error") | 없음             |
| 타임아웃·연결 실패 | `Exception` | 플래그 갱신 안 함                                    | 없음                                                         | `Log__c` Error "API Exception" + 예외 메시지                          | 없음             |

- 멱등성 키: 명시적 키 없음. `QuoteLineItemID` 가 행 식별자로 함께 가며, ERP 가 같은 Id 를 upsert 하는지 확인 필요. 같은 행이 반복 전송된다.
- 재처리 방법: 수동 재전송 기능 없음. 견적제품을 다시 저장하거나 기회 단계를 다시 바꿔야 재전송된다 (확인 필요 — 운영 매뉴얼 반영 대상).
- 사용자 알림 없음 — 실패는 `Log__c` 를 봐야만 알 수 있다.

## 8. 테스트

| 구분             | 내용                                                                                                                                                                                 | 위치                                                                   |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------- |
| 단위             | 내부 Mock (`MockThrow` 등) — 200 성공, 견적제품 0건, 400, 401, 4xx, 500, 예외, QuoteSyncYn Y/N, CRMIFFlag C, 성공 시 `Is_ERP_Synced__c` 갱신·실패 시 미갱신 (13개 메서드, Assert 22) | `Que_QuoteEstimateSync_Test`                                           |
| 단위 (Trigger)   | enqueue 조건                                                                                                                                                                         | `TriggerHandler_QuoteLineItem_Test`, `TriggerHandler_Opportunity_Test` |
| SIT 연동         | 확인 필요                                                                                                                                                                            | `docs/test/`                                                           |
| 상대 테스트 환경 | 확인 필요 (코드 상수가 운영 주소 하나뿐)                                                                                                                                             |                                                                        |

## 9. 전환 (오픈)

AS-IS 운영 중이므로 현행 운영 설정을 적는다.

| 순서 | 작업                                                                                               | 담당      | 시점      |
| ---- | -------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): `FKSM_ACCESS_TOKEN__c` 레코드 1건 (토큰)                                         | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `FKSM_API_KEY__c` 레코드 (401 시 토큰 재발급에 사용)                             | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): `Scheduler_AccessToken` 스케줄 등록                                              | 확인 필요 | 확인 필요 |
| 5    | 운영 설정 (현행): Trigger `Tri_Opportunity`·`Tri_QuoteLineItem` 활성, `TriggerHandler` bypass 없음 | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                               | 상대   | 담당      | 기한 |
| --- | -------------------------------------------------------------------------------------------------- | ------ | --------- | ---- |
| 1   | ERP 쪽 필드 유형·길이·필수, 응답 구조                                                              | ERP    | 확인 필요 |      |
| 2   | ERP 가 `QuoteLineItemID` 기준 upsert 하는지 (반복 전송 시 중복 여부)                               | ERP    | 확인 필요 |      |
| 3   | 동기화 견적이 아닌 견적의 견적제품까지 보내는 것이 의도인지 (`QuoteSyncYn` 으로 ERP 가 구분하는지) | ERP·PL | 확인 필요 |      |
| 4   | 엔드포인트가 코드 상수(`http://CRMIF.ksm.co.kr:8080`) — Sandbox 에서도 운영 ERP 를 호출함          | PL     | 확인 필요 |      |
| 5   | 401 후 재전송 없음, 실패 알림 없음 — 누락 감지 방법                                                | PL     | 확인 필요 |      |
| 6   | `OpptyRecordType` 이 Label(`RecordType.Name`) — 번역·Label 변경 시 값이 바뀜                       | ERP    | 확인 필요 |      |
| 7   | 1회 전송 건수 상한·body 크기 (견적제품 많은 기회)                                                  | ERP    | 확인 필요 |      |
| 8   | 1일 호출 건수                                                                                      | PL     | 확인 필요 |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
