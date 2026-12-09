# IF-ERP-012 거래처 수정 정의서

| 항목          | 내용                                                                                   |
| ------------- | -------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-012                                                                             |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                            |
| 방향          | Outbound (Salesforce → ERP)                                                            |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)                                   |
| 방식          | REST (JSON, `HttpRequest`)                                                             |
| 실행          | 실시간 — Trigger(`Tri_Account` after update) → Queueable(`Ctr_UpdateAccountQueueable`) |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                          |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                              |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                             |

## 1. 개요

거래처(Account)가 수정될 때마다 거래처 정보 전체를 ERP 중계서버에 PATCH 로 보내 ERP 거래처를 갱신한다. **변경 필드를 따지지 않고** 모든 update 에서 보낸다. 응답 값은 Salesforce 에 되쓰지 않는다. 제외 조건: 수정자 Profile 이 `Minimum Access - API Only Integrations`, IF-ERP-011 응답 반영 중(`isUpdatingFromAPI`), Seal 집계 갱신 중(`isUpdatingFromSealCount`).

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자/자동화
  participant SF as Salesforce (Trigger)
  participant Q as Ctr_UpdateAccountQueueable
  participant ERP as FKSM ERP
  U->>SF: Account update
  SF->>Q: System.enqueueJob (레코드당 1건)
  Q->>ERP: PATCH {endpoint}/api/account (Bearer 토큰)
  ERP-->>Q: 200 { message }
  Q->>SF: Log__c (Outbound API) insert
  alt 401
    Q->>ERP: POST /auth/token (IF-ERP-018)
    Q->>Q: 재시도 Queueable 1회 enqueue (지연 1분)
  end
```

| 단계 | 처리                                                                                                                                                                                                 | 구현 위치 (Salesforce)                                 |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------ |
| 1    | Account update 후 Trigger 실행                                                                                                                                                                       | `Tri_Account` → `TriggerHandler_Account.afterUpdate()` |
| 2    | 제외: 수정자 Profile `Minimum Access - API Only Integrations` / static 플래그 `isUpdatingFromAPI`(IF-ERP-011 응답 반영) / `isUpdatingFromSealCount`(Seal 수 집계, `setUpdatingFromSealCount` 호출측) | `TriggerHandler_Account.afterUpdate()`                 |
| 3    | Account·User 재조회 후 IF-ERP-011 과 같은 키 구성의 페이로드 작성, 레코드마다 `System.enqueueJob`                                                                                                    | `TriggerHandler_Account.afterUpdate()`                 |
| 4    | `FKSM_API_KEY__c.endpoint__c` + `/api/account`, 토큰 조회 후 PATCH                                                                                                                                   | `Ctr_UpdateAccountQueueable.execute()`                 |
| 5    | 200 이면 로그만 (Salesforce 반영 없음)                                                                                                                                                               | `Ctr_UpdateAccountQueueable.execute()`                 |
| 6    | 401 이면 `Ctr_GetAccessToken.getAccessToken()` 후 재시도 Queueable 1분 지연 enqueue (최대 1회)                                                                                                       | `Ctr_UpdateAccountQueueable.execute()`                 |

호출 원인 참고: Account 에는 `Account_BeforeSave_RepCust_chk`(before save), `Account_AfterSave_RepCust_chk`·`RepCust_SealList_Update`(after save, update) Flow 가 함께 있다. After-save Flow 가 Account 를 다시 update 하면 그 레코드도 이 인터페이스로 전송된다 — 실제 건수 영향은 확인 필요.

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                             |
| ------------------ | -------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/account` (IF-ERP-011 과 같은 경로, 메서드만 다름). Named Credential 없음 |
| HTTP 메서드        | PATCH                                                                                                          |
| Content-Type       | `application/json`                                                                                             |
| 인증               | `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (IF-ERP-018, 값은 문서에 적지 않음)             |
| 타임아웃           | 120,000 ms                                                                                                     |
| 연동 사용자 · 권한 | 없음 — 수정한 사용자 권한으로 Queueable 실행 (`with sharing`)                                                  |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`, **TLS 없음**)                                     |

## 4. 필드 매핑

요청 키·변환 규칙은 **IF-ERP-011 §4 와 같다** (44개 키, `TriggerHandler_Account.afterUpdate()` 가 afterInsert 와 같은 코드로 작성). 차이점만 적는다.

| #    | 상대 필드                    | 유형·길이 | 필수      | Salesforce 필드 (API Name)         | 유형·길이 | 변환 규칙                                              | 기준 |
| ---- | ---------------------------- | --------- | --------- | ---------------------------------- | --------- | ------------------------------------------------------ | ---- |
| 1    | `CRMAccountID`               | 확인 필요 | 확인 필요 | `Account.Id`                       | Id(18)    | 그대로 — ERP 가 갱신 대상을 찾는 키로 추정 (확인 필요) | 운영 |
| 2    | `CustCd`                     | 확인 필요 | 확인 필요 | `Account.Cust_Cd__c` (External ID) | Text(255) | 그대로 — IF-ERP-011 이 실패해 비어 있으면 null 로 전송 | 운영 |
| 3    | `UpDt`                       | 확인 필요 | 확인 필요 | `Account.LastModifiedDate`         | DateTime  | ISO-8601 UTC                                           | 운영 |
| 4~44 | IF-ERP-011 §4 #1~#44 와 같음 |           |           |                                    |           |                                                        | 운영 |

응답: Salesforce 에 반영하는 필드 없음. `message` 는 오류 시 `Log__c.ErrorMessage__c` 로만 사용.

### 4.1 코드 매핑

IF-ERP-011 §4.1 과 같다 (Picklist API 값 그대로, `BnMainCustYn` null → `N`).

