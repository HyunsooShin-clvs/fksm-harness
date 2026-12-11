# IF-ERP-006 견적제품 삭제 Forecast 전송 정의서

| 항목          | 내용                                                                                        |
| ------------- | ------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-006                                                                                  |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                 |
| 방향          | Outbound (Salesforce → ERP)                                                                 |
| 상대 시스템   | FKSM ERP (CRMIF.ksm.co.kr) (담당 확인 필요)                                                 |
| 방식          | REST (HttpRequest, JSON 배열)                                                               |
| 실행          | 실시간(이벤트) — QuoteLineItem delete Trigger → Queueable (`Que_QuoteLineItemDeleteSync`)   |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                   |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                  |

## 1. 개요

ERP 에 이미 Forecast 로 보낸 견적제품(`Is_ERP_Synced__c = true`)을 삭제하면, 같은 Forecast API 에 `CRMIFFlag = D` 로 삭제를 알린다. ERP 가 실패를 돌려주면 삭제한 견적제품을 휴지통에서 복원하고 요청자·시스템 관리자에게 인앱 알림을 보낸다.

- IF-ERP-002 와 엔드포인트·필드 구성이 같고 `CRMIFFlag` 만 다르다. 페이로드는 삭제 시점의 Trigger 데이터(`Trigger.old`)로 만든다.
- 업무 시점: 기회가 `네고`/`수주검토` 단계일 때 견적제품 삭제 직후 (비동기).

## 2. 흐름

```mermaid
sequenceDiagram
  participant T as Tri_QuoteLineItem (after delete)
  participant Q as Que_QuoteLineItemDeleteSync
  participant ERP as FKSM ERP
  T->>T: Is_ERP_Synced__c = true 이고 기회 단계 네고/수주검토인 행만 페이로드 생성
  T->>Q: enqueueJob(oppIds, payloads, deletedIds, 요청자 Id)
  Q->>ERP: POST /api/forecast [CRMIFFlag = D 배열]
  ERP-->>Q: HTTP 상태
  alt 2xx
    Q->>Q: Log__c Success
  else 실패·예외
    Q->>Q: Database.undelete(deletedIds) + Custom Notification
    Q->>Q: Log__c Error
  end
```

