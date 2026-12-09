# IF-ERP-007 Case Remark 전송 정의서

| 항목          | 내용                                                                                                        |
| ------------- | ----------------------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-007                                                                                                  |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                                 |
| 방향          | Outbound (Salesforce → ERP)                                                                                 |
| 상대 시스템   | FKSM ERP (CRMIF.ksm.co.kr) (담당 확인 필요)                                                                 |
| 방식          | REST (HttpRequest, JSON 단건)                                                                               |
| 실행          | 실시간(이벤트) — `Case_Remark__c` Trigger → Queueable Chain (`Que_CaseRemarkErpSync`, Remark 1건당 Job 1개) |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                                   |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                                  |

## 1. 개요

Repair/AS(Case) 의 Remark(`Case_Remark__c`, 구분 영업 `S`)를 생성·수정·삭제하면 ERP 고객불만 Remark(custclaimremark)로 보낸다 (`CRMIFFlag` `C` / `D`). ERP 가 돌려준 순번(`RemarkSeq`)을 저장한다. 상위 Case 에 ERP 요청서번호(`Repair_Req_No__c`)가 있어야 보낸다.

- 반대 방향(ERP → Salesforce Remark 수신, `Server_CaseRemark`)은 별도 Inbound 인터페이스이며 이 문서 범위가 아니다. 구분 `W`(생산) Remark 는 ERP 에서만 만들고 Salesforce 에서 생성·수정·삭제를 막는다.
- 업무 시점: Remark 저장 직후 (비동기). Case 최초 ERP 전송 성공 시(IF-ERP-005) 그때까지 쌓인 Remark 도 이어서 보낸다.

## 2. 흐름

```mermaid
sequenceDiagram
  participant T as Tri_CaseRemark / Client_Case(최초 전송)
  participant Q as Que_CaseRemarkErpSync
  participant C as Client_Case_Remark
  participant ERP as FKSM ERP
  T->>Q: enqueueJob(caseId, remarkIds, 'C' 또는 'D')
  Q->>C: requestApi(caseId, remarkIds[0], flag)
  C->>ERP: POST {endpoint__c}/api/custclaimremark
  ERP-->>C: {status, message, CRMRemarkId, RepairReqNo, RemarkSeq, timestamp}
  C->>C: 성공(C): RemarkSeq__c·syncStatus__c = 연동 성공 / 실패(C): 연동 실패
  C->>C: Log__c (Outbound API)
  Q->>Q: 401·5xx 1회 재시도 / D 최종 실패 → 알림 + undelete
  Q->>Q: 남은 remarkIds 로 다음 Job enqueue
```

| 단계 | 처리                                                                                                                                                                                   | 구현 위치 (Salesforce)                                                                  |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| 1a   | Remark insert/update → `F_Repair_Req_No__c`(= `Case__r.Repair_Req_No__c`) 있는 행만, 상위 Case 별로 enqueue (`C`). 구분 `W` 는 `addError`. 연동 사용자 Profile·`bypassErpSync` 는 제외 | `Tri_CaseRemark` → `TriggerHandler_CaseRemark.afterInsert` / `afterUpdate`              |
| 1b   | Remark delete → 구분 `W` 제외, `syncStatus__c = 연동 성공` 이었던 행은 복원 가능(`isRestorable = true`), 나머지는 복원 안 함으로 나눠 enqueue (`D`)                                    | `TriggerHandler_CaseRemark.afterDelete`                                                 |
| 1c   | Case 최초 ERP 전송 성공 시 하위 Remark 전체 enqueue (`C`)                                                                                                                              | `Client_Case.requestApi` → `Que_CaseRemarkErpSync(caseId, remarkIds, 'C')` (IF-ERP-005) |
| 2    | 목록의 첫 Remark 1건만 호출                                                                                                                                                            | `Que_CaseRemarkErpSync.execute`                                                         |
| 3    | Case·Remark 조회(`WITH USER_MODE ALL ROWS`, 삭제 행 포함), DTO 생성                                                                                                                    | `Client_Case_Remark.findCase`, `buildRequestDto`                                        |
| 4    | 엔드포인트·토큰 조회, POST                                                                                                                                                             | `Client_Case_Remark.getApiKey`, `getAccessToken`, `requestApi`                          |
| 5    | 결과 반영 (bypass 로 재전송 방지)                                                                                                                                                      | `Client_Case_Remark.updateSyncStatus` / `updateSyncStatusById`                          |
| 6    | 401 → 토큰 재발급                                                                                                                                                                      | `Ctr_GetAccessToken.getAccessToken`                                                     |
| 7    | 재시도·복원·알림, 다음 Remark 로 체이닝                                                                                                                                                | `Que_CaseRemarkErpSync.execute`                                                         |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                 |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/custclaimremark` (Hierarchy Custom Setting, `LIMIT 1`). 값은 소스에 없음 (Remote Site 로 보아 `http://CRMIF.ksm.co.kr:8080` 추정, 확인 필요) |
| HTTP 메서드        | POST (생성·수정·삭제 모두. 구분은 body `CRMIFFlag`)                                                                                                                                |
| 헤더               | `Content-Type: application/json`, `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>`                                                                                   |
| 인증               | Named Credential 없음. Custom Setting 토큰 (발급·갱신 `Ctr_GetAccessToken`, `Scheduler_AccessToken`). 비밀값은 문서에 적지 않음                                                    |
| 타임아웃           | 지정 안 함 (Apex 기본 10초)                                                                                                                                                        |
| 연동 사용자 · 권한 | Remark 를 저장·삭제한 사용자 (Queueable 실행 사용자, `with sharing`, 조회 `WITH USER_MODE`). Profile 이름 `Minimum Access - API Only Integrations` 사용자의 변경은 보내지 않음     |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, 평문)                                                                                                                                     |

