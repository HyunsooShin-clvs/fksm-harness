# IF-ERP-018 인증 토큰 발급 정의서

| 항목          | 내용                                                                                                                         |
| ------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-018                                                                                                                   |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                                                  |
| 방향          | Outbound (Salesforce → ERP 인증 서버)                                                                                        |
| 상대 시스템   | FKSM ERP 중계서버 (CRMIF.ksm.co.kr) (담당 확인 필요)                                                                         |
| 방식          | REST — OAuth 2.0 Client Credentials 형식 (`application/x-www-form-urlencoded`)                                               |
| 실행          | 스케줄(`Scheduler_AccessToken` → Queueable `Ctr_GetAccessToken`, 주석상 10시간마다) + 401 수신 시 즉시 재발급(Apex·LWC 호출) |
| 기준 설계     | AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                                                                |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                                                    |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                                                   |

## 1. 개요

ERP 중계서버의 모든 API(IF-ERP-001·002·005·011~017, 수주·Case Remark 등)가 쓰는 Bearer 토큰을 발급받아 Custom Setting `FKSM_ACCESS_TOKEN__c.access_token__c` 에 저장한다. 다른 인터페이스는 호출 때마다 이 값을 읽어 `Authorization: Bearer` 헤더에 넣고, ERP 가 401 을 돌려주면 이 인터페이스를 불러 토큰을 바꾼 뒤 재시도한다. Salesforce 가 토큰 만료 시각을 관리하지 않는다 (응답의 `access_token` 만 저장).

## 2. 흐름

```mermaid
sequenceDiagram
  participant S as Scheduler_AccessToken / 401 처리 / LWC
  participant SF as Ctr_GetAccessToken
  participant ERP as FKSM ERP (/auth/token)
  S->>SF: execute() (Queueable) 또는 getAccessToken() (static)
  SF->>SF: FKSM_API_KEY__c (client_id__c, client_secret__c, endpoint__c) 조회
  SF->>ERP: POST {endpoint}/auth/token (grant_type=client_credentials)
  ERP-->>SF: 200 { access_token, ... }
  SF->>SF: update FKSM_ACCESS_TOKEN__c.access_token__c
  SF->>SF: Log__c (Outbound API)
```

| 단계 | 처리                                                                                                           | 구현 위치 (Salesforce)                                                                      |
| ---- | -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| 1a   | 정기 재발급: 스케줄 잡이 `System.enqueueJob(new Ctr_GetAccessToken())`                                         | `Scheduler_AccessToken.execute()` (주석 "10시간마다 재발급 요청", 실제 등록 cron 확인 필요) |
| 1b   | 서버 401 재발급: 각 연동 클래스가 401 수신 시 `Ctr_GetAccessToken.getAccessToken()` 동기 호출                  | 아래 "토큰 사용처" 표                                                                       |
| 1c   | 화면 401 재발급: LWC 가 응답 `status === '401'` 이면 `Ctr_GetAccessToken.refreshAccessTokenViaLwc()` 호출      | LWC `createCase`, `createQuoteLineItemV2`, `quickActionItemSearch`, `sealNewRecord`         |
| 2    | `FKSM_API_KEY__c` 첫 행에서 `client_id__c`·`client_secret__c`·`endpoint__c`, `FKSM_ACCESS_TOKEN__c` 첫 행 조회 | `Ctr_GetAccessToken.getAccessToken()` / `execute()` (두 메서드가 같은 코드를 중복 보유)     |
| 3    | `endpoint__c + '/auth/token'` 로 form POST                                                                     | 〃                                                                                          |
| 4    | 200 이면 응답 `access_token` 을 `FKSM_ACCESS_TOKEN__c.access_token__c` 에 update                               | 〃                                                                                          |
| 5    | 결과를 `Log__c` (Outbound API, `RelatedObject__c` = `FKSM_ACCESS_TOKEN__c`) 에 기록                            | `Log.createLog()`                                                                           |

토큰 사용처 (force-app 기준)

