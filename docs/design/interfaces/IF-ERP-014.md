# IF-ERP-014 프로젝트 수정 정의서

| 항목          | 내용                                                                                     |
| ------------- | ---------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-014                                                                               |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                              |
| 방향          | Outbound (Salesforce → ERP)                                                              |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)                                     |
| 방식          | REST (JSON, `HttpRequest`)                                                               |
| 실행          | 실시간 — Trigger(`Tri_Project` after update) → Queueable(`Ctr_UpdateProjectQueueableV2`) |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                            |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                               |

## 1. 개요

프로젝트(`Project__c`)가 수정될 때마다 IF-ERP-013 과 같은 페이로드를 ERP 중계서버로 보낸다. **등록과 같은 경로·메서드(POST `/api/project`)** 를 쓰며, ERP 가 `CRMProjectID` 로 신규/수정을 가르는 것으로 추정한다 (확인 필요). 변경 필드를 따지지 않고 모든 update 에서 보낸다. 제외 조건·사용처 검사(`addError`)는 IF-ERP-013 과 같다. 응답은 Salesforce 에 반영하지 않는다.

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자/자동화
  participant SF as Salesforce (Trigger)
  participant Q as Ctr_UpdateProjectQueueableV2
  participant ERP as FKSM ERP
  U->>SF: Project__c update
  SF->>SF: 대상 여부·사용처 ERP 코드 검사 (없으면 addError)
  SF->>Q: System.enqueueJob (레코드당 1건)
  Q->>Q: TriggerHelper_Project.isAfterUpdateRunning = false
  Q->>ERP: POST {endpoint}/api/project (Bearer 토큰)
  ERP-->>Q: 200/201
  Q->>SF: Log__c (Outbound API)
  alt 401
    Q->>ERP: POST /auth/token (IF-ERP-018)
    Q->>Q: 재시도 Queueable 1회 enqueue (지연 1분)
  end
```

| 단계 | 처리                                                                                                                                              | 구현 위치 (Salesforce)                   |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------- |
| 1    | `TriggerHelper_Project.isAfterUpdateRunning` 이 true 일 때만 Handler 실행                                                                         | `Tri_Project`                            |
| 2    | 사용처 Account·수정자 User 일괄 조회 (프로젝트는 재조회하지 않고 `Trigger.new` 값 사용)                                                           | `TriggerHandler_Project.afterUpdate()`   |
| 3    | 수정자 Profile `Minimum Access - API Only Integrations` 이면 `continue`                                                                           | 〃                                       |
| 4    | `IsErpCode_Yn__c == 'N'` / `Project_Type__c == '수처리'` / 사용처 `Is_Exception_Project_Integration__c` 이면 **`break`** (나머지 레코드도 미전송) | 〃                                       |
| 5    | 사용처 `Cust_Cd__c`·`Use_Cust_Qrc_Div__c` 레코드별 SOQL, 없으면 `addError`                                                                        | 〃                                       |
| 6    | `System.enqueueJob(new Ctr_UpdateProjectQueueableV2(projectData))`                                                                                | 〃                                       |
| 7    | Queueable 시작 시 `isAfterUpdateRunning = false` (이 트랜잭션 안의 Project update 가 다시 전송되지 않게)                                          | `Ctr_UpdateProjectQueueableV2.execute()` |
| 8    | 엔드포인트·토큰 조회 후 POST. 200/201 이면 로그만 (`Project_Cd__c` 반영 코드는 주석)                                                              | 〃                                       |
| 9    | 401: `Ctr_GetAccessToken.getAccessToken()` 후 재시도 Queueable 1분 지연 enqueue (최대 1회)                                                        | 〃                                       |

호출 원인 참고: IF-ERP-013 Queueable(`Ctr_InsertProjectQueueable`)이 성공 후 `Project_Cd__c` 가 비어 있으면 필드 변경 없는 update 를 하므로, 신규 프로젝트도 등록 직후 이 인터페이스로 한 번 더 전송되는 것으로 보인다 (확인 필요).

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                 |
| ------------------ | ------------------------------------------------------------------------------------------------------------------ |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/project` (IF-ERP-013 과 같음). 행이 없으면 `http://` 로 호출 시도            |
| HTTP 메서드        | POST (수정인데 PUT/PATCH 아님)                                                                                     |
| Content-Type       | `application/json`                                                                                                 |
| 인증               | `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (IF-ERP-018, 값은 문서에 적지 않음). null 검사 없음 |
| 타임아웃           | 120,000 ms                                                                                                         |
| 연동 사용자 · 권한 | 없음 — 수정한 사용자 권한으로 실행 (`with sharing`)                                                                |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`, **TLS 없음**)                                         |

