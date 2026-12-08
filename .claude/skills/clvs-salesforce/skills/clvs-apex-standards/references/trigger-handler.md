# TriggerHandler 사용법 (CLVS Core)

기반 클래스 `TriggerHandler` 는 CLVS Core `trigger-handler` 구성요소다. 코드는 이 문서에 두지 않는다 — PL이 `/clvs-salesforce:core-setup 설치 trigger-handler` 로 프로젝트에 넣고, 원본은 `skills/core-setup/assets/force-app/main/default/classes/TriggerHandler.cls` 다.

- 프로젝트에 `TriggerHandler` 가 없으면 직접 만들지 말고 PL에게 core-setup 실행을 요청한다.
- 고객사가 다른 프레임워크(Kevin O'Hara TriggerHandler, fflib 등)를 쓰기로 했으면(`.claude/rules/client-conventions.md`) 그것을 따른다. Kevin O'Hara 버전도 클래스 이름이 `TriggerHandler` 지만 메서드 시그니처가 다르다 (`beforeInsert()` 에 인자가 없다). 기존 Handler 를 보고 맞춘다.

## Trigger 와 Handler

```apex
trigger AccountTrigger on Account (before insert, before update, before delete,
                                   after insert, after update, after delete, after undelete) {
    new AccountTriggerHandler().run();
}
```

```apex
public with sharing class AccountTriggerHandler extends TriggerHandler {
    protected override void beforeInsert(List<SObject> newList) {
        AccountService.setDefaults((List<Account>) newList);
    }

    protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
        List<Account> ownerChanged = new List<Account>();
        for (Account acc : (List<Account>) newList) {
            if (TriggerHandler.isChanged(acc, oldMap, Account.OwnerId)) {
                ownerChanged.add(acc);
            }
        }
        if (!ownerChanged.isEmpty()) {
            AccountService.syncOwnerToContacts(ownerChanged, (Map<Id, Account>) oldMap);
        }
    }
}
```

- Trigger 에는 모든 이벤트를 선언하고 Handler 호출 한 줄만 둔다 (`check-apex-edit` 가 Trigger 안 로직을 막는다).
- Handler 에는 이벤트 분기와 대상 레코드 고르기만 두고, 실제 로직은 Service 에 둔다.
- 루프 변수 이름을 객체 이름과 같게(`Account account`) 쓰지 않는다. Apex 는 대소문자를 구분하지 않아 `Account.OwnerId` 가 필드 토큰이 아니라 변수의 값으로 해석된다.
- 오버라이드할 수 있는 메서드: `beforeInsert(newList)`, `beforeUpdate(newList, oldMap)`, `beforeDelete(oldList, oldMap)`, `afterInsert(newList, newMap)`, `afterUpdate(newList, oldMap)`, `afterDelete(oldList, oldMap)`, `afterUndelete(newList, newMap)`.

## 우회

| 상황 | 방법 |
| --- | --- |
| 코드 안에서 특정 Handler 를 잠깐 끈다 (일괄 보정 중 재실행 방지 등) | `TriggerHandler.bypass('AccountTriggerHandler');` → 처리 → `TriggerHandler.clearBypass('AccountTriggerHandler');` (같은 트랜잭션에서만 유효) |
| 데이터 이관·대량 보정 사용자 | Permission Set `PS_TriggerBypass`(Custom Permission `Bypass_Triggers`)를 **작업 기간에만** 할당 → 모든 Handler 우회. 할당·해제는 릴리스 이력서의 수동 작업으로 남긴다 |
| 테스트에서 다른 Handler 영향을 빼고 싶을 때 | `TriggerHandler.bypass(...)` 를 `Test.startTest()` 전에 |

- 우회는 Apex Trigger 만 끈다. Flow·Validation Rule·Duplicate Rule 은 따로 판단한다.
- `SystemLogEventTrigger`(Logger)는 `TriggerHandler` 를 쓰지 않으므로 우회 중에도 로그는 저장된다.

## 재귀

- 같은 Handler 가 자기 DML 로 다시 호출되면 깊이가 올라간다. `maxDepth`(기본 5)를 넘으면 `TriggerHandler.TriggerHandlerException` 이 난다. Handler 생성자에서 `maxDepth` 를 바꿀 수 있다.
- 한 번만 처리해야 하는 로직은 두 가지로 거른다.
  - `isChanged(record, oldMap, field)` — 값이 실제로 바뀐 레코드만 처리 (권장, 결과가 같으면 다시 실행되어도 무해하게 만든다)
  - `isRecursive()` — 바깥 실행이 끝나기 전에 다시 호출된 상태면 `true`
- 트랜잭션당 실행 횟수로 세지 않는다. 200건 단위 chunk 로 같은 Trigger 가 여러 번 호출되는 대량 DML 이 막히기 때문이다.

## 테스트

- Handler 테스트는 실제 DML 로 Trigger 를 태운다 (`TestDataFactory`). 기반 클래스 자체는 Core 의 `TriggerHandlerTest` 가 검증한다.
- 우회 동작은 `TestDataFactory.createUser(null, new List<String>{ 'PS_TriggerBypass' })` + `System.runAs` 로 확인한다.