| 인터페이스 / 클래스                                                                                                   | 토큰 읽기                                 | 엔드포인트 출처                             | 401 처리                                                         |
| --------------------------------------------------------------------------------------------------------------------- | ----------------------------------------- | ------------------------------------------- | ---------------------------------------------------------------- |
| IF-ERP-001 `Ctr_GetListPrice` (`/api/listprice`)                                                                      | `FKSM_ACCESS_TOKEN__c`                    | `FKSM_API_KEY__c.endpoint__c`               | 서버 재발급 없음, 응답 반환 (화면 처리 확인 필요)                |
| IF-ERP-002 `Que_QuoteEstimateSync`, `Que_QuoteLineItemDeleteSync` (`/api/forecast`)                                   | `FKSM_ACCESS_TOKEN__c`                    | **코드 상수** `http://CRMIF.ksm.co.kr:8080` | `getAccessToken()` 호출                                          |
| IF-ERP-005 `Client_Case` (`/api/custclaim`), `Client_Case_Remark` (재시도 `Que_CaseErpSync`, `Que_CaseRemarkErpSync`) | `FKSM_ACCESS_TOKEN__c`                    | `endpoint__c` (로그에는 상수 URL)           | `getAccessToken()` 호출 + Queueable 재시도                       |
| `Ctr_CreateOrder` (`/api/salesorder`)                                                                                 | `FKSM_ACCESS_TOKEN__c` (`WITH USER_MODE`) | 코드 상수                                   | `getAccessToken()` 호출                                          |
| IF-ERP-011~014 `Ctr_Insert/UpdateAccountQueueable`, `Ctr_InsertProjectQueueable`, `Ctr_UpdateProjectQueueableV2`      | `FKSM_ACCESS_TOKEN__c`                    | `endpoint__c`                               | `getAccessToken()` 호출 + 재시도 Queueable 1회                   |
| IF-ERP-015~017 `Ctr_ItemVerify`, `Ctr_RepairSearch`                                                                   | `FKSM_ACCESS_TOKEN__c`                    | `endpoint__c`                               | 응답 반환 → LWC 가 `refreshAccessTokenViaLwc()` 후 사용자 재시도 |

토큰 발급은 `FKSM_API_KEY__c.endpoint__c` 로, IF-ERP-002·수주는 코드 상수 URL 로 호출한다 — 두 값이 다르면 발급한 토큰이 상수 URL 서버에서 통하지 않을 수 있다 (운영 값 일치 확인 필요).

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                             |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/auth/token` (Named Credential 없음)                                                                                                                          |
| HTTP 메서드        | POST                                                                                                                                                                                           |
| Content-Type       | `application/x-www-form-urlencoded`                                                                                                                                                            |
| 요청 본문          | `grant_type=client_credentials&client_id=<client_id__c>&client_secret=<client_secret__c>` — 값은 문서에 적지 않음. **URL 인코딩 없이 문자열 연결**                                             |
| 인증               | 본문의 client_id / client_secret (Basic 헤더 아님)                                                                                                                                             |
| 타임아웃           | 지정 안 함 (Apex 기본 10초)                                                                                                                                                                    |
| 자격증명 저장      | Hierarchy Custom Setting `FKSM_API_KEY__c` (Visibility Protected, 비관리 패키지라 Org 내 제한 효과 없음). `client_id__c`·`client_secret__c`·`endpoint__c` 모두 **일반 Text(255), 암호화 아님** |
| 토큰 저장          | Hierarchy Custom Setting `FKSM_ACCESS_TOKEN__c.access_token__c` Text(255), 암호화 아님                                                                                                         |
| 연동 사용자 · 권한 | 없음 — 스케줄 등록 사용자 / 401 을 받은 사용자 / 화면 사용자 권한으로 실행. 클래스 API 64.0 이라 SOQL 은 system mode (67.0 이상으로 올리면 Custom Setting 조회에 사용자 권한 필요)             |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`, **TLS 없음 — client_secret 과 토큰이 평문 전송**)                                                                                 |

## 4. 필드 매핑

요청 (form 파라미터)