## 4. 필드 매핑

요청 키 27개와 변환 규칙은 **IF-ERP-013 §4 와 같다** (키 구성 동일, 순서만 다름). 차이점만 적는다.

| #    | 상대 필드             | 유형·길이 | 필수      | Salesforce 필드 (API Name)                                     | 유형·길이    | 변환 규칙                             | 기준 |
| ---- | --------------------- | --------- | --------- | -------------------------------------------------------------- | ------------ | ------------------------------------- | ---- |
| 1    | `CRMProjectID`        | 확인 필요 | 확인 필요 | `Project__c.Id`                                                | Id(18)       | 그대로 — ERP 수정 대상 식별 키로 추정 | 운영 |
| 2    | `UpDt`                | 확인 필요 | 확인 필요 | `Project__c.LastModifiedDate` (`Trigger.new`)                  | DateTime     | ISO-8601 UTC                          | 운영 |
| 3    | `UpId`                | 확인 필요 | 확인 필요 | `Project__c.F_Modifier_Emp_No__c` (`LastModifiedBy.Emp_No__c`) | Formula Text | 그대로                                | 운영 |
| 4~27 | IF-ERP-013 §4 와 같음 |           |           |                                                                |              |                                       | 운영 |

응답: 반영 필드 없음 (`ProjectCd` → `Project_Cd__c` 코드는 주석 처리, 조회만 하고 update 하지 않음).

### 4.1 코드 매핑

IF-ERP-013 §4.1 과 같다 (Picklist API 값 그대로).

## 5. 페이로드 예시 (가상 데이터)

요청 (IF-ERP-013 과 같은 구조, 일부 생략)

```json
{
  "CoCd": "1000",
  "CRMProjectID": "a0Bxx0000001AbCEAU",
  "ProjectNm": "테스트 플랜트 신설 (변경)",
  "UseCust": "C000000001",
  "UseCustQrcDiv": "A",
  "CRMProjectNo": "P26-0001",
  "ExpSoAmt": 60000000.0,
  "UseYn": "Y",
  "InDt": "2026-12-09T01:00:00.000Z",
  "UpDt": "2026-12-09T05:00:00.000Z",
  "InId": "E0000001",
  "UpId": "E0000002"
}
```

응답 (실제 구조 확인 필요)

