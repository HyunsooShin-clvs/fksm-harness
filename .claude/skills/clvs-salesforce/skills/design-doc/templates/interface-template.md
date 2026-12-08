# {IF-ID} {인터페이스 이름} 정의서

| 항목 | 내용 |
| --- | --- |
| 인터페이스 ID | {IF-ERP-001} |
| 근거 요구사항 | {REQ-INT-001} |
| 방향 | Inbound (상대 → Salesforce) / Outbound (Salesforce → 상대) |
| 상대 시스템 | {ERP} ({담당 부서·업체}) |
| 방식 | REST / SOAP / Bulk API 2.0 / Platform Event / Change Data Capture / 파일(SFTP 등) |
| 실행 | 실시간(이벤트) / 배치({주기}) / 화면 호출 |
| 기준 설계 | `automation.md` §5 v{x.y} ({상태}) |
| 작성 / 검토 | {작성자} / {PL} · {상대 시스템 담당} |
| 버전 · 상태 | v0.1 ({YYYY-MM-DD}) · 작성중 / 검토중 / 합의 |

## 1. 개요

{무엇을 왜 주고받는지 2~3줄. 업무 시점(예: ERP 거래처 등록 후 10분 안에 Salesforce Account 반영)}

## 2. 흐름

```mermaid
sequenceDiagram
  participant ERP as {상대 시스템}
  participant SF as Salesforce
  ERP->>SF: {요청}
  SF-->>ERP: {응답}
```

| 단계 | 처리 | 구현 위치 (Salesforce) |
| --- | --- | --- |
| 1 | | `{Apex 클래스 / Flow / Platform Event}` |

## 3. 엔드포인트 · 인증

| 항목 | 값 |
| --- | --- |
| 엔드포인트 | Outbound: `callout:NC_{시스템}/{경로}` / Inbound: `/services/apexrest/{경로}` 또는 표준 REST(sObject Collections·Composite) |
| HTTP 메서드 | |
| 인증 | Outbound: Named Credential `NC_{시스템}` + External Credential ({OAuth 2.0 Client Credentials / JWT / Basic}) / Inbound: Connected App(또는 External Client App) + 연동 사용자 |
| 연동 사용자 · 권한 | {Integration User} · `PS_{시스템}Integration` (기준 설계 `security.md`) |
| 네트워크 | IP 허용 목록, Remote Site / CSP 필요 여부 |

비밀값(Client Secret, 인증서, 비밀번호)은 문서에 적지 않는다. 운영 값 설정 담당과 시점은 §9 전환에 적는다.

## 4. 필드 매핑

Salesforce 쪽 API Name 은 기준 설계(`data-model.md`)에 있는 것만 쓴다.

| # | 상대 필드 | 유형·길이 | 필수 | Salesforce 필드 (API Name) | 유형·길이 | 변환 규칙 | 기준 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `CUST_CD` | CHAR(10) | Y | `Account.ErpCustomerCode__c` (External ID) | Text(10) | 그대로 | 확정 |
| 2 | `CUST_NM` | VARCHAR(100) | Y | `Account.Name` | Text(255) | 앞뒤 공백 제거 | 확정 |
| 3 | `BIZ_TYPE` | CHAR(3) | N | `Account.Industry` | Picklist | §4.1 코드 매핑 | 설계 |

> 기준: 기준 설계 행 상태 (`확정`/`설계`/`잠정`/`변경중`) 또는 `추가`(이 정의서 때문에 기준 설계에 추가한 필드)

### 4.1 코드 매핑

| 상대 코드 | 의미 | Salesforce 값 (API) | 비고 |
| --- | --- | --- | --- |
| A01 | | | |
| (그 밖) | | 거부 / 기본값 {…} | |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
{
  "records": [
    { "CUST_CD": "C000000001", "CUST_NM": "테스트상사", "BIZ_TYPE": "A01" }
  ]
}
```

응답

```json
{ "results": [ { "CUST_CD": "C000000001", "success": true, "id": "001xx000003DGb0AAG" } ] }
```

## 6. 건수 · 주기 · 한도

| 항목 | 값 | 근거 |
| --- | --- | --- |
| 1회 건수 / 1일 건수 / 피크 | | |
| 호출 수 (일) | | Org API 한도 대비 |
| 응답 시간 · 타임아웃 | | Callout 최대 120초 |
| 대량 처리 | 200건 단위 / Bulk API 2.0 / Queueable Chain | 거버너 한도 판단 |

## 7. 오류 처리 · 재처리

| 상황 | 감지 | 처리 | 재시도 | 기록 | 사용자·운영 알림 |
| --- | --- | --- | --- | --- | --- |
| 상대 시스템 응답 없음 (타임아웃) | CalloutException | 실패 큐에 남김 | {3회, 5분 간격} | `Logger` → `SystemLog__c` | 운영 담당 알림 |
| 4xx (요청 오류) | HTTP 상태 | 재시도 안 함 | — | 요청 키·오류 코드 (값은 남기지 않음) | |
| 5xx | HTTP 상태 | | | | |
| 일부 레코드 실패 (Inbound) | 응답 `success=false` | 성공분 반영, 실패분 응답 | 상대 시스템 재전송 | | |
| 중복 수신 | 멱등성 키 | upsert(External ID)로 같은 결과 | — | | |

- 멱등성 키: {`Account.ErpCustomerCode__c` upsert / 요청 ID `RequestId__c`}
- 재처리 방법: {실패 큐 재실행 배치 `…` / 관리자 화면 수동 재전송} — 운영 매뉴얼에 넣는다
- 로그에는 키와 오류 코드만 남기고 개인정보 값은 남기지 않는다

## 8. 테스트

| 구분 | 내용 | 위치 |
| --- | --- | --- |
| 단위 | `HttpCalloutMock` — 200 / 4xx / 5xx / 타임아웃, 200건 | `{클래스}Test` |
| SIT 연동 | 정상 송수신, 일부 실패, 재처리, 중복 수신 | `docs/test/scenarios/{영역}.md` |
| 상대 테스트 환경 | {URL·기간·담당} | |

## 9. 전환 (오픈)

| 순서 | 작업 | 담당 | 시점 |
| --- | --- | --- | --- |
| 1 | Named Credential·External Credential 운영 값 설정 | 배포 담당 | D-3 |
| 2 | 연동 사용자 활성화·PS 할당 | 관리자 | D-day |
| 3 | 최초 동기화 (이관 데이터와의 경계: {기준 시각}) | 연동 담당 | D-day |
| 4 | 스케줄 등록 / 이벤트 구독 활성화 | 배포 담당 | D-day |

`/clvs-salesforce:release-note 오픈` 이 이 표를 오픈 계획 일정표로 가져간다.

## 10. 확인 필요

| # | 내용 | 상대 | 담당 | 기한 |
| --- | --- | --- | --- | --- |
| | | | | |

## 11. 변경 이력

| 버전 | 일자 | 내용 | 작성 |
| --- | --- | --- | --- |
| v0.1 | | 최초 작성 | |