| #   | 상대 필드       | 유형·길이 | 필수     | Salesforce 필드 (API Name)         | 유형·길이 | 변환 규칙                | 기준 |
| --- | --------------- | --------- | -------- | ---------------------------------- | --------- | ------------------------ | ---- |
| 1   | `grant_type`    | 확인 필요 | Y (추정) | (상수)                             | —         | `client_credentials`     | 운영 |
| 2   | `client_id`     | 확인 필요 | Y (추정) | `FKSM_API_KEY__c.client_id__c`     | Text(255) | 그대로 (URL 인코딩 없음) | 운영 |
| 3   | `client_secret` | 확인 필요 | Y (추정) | `FKSM_API_KEY__c.client_secret__c` | Text(255) | 그대로 (URL 인코딩 없음) | 운영 |

응답

| #   | 응답 키                       | 유형      | Salesforce 필드                                    | 처리                                                    | 기준 |
| --- | ----------------------------- | --------- | -------------------------------------------------- | ------------------------------------------------------- | ---- |
| 1   | `access_token`                | 문자열    | `FKSM_ACCESS_TOKEN__c.access_token__c` (Text(255)) | 200 이면 첫 행에 update. 255자 초과 시 update 실패      | 운영 |
| 2   | `token_type`, `expires_in` 등 | 확인 필요 | —                                                  | 읽지 않음 (테스트 Mock 에만 `expires_in: 3600` 이 있음) | 운영 |

### 4.1 코드 매핑

없음.

## 5. 페이로드 예시 (가상 데이터)

요청 (form)

```text
grant_type=client_credentials&client_id=SAMPLE_CLIENT&client_secret=********
```

응답

```json
{
  "access_token": "sample.token.value",
  "token_type": "Bearer",
  "expires_in": 36000
}
```

## 6. 건수 · 주기 · 한도

| 항목                 | 값                                                                                                                          | 근거                                                  |
| -------------------- | --------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------- |
| 정기 발급            | 주석상 10시간마다 — 운영 Org 에 등록된 스케줄 잡(이름·cron·실행 사용자) 확인 필요. 테스트는 `'0 0 1 1 * ? *'` (테스트 전용) | `Scheduler_AccessToken`, `Scheduler_AccessToken_Test` |
| 401 발급             | 401 을 받은 호출마다 1회. 동시 다발 401 이면 동시에 여러 번 발급                                                            | 코드                                                  |
| 토큰 유효 기간       | 확인 필요 (Salesforce 는 저장하지 않음)                                                                                     |                                                       |
| 응답 시간 · 타임아웃 | 기본 10초 (`setTimeout` 없음)                                                                                               | 코드                                                  |
| 대량 처리            | 해당 없음                                                                                                                   |                                                       |

## 7. 오류 처리 · 재처리

| 상황                           | 감지                               | 처리                                                                       | 재시도                    | 기록                                                        | 사용자·운영 알림                          |
| ------------------------------ | ---------------------------------- | -------------------------------------------------------------------------- | ------------------------- | ----------------------------------------------------------- | ----------------------------------------- |
| `FKSM_ACCESS_TOKEN__c` 행 없음 | `LI_ACCESS_TOKEN[0]` ListException | catch — 토큰을 새로 만들지 않고 update 만 하므로 **행이 없으면 영구 실패** | 없음                      | `Log__c` Error (예외 메시지)                                | 없음                                      |
| `FKSM_API_KEY__c` 행 없음      | 조회 0건                           | 호출 안 함                                                                 | 없음                      | `Log__c` Error "client_id, client_secret, endpoint is null" | 없음                                      |
| 200                            | 상태코드                           | 토큰 update                                                                | —                         | `Log__c` Success "Access Token 재발급 성공"                 | 없음                                      |
| 200 외                         | 상태코드                           | 기존 토큰 유지                                                             | 다음 스케줄 또는 다음 401 | `Log__c` Error "API 호출 실패: Status Code n"               | 없음                                      |
| 타임아웃·연결 실패             | 예외                               | catch                                                                      | 다음 스케줄 / 401         | `Log__c` Error                                              | 없음                                      |
| 동시 재발급                    | —                                  | 마지막 update 가 남음. 행 잠금 충돌(`UNABLE_TO_LOCK_ROW`) 가능             | —                         | 확인 필요                                                   | 없음                                      |
| LWC 호출 실패                  | —                                  | `refreshAccessTokenViaLwc` 는 예외를 삼키므로 화면은 성공으로 인식         | 사용자 재조회             | `Log__c`                                                    | "인증오류입니다. 다시 한번 시도해주세요." |