## 5. 페이로드 예시 (가상 데이터)

요청 (IF-ERP-011 과 같은 구조, 일부 생략)

```json
{
  "CoCd": "1000",
  "CRMAccountID": "001xx000003DGb0AAG",
  "CustCd": "C000000001",
  "CustNm": "테스트상사",
  "AssignYn": "Y",
  "BnMainCustYn": "N",
  "SaleManId": "E0000001",
  "PhoneNo": "02-000-0000",
  "InDt": "2026-12-01T01:00:00.000Z",
  "UpDt": "2026-12-09T02:30:00.000Z"
}
```

응답 (전체 구조 확인 필요)

```json
{ "message": "OK" }
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                                                                                                            | 근거                    |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| 1회 건수 / 1일 건수 / 피크 | 레코드 1건 = 호출 1회. 변경 필드 무관하게 모든 update 마다 전송. 일 건수 확인 필요 (`Log__c` ClassName = `Ctr_UpdateAccountQueueable` 건수로 산정 가능)       | 코드                    |
| 호출 수 (일)               | 거래처 update 수 + 401 재시도분                                                                                                                               | 코드                    |
| 응답 시간 · 타임아웃       | 120초                                                                                                                                                         | `setTimeout(120000)`    |
| 대량 처리                  | 레코드마다 enqueue — 동기 51건↑ 일괄 update, 비동기 문맥(Batch·Queueable) 2건↑ update 시 Queueable 한도로 **update 전체 실패**. 대량 데이터 수정·이관 시 주의 | 거버너 한도 (코드 관찰) |

## 7. 오류 처리 · 재처리

| 상황                       | 감지      | 처리                                     | 재시도 | 기록                                   | 사용자·운영 알림 |
| -------------------------- | --------- | ---------------------------------------- | ------ | -------------------------------------- | ---------------- |
| API 키 행 없음 / 토큰 없음 | 조회 결과 | 호출 안 함                               | 없음   | `Log__c` Error                         | 없음             |
| 200                        | 상태코드  | 로그만                                   | —      | `Log__c` Success (요청·응답 본문 전체) | 없음             |
| 200 외 2xx                 | 상태코드  | 오류 처리                                | 없음   | `Log__c` Error                         | 없음             |
| 401                        | 상태코드  | 토큰 재발급 후 재시도 Queueable 1분 지연 | 1회    | `Log__c` In Progress → 초과 시 Error   | 없음             |
| 4xx / 5xx                  | 상태코드  | 로그만                                   | 없음   | `Log__c` Error, 응답 `message`         | 없음             |
| 비 JSON 응답 / 타임아웃    | 예외      | catch                                    | 없음   | `Log__c` Error (예외 메시지만)         | 없음             |

- 멱등성: PATCH 전체 값 전송이라 같은 요청 반복은 같은 결과로 보인다. 순서 보장 없음 — 짧은 간격의 두 수정이 Queueable 실행 순서가 바뀌면 이전 값이 ERP 에 남을 수 있다 (`UpDt` 로 ERP 가 판별하는지 확인 필요).
- 재처리 방법: 수동 재전송 수단 없음. 거래처를 다시 저장하면 재전송된다.
- 로그에 거래처 전체 값 평문 저장.

## 8. 테스트

| 구분             | 내용                                                                                                                          | 위치                                                     |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| 단위             | API 키 없음, 토큰 없음, 200, 401 재시도/초과, 400/404/500/502/503, TriggerHandler afterUpdate, `Cust_Cd__c` 응답 반영 시 제외 | `Ctr_UpdateAccountQueueable_Test` (`TestAPIMockFactory`) |
| 단위 (미작성)    | 일괄 update 51건↑, 비동기 문맥 update, 비 JSON 응답                                                                           | —                                                        |
| SIT 연동         | 확인 필요                                                                                                                     | `docs/test/`                                             |
| 상대 테스트 환경 | 확인 필요                                                                                                                     |                                                          |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                                                                                      | 담당      | 시점      |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` 활성                                                                                                         | 확인 필요 | 확인 필요 |
| 2    | `FKSM_API_KEY__c.endpoint__c`, `FKSM_ACCESS_TOKEN__c` 행 (IF-ERP-018)                                                                     | 확인 필요 | 확인 필요 |
| 3    | 연동 사용자 Profile 명 `Minimum Access - API Only Integrations` 유지                                                                      | 확인 필요 | 확인 필요 |
| 4    | 데이터 이관·대량 수정 시 Trigger 우회 방법 (고객사 `TriggerHandler.bypass('TriggerHandler_Account')` 또는 API Only Profile 사용자로 적재) | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                              | 상대   | 담당      | 기한      |
| --- | ------------------------------------------------------------------------------------------------- | ------ | --------- | --------- |
| 1   | ERP 가 갱신 대상을 `CRMAccountID`·`CustCd` 중 무엇으로 찾는지, ERP 미등록 거래처 PATCH 시 동작    | ERP    | 확인 필요 | 확인 필요 |
| 2   | 변경 필드 무관 전송이 의도인지 (호출량·ERP 부하)                                                  | PL·ERP | 확인 필요 | 확인 필요 |
| 3   | 동시 수정 순서 역전 처리 (`UpDt` 비교 여부)                                                       | ERP    | 확인 필요 | 확인 필요 |
| 4   | 위험: `http://` 평문, 로그에 개인정보 평문                                                        | PL     | 확인 필요 | 확인 필요 |
| 5   | 위험: 레코드마다 enqueue → 대량·비동기 update 실패                                                | PL     | 확인 필요 | 확인 필요 |
| 6   | After-save Flow(`Account_AfterSave_RepCust_chk`, `RepCust_SealList_Update`)로 인한 추가 전송 여부 | PL     | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
