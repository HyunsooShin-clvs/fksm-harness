---
name: clvs-apex-standards
description: CLVS Apex 코딩 표준. Apex 클래스·Trigger·테스트 클래스를 작성, 수정, 리뷰할 때 적용한다. Trigger Handler 패턴, Bulk 처리, SOQL/DML 규칙, Queueable Chain 비동기 처리, 예외 처리와 로그(CLVS Core Logger·BusinessException), 테스트 커버리지 85%·TestDataFactory 기준을 다룬다.
user-invocable: false
paths:
  - "**/classes/**/*.cls"
  - "**/triggers/**/*.trigger"
---

# CLVS Apex 표준

고객사 프로젝트의 `.claude/rules/` 나 CLAUDE.md 에 다른 규칙이 있으면 **고객사 규칙이 우선**한다.

## 0. 구현 전 확인

1. 표준 기능(필드 속성, Validation Rule, Approval, Assignment Rule 등)으로 되는가? → 되면 Apex를 쓰지 않는다.
2. Flow로 유지보수 가능한 수준인가? → `clvs-flow-standards` 의 Flow↔Apex 경계 기준을 따른다.
3. 그래도 Apex가 필요할 때만 아래 표준으로 작성한다.
4. 공통 구성요소는 **CLVS Core** 를 쓴다 (8장). `.claude/rules/client-conventions.md` 의 "CLVS Core" 줄에서 설치된 구성요소와 고객사 기존 프레임워크로 대체한 항목을 확인한다.

## 1. 클래스 구조와 명명

| 역할 | 접미사 | 예시 |
| --- | --- | --- |
| Trigger | `Trigger` | `AccountTrigger` |
| Trigger 로직 | `TriggerHandler` | `AccountTriggerHandler` |
| 비즈니스 로직 | `Service` | `OpportunityService` |
| SOQL 모음 | `Selector` | `AccountSelector` |
| LWC/Aura 컨트롤러 | `Controller` | `QuoteApprovalController` |
| 비동기 | `Queueable` / `Batch` / `Schedulable` | `ErpSyncQueueable` |
| 외부 연동 | `Integration` / `Callout` | `ErpOrderIntegration` |
| 테스트 | `Test` | `OpportunityServiceTest` |
| 테스트 데이터 | — | `TestDataFactory` (프로젝트당 1개, CLVS Core) |

- 클래스·메서드·변수는 영문(PascalCase / camelCase). 주석은 한국어 허용.
- 모든 클래스는 sharing을 명시한다: 기본 `with sharing`, 호출자 컨텍스트를 따라야 하면 `inherited sharing`, `without sharing` 은 사유 주석 필수.
- 사용자에게 노출되는 조회는 `WITH USER_MODE` 또는 `AccessLevel.USER_MODE` 를 사용한다.

## 2. Trigger Handler 패턴

- **Object 당 Trigger 1개**, 모든 이벤트를 선언하고 Handler 호출 한 줄만 둔다.
- Handler는 CLVS Core `TriggerHandler` 를 상속하고 필요한 이벤트 메서드만 오버라이드한다. Handler 에는 분기만 두고 로직은 Service 에 둔다. 사용법·우회·재귀는 `references/trigger-handler.md`.
- 우회는 기반 클래스 기능으로 한다: 같은 트랜잭션 안의 일시 우회는 `TriggerHandler.bypass('<Handler>')` → 끝나면 `clearBypass`, 데이터 이관 사용자는 `PS_TriggerBypass`(Custom Permission `Bypass_Triggers`)를 이관 기간에만 할당.
- 재귀·중복 처리는 `isChanged(record, oldMap, field)` 로 바뀐 레코드만 고르거나 `isRecursive()` 로 거른다. 실행 횟수 카운터를 따로 만들지 않는다.

```apex
trigger AccountTrigger on Account (before insert, before update, before delete,
                                   after insert, after update, after delete, after undelete) {
    new AccountTriggerHandler().run();
}
```

## 3. Bulk 처리, SOQL, DML

- 모든 메서드는 `List`/`Map`/`Set` 을 받는다. 레코드 1건 처리 메서드를 루프에서 호출하지 않는다.
- 루프 안 SOQL/DML 금지. 필요한 Id를 Set으로 모아 한 번 조회 → Map으로 매칭.
- SOQL은 필요한 필드만, WHERE 절은 인덱스 필드 우선, 대량 가능성이 있으면 LIMIT 또는 Batch.
- 하드코딩 금지: Record Id, Profile명, URL, 이메일 → Custom Metadata / Custom Label / `DeveloperName` 조회.
- 부분 성공이 필요한 DML은 `Database.insert(records, false, AccessLevel.USER_MODE)` 후 `Logger.logSaveResults(source, results, records)` 로 실패 행을 남긴다.

## 4. 비동기 처리 — Queueable Chain