- **로그 보안**: 성공·실패 모두 `Log__c.RequestBody__c` 에 `client_id`·`client_secret` 이 든 요청 본문을, `ResponseBody__c` 에 `access_token` 을 평문 저장한다. `Log__c` 를 읽을 수 있는 사용자는 ERP 자격증명과 토큰을 볼 수 있다.
- `getAccessToken()` 와 `execute()` 가 같은 코드를 중복 보유 — 한쪽만 고치면 동작이 갈린다.

## 8. 테스트

| 구분             | 내용                                                                                                                                      | 위치                                               |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------- |
| 단위             | static: 성공, API 오류, API 키 없음, 토큰 행 없음, 같은 토큰, 예외, 로그 생성 / Queueable: 200, 400, 500, API 키 없음, 토큰 행 없음, 예외 | `Ctr_GetAccessToken_Test` (자체 `HttpCalloutMock`) |
| 단위             | 스케줄 등록만 (Assert 없음)                                                                                                               | `Scheduler_AccessToken_Test`                       |
| SIT 연동         | 확인 필요                                                                                                                                 | `docs/test/`                                       |
| 상대 테스트 환경 | 확인 필요 (Sandbox 용 client_id 별도 여부)                                                                                                |                                                    |

## 9. 전환 (오픈) — 운영 설정 (현행)

| 순서 | 작업                                                                                                                                       | 담당      | 시점      |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------ | --------- | --------- |
| 1    | Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                                                                          | 확인 필요 | 확인 필요 |
| 2    | `FKSM_API_KEY__c` Org 기본값 1행: `client_id__c`·`client_secret__c`·`endpoint__c` 입력 (값은 ERP 담당에게 받음, 문서·저장소에 남기지 않음) | 확인 필요 | 확인 필요 |
| 3    | `FKSM_ACCESS_TOKEN__c` Org 기본값 1행 생성 (값은 비워도 됨 — 코드가 행을 만들지 않으므로 필수)                                             | 확인 필요 | 확인 필요 |
| 4    | `Scheduler_AccessToken` 스케줄 등록 (cron·실행 사용자), 등록 직후 1회 수동 발급                                                            | 확인 필요 | 확인 필요 |
| 5    | Sandbox 갱신(Refresh) 후 위 2~4 재설정 — Custom Setting 데이터·스케줄 잡 복사 여부 확인                                                    | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                  | 상대   | 담당      | 기한      |
| --- | --------------------------------------------------------------------------------------------------------------------- | ------ | --------- | --------- |
| 1   | 토큰 유효 기간과 스케줄 주기(10시간) 관계, 운영 스케줄 잡 등록 상태                                                   | ERP·PL | 확인 필요 | 확인 필요 |
| 2   | 재발급 시 이전 토큰이 즉시 무효화되는지 (동시 401·Queueable 경합)                                                     | ERP    | 확인 필요 | 확인 필요 |
| 3   | `FKSM_API_KEY__c.endpoint__c` 운영 값과 코드 상수 URL(`http://CRMIF.ksm.co.kr:8080`) 일치                             | PL     | 확인 필요 | 확인 필요 |
| 4   | 위험: client_secret·토큰 평문 전송(`http://`), 비암호화 Text 저장, `Log__c` 에 평문 기록 — 로그 정리와 열람 권한 점검 | PL     | 확인 필요 | 확인 필요 |
| 5   | 위험: Hierarchy Custom Setting 을 `LIMIT 1` 로 읽음 — Profile/User 행이 생기면 다른 행을 읽을 수 있음                 | PL     | 확인 필요 | 확인 필요 |
| 6   | Named Credential + External Credential(OAuth Client Credentials) 전환 — ADR 0004 로 1차 유지, 전환 REQ 일정           | PM     | 확인 필요 | 확인 필요 |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
