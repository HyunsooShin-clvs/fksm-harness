# IF-ERP-013 프로젝트 등록 정의서

| 항목          | 내용                                                                                   |
| ------------- | -------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-013                                                                             |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                            |
| 방향          | Outbound (Salesforce → ERP)                                                            |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)                                   |
| 방식          | REST (JSON, `HttpRequest`)                                                             |
| 실행          | 실시간 — Trigger(`Tri_Project` after insert) → Queueable(`Ctr_InsertProjectQueueable`) |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                          |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                              |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                             |

## 1. 개요

프로젝트(`Project__c`)가 생성되면 ERP 프로젝트 등록 정보를 ERP 중계서버로 보낸다. ERP 전송 대상이 아닌 프로젝트(`IsErpCode_Yn__c = N`, `Project_Type__c = 수처리`, 사용처 거래처 `Is_Exception_Project_Integration__c = true`)는 보내지 않는다. 사용처(`Use_Cust__c`)의 ERP 거래처코드·사용처관할지가 없으면 **프로젝트 저장 자체를 막는다** (Trigger `addError`). 응답의 ERP 프로젝트코드(`ProjectCd`)를 되쓰는 코드는 주석 처리되어 현재 반영하지 않는다.

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자
  participant SF as Salesforce (Trigger)
  participant Q as Ctr_InsertProjectQueueable
  participant ERP as FKSM ERP
  U->>SF: Project__c insert
  SF->>SF: 대상 여부·사용처 ERP 코드 검사 (없으면 addError)
  SF->>Q: System.enqueueJob (레코드당 1건)
  Q->>ERP: POST {endpoint}/api/project (Bearer 토큰)
  ERP-->>Q: 200/201
  Q->>SF: Log__c (Outbound API)
  Q->>SF: Project_Cd__c 비어 있으면 필드 변경 없는 update (아래 참고)
  alt 401
    Q->>ERP: POST /auth/token (IF-ERP-018)
    Q->>Q: 재시도 Queueable 1회 enqueue (지연 1분)
  end
```

| 단계 | 처리                                                                                                                                                                             | 구현 위치 (Salesforce)                     |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------ |
| 1    | `TriggerHelper_Project.isAfterUpdateRunning`(static, 기본 true) 이 true 일 때만 Handler 실행                                                                                     | `Tri_Project` (after insert, after update) |
| 2    | 대상 프로젝트 재조회, 사용처 Account·수정자 User 일괄 조회                                                                                                                       | `TriggerHandler_Project.afterInsert()`     |
| 3    | 수정자(LastModifiedById) Profile `Minimum Access - API Only Integrations` 이면 제외(`continue`)                                                                                  | 〃                                         |
| 4    | `IsErpCode_Yn__c == 'N'` 또는 `Project_Type__c == '수처리'` 또는 사용처 `Is_Exception_Project_Integration__c` 이면 **`break`** — 같은 트랜잭션의 나머지 프로젝트도 전송하지 않음 | 〃                                         |
| 5    | 사용처 `Cust_Cd__c`·`Use_Cust_Qrc_Div__c` 를 레코드마다 SOQL 로 조회, 없으면 `addError` (저장 실패)                                                                              | 〃                                         |
| 6    | 페이로드 작성 후 `System.enqueueJob(new Ctr_InsertProjectQueueable(projectData))`                                                                                                | 〃                                         |
| 7    | `FKSM_API_KEY__c.endpoint__c` + `/api/project` (행이 없으면 `http://` 만으로 호출 시도), 토큰 조회 후 POST                                                                       | `Ctr_InsertProjectQueueable.execute()`     |
| 8    | 200/201: 로그 후 `Project_Cd__c` 가 비어 있으면 `update projectToUpdate` — 값 대입 줄이 주석이라 **필드 변경 없는 update**                                                       | 〃                                         |
| 9    | 401: `Ctr_GetAccessToken.getAccessToken()` 후 재시도 Queueable 1분 지연 enqueue (최대 1회)                                                                                       | 〃                                         |

