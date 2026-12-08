---
name: clvs-flow-standards
description: CLVS Flow 표준. Record-Triggered / Screen / Scheduled / Autolaunched Flow를 설계, 작성, 수정, 리뷰할 때와, 요구사항을 Flow로 할지 Apex로 할지 판단할 때 적용한다. Fault Path 는 CLVS Core 공통 Subflow Common_AL_LogError 로 연결한다.
user-invocable: false
paths:
  - "**/flows/**"
---

# CLVS Flow 표준

CLVS 자동화 우선순위는 **표준 기능 → Flow → Apex** 이다.

## 1. Flow ↔ Apex 경계

아래 중 하나라도 해당하면 Apex로 구현하고, 설계서에 사유를 적는다.

- 한 트랜잭션에서 수천 건 이상을 루프 처리
- 복잡한 컬렉션 연산(중첩 루프, 그룹핑, 정렬)이나 요소 수가 50개를 넘어 가독성이 떨어질 때
- 재시도·트랜잭션 제어가 필요한 외부 연동
- 같은 객체에 이미 Apex Trigger 로직이 많아 실행 순서 제어가 중요할 때

그 외에는 Flow를 우선하고, Flow에서 부족한 부분만 Invocable Apex로 보완한다.

## 2. 명명 규칙

`<Object>_<Type>_<Purpose>` (API Name 영문, Label 한글)

| Type | 의미 | 예시 API Name | Label 예시 |
| --- | --- | --- | --- |
| `BS` | Record-Triggered, Before Save | `Opportunity_BS_SetDefaults` | 영업기회 저장 전 기본값 설정 |
| `AS` | Record-Triggered, After Save | `Opportunity_AS_CreateFollowUpTask` | 영업기회 저장 후 후속 활동 생성 |
| `SCR` | Screen Flow | `Case_SCR_EscalationRequest` | 케이스 에스컬레이션 요청 |
| `SCH` | Scheduled | `Contract_SCH_ExpiryReminder` | 계약 만료 알림 |
| `AL` | Autolaunched (Subflow) | `Common_AL_SendNotification` | 공통 알림 발송 |

## 3. 작성 규칙

- **진입 조건 필수**: Record-Triggered Flow는 Entry Condition으로 실행 범위를 좁힌다. "Only when a record is updated to meet the condition" 을 기본으로 한다.
- 같은 레코드 필드 갱신은 **Before Save** 로 한다 (DML 없음).
- 루프 안에서 Get Records / Create / Update / Delete 금지 → 루프에서는 컬렉션에 담고 루프 밖에서 한 번에 처리.
- DML·Action·Subflow 요소에는 **Fault Path 필수**: CLVS Core 공통 오류 처리 Subflow `Common_AL_LogError` 로 연결한다 (4장).
- 하드코딩 금지: Record Type, Queue, 사용자 Id는 Get Records 또는 Custom Metadata 로 조회.
- Flow와 각 요소의 Description 작성. 버전을 활성화할 때 변경 내용을 Description 첫 줄에 남긴다.
- 객체당 Record-Triggered Flow 수가 늘어나면 Trigger Order 값을 지정한다.

## 4. 오류 처리 — CLVS Core

Fault Path 는 Subflow 요소로 `Common_AL_LogError` 를 호출한다. 결과는 시스템 로그(`SystemLog__c`, `PS_LogViewer` 로 조회)에 남는다.

| 입력 변수 | 값 |
| --- | --- |
| `sourceName` | 이 Flow 의 API Name (텍스트로 직접 입력, 예: `Opportunity_AS_CreateFollowUpTask`) |
| `errorMessage` | `{!$Flow.FaultMessage}` |
| `recordId` | `{!$Record.Id}` (Screen Flow 는 `{!recordId}`, 없으면 비움) |
| `level` | 비우면 `Error`. 업무상 계속 진행해도 되는 실패는 `Warn` |

- 출력 `logFailed` 는 로그 기록마저 실패했을 때만 `true` 다. Subflow 자체는 실패해도 호출한 Flow 를 멈추지 않는다.
- 로그만 남기고 끝낼지, 사용자에게 알릴지(Screen Flow 의 오류 화면, Record-Triggered Flow 의 Custom Error 요소)는 설계서를 따른다. 사용자에게 보이는 문구는 Custom Label 로 만든다.
- Fault Path 안에서 루프를 돌며 로그를 남기지 않는다. `FlowLogAction` 은 Flow 런타임이 묶어 넘긴 여러 건을 이벤트 발행 한 번으로 남긴다.
- Apex Action 을 직접 쓰고 싶으면 `FlowLogAction`(Action 이름 "CLVS 로그 기록")을 같은 입력으로 호출해도 된다.
- 프로젝트에 `Common_AL_LogError` 가 없으면 Fault Path 용 Subflow 를 새로 만들지 않는다. PL에게 `/clvs-salesforce:core-setup 설치 flow-logging` 실행을 요청한다.

## 5. 테스트와 배포

- Flow Test(Flow Builder 테스트)를 핵심 분기마다 작성한다.
- Flow가 호출하는 Invocable Apex는 Apex 테스트로 85% 기준을 맞춘다.
- 배포 시 Flow는 활성 버전으로 배포되는지(`<status>Active</status>`) 확인한다.
- 정적 분석: `sf code-analyzer run --workspace . --target force-app/main/default/flows --rule-selector flow` — Fault Path 누락(`MissingFaultHandler`)은 High 다.
