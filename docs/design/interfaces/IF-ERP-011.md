# IF-ERP-011 거래처 등록 정의서

| 항목          | 내용                                                                                   |
| ------------- | -------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-011                                                                             |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                            |
| 방향          | Outbound (Salesforce → ERP)                                                            |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)                                   |
| 방식          | REST (JSON, `HttpRequest`)                                                             |
| 실행          | 실시간 — Trigger(`Tri_Account` after insert) → Queueable(`Ctr_InsertAccountQueueable`) |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                          |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                              |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                             |

## 1. 개요

Salesforce 에서 거래처(Account)가 생성되면 거래처 정보 전체를 ERP 중계서버로 보내 ERP 거래처를 등록하고, 응답의 ERP 거래처코드(`erpAccountId`)를 `Account.Cust_Cd__c` 에 되써 넣는다. 레코드 1건당 Queueable 1개·호출 1회로 처리한다. 연동 사용자(Profile `Minimum Access - API Only Integrations`)가 만든 거래처는 보내지 않는다 (ERP → Salesforce 로 들어온 거래처의 역전송 방지로 보임).

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자/자동화
  participant SF as Salesforce (Trigger)
  participant Q as Ctr_InsertAccountQueueable
  participant ERP as FKSM ERP
  U->>SF: Account insert
  SF->>Q: System.enqueueJob (레코드당 1건)
  Q->>ERP: POST {endpoint}/api/account (Bearer 토큰)
  ERP-->>Q: 200 { erpAccountId, message }
  Q->>SF: update Account.Cust_Cd__c (setUpdatingFromAPI=true)
  Q->>SF: Log__c (Outbound API) insert
  alt 401
    Q->>ERP: POST /auth/token (IF-ERP-018)
    Q->>Q: 재시도 Queueable 1회 enqueue (지연 1분)
  end
```

| 단계 | 처리                                                                                                                                            | 구현 위치 (Salesforce)                                                              |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| 1    | Account insert 후 Trigger 실행                                                                                                                  | `Tri_Account` (after insert, after update) → `TriggerHandler_Account.afterInsert()` |
| 2    | 생성자 Profile 이 `Minimum Access - API Only Integrations` 이면 제외                                                                            | `TriggerHandler_Account.afterInsert()`                                              |
| 3    | Account·User(Owner 사번) 재조회 후 `Map<String,Object>` 페이로드 작성, 레코드마다 `System.enqueueJob`                                           | `TriggerHandler_Account.afterInsert()`                                              |
| 4    | `FKSM_API_KEY__c.endpoint__c` + `/api/account`, `FKSM_ACCESS_TOKEN__c.access_token__c` 조회 후 POST                                             | `Ctr_InsertAccountQueueable.execute()`                                              |
| 5    | 200 이면 `erpAccountId` → `Account.Cust_Cd__c` update. 이때 `TriggerHandler_Account.setUpdatingFromAPI(true)` 로 IF-ERP-012 재전송 차단         | `Ctr_InsertAccountQueueable.execute()`                                              |
| 6    | 401 이면 `Ctr_GetAccessToken.getAccessToken()` 동기 호출 후 `new Ctr_InsertAccountQueueable(data, retryCount+1)` 를 1분 지연 enqueue (최대 1회) | `Ctr_InsertAccountQueueable.execute()`                                              |
| 7    | 모든 결과를 `Log.createLog()` → `Log__c` (Record Type Outbound API)                                                                             | `Log`                                                                               |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/account` (Named Credential 없음). Remote Site `FKSM_Auth_Test` = `http://CRMIF.ksm.co.kr:8080` 로 보아 운영 값도 같은 호스트로 추정 — 운영 설정값 확인 필요 |
| HTTP 메서드        | POST                                                                                                                                                                                              |
| Content-Type       | `application/json`                                                                                                                                                                                |
| 인증               | `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` — 토큰은 IF-ERP-018 로 발급 (값은 문서에 적지 않음)                                                                                |
| 타임아웃           | 120,000 ms (`req.setTimeout(120000)`)                                                                                                                                                             |
| 연동 사용자 · 권한 | 별도 연동 사용자 없음 — Trigger 를 일으킨 사용자 권한으로 Queueable 실행 (`with sharing`)                                                                                                         |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, **TLS 없음** — 거래처 정보·Bearer 토큰이 평문 전송)                                                                                                      |