단계 8 관찰: 필드 변경 없는 update 도 `Tri_Project` after update 를 실행하므로, Queueable 트랜잭션 안에서 `TriggerHandler_Project.afterUpdate()` → `Ctr_UpdateProjectQueueableV2`(IF-ERP-014)가 enqueue 되어 **등록 직후 같은 프로젝트가 한 번 더 POST** 되는 것으로 보인다. 실제 발생 여부는 `Log__c` 로 확인 필요.

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                     |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/project`. Named Credential 없음. API 키 행이 없으면 `http://` (잘못된 URL) 로 호출 → 예외 로그                   |
| HTTP 메서드        | POST                                                                                                                                                   |
| Content-Type       | `application/json`                                                                                                                                     |
| 인증               | `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (IF-ERP-018, 값은 문서에 적지 않음). 토큰이 null 이어도 검사 없이 `Bearer null` 로 호출 |
| 타임아웃           | 120,000 ms                                                                                                                                             |
| 연동 사용자 · 권한 | 없음 — 저장한 사용자 권한으로 실행 (`with sharing`)                                                                                                    |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`, **TLS 없음**)                                                                             |

## 4. 필드 매핑

요청. `JSON.serialize(Map)` — null 도 `null` 로 실림. ERP 쪽 유형·필수는 명세 미확보로 확인 필요.

