# {REQ-ID} {기능명} 설계서

| 항목 | 내용 |
| --- | --- |
| 요구사항 | {REQ-ID 목록} |
| 작성 / 검토 | {작성자} / {검토자} |
| 버전 | v0.1 ({YYYY-MM-DD}) |
| 상태 | 작성중 / 검토중 / 확정 |
| 기준 설계 | {v1.0 (docs/design/baseline/) · 기준 미확정 구성요소 n건 / 없음} |

## 1. 개요

{기능 목적과 사용자 시나리오 3~5줄}

## 2. 데이터 모델

이 기능이 쓰는 객체·필드만 적는다. 속성은 기준 설계(`docs/design/baseline/data-model.md`)와 같아야 한다. 다르면 기준 설계를 먼저 고친다.

| 객체 | 필드 Label | API Name | 유형 | 필수 | 설명 / 규칙 | 기준 |
| --- | --- | --- | --- | --- | --- | --- |
| | | | | | | 확정 / 설계 / 잠정 / 변경중 / 추가 |

## 3. 자동화

| 구분 | 이름(API) | 실행 조건 | 처리 내용 | 기준 |
| --- | --- | --- | --- | --- |
| Flow (BS/AS/SCR/SCH) | | | | |
| Apex Trigger Handler | | | | |
| Apex Service / Queueable | | | | |

처리 순서와 분기는 단계별로 기술한다. 같은 객체의 다른 처리와 실행 순서는 기준 설계 `automation.md` §2 를 기준으로 적는다.

### 3.1 승인 프로세스 (해당 시)

| 이름(API) | 진입 조건 | 단계 · 승인자 | 승인 시 | 반려 시 | 회수·잠금 | 기준 |
| --- | --- | --- | --- | --- | --- | --- |
| | | 1) {역할 / 관리자 필드} | 필드 갱신, 알림 | | | |

> 승인자는 사람 이름이 아니라 역할·Queue·관리자 필드로 적는다. 결재선 분기가 많으면 Flow Approval Orchestration 여부를 sf-architect 와 판단한다.

## 4. 화면 · 보고서 · 알림

### 4.1 화면 (Lightning Page / LWC)

| 화면 | 구현 방식 | 구성 | 컴포넌트 | 시안 |
| --- | --- | --- | --- | --- |
| | 표준 (Record Page·Dynamic Forms·Quick Action) / 커스텀 (LWC·Screen Flow) | | | {`docs/design/screens/<REQ-ID>/README.md` · 결정 안 / 해당 없음(표준) / 시안 없음} |

> 커스텀 화면은 Salesforce 표준 디자인(SLDS 2)을 따른다. 시안이 `결정` 이면 아래 컴포넌트 분해를 시안 기록 §5 에서 가져온다 (`/clvs-salesforce:screen-design 결정`).

컴포넌트 분해 (커스텀 화면, 시안 결정 후)

| 화면 요소 | 구현 (Base Component · 하위 LWC) | 데이터 (LDS / Apex) | 이벤트 · 통신 |
| --- | --- | --- | --- |
| | | | |

### 4.2 보고서 · 대시보드 (해당 시)

| 이름(API) | 유형 (Report Type) | 대상 사용자 | 필터·그룹 | 공유 폴더 | 비고 |
| --- | --- | --- | --- | --- | --- |
| | 표준 / Custom Report Type `{…}` | | | | |

> 보고서는 실행 사용자의 레코드 접근 범위대로 보인다(§5). 다른 사용자 기준 대시보드(Dynamic 아님)는 실행 사용자를 적는다.

### 4.3 알림 (해당 시)

| 이름(API) | 수단 | 조건 | 수신자 | 템플릿 (Email Template / Custom Notification Type) | 기준 |
| --- | --- | --- | --- | --- | --- |
| | Email Alert / Custom Notification | | | | |

> 문구는 Custom Label 또는 Email Template(Lightning, 한국어)로 둔다. 운영 전 Sandbox 의 Email Deliverability 설정을 확인한다.

## 5. 권한 · 공유

Permission Set·OWD·Sharing Rule은 기준 설계 `security.md` 행을 쓴다.

| 대상(Profile / Permission Set) | 객체·필드 권한 | 레코드 접근 | 비고 | 기준 |
| --- | --- | --- | --- | --- |
| | | | | |

## 6. 연동 (해당 시)

인터페이스 한 줄과 정의서 링크만 둔다. 필드 매핑·페이로드·오류 처리는 인터페이스 정의서(`docs/design/interfaces/<IF-ID>.md`, `/clvs-salesforce:design-doc 인터페이스 <IF-ID>`)에 있다.

| 인터페이스 ID | 방향 | 시스템 | 방식(REST/SOAP/Platform Event) | 인증(Named Credential) | 주기 | 정의서 |
| --- | --- | --- | --- | --- | --- | --- |
| IF-ERP-001 | | | | | | `docs/design/interfaces/IF-ERP-001.md` |

## 7. 예외 처리

| 상황 | 처리 | 사용자 메시지(Custom Label) |
| --- | --- | --- |
| | | |

## 8. 테스트 시나리오

| # | 구분 | 사전 조건 | 수행 | 기대 결과 |
| --- | --- | --- | --- | --- |
| 1 | 정상 | | | |
| 2 | 예외 | | | |
| 3 | 권한 | | | |
| 4 | 대량(200건) | | | |

## 9. 배포 대상 메타데이터

| 유형 | API Name | 신규/수정/삭제 |
| --- | --- | --- |
| CustomField | | |
| Flow | | |
| ApexClass | | |

## 10. 확인 필요

| # | 내용 | 담당 | 기한 |
| --- | --- | --- | --- |
| | | | |