설정 저장소 `FKSM_API_KEY__c`·`FKSM_ACCESS_TOKEN__c` 는 Hierarchy Custom Setting 이며 코드가 `SELECT … LIMIT 1` 로 첫 행을 읽는다 (Org 기본값 외에 Profile/User 행이 있으면 어느 행이 읽힐지 정해지지 않음).

## 4. 필드 매핑

요청 (JSON 키 ↔ Salesforce). 값은 `JSON.serialize(Map)` 로 직렬화 — null 값도 `null` 로 실린다. Picklist 는 API 값(코드)을 그대로 보낸다. ERP 쪽 유형·필수 여부는 ERP 명세를 받지 못해 전부 확인 필요.

| #   | 상대 필드        | 유형·길이 | 필수      | Salesforce 필드 (API Name)           | 유형·길이                         | 변환 규칙                                     | 기준 |
| --- | ---------------- | --------- | --------- | ------------------------------------ | --------------------------------- | --------------------------------------------- | ---- |
| 1   | `CoCd`           | 확인 필요 | 확인 필요 | `Account.Co_Cd__c`                   | Picklist (GVS `Co_Cd`, 예 `1000`) | 그대로                                        | 운영 |
| 2   | `CRMAccountID`   | 확인 필요 | 확인 필요 | `Account.Id`                         | Id(18)                            | 그대로. 응답 처리 시 갱신 대상 키             | 운영 |
| 3   | `CustCd`         | 확인 필요 | 확인 필요 | `Account.Cust_Cd__c` (External ID)   | Text(255)                         | 그대로 (신규는 보통 null)                     | 운영 |
| 4   | `PLMID`          | 확인 필요 | 확인 필요 | `Account.PLM_Id__c`                  | Text(255)                         | 그대로                                        | 운영 |
| 5   | `CustDiv`        | 확인 필요 | 확인 필요 | `Account.Cust_Div__c`                | Picklist (GVS `Cust_Div`)         | 그대로                                        | 운영 |
| 6   | `CustType`       | 확인 필요 | 확인 필요 | `Account.Cust_Type__c`               | Picklist (GVS `Cust_Type`)        | 그대로                                        | 운영 |
| 7   | `CustCat`        | 확인 필요 | 확인 필요 | `Account.Cust_Cat__c`                | Picklist (GVS `Cust_Cat`)         | 그대로                                        | 운영 |
| 8   | `CustStatus`     | 확인 필요 | 확인 필요 | `Account.Cust_Status__c`             | Picklist (GVS `Account_Status`)   | 그대로                                        | 운영 |
| 9   | `RepCustCd`      | 확인 필요 | 확인 필요 | `Account.Rep_Cust_Cd__c`             | Text(20)                          | 그대로                                        | 운영 |
| 10  | `CustNm`         | 확인 필요 | 확인 필요 | `Account.Name`                       | Name(255)                         | 그대로                                        | 운영 |
| 11  | `CustNmOfficial` | 확인 필요 | 확인 필요 | `Account.Cust_Name_Official__c`      | Text(100)                         | 그대로                                        | 운영 |
| 12  | `CustNmEn`       | 확인 필요 | 확인 필요 | `Account.Cust_Name_English__c`       | Text(100)                         | 그대로                                        | 운영 |
| 13  | `PresidentNm`    | 확인 필요 | 확인 필요 | `Account.President_Nm__c`            | Text(100)                         | 그대로 (개인정보)                             | 운영 |
| 14  | `IndType`        | 확인 필요 | 확인 필요 | `Account.Ind_Type__c`                | Picklist (GVS `Industry_Code`)    | 그대로                                        | 운영 |
| 15  | `IndTypeDet`     | 확인 필요 | 확인 필요 | `Account.Ind_Type_Det__c`            | Picklist (GVS `Industry_Detail`)  | 그대로                                        | 운영 |
| 16  | `BizRegNo`       | 확인 필요 | 확인 필요 | `Account.Biz_Reg_No__c`              | Text(100)                         | 그대로                                        | 운영 |
| 17  | `UseCustQrcDiv`  | 확인 필요 | 확인 필요 | `Account.Use_Cust_Qrc_Div__c`        | Picklist (GVS `Use_Cust_Qrc_Div`) | 그대로                                        | 운영 |
| 18  | `Currency`       | 확인 필요 | 확인 필요 | `Account.Currency__c`                | Picklist (GVS `Currency`)         | 그대로                                        | 운영 |
| 19  | `VatType`        | 확인 필요 | 확인 필요 | `Account.Vat_Type__c`                | Picklist (GVS `Vat_Type`)         | 그대로                                        | 운영 |
| 20  | `PayUnit`        | 확인 필요 | 확인 필요 | `Account.Pay_Unit__c`                | Picklist (GVS `Payment_Unit`)     | 그대로                                        | 운영 |
| 21  | `PayCondCd`      | 확인 필요 | 확인 필요 | `Account.Pay_Cond_Cd__c`             | Picklist (GVS `Pay_Cond_Cd`)      | 그대로                                        | 운영 |
| 22  | `AssignYn`       | 확인 필요 | 확인 필요 | `Account.Assign_Yn__c`               | Picklist (GVS `Y_N`)              | 그대로                                        | 운영 |
| 23  | `BnMainCustYn`   | 확인 필요 | 확인 필요 | `Account.Bn_Main_Cust_Yn__c`         | Picklist (GVS `Y_N`)              | null 이면 `N`                                 | 운영 |
| 24  | `SaleManId`      | 확인 필요 | 확인 필요 | `Account.OwnerId` → `User.Emp_No__c` | Text(10)                          | Owner 사번. 사번이 없으면 키 자체를 넣지 않음 | 운영 |
| 25  | `SaleDeptCd`     | 확인 필요 | 확인 필요 | `Account.Sales_Dept_Cd__c`           | Text(80)                          | 그대로                                        | 운영 |
| 26  | `UseMainYn`      | 확인 필요 | 확인 필요 | `Account.Use_Main_Yn__c`             | Picklist (GVS `Y_N`)              | 그대로                                        | 운영 |
| 27  | `UseCustUseYn`   | 확인 필요 | 확인 필요 | `Account.Use_Cust_Use_Yn__c`         | Picklist (GVS `Y_N`)              | 그대로                                        | 운영 |
| 28  | `BizCatNm`       | 확인 필요 | 확인 필요 | `Account.Biz_Cat_Nm__c`              | Text(255)                         | 그대로                                        | 운영 |
| 29  | `BizType`        | 확인 필요 | 확인 필요 | `Account.Biz_Type__c`                | Picklist (GVS `Biz_Type`)         | 그대로                                        | 운영 |
| 30  | `DistType`       | 확인 필요 | 확인 필요 | `Account.Dist_Type__c`               | Picklist (GVS `Dist_Type`)        | 그대로                                        | 운영 |
| 31  | `DistTypeDet`    | 확인 필요 | 확인 필요 | `Account.Dist_Type_Det__c`           | Picklist (GVS `Dist_Type_Det`)    | 그대로                                        | 운영 |
| 32  | `CountryCd`      | 확인 필요 | 확인 필요 | `Account.Country_Cd__c`              | Picklist (GVS `Country`)          | 그대로                                        | 운영 |
| 33  | `RegionCd`       | 확인 필요 | 확인 필요 | `Account.Region_Cd__c`               | Picklist (GVS `Region_Cd`)        | 그대로                                        | 운영 |
| 34  | `ZipCd`          | 확인 필요 | 확인 필요 | `Account.Zip_Cd__c`                  | Text(20)                          | 그대로                                        | 운영 |
| 35  | `RoadAddr`       | 확인 필요 | 확인 필요 | `Account.Road_Addr__c`               | Text(255)                         | 그대로                                        | 운영 |
| 36  | `AddrDet`        | 확인 필요 | 확인 필요 | `Account.Addr_Det__c`                | Text(255)                         | 그대로                                        | 운영 |
| 37  | `EnAddr`         | 확인 필요 | 확인 필요 | `Account.En_Addr__c`                 | Text(255)                         | 그대로                                        | 운영 |
| 38  | `PhoneNo`        | 확인 필요 | 확인 필요 | `Account.Phone`                      | Phone(40)                         | 그대로                                        | 운영 |
| 39  | `FaxNo`          | 확인 필요 | 확인 필요 | `Account.Fax`                        | Fax(40)                           | 그대로                                        | 운영 |
| 40  | `RepEmail`       | 확인 필요 | 확인 필요 | `Account.Rep_Email__c`               | Email                             | 그대로                                        | 운영 |
| 41  | `WebSiteUrl`     | 확인 필요 | 확인 필요 | `Account.Website`                    | URL(255)                          | 그대로                                        | 운영 |
| 42  | `Remark`         | 확인 필요 | 확인 필요 | `Account.Description`                | Long Text(32000)                  | 그대로                                        | 운영 |
| 43  | `InDt`           | 확인 필요 | 확인 필요 | `Account.CreatedDate`                | DateTime                          | ISO-8601 UTC (`2026-12-09T01:00:00.000Z`)     | 운영 |
| 44  | `UpDt`           | 확인 필요 | 확인 필요 | `Account.LastModifiedDate`           | DateTime                          | ISO-8601 UTC                                  | 운영 |