## 4. 필드 매핑

요청 = `Case_Remark__c` 1건.

| #   | 상대 필드     | 유형·길이 | 필수      | Salesforce 필드 (API Name)                              | 유형·길이                                   | 변환 규칙                                                                               | 기준 |
| --- | ------------- | --------- | --------- | ------------------------------------------------------- | ------------------------------------------- | --------------------------------------------------------------------------------------- | ---- |
| 1   | `CoCd`        | 확인 필요 | 확인 필요 | (상수)                                                  | —                                           | `"1000"` 고정                                                                           | 운영 |
| 2   | `CRMRemarkId` | 확인 필요 | 확인 필요 | `Case_Remark__c.Id`                                     | Id(18)                                      | 그대로                                                                                  | 운영 |
| 3   | `RepairReqNo` | 확인 필요 | 확인 필요 | `Case.Repair_Req_No__c` (상위 `Case_Remark__c.Case__c`) | Text(255)                                   | 그대로                                                                                  | 운영 |
| 4   | `RemarkSeq`   | 확인 필요 | 확인 필요 | `Case_Remark__c.RemarkSeq__c`                           | Number(18,0)                                | 문자열, 없으면 `""` (최초 생성)                                                         | 운영 |
| 5   | `RemarkDiv`   | 확인 필요 | 확인 필요 | `Case_Remark__c.Div__c`                                 | Picklist (전역 `Case_Div`: S 영업 / W 생산) | 그대로                                                                                  | 운영 |
| 6   | `Remark`      | 확인 필요 | 확인 필요 | `Case_Remark__c.Remark__c`                              | LongTextArea(131072)                        | 그대로                                                                                  | 운영 |
| 7   | `InDeptCd`    | 확인 필요 | 확인 필요 | `Case_Remark__c.In_Dept_Cd__c`                          | Picklist (전역 `Department`)                | 비어 있으면 저장 시 소유자 `User.Department__c` 로 채움 (`beforeInsert`/`beforeUpdate`) | 운영 |
| 8   | `InId`        | 확인 필요 | 확인 필요 | `Case_Remark__c.CreatedBy.Emp_No__c`                    | Text(10)                                    | 작성자 사번                                                                             | 운영 |
| 9   | `UpId`        | 확인 필요 | 확인 필요 | `Case_Remark__c.LastModifiedBy.Emp_No__c`               | Text(10)                                    | 최종 수정자 사번                                                                        | 운영 |
| 10  | `CRMIFFlag`   | 확인 필요 | 확인 필요 | (호출 인자)                                             | —                                           | `C` / `D`                                                                               | 운영 |

### 응답 매핑

| #   | 응답 키                                      | Salesforce 필드 (API Name)     | 유형·길이                      | 변환 규칙                               | 기준 |
| --- | -------------------------------------------- | ------------------------------ | ------------------------------ | --------------------------------------- | ---- |
| 1   | `CRMRemarkId`                                | (갱신 대상 레코드 Id)          | Id                             | 응답의 Id 로 `Case_Remark__c` 를 update | 운영 |
| 2   | `RemarkSeq`                                  | `Case_Remark__c.RemarkSeq__c`  | Number(18,0)                   | `Integer.valueOf`, 없으면 null          | 운영 |
| 3   | (HTTP 2xx, `C`)                              | `Case_Remark__c.syncStatus__c` | Picklist (연동 성공/연동 실패) | `연동 성공`                             | 운영 |
| 4   | (HTTP 그 밖, `C`)                            | `Case_Remark__c.syncStatus__c` | 동일                           | `연동 실패` (요청한 Remark Id 기준)     | 운영 |
| 5   | `status`·`message`·`RepairReqNo`·`timestamp` | —                              | —                              | 파싱만, 저장 안 함                      | 운영 |