| #   | 상대 필드            | 유형·길이 | 필수                          | Salesforce 필드 (API Name)                               | 유형·길이                                 | 변환 규칙                                        | 기준 |
| --- | -------------------- | --------- | ----------------------------- | -------------------------------------------------------- | ----------------------------------------- | ------------------------------------------------ | ---- |
| 1   | `CoCd`               | 확인 필요 | 확인 필요                     | `Project__c.Co_Cd__c`                                    | Picklist (GVS `Co_Cd`)                    | 그대로                                           | 운영 |
| 2   | `CRMProjectID`       | 확인 필요 | 확인 필요                     | `Project__c.Id`                                          | Id(18)                                    | 그대로                                           | 운영 |
| 3   | `ProjectNm`          | 확인 필요 | 확인 필요                     | `Project__c.Name`                                        | Text(80)                                  | 그대로                                           | 운영 |
| 4   | `UseCust`            | 확인 필요 | 확인 필요 (SF 에서 필수 강제) | `Project__c.Use_Cust__c` → `Account.Cust_Cd__c`          | Text(255)                                 | 사용처 거래처의 ERP 거래처코드. 없으면 저장 차단 | 운영 |
| 5   | `UseCustQrcDiv`      | 확인 필요 | 확인 필요 (SF 에서 필수 강제) | `Project__c.Use_Cust__c` → `Account.Use_Cust_Qrc_Div__c` | Picklist (GVS `Use_Cust_Qrc_Div`)         | 그대로. 없으면 저장 차단                         | 운영 |
| 6   | `InDt`               | 확인 필요 | 확인 필요                     | `Project__c.CreatedDate`                                 | DateTime                                  | ISO-8601 UTC                                     | 운영 |
| 7   | `UpDt`               | 확인 필요 | 확인 필요                     | `Project__c.LastModifiedDate`                            | DateTime                                  | ISO-8601 UTC                                     | 운영 |
| 8   | `CRMProjectNo`       | 확인 필요 | 확인 필요                     | `Project__c.Project_No__c`                               | Auto Number (`P{YY}-{0000}`)              | 그대로                                           | 운영 |
| 9   | `ProjectStNm`        | 확인 필요 | 확인 필요                     | `Project__c.Project_St_Nm__c`                            | Text(100)                                 | 그대로                                           | 운영 |
| 10  | `SpareExpCost`       | 확인 필요 | 확인 필요                     | `Project__c.Spare_Exp_Cost__c`                           | Number(18,4)                              | 숫자                                             | 운영 |
| 11  | `SpareYear`          | 확인 필요 | 확인 필요                     | `Project__c.Spare_Year__c`                               | Date                                      | `YYYY-MM-DD`                                     | 운영 |
| 12  | `ExpSoAmt`           | 확인 필요 | 확인 필요                     | `Project__c.Exp_So_Amt__c`                               | Currency(18,4)                            | 숫자                                             | 운영 |
| 13  | `FlsCompensationAmt` | 확인 필요 | 확인 필요                     | `Project__c.Flowserve_Compensation_Amount__c`            | Currency(18,0)                            | 숫자                                             | 운영 |
| 14  | `ContributionProfit` | 확인 필요 | 확인 필요                     | `Project__c.Contribution_Profit__c`                      | Currency(18,4)                            | 숫자                                             | 운영 |
| 15  | `TotSalesProfit`     | 확인 필요 | 확인 필요                     | `Project__c.Total_Sales_Profit__c`                       | Currency(18,4)                            | 숫자                                             | 운영 |
| 16  | `ConstructionPeriod` | 확인 필요 | 확인 필요                     | `Project__c.Construction_Period__c`                      | Text(255)                                 | 그대로                                           | 운영 |
| 17  | `AmEstimatePeriod`   | 확인 필요 | 확인 필요                     | `Project__c.AM_Estimated_Period__c`                      | Text(255)                                 | 그대로                                           | 운영 |
| 18  | `SalesOem`           | 확인 필요 | 확인 필요                     | `Project__c.Sales_Oem__c`                                | Text(255)                                 | 그대로                                           | 운영 |
| 19  | `OperationDt`        | 확인 필요 | 확인 필요                     | `Project__c.Operating_Dt__c`                             | Date                                      | `YYYY-MM-DD`                                     | 운영 |
| 20  | `AssignYn`           | 확인 필요 | 확인 필요                     | `Project__c.Assign_Yn__c`                                | Picklist (GVS `Y_N`)                      | 그대로                                           | 운영 |
| 21  | `UseYn`              | 확인 필요 | 확인 필요                     | `Project__c.Use_Yn__c`                                   | Picklist (GVS `Y_N`)                      | 그대로                                           | 운영 |
| 22  | `ProfitabilityYn`    | 확인 필요 | 확인 필요                     | `Project__c.Profitability_Yn__c`                         | Picklist (GVS `Profitability`)            | 그대로                                           | 운영 |
| 23  | `SpecialMarginYn`    | 확인 필요 | 확인 필요                     | `Project__c.Special_Margin_Yn__c`                        | Picklist (GVS `Y_N`)                      | 그대로                                           | 운영 |
| 24  | `Purpose`            | 확인 필요 | 확인 필요                     | `Project__c.Purpose__c`                                  | Picklist (로컬 값 `S`·`Q`·`E` 등)         | 그대로                                           | 운영 |
| 25  | `Remark`             | 확인 필요 | 확인 필요                     | `Project__c.Remark__c`                                   | Long Text(32768)                          | 그대로                                           | 운영 |
| 26  | `InId`               | 확인 필요 | 확인 필요                     | `Project__c.F_Creator_Emp_No__c`                         | Formula Text (`Owner:User.Emp_No__c`)     | 그대로 — 이름은 생성자지만 **소유자 사번**       | 운영 |
| 27  | `UpId`               | 확인 필요 | 확인 필요                     | `Project__c.F_Modifier_Emp_No__c`                        | Formula Text (`LastModifiedBy.Emp_No__c`) | 그대로                                           | 운영 |

응답 (ERP → Salesforce 반영)

| #   | 응답 키     | Salesforce 필드                                     | 처리                                                                                     | 기준 |
| --- | ----------- | --------------------------------------------------- | ---------------------------------------------------------------------------------------- | ---- |
| 1   | `ProjectCd` | `Project__c.Project_Cd__c` (Text(100), External ID) | **현재 반영 안 함** — 반영 코드 주석 처리. `Project_Cd__c` 를 채우는 다른 경로 확인 필요 | 운영 |

전송 제외 조건 (Salesforce 판단)