응답 (ERP → Salesforce 반영)

| #   | 응답 키        | Salesforce 필드                               | 처리                                                     | 기준 |
| --- | -------------- | --------------------------------------------- | -------------------------------------------------------- | ---- |
| 1   | `erpAccountId` | `Account.Cust_Cd__c` (Text(255), External ID) | HTTP 200 이고 값이 있으면 `CRMAccountID` 레코드에 update | 운영 |
| 2   | `message`      | `Log__c.ErrorMessage__c`                      | 오류 응답일 때 로그 메시지로만 사용                      | 운영 |

### 4.1 코드 매핑

별도 변환표 없음. Picklist 의 API 값이 ERP 코드와 같다는 전제로 그대로 보낸다 (Global Value Set `Co_Cd`, `Cust_Div`, `Cust_Type`, `Cust_Cat`, `Account_Status`, `Industry_Code`, `Industry_Detail`, `Use_Cust_Qrc_Div`, `Currency`, `Vat_Type`, `Payment_Unit`, `Pay_Cond_Cd`, `Y_N`, `Biz_Type`, `Dist_Type`, `Dist_Type_Det`, `Country`, `Region_Cd`). ERP 코드표와 값 일치 여부는 확인 필요.

| 상대 코드 | 의미                | Salesforce 값 (API)         | 비고                                   |
| --------- | ------------------- | --------------------------- | -------------------------------------- |
| `N`       | 매출핵심거래처 아님 | `Bn_Main_Cust_Yn__c` = null | 코드에서 null → `N` 기본값             |
| (그 밖)   |                     | API 값 그대로               | ERP 가 모르는 코드 처리 방식 확인 필요 |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
{
  "CoCd": "1000",
  "CRMAccountID": "001xx000003DGb0AAG",
  "CustCd": null,
  "CustNm": "테스트상사",
  "CustNmOfficial": "(주)테스트상사",
  "CustNmEn": "TEST TRADING",
  "PresidentNm": "홍길동",
  "BizRegNo": "000-00-00000",
  "CustDiv": "C",
  "AssignYn": "Y",
  "BnMainCustYn": "N",
  "SaleManId": "E0000001",
  "SaleDeptCd": "D000",
  "CountryCd": "KR",
  "ZipCd": "00000",
  "RoadAddr": "서울시 가상구 테스트로 1",
  "PhoneNo": "02-000-0000",
  "RepEmail": "sample@example.com",
  "InDt": "2026-12-09T01:00:00.000Z",
  "UpDt": "2026-12-09T01:00:00.000Z"
}
```

응답 (정상 — 키 구성은 코드에서 읽는 키만 표시, 전체 구조 확인 필요)

```json
{ "erpAccountId": "C000000001", "message": "OK" }
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                                                                                                                                             | 근거                                   |
| -------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| 1회 건수 / 1일 건수 / 피크 | 레코드 1건 = 호출 1회. 일 건수 확인 필요                                                                                                                                                       | `TriggerHandler_Account.afterInsert()` |
| 호출 수 (일)               | 거래처 생성 수 + 401 재시도 시 토큰 발급 1회·재전송 1회                                                                                                                                        | 코드                                   |
| 응답 시간 · 타임아웃       | 타임아웃 120초                                                                                                                                                                                 | `setTimeout(120000)`                   |
| 대량 처리                  | **레코드마다 `System.enqueueJob`** — 동기 트랜잭션에서 51건 이상 한 번에 insert 하면 Queueable 한도(50) 초과로 insert 전체가 실패한다. Batch·Queueable 등 비동기 문맥에서는 1건만 enqueue 가능 | 거버너 한도 (코드 관찰)                |