- 신규 코드에서 `@future` 는 쓰지 않는다. Queueable을 기본으로 한다.
- 대량 처리·연동 재시도는 **Queueable Chain**: 한 실행에서 정해진 건수만 처리하고, 남은 작업이 있으면 다음 Queueable 을 1개만 enqueue 한다.
- 실패 추적은 `System.Finalizer` 에서 `Logger.error` 로 한다. 패턴은 `references/queueable-chain.md`.
- 수만 건 이상 정기 처리는 Batch Apex, 스케줄은 Schedulable 에서 Batch/Queueable 을 호출만 한다.

## 5. 예외 처리와 로그

- 사용자에게 보여줄 업무 오류는 `BusinessException`(또는 이를 상속한 프로젝트 예외)으로 던진다. 메시지는 Custom Label.
- 예상하지 못한 오류는 삼키지 않고 `Logger.error(source, e[, recordIds])` 로 남긴 뒤 다시 던지거나 사용자 예외로 바꾼다. `catch (Exception e) {}` 금지.
- LWC·Aura Controller 의 `@AuraEnabled` 메서드는 `catch (Exception e) { throw ControllerErrorHandler.toAuraException('<Class>.<method>', e); }` 로 끝낸다. 내부 메시지를 그대로 `AuraHandledException` 에 넣지 않는다.
- `source` 는 `'클래스.메서드'`. 로그에 개인정보를 넣지 않고 레코드는 Id 로 남긴다. 루프 안에서 Logger 를 부르지 않는다 (여러 건은 `Logger.log(List<Logger.Entry>)`).
- 운영 코드에 디버깅용 `System.debug` 를 남기지 않는다. 남겨야 할 정보는 `Logger.info` / `Logger.warn`.

## 6. 테스트

- 클래스별 커버리지 **85% 이상**(Org 전체 75%가 아니라 클래스 단위 기준).
- 테스트 데이터는 CLVS Core `TestDataFactory` 로 만든다 (`create`, `createList`, `createAccounts` 등. 자주 쓰는 객체는 TestDataFactory 에 메서드를 추가한다). `@IsTest(SeeAllData=true)` 금지.
- 권한 시나리오: `TestDataFactory.createUser(<Profile 이름 또는 null>, new List<String>{ '<PS 또는 PSG>' })` + `System.runAs`.
- 메서드마다 의미 있는 `Assert` 필수. 시나리오: 정상 / 예외(권한·검증 실패) / Bulk(200건).
- `Test.startTest()`/`Test.stopTest()` 로 Governor Limit 구간과 비동기 실행을 분리한다. Logger 로그는 `Test.stopTest()`(또는 `Test.getEventBus().deliver()`) 뒤에 `SystemLog__c` 에 저장된다.
- Callout은 `HttpCalloutMock`, 사용자 권한 검증은 `System.runAs`.
- 테스트 실행은 비운영 Org에서: `sf apex run test --class-names <Test> --code-coverage --result-format human --wait 20 --target-org <sandbox>`

## 7. 작성 후

- 저장 직후 `check-apex-edit` hook 이 휴리스틱 점검 결과를 돌려준다. 지적 사항은 바로 수정한다.
- 큰 변경은 `sf-code-reviewer` subagent 로 리뷰한다.

## 8. CLVS Core

회사 공통 구성요소. PL이 `/clvs-salesforce:core-setup` 으로 프로젝트에 설치하고, 원본은 플러그인에 있다. 사용법은 각 클래스 머리 주석에 있다.

| 구성요소 | Apex | 주요 API |
| --- | --- | --- |
| trigger-handler | `TriggerHandler` | `run()`, 이벤트별 `protected virtual` 메서드, `bypass` / `clearBypass` / `isBypassed`, `isRecursive()`, `isChanged(record, oldMap, field)` |
| logger | `Logger` | `error(source, message)`, `error(source, e [, recordIds])`, `warn(source, message [, recordIds])`, `info(source, message)`, `logSaveResults(source, results, records)`, `log(List<Logger.Entry>)` |
| error-handling | `BusinessException`, `ControllerErrorHandler` | `throw new BusinessException(System.Label.X)`, `ControllerErrorHandler.toAuraException(source, e)` |
| flow-logging | `FlowLogAction` | Flow 전용 (`clvs-flow-standards`) |
| test-data | `TestDataFactory` | `build` / `buildList` / `create` / `createList`, `createAccounts`, `createContacts`, `createUser`, `assignPermissionSets` |

- **프로젝트에 필요한 Core 구성요소가 없으면 비슷한 것을 새로 만들지 않는다.** 작업을 멈추고 PL에게 `/clvs-salesforce:core-setup 설치 <구성요소>` 실행을 요청한다. 고객사 기존 프레임워크를 쓰기로 한 항목(`client-conventions.md`)은 그것을 따른다.
- Core 파일(`TestDataFactory` 제외)은 프로젝트에서 고치지 않는다. 고쳐야 하면 PL에게 알리고, 회사 공통으로 필요한 수정은 하네스 오너에게 요청한다.