| 조건                      | 필드                                                                                                     | 동작       |
| ------------------------- | -------------------------------------------------------------------------------------------------------- | ---------- |
| ERP 코드 등록 대상 아님   | `Project__c.IsErpCode_Yn__c = 'N'`                                                                       | `break`    |
| 수처리 프로젝트           | `Project__c.Project_Type__c = '수처리'` (정확히 일치. `수처리/Global`·`수처리/Local` 값은 제외되지 않음) | `break`    |
| 사용처가 연동 제외 거래처 | `Account.Is_Exception_Project_Integration__c = true`                                                     | `break`    |
| 연동 사용자 저장          | 수정자 Profile `Minimum Access - API Only Integrations`                                                  | `continue` |

### 4.1 코드 매핑

변환표 없음. Picklist API 값을 그대로 보낸다 (`Co_Cd`, `Use_Cust_Qrc_Div`, `Y_N`, `Profitability`, `Purpose__c` 로컬 값). ERP 코드표 일치 여부 확인 필요.

| 상대 코드 | 의미 | Salesforce 값 (API) | 비고      |
| --------- | ---- | ------------------- | --------- |
| (전체)    |      | API 값 그대로       | 확인 필요 |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
{
  "CoCd": "1000",
  "CRMProjectID": "a0Bxx0000001AbCEAU",
  "ProjectNm": "테스트 플랜트 신설",
  "UseCust": "C000000001",
  "UseCustQrcDiv": "A",
  "InDt": "2026-12-09T01:00:00.000Z",
  "UpDt": "2026-12-09T01:00:00.000Z",
  "CRMProjectNo": "P26-0001",
  "ProjectStNm": "TEST-PLANT",
  "SpareExpCost": 1000000.0,
  "SpareYear": "2028-12-31",
  "ExpSoAmt": 50000000.0,
  "FlsCompensationAmt": null,
  "ContributionProfit": null,
  "TotSalesProfit": null,
  "ConstructionPeriod": "2027.01~2027.12",
  "AmEstimatePeriod": null,
  "SalesOem": null,
  "OperationDt": null,
  "AssignYn": "N",
  "UseYn": "Y",
  "ProfitabilityYn": null,
  "SpecialMarginYn": "N",
  "Purpose": "S",
  "Remark": null,
  "InId": "E0000001",
  "UpId": "E0000001"
}
```

응답 (테스트 Mock 기준 — 실제 구조 확인 필요)

```json
{ "status": "200", "ProjectCd": "PRJ0000001" }
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                                                                                                         | 근거                    |
| -------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| 1회 건수 / 1일 건수 / 피크 | 프로젝트 1건 = 호출 1회 (+ 단계 8 관찰대로면 IF-ERP-014 1회 추가). 일 건수 확인 필요                                                                       | 코드                    |
| 호출 수 (일)               | 확인 필요                                                                                                                                                  |                         |
| 응답 시간 · 타임아웃       | 120초                                                                                                                                                      | `setTimeout(120000)`    |
| 대량 처리                  | 레코드마다 SOQL 2회 + enqueue 1회 — 동기 51건↑(Queueable 한도), 50건↑(SOQL 100 한도에 근접) 일괄 insert 시 실패 가능. 비동기 문맥에서는 1건만 enqueue 가능 | 거버너 한도 (코드 관찰) |

## 7. 오류 처리 · 재처리