## 7. 오류 처리 · 재처리

| 상황                                   | 감지                           | 처리                                                         | 재시도                      | 기록                                                | 사용자·운영 알림 |
| -------------------------------------- | ------------------------------ | ------------------------------------------------------------ | --------------------------- | --------------------------------------------------- | ---------------- |
| `FKSM_API_KEY__c` 행 없음              | 조회 0건                       | 호출 안 함, 종료                                             | 없음                        | `Log__c` Error "Endpoint를 찾을 수 없습니다."       | 없음             |
| 토큰 없음                              | `access_token__c` null         | 호출 안 함, 종료                                             | 없음                        | `Log__c` Error "Access Token을 가져올 수 없습니다." | 없음             |
| 200                                    | 상태코드                       | `Cust_Cd__c` update                                          | —                           | `Log__c` Success (요청·응답 본문 전체)              | 없음             |
| 200 후 Account update 실패             | 예외                           | 로그만                                                       | 없음                        | `Log__c` Error (className 미기재)                   | 없음             |
| 201 등 200 외 2xx                      | 상태코드                       | **오류로 처리** (`else` 분기)                                | 없음                        | `Log__c` Error                                      | 없음             |
| 401                                    | 상태코드                       | 토큰 재발급(IF-ERP-018) 후 재전송 Queueable 1분 지연 enqueue | 1회 (`MAX_RETRY_COUNT = 1`) | `Log__c` In Progress → 초과 시 Error                | 없음             |
| 4xx / 5xx                              | 상태코드                       | 로그만                                                       | 없음                        | `Log__c` Error, 응답 `message`                      | 없음             |
| 응답이 JSON 아님 (예: 게이트웨이 HTML) | `JSON.deserializeUntyped` 예외 | 상태코드 분기 전에 catch                                     | 없음                        | `Log__c` Error (예외 메시지만, 상태코드·본문 없음)  | 없음             |
| 타임아웃·연결 실패                     | `CalloutException`             | catch                                                        | 없음                        | `Log__c` Error (예외 메시지만)                      | 없음             |