갱신은 `TriggerHandler_CaseRemark.bypassErpSync = true` 로 다시 전송되지 않게 한다. `D` 는 갱신하지 않는다.

### 4.1 코드 매핑

| 상대 코드         | 의미      | Salesforce 값 (API)                    | 비고                                                                                                |
| ----------------- | --------- | -------------------------------------- | --------------------------------------------------------------------------------------------------- |
| `CRMIFFlag` = `C` | 생성·수정 | Remark insert / update, Case 최초 전송 |                                                                                                     |
| `CRMIFFlag` = `D` | 삭제      | Remark delete                          |                                                                                                     |
| `RemarkDiv` = `S` | 영업      | `Div__c = S`                           | Salesforce 에서 만드는 값                                                                           |
| `RemarkDiv` = `W` | 생산      | `Div__c = W`                           | ERP 에서만 생성. Salesforce 생성·수정·삭제 차단 (관리자·연동 사용자 삭제는 허용, 삭제 전송은 안 함) |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
{
  "CoCd": "1000",
  "CRMRemarkId": "a0Bxx0000000001AAA",
  "RepairReqNo": "RQ-TEST-0001",
  "RemarkSeq": "",
  "RemarkDiv": "S",
  "Remark": "가상 Remark 내용",
  "InDeptCd": "D100",
  "InId": "E0001",
  "UpId": "E0001",
  "CRMIFFlag": "C"
}
```

응답 (`RemarkResponseDto` 기준)

```json
{
  "status": "200",
  "message": "OK",
  "CRMRemarkId": "a0Bxx0000000001AAA",
  "RepairReqNo": "RQ-TEST-0001",
  "RemarkSeq": "1",
  "timestamp": "2026-01-05T10:00:00"
}
```

## 6. 건수 · 주기 · 한도

| 항목                 | 값                                                                                                                                                                          | 근거                                                                |
| -------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| 1회 건수             | Remark 1건 = Queueable Job 1개 = callout 1회. N건이면 N개 Job 이 순차 체이닝                                                                                                | `Que_CaseRemarkErpSync.execute` (DML 후 callout 문제를 피하는 구조) |
| 1일 건수 / 피크      | 확인 필요 (`Log__c` ClassName=`Client_Case_Remark`)                                                                                                                         |                                                                     |
| 응답 시간 · 타임아웃 | 미지정 (기본 10초)                                                                                                                                                          |                                                                     |
| 대량 처리            | 상위 Case 마다 Job 1개를 Trigger 에서 enqueue — 한 트랜잭션에서 여러 Case 의 Remark 를 바꾸면 Case 수만큼 enqueue (동기 컨텍스트 50개 한도, 비동기 컨텍스트에서는 1개 한도) | `TriggerHandler_CaseRemark`                                         |

## 7. 오류 처리 · 재처리

| 상황                                       | 감지                | 처리                                                                                                                 | 재시도                           | 기록                                                                 | 사용자·운영 알림        |
| ------------------------------------------ | ------------------- | -------------------------------------------------------------------------------------------------------------------- | -------------------------------- | -------------------------------------------------------------------- | ----------------------- |
| Case/Remark 없음, Endpoint·토큰 없음       | 조회 결과           | 예외 → status 400 반환                                                                                               | 없음                             | `Log__c` Error "API Exception" (설정 없음 로그는 Record Type 미지정) | 없음                    |
| 2xx                                        | HTTP 상태           | `RemarkSeq__c`·`연동 성공` 갱신 (`C`)                                                                                | —                                | `Log__c` Success                                                     | 없음                    |
| 401                                        | HTTP 상태           | 토큰 재발급, `연동 실패` (`C`)                                                                                       | 1회 재시도 (같은 목록 재enqueue) | `Log__c` Error                                                       | 없음                    |
| 400 / 기타 4xx                             | HTTP 상태           | `연동 실패` (`C`)                                                                                                    | 없음, 다음 Remark 진행           | `Log__c` Error                                                       | 없음                    |
| 5xx                                        | HTTP 상태           | `연동 실패` (`C`)                                                                                                    | 1회 재시도                       | `Log__c` Error                                                       | 없음                    |
| 타임아웃·연결 실패                         | `Exception`         | status 400 반환 → 재시도 안 함                                                                                       | 없음                             | `Log__c` Error "API Exception"                                       | 없음                    |
| 삭제(`D`) 최종 실패, 이전 상태 `연동 성공` | 결과 status `error` | Custom Notification `Common_Notification` ("Remark 삭제에 실패하여 레코드가 복원되었습니다.") 후 `Database.undelete` | —                                | 복원 실패 시 `Log__c` (Automation)                                   | Remark 소유자 인앱 알림 |
| 삭제(`D`) 최종 실패, 그 밖                 | 결과 status `error` | 복원 안 함                                                                                                           | —                                | `Log__c` Error                                                       | 없음                    |

- 멱등성 키: `CRMRemarkId` + `RemarkSeq` (최초 전송은 `RemarkSeq` 빈 값, ERP 가 순번을 매겨 돌려줌). ERP 의 upsert 기준 확인 필요.
- 재처리 방법: 수동 재전송 화면 없음. Remark 를 다시 저장하면 재전송된다 (확인 필요 — 운영 매뉴얼 반영 대상). 상태는 `Case_Remark__c.syncStatus__c` 로 확인.
- 관찰 사항 (코드 기준):
  - 성공 응답의 `CRMRemarkId` 로 update 하므로, 응답에 이 값이 없거나 다르면 update 예외 → catch 에서 status 400 "API Exception" 으로 처리된다 (ERP 는 이미 반영).
  - 401 분기는 DML 전에 토큰 재발급 callout 을 하므로 재발급이 정상 동작한다 (IF-ERP-003·005 와 다름).
  - 알림을 undelete 보다 먼저 보낸다 — 복원 실패해도 "복원되었습니다" 알림이 나간다.

## 8. 테스트

| 구분             | 내용                                                                                                                                                                                    | 위치                             |
| ---------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------- |
| 단위             | 내부 `MockSuccess`·`MockError` — upsert·delete 성공, 401, 400, 4xx, 5xx, Case 없음, API KEY·토큰 없음, Remark 없음 (13개 메서드, Assert 32)                                             | `Client_Case_Remark_Test`        |
| 단위 (Queueable) | 단건 성공, 401 재시도·재시도 초과, 500 재시도 초과, 삭제 복원·복원 실패·복원 대상 아님, 400 비재시도, 빈 목록 (10개, Assert 10). 체이닝은 `Test.isRunningTest()` 로 생략되어 검증 안 됨 | `Que_CaseRemarkErpSync_Test`     |
| 단위 (Trigger)   | enqueue 조건, 구분 W 차단, bypass, 관리자 삭제 (12개, Assert 11)                                                                                                                        | `TriggerHandler_CaseRemark_Test` |
| SIT 연동         | 확인 필요                                                                                                                                                                               | `docs/test/`                     |
| 상대 테스트 환경 | 확인 필요                                                                                                                                                                               |                                  |

## 9. 전환 (오픈)

AS-IS 운영 중이므로 현행 운영 설정을 적는다.

| 순서 | 작업                                                                                                                                                   | 담당      | 시점      |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | --------- | --------- |
| 1    | 운영 설정 (현행): Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                                                                    | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): `FKSM_API_KEY__c` (endpoint__c 등)·`FKSM_ACCESS_TOKEN__c` 레코드                                                                     | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `Scheduler_AccessToken` 스케줄 등록                                                                                                  | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): Custom Notification Type `Common_Notification` 존재                                                                                  | 확인 필요 | 확인 필요 |
| 5    | 운영 설정 (현행): ERP → Salesforce 연동 사용자 Profile 이름이 `Minimum Access - API Only Integrations` 인지 (아니면 수신한 Remark 를 다시 ERP 로 보냄) | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                        | 상대   | 담당      | 기한 |
| --- | --------------------------------------------------------------------------------------------------------------------------- | ------ | --------- | ---- |
| 1   | ERP 쪽 필드 유형·길이·필수, 응답 전체 구조 (`CRMRemarkId` 를 항상 돌려주는지)                                               | ERP    | 확인 필요 |      |
| 2   | ERP 의 Remark upsert 기준 (`CRMRemarkId` / `RepairReqNo`+`RemarkSeq`)                                                       | ERP    | 확인 필요 |      |
| 3   | 상위 Case 에 요청서번호가 없을 때 저장한 Remark 는 Case 최초 전송 때만 보내짐 — 최초 전송 이후 실패한 Remark 의 재전송 방법 | PL     | 확인 필요 |      |
| 4   | 이전 상태가 `연동 성공` 이 아닌 Remark 삭제 실패 시 복원 안 함 — ERP 에 남는 데이터 정리 방법                               | ERP·PL | 확인 필요 |      |
| 5   | Profile 이름 비교 (`시스템 관리자`, `Minimum Access - API Only Integrations`) 가 운영 Profile 이름과 맞는지                 | PL     | 확인 필요 |      |
| 6   | Endpoint·토큰 없음 로그가 Record Type 없이 생성됨 (`getApiKey`·`getAccessToken`)                                            | 개발   | 확인 필요 |      |
| 7   | `http://` 평문 전송, Remark 본문이 `Log__c` 에 저장됨                                                                       | PL     | 확인 필요 |      |
| 8   | 1일 전송 건수                                                                                                               | PL     | 확인 필요 |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