| 상황                                     | 감지               | 처리                                                             | 재시도 | 기록                                                  | 사용자·운영 알림                                                               |
| ---------------------------------------- | ------------------ | ---------------------------------------------------------------- | ------ | ----------------------------------------------------- | ------------------------------------------------------------------------------ |
| 사용처 없음 / 사용처 ERP 거래처코드 없음 | Trigger 검사       | `addError` → 저장 실패                                           | —      | 없음                                                  | 화면 오류 "사용처의 ERP 거래처코드가 없습니다. ERP 거래처코드를 확인해주세요." |
| 사용처관할지 없음                        | Trigger 검사       | `addError` → 저장 실패                                           | —      | 없음                                                  | 화면 오류 "사용처의 사용처 관할지가 없습니다. 사용처 관할지를 확인해주세요."   |
| API 키 행 없음                           | `endpoint__c` null | `http://` 로 호출 시도 → 예외                                    | 없음   | `Log__c` Error (예외 메시지)                          | 없음                                                                           |
| 토큰 없음                                | 검사 없음          | `Bearer null` 로 호출 → 401 예상 → 재발급·재시도                 | 1회    | `Log__c`                                              | 없음                                                                           |
| 200 / 201                                | 상태코드           | 로그, 필드 변경 없는 update                                      | —      | `Log__c` Success (`RelatedRecordId__c` = 프로젝트 Id) | 없음                                                                           |
| 401                                      | 상태코드           | 토큰 재발급 후 재시도 Queueable 1분 지연. 재발급 중 예외면 Error | 1회    | `Log__c` In Progress → Error                          | 없음                                                                           |
| 그 밖의 상태코드                         | 상태코드           | 로그만 ("API 호출 실패: Status Code n")                          | 없음   | `Log__c` Error                                        | 없음                                                                           |
| 타임아웃·연결 실패                       | 예외               | catch                                                            | 없음   | `Log__c` Error                                        | 없음                                                                           |

- 멱등성 키: `CRMProjectID` 로 보이나 ERP 의 중복 처리 방식 확인 필요 (IF-ERP-014 도 같은 POST 경로를 쓰므로 ERP 가 upsert 로 처리하는 것으로 추정).
- 재처리 방법: 수동 재전송 수단 없음. 프로젝트를 다시 저장하면 IF-ERP-014 로 재전송된다.
- 로그에 요청 본문 전체 평문 저장.

## 8. 테스트

| 구분             | 내용                                                                                                                      | 위치                                                       |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------- |
| 단위             | API 키 없음, 토큰 없음, 200, 401 재시도/초과, 400, 500                                                                    | `Ctr_InsertProjectQueueable_Test` (자체 `HttpCalloutMock`) |
| 단위 (미작성)    | 제외 조건별(`IsErpCode_Yn__c`·수처리·연동 제외 거래처), `break` 로 인한 다건 누락, 사용처 코드 없음 addError, 일괄 insert | —                                                          |
| SIT 연동         | 확인 필요                                                                                                                 | `docs/test/`                                               |
| 상대 테스트 환경 | 확인 필요                                                                                                                 |                                                            |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                          | 담당      | 시점      |
| ---- | ----------------------------------------------------------------------------- | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` 활성                                             | 확인 필요 | 확인 필요 |
| 2    | `FKSM_API_KEY__c.endpoint__c`, `FKSM_ACCESS_TOKEN__c` 행 (IF-ERP-018)         | 확인 필요 | 확인 필요 |
| 3    | 사용처 거래처의 `Cust_Cd__c`(IF-ERP-011 결과)·`Use_Cust_Qrc_Div__c` 선행 입력 | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                 | 상대    | 담당      | 기한      |
| --- | ------------------------------------------------------------------------------------ | ------- | --------- | --------- |
| 1   | ERP 요청 키 유형·필수, 응답 구조 (`ProjectCd` 포함 여부)                             | ERP     | 확인 필요 | 확인 필요 |
| 2   | `Project_Cd__c` 응답 반영을 주석 처리한 이유와 현재 `Project_Cd__c` 채우는 경로      | PL      | 확인 필요 | 확인 필요 |
| 3   | 등록 직후 필드 변경 없는 update 로 IF-ERP-014 가 한 번 더 호출되는지 (`Log__c` 확인) | PL      | 확인 필요 | 확인 필요 |
| 4   | 위험: 제외 조건에서 `continue` 가 아닌 `break` — 다건 저장 시 뒤 레코드 전송 누락    | PL      | 확인 필요 | 확인 필요 |
| 5   | `Project_Type__c` 값 `수처리/Global`·`수처리/Local` 도 제외 대상인지                 | PL·고객 | 확인 필요 | 확인 필요 |
| 6   | `InId` 가 생성자가 아닌 소유자 사번인 것이 의도인지                                  | ERP     | 확인 필요 | 확인 필요 |
| 7   | 위험: `http://` 평문, 토큰 null 검사 없음, 레코드별 SOQL·enqueue 한도                | PL      | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