| 단계 | 처리                                                                                                                                                                | 구현 위치 (Salesforce)                                                               |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| 1    | 삭제된 행 중 `Is_ERP_Synced__c = true` 만 대상. 상위 견적의 기회 단계가 `네고`/`수주검토` 인 것만 남김. `Product2.Name` 조회 후 행별 페이로드(`CRMIFFlag = D`) 생성 | `Tri_QuoteLineItem` → `TriggerHandler_QuoteLineItem.afterDelete` → `syncErpOnDelete` |
| 2    | Queueable enqueue (요청자 = `UserInfo.getUserId()`)                                                                                                                 | `TriggerHandler_QuoteLineItem.syncErpOnDelete` (258행)                               |
| 3    | 1회 POST (전체 배열)                                                                                                                                                | `Que_QuoteLineItemDeleteSync.sendRequest`                                            |
| 4    | 401 → 토큰 재발급 (실패 처리와 함께)                                                                                                                                | `Ctr_GetAccessToken.getAccessToken`                                                  |
| 5    | 실패·예외 → 삭제 행 복원, 알림                                                                                                                                      | `Que_QuoteLineItemDeleteSync.handleFailure` → `sendNotification`                     |
| 6    | 로그                                                                                                                                                                | `Log.createLog` → `Log__c` (Record Type `OutboundAPI`)                               |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                              |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | 코드 상수 `http://CRMIF.ksm.co.kr:8080/api/forecast` (`Que_QuoteLineItemDeleteSync.ENDPOINT`). Sandbox 에서도 같은 주소 호출    |
| HTTP 메서드        | POST                                                                                                                            |
| 헤더               | `Content-Type: application/json`, `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (없으면 `Bearer null`)         |
| 인증               | Named Credential 없음. Custom Setting 토큰 (발급·갱신 `Ctr_GetAccessToken`, `Scheduler_AccessToken`). 비밀값은 문서에 적지 않음 |
| 타임아웃           | 지정 안 함 (Apex 기본 10초)                                                                                                     |
| 연동 사용자 · 권한 | 삭제한 사용자 (Queueable 실행 사용자). 알림 대상 조회는 `WITH USER_MODE`                                                        |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, 평문)                                                                                  |

## 4. 필드 매핑

요청 배열의 원소 1개 = 삭제된 `QuoteLineItem` 1건. 값은 `Trigger.old` 와 상위 Quote·Opportunity 조회값.

| #     | 상대 필드            | 유형·길이 | 필수      | Salesforce 필드 (API Name)                           | 유형·길이  | 변환 규칙                              | 기준 |
| ----- | -------------------- | --------- | --------- | ---------------------------------------------------- | ---------- | -------------------------------------- | ---- |
| 1     | `CoCd`               | 확인 필요 | 확인 필요 | (상수)                                               | —          | `"1000"` 고정                          | 운영 |
| 2     | `CRMIFFlag`          | 확인 필요 | 확인 필요 | (상수)                                               | —          | `"D"` 고정                             | 운영 |
| 3     | `QuoteLineItemID`    | 확인 필요 | 확인 필요 | `QuoteLineItem.Id`                                   | Id(18)     | 그대로 (ERP 삭제 키로 추정, 확인 필요) | 운영 |
| 4     | `QuoteLineItemSeq`   | 확인 필요 | 확인 필요 | `QuoteLineItem.SortOrder`                            | Number     | 그대로                                 | 운영 |
| 5     | `OpportunityID`      | 확인 필요 | 확인 필요 | `Quote.OpportunityId`                                | Id(18)     | 그대로                                 | 운영 |
| 6     | `OpportunityNo`      | 확인 필요 | 확인 필요 | `Opportunity.Opportunity_No__c`                      | AutoNumber | 그대로                                 | 운영 |
| 7     | `OpptyStatus`        | 확인 필요 | 확인 필요 | `Opportunity.StageName`                              | Picklist   | 그대로                                 | 운영 |
| 8     | `OpptyRecordType`    | 확인 필요 | 확인 필요 | `Opportunity.RecordType.Name`                        | Text       | Label                                  | 운영 |
| 9     | `OpptyType`          | 확인 필요 | 확인 필요 | `Opportunity.Type`                                   | Picklist   | 그대로                                 | 운영 |
| 10    | `QuoteId`            | 확인 필요 | 확인 필요 | `QuoteLineItem.QuoteId`                              | Id(18)     | 그대로                                 | 운영 |
| 11    | `QuoteNo`            | 확인 필요 | 확인 필요 | `Quote.Est_Reg_No__c`                                | Text(100)  | 그대로                                 | 운영 |
| 12    | `QuoteStatus`        | 확인 필요 | 확인 필요 | `Quote.Status`                                       | Picklist   | 그대로                                 | 운영 |
| 13    | `QuoteSyncYn`        | 확인 필요 | 확인 필요 | `Quote.CustomIsSyncing__c`                           | Checkbox   | true→`Y`, 그 밖 `N`                    | 운영 |
| 14    | `ItemType`           | 확인 필요 | 확인 필요 | `Product2.Name` (`QuoteLineItem.Product2Id` 로 조회) | Text       | 없으면 null                            | 운영 |
| 15~43 | `ItemCd` ~ `CostAmt` | 확인 필요 | 확인 필요 | IF-ERP-002 §4 #15~#43 과 같은 `QuoteLineItem` 필드   | 동일       | 동일 (`DiscountRate` 계산식 포함)      | 운영 |

### 응답 매핑

응답 body 는 읽지 않는다 (HTTP 상태만). 성공 시 갱신하는 레코드 없음. 실패 시 삭제한 `QuoteLineItem` 을 `Database.undelete(deletedIds, false)` 로 복원한다 (복원된 행은 `Is_ERP_Synced__c = true` 그대로).

### 4.1 코드 매핑

| 상대 코드         | 의미                    | Salesforce 값 (API)  | 비고 |
| ----------------- | ----------------------- | -------------------- | ---- |
| `CRMIFFlag` = `D` | 삭제                    | QuoteLineItem delete |      |
| (그 밖)           | IF-ERP-002 §4.1 과 같음 |                      |      |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
[
  {
    "CoCd": "1000",
    "CRMIFFlag": "D",
    "QuoteLineItemID": "0QLxx0000000002AAA",
    "QuoteLineItemSeq": 2,
    "OpportunityID": "006xx0000000001AAA",
    "OpportunityNo": "OPP-000001",
    "OpptyStatus": "수주검토",
    "OpptyRecordType": "First Fit",
    "OpptyType": "신규",
    "QuoteId": "0Q0xx0000000001AAA",
    "QuoteNo": "Q-TEST-0001",
    "QuoteStatus": "Draft",
    "QuoteSyncYn": "Y",
    "ItemType": "TEST PRODUCT",
    "ItemCd": "TEST-ITEM-0002",
    "RefBom": null,
    "DwgNo": null,
    "DwgRev": null,
    "DwgSheetNo": null,
    "ItemNm": "테스트 품목2",
    "EquipItemNo": null,
    "CustMatNo": null,
    "RepairNo": null,
    "EstUnit": "EA",
    "EstQty": 1,
    "EstPriceLoc": 500000,
    "EstAmtLoc": 500000,
    "EstPrice": null,
    "EstAmt": null,
    "Remark": null,
    "ListPricePrice": 600000,
    "ListPriceAmt": 600000,
    "DirPrice": null,
    "DirAmt": null,
    "DiscountRate": 16.67,
    "DeNde": null,
    "EquipType": null,
    "EquipQty": null,
    "EquipNm": null,
    "FluidNm": null,
    "ApiPlan": null,
    "CostPrice": 300000.0,
    "CostAmt": 300000
  }
]
```

응답 — 코드가 body 를 읽지 않아 구조 확인 필요. HTTP 2xx 를 성공으로 본다.

## 6. 건수 · 주기 · 한도