```json
{ "status": "200", "ProjectCd": "PRJ0000001" }
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                                                                    | 근거                    |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| 1회 건수 / 1일 건수 / 피크 | 프로젝트 update 1건 = 호출 1회. 변경 필드 무관. 일 건수 확인 필요 (`Log__c` ClassName `Ctr_UpdateProjectQueueableV2`) | 코드                    |
| 호출 수 (일)               | 확인 필요                                                                                                             |                         |
| 응답 시간 · 타임아웃       | 120초                                                                                                                 | `setTimeout(120000)`    |
| 대량 처리                  | 레코드별 SOQL 2회 + enqueue 1회 — 일괄 update 51건↑ 또는 비동기 문맥 2건↑ 에서 update 실패 가능                       | 거버너 한도 (코드 관찰) |

## 7. 오류 처리 · 재처리

| 상황                                | 감지         | 처리                                                 | 재시도       | 기록                                            | 사용자·운영 알림                       |
| ----------------------------------- | ------------ | ---------------------------------------------------- | ------------ | ----------------------------------------------- | -------------------------------------- |
| 사용처 ERP 거래처코드 / 관할지 없음 | Trigger 검사 | `addError` → 수정 저장 실패                          | —            | 없음                                            | 화면 오류 (IF-ERP-013 §7 과 같은 문구) |
| API 키 행 없음 / 토큰 없음          | 검사 없음    | `http://` 또는 `Bearer null` 로 호출 → 예외 또는 401 | 401 이면 1회 | `Log__c` Error                                  | 없음                                   |
| 200 / 201                           | 상태코드     | 로그만                                               | —            | `Log__c` Success                                | 없음                                   |
| 401                                 | 상태코드     | 토큰 재발급 후 재시도 Queueable 1분 지연             | 1회          | `Log__c` In Progress → Error                    | 없음                                   |
| 그 밖의 상태코드                    | 상태코드     | 로그만                                               | 없음         | `Log__c` Error ("API 호출 실패: Status Code n") | 없음                                   |
| 타임아웃·연결 실패                  | 예외         | catch                                                | 없음         | `Log__c` Error                                  | 없음                                   |

- 멱등성: 전체 값 POST 라 같은 요청 반복은 같은 결과로 보인다. Queueable 실행 순서가 바뀌면 이전 값이 ERP 에 남을 수 있음 (`UpDt` 비교 여부 확인 필요).
- 재처리 방법: 수동 재전송 수단 없음. 프로젝트를 다시 저장하면 재전송.
- 사용처 거래처의 ERP 코드가 지워지면 해당 프로젝트는 어떤 필드도 수정할 수 없게 된다 (`addError`).

## 8. 테스트

| 구분             | 내용                                                     | 위치                                                         |
| ---------------- | -------------------------------------------------------- | ------------------------------------------------------------ |
| 단위             | API 키 없음, 토큰 없음, 200, 401 재시도/초과, 400, 500   | `Ctr_UpdateProjectQueueableV2_Test` (자체 `HttpCalloutMock`) |
| 단위 (미작성)    | 제외 조건·`break` 다건, 일괄 update, 등록 직후 중복 전송 | —                                                            |
| SIT 연동         | 확인 필요                                                | `docs/test/`                                                 |
| 상대 테스트 환경 | 확인 필요                                                |                                                              |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                                                                   | 담당      | 시점      |
| ---- | ---------------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` 활성                                                                                      | 확인 필요 | 확인 필요 |
| 2    | `FKSM_API_KEY__c.endpoint__c`, `FKSM_ACCESS_TOKEN__c` 행 (IF-ERP-018)                                                  | 확인 필요 | 확인 필요 |
| 3    | 데이터 이관·대량 수정 시 Trigger 우회 (`TriggerHandler.bypass('TriggerHandler_Project')` 또는 API Only Profile 사용자) | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                         | 상대   | 담당      | 기한      |
| --- | -------------------------------------------------------------------------------------------- | ------ | --------- | --------- |
| 1   | 등록·수정이 같은 POST 경로 — ERP 가 `CRMProjectID` 로 upsert 하는지                          | ERP    | 확인 필요 | 확인 필요 |
| 2   | 변경 필드 무관 전송이 의도인지 (호출량)                                                      | PL·ERP | 확인 필요 | 확인 필요 |
| 3   | 위험: 제외 조건 `break` 로 다건 수정 시 뒤 레코드 누락                                       | PL     | 확인 필요 | 확인 필요 |
| 4   | 위험: `http://` 평문, 토큰 null 검사 없음, 레코드별 SOQL·enqueue 한도                        | PL     | 확인 필요 | 확인 필요 |
| 5   | 클래스 이름 `V2` — 이전 버전(`Ctr_UpdateProjectQueueable`)은 소스에 없음. 운영 Org 잔존 여부 | PL     | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