- 멱등성 키: 없음. 같은 `CRMAccountID` 를 다시 보내면 ERP 가 중복 생성하는지 확인 필요.
- 재처리 방법: 코드상 수동 재전송 수단 없음. 실패 건은 `Log__c` 에서 찾아 거래처를 다시 수정(→ IF-ERP-012 PATCH)하는 방식으로 보이나 ERP 가 미등록 거래처 PATCH 를 받는지 확인 필요.
- 로그 `RequestBody__c` 에 대표자명·전화·이메일 등 거래처 전체 값이 평문으로 남는다 (CLVS 표준 "키와 오류 코드만" 과 다름).
- 사용자에게는 실패가 표시되지 않는다 (비동기).

## 8. 테스트

| 구분             | 내용                                                                          | 위치                                                                             |
| ---------------- | ----------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| 단위             | API 키 없음, 토큰 없음, 200, 401 재시도, 401 재시도 초과, 400/404/500/502/503 | `Ctr_InsertAccountQueueable_Test` (`TestAPIMockFactory`, 자체 `HttpCalloutMock`) |
| 단위 (미작성)    | 51건 이상 일괄 insert, 비동기 문맥 insert, 비 JSON 응답, 201 응답             | —                                                                                |
| SIT 연동         | 확인 필요                                                                     | `docs/test/`                                                                     |
| 상대 테스트 환경 | 확인 필요 (Sandbox 의 `FKSM_API_KEY__c.endpoint__c` 값)                       |                                                                                  |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                                                   | 담당      | 시점      |
| ---- | ------------------------------------------------------------------------------------------------------ | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                                      | 확인 필요 | 확인 필요 |
| 2    | Custom Setting `FKSM_API_KEY__c` Org 기본값 1행 (`endpoint__c`)                                        | 확인 필요 | 확인 필요 |
| 3    | Custom Setting `FKSM_ACCESS_TOKEN__c` 1행 존재 + 유효 토큰 (IF-ERP-018)                                | 확인 필요 | 확인 필요 |
| 4    | 연동 사용자 Profile 명 `Minimum Access - API Only Integrations` 유지 (제외 조건이 Profile 이름 문자열) | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                                 | 상대 | 담당      | 기한      |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------------------- | ---- | --------- | --------- |
| 1   | ERP 요청 키별 유형·길이·필수, 응답 전체 구조 (`erpAccountId` 외)                                                                                     | ERP  | 확인 필요 | 확인 필요 |
| 2   | 같은 `CRMAccountID` 재수신 시 ERP 동작 (중복 생성 / 무시)                                                                                            | ERP  | 확인 필요 | 확인 필요 |
| 3   | Picklist API 값과 ERP 코드표 일치 여부                                                                                                               | ERP  | 확인 필요 | 확인 필요 |
| 4   | 위험: `http://` 평문 전송 (거래처 정보·토큰). ADR 0004 로 1차 유지 결정                                                                              | PL   | 확인 필요 | 확인 필요 |
| 5   | 위험: 레코드마다 enqueue → 일괄 insert 51건↑ 또는 비동기 문맥 2건↑ 에서 insert 실패                                                                  | PL   | 확인 필요 | 확인 필요 |
| 6   | 위험: 실패 시 사용자 알림·재전송 수단 없음, `Cust_Cd__c` 가 비어 남음 → 이후 IF-ERP-013 프로젝트 등록이 "사용처의 ERP 거래처코드가 없습니다" 로 막힘 | PL   | 확인 필요 | 확인 필요 |
| 7   | 위험: `Log__c` 에 거래처 개인정보 평문 저장, 로그 보관 기간 미정                                                                                     | PL   | 확인 필요 | 확인 필요 |
| 8   | 201 응답을 오류로 기록하는 것이 의도인지                                                                                                             | ERP  | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