| 항목                 | 값                                                                                      | 근거                               |
| -------------------- | --------------------------------------------------------------------------------------- | ---------------------------------- |
| 1회 건수             | 한 delete 트랜잭션에서 지운 대상 견적제품 전부 (기회 여러 개 섞일 수 있음), callout 1회 | `syncErpOnDelete`                  |
| 1일 건수 / 피크      | 확인 필요 (`Log__c` ClassName=`Que_QuoteLineItemDeleteSync`)                            |                                    |
| 응답 시간 · 타임아웃 | 미지정 (기본 10초)                                                                      |                                    |
| 대량 처리            | 분할 없음. 테스트는 200건 1회 전송을 검증 (`testBulk`)                                  | `Que_QuoteLineItemDeleteSync_Test` |

## 7. 오류 처리 · 재처리

| 상황               | 감지                      | 처리                              | 재시도                    | 기록                                                  | 사용자·운영 알림                     |
| ------------------ | ------------------------- | --------------------------------- | ------------------------- | ----------------------------------------------------- | ------------------------------------ |
| 2xx                | HTTP 상태                 | 없음                              | —                         | `Log__c` Success                                      | 없음                                 |
| 401                | HTTP 상태                 | 토큰 재발급 + 삭제 행 복원 + 알림 | 없음 (사용자가 다시 삭제) | `Log__c` Error "401 Unauthorized - Access Token 갱신" | Custom Notification                  |
| 400 / 4xx / 5xx    | HTTP 상태                 | 삭제 행 복원 + 알림               | 없음                      | `Log__c` Error                                        | Custom Notification                  |
| 타임아웃·연결 실패 | `Exception`               | 삭제 행 복원 + 알림               | 없음                      | `Log__c` Error "API Exception"                        | Custom Notification                  |
| 복원 실패          | `undelete(…, false)` 결과 | **결과를 확인하지 않음**          | —                         | 없음                                                  | 알림 문구는 "복원되었습니다" 로 동일 |

- 알림: Custom Notification Type `Common_Notification`, 제목 "견적제품 ERP 연동 실패", 본문에 기회번호·견적번호·견적제품 Id(300자 절단), 대상 = 삭제 요청자 + `Profile.Name = 'System Administrator'` 활성 사용자, 링크 대상 = 견적(없으면 기회).
- 멱등성 키: 명시적 키 없음. `QuoteLineItemID` 로 ERP 가 삭제하는 것으로 추정 (확인 필요). 같은 행 삭제가 재전송되는 경로는 없다.
- 재처리 방법: 복원된 견적제품을 사용자가 다시 삭제.

## 8. 테스트

| 구분             | 내용                                                                                                                                                    | 위치                                |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------- |
| 단위             | 내부 Mock (`MockThrow` 등) — 성공, 성공 시 복원 안 함, 500·400 실패 시 복원, 예외 시 복원, 빈 페이로드, CRMIFFlag D, 200건 bulk (9개 메서드, Assert 15) | `Que_QuoteLineItemDeleteSync_Test`  |
| 단위 (Trigger)   | delete 시 enqueue 조건                                                                                                                                  | `TriggerHandler_QuoteLineItem_Test` |
| SIT 연동         | 확인 필요                                                                                                                                               | `docs/test/`                        |
| 상대 테스트 환경 | 확인 필요 (코드 상수가 운영 주소 하나뿐)                                                                                                                |                                     |

## 9. 전환 (오픈)

AS-IS 운영 중이므로 현행 운영 설정을 적는다.

| 순서 | 작업                                                                                | 담당      | 시점      |
| ---- | ----------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성 | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): `FKSM_ACCESS_TOKEN__c`·`FKSM_API_KEY__c` 레코드                   | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `Scheduler_AccessToken` 스케줄 등록                               | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): Custom Notification Type `Common_Notification` 존재               | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                     | 상대   | 담당      | 기한 |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------- | ------ | --------- | ---- |
| 1   | ERP 의 `CRMIFFlag = D` 처리 방식(삭제 키, 없는 행 삭제 시 응답)                                                                          | ERP    | 확인 필요 |      |
| 2   | 기회 단계가 `네고`/`수주검토` 가 아닐 때 지운 동기화 행은 ERP 에 알리지 않음 — ERP Forecast 에 남는 것이 의도인지                        | ERP·PL | 확인 필요 |      |
| 3   | 알림 대상 조회 `Profile.Name = 'System Administrator'` — 같은 Org 의 다른 핸들러는 `시스템 관리자` 로 비교함. 실제 Profile 이름과 맞는지 | PL     | 확인 필요 |      |
| 4   | undelete 결과 미확인 — 복원 실패해도 "복원되었습니다" 알림                                                                               | 개발   | 확인 필요 |      |
| 5   | 견적·기회를 통째로 지울 때(Cascade) 견적제품 Trigger 가 도는지와 이 인터페이스 동작                                                      | PL     | 확인 필요 |      |
| 6   | 엔드포인트 코드 상수 — Sandbox 에서 운영 ERP 호출                                                                                        | PL     | 확인 필요 |      |
| 7   | `http://` 평문 전송                                                                                                                      | ERP    | 확인 필요 |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
