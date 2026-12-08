# 자동화 인벤토리

> 기준 버전 v{x.y}. 객체당 진입점은 하나다 (CLAUDE.md 플랫폼 기준). 같은 객체에 Flow와 Apex Trigger 진입점이 함께 필요하면 `README.md` §3 `진입점` 으로 올리고 ADR로 결정한다.
> 진입점 판단: 표준 기능 → Flow → Apex 순서와 `sf-architect` 의 자동화 밀도 기준(약 15개 미만 Flow / 15–30 Flow + Invocable / 30개 초과 Trigger).

## 1. 객체별 진입점

| 객체 | 진입점 | 이름 (API) | 처리 수 | 기존 Org 자동화 | 판단 근거 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Quote` | Record-Triggered Flow | `Quote_BS_Main`, `Quote_AS_Main` | 4 | 없음 | 처리 4건, 단순 필드 갱신·결재 제출 | REQ-SAL-001, REQ-SAL-003 | 설계 |

> 진입점: Record-Triggered Flow / Flow + Invocable Apex / Apex Trigger (`<Object>Trigger` + `<Object>TriggerHandler`)
> 기존 Org 자동화: 기존 Trigger·Flow·Process Builder 이름. Process Builder·Workflow Rule이 남아 있으면 전환 대상으로 `README.md` §3 에 올린다.

## 2. 객체별 처리 목록

### `Quote`

| 순서 | 이벤트 | 처리 | 구현 위치 | 실행 모드 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | before insert, update | 무상제공여부 true → 금액 0 설정 | `Quote_BS_Main` | — | REQ-SAL-001 | 설계 |
| 2 | after update | 결재 제출 조건 충족 시 승인 요청 | `Quote_AS_Main` | — | REQ-SAL-003 | 설계 |

> 이벤트: before/after insert·update·delete·undelete, 화면(Screen Flow·Quick Action), 플랫폼 이벤트
> 구현 위치: Flow 이름(요소 이름) / `<Object>TriggerHandler.<method>` / Queueable 클래스
> 실행 모드: Apex만. `user` / `system`(사유는 `security.md` §7)
> 같은 레코드 필드 갱신은 before-save에 둔다. 순서는 같은 이벤트 안에서의 실행 순서다.

<!-- 객체마다 위 표를 반복한다 -->

## 3. 승인 프로세스

| 객체 | 이름 (API) | 진입 조건 | 결재 단계 | 승인·반려 시 처리 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| `Quote` | `Quote_FreeOfChargeApproval` | 무상제공여부 = true | 1) 영업팀장 2) 영업본부장 | 상태 갱신, 잠금 | REQ-SAL-003 | 설계 |

## 4. 스케줄 · 배치 · 비동기

| 이름 (API) | 유형 | 주기·트리거 | 대상·처리 | 실행 사용자 (Permission Set) | 예상 건수 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | Scheduled Flow / Batch / Queueable Chain / Schedulable | | | | | | |

> API 67.0+ 는 실행 사용자 권한(user mode)이 적용되므로 실행 사용자의 Permission Set을 정한다.
> 오픈 때 등록해야 하는 스케줄은 `release-note 오픈` 이 이 표에서 일정표로 가져간다.

## 5. 연동 인터페이스

| ID | 방향 | 시스템 | 대상 객체 | 방식 | Named Credential | 주기 | 키 필드 (External ID) | 오류 처리 | 정의서 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `IF-ERP-001` | Inbound | ERP | `Account` | REST (Composite) | — | 일 1회 | `Account.ErpCustomerCode__c` | 로그 객체 기록 | `docs/design/interfaces/IF-ERP-001.md` | REQ-INT-001 | 잠정 |

> 방향: Inbound(외부 → Salesforce) / Outbound. Outbound 인증은 Named Credential + External Credential (`NC_<시스템>`). 연동 사용자·PS 는 `security.md`.
> ID: `IF-<상대 시스템 코드>-<3자리>`. 필드 매핑·페이로드·재처리·전환은 인터페이스 정의서(`/clvs-salesforce:design-doc 인터페이스 <IF-ID>`)에 둔다. 이 표가 인터페이스 목록의 원장이다.

## 6. 알림 · 이메일

| 이름 (API) | 수단 | 조건 | 수신자 | 템플릿 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| | Email Alert / Custom Notification / Chatter | | | | | |
