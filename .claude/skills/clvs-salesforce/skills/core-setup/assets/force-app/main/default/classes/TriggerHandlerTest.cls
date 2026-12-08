/**
 * CLVS Core — TriggerHandler 테스트
 * 표준 객체 DML 을 하지 않는다 (고객사 Org 의 필수 필드·Validation Rule 과 무관하게 통과해야 한다).
 */
@IsTest
private class TriggerHandlerTest {
    private static List<String> events = new List<String>();
    private static List<Boolean> recursiveFlags = new List<Boolean>();

    private class SampleHandler extends TriggerHandler {
        protected override void beforeInsert(List<SObject> newList) {
            TriggerHandlerTest.events.add('BEFORE_INSERT');
        }
        protected override void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
            TriggerHandlerTest.events.add('BEFORE_UPDATE');
        }
        protected override void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {
            TriggerHandlerTest.events.add('BEFORE_DELETE');
        }
        protected override void afterInsert(List<SObject> newList, Map<Id, SObject> newMap) {
            TriggerHandlerTest.events.add('AFTER_INSERT');
        }
        protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
            TriggerHandlerTest.events.add('AFTER_UPDATE');
        }
        protected override void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {
            TriggerHandlerTest.events.add('AFTER_DELETE');
        }
        protected override void afterUndelete(List<SObject> newList, Map<Id, SObject> newMap) {
            TriggerHandlerTest.events.add('AFTER_UNDELETE');
        }
    }

    /** 자기 자신을 끝없이 다시 호출하는 Handler (재귀 한도 확인용) */
    private class EndlessHandler extends TriggerHandler {
        protected override void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
            EndlessHandler nested = new EndlessHandler();
            nested.operation = System.TriggerOperation.BEFORE_UPDATE;
            nested.run();
        }
    }

    /** 한 번만 자기 자신을 다시 호출하고 isRecursive() 값을 기록하는 Handler */
    private class OnceNestedHandler extends TriggerHandler {
        protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
            TriggerHandlerTest.recursiveFlags.add(isRecursive());
            if (TriggerHandlerTest.recursiveFlags.size() == 1) {
                OnceNestedHandler nested = new OnceNestedHandler();
                nested.operation = System.TriggerOperation.AFTER_UPDATE;
                nested.run();
            }
        }
    }

    private static SampleHandler sampleFor(System.TriggerOperation operation) {
        SampleHandler handler = new SampleHandler();
        handler.operation = operation;
        return handler;
    }

    @IsTest
    static void dispatchesEveryTriggerOperation() {
        for (System.TriggerOperation operation : System.TriggerOperation.values()) {
            sampleFor(operation).run();
        }
        Assert.areEqual(System.TriggerOperation.values().size(), events.size(), '이벤트마다 해당 메서드가 한 번씩 호출된다');
        for (System.TriggerOperation operation : System.TriggerOperation.values()) {
            Assert.isTrue(events.contains(operation.name()), operation.name() + ' 메서드가 호출되어야 한다');
        }
    }

    @IsTest
    static void bypassSkipsOnlyTheNamedHandler() {
        TriggerHandler.bypass('SampleHandler');
        Assert.isTrue(TriggerHandler.isBypassed('SampleHandler'));
        sampleFor(System.TriggerOperation.BEFORE_INSERT).run();
        Assert.isTrue(events.isEmpty(), '우회한 Handler 는 실행되지 않는다');

        TriggerHandler.clearBypass('SampleHandler');
        sampleFor(System.TriggerOperation.BEFORE_INSERT).run();
        Assert.areEqual(1, events.size(), '우회를 해제하면 다시 실행된다');

        TriggerHandler.bypass('SampleHandler');
        TriggerHandler.bypass('OtherHandler');
        TriggerHandler.clearAllBypasses();
        Assert.isFalse(TriggerHandler.isBypassed('SampleHandler'));
        Assert.isFalse(TriggerHandler.isBypassed('OtherHandler'));
    }

    @IsTest
    static void stopsRecursionBeyondMaxDepth() {
        EndlessHandler handler = new EndlessHandler();
        handler.operation = System.TriggerOperation.BEFORE_UPDATE;
        try {
            handler.run();
            Assert.fail('재귀 깊이 한도를 넘으면 예외가 나야 한다');
        } catch (TriggerHandler.TriggerHandlerException e) {
            Assert.isTrue(e.getMessage().contains('EndlessHandler'), '예외 메시지에 Handler 이름이 있어야 한다: ' + e.getMessage());
        }
        // 예외가 나도 finally 에서 깊이를 되돌리므로 같은 트랜잭션의 다음 실행은 정상이다
        sampleFor(System.TriggerOperation.AFTER_INSERT).run();
        Assert.areEqual(1, events.size());
    }

    @IsTest
    static void reportsRecursiveCallOnlyInsideNestedRun() {
        OnceNestedHandler handler = new OnceNestedHandler();
        handler.operation = System.TriggerOperation.AFTER_UPDATE;
        handler.run();
        Assert.areEqual(new List<Boolean>{ false, true }, recursiveFlags, '바깥 실행은 false, 안쪽 실행은 true');
    }

    @IsTest
    static void detectsFieldChanges() {
        Id fakeId = Id.valueOf(Account.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() + '000000000001');
        Account newRecord = new Account(Id = fakeId, Name = 'acme');
        Map<Id, SObject> oldMap = new Map<Id, SObject>{ fakeId => new Account(Id = fakeId, Name = 'ACME') };
        Assert.isTrue(TriggerHandler.isChanged(newRecord, oldMap, Account.Name), '대소문자만 바뀌어도 변경이다');
        Assert.isFalse(TriggerHandler.isChanged(newRecord, oldMap, Account.Description), '둘 다 null 이면 변경이 아니다');
        Assert.isTrue(TriggerHandler.isChanged(newRecord, null, Account.Name), 'insert(oldMap 없음)는 변경으로 본다');
    }

    @IsTest
    static void bypassesAllHandlersForUsersWithBypassPermission() {
        User migrationUser = new User(
            ProfileId = UserInfo.getProfileId(),
            LastName = 'CLVS Core Bypass',
            Email = 'clvs.core.bypass@example.com',
            Username = UserInfo.getOrganizationId() + '.' + System.currentTimeMillis() + '.bypass@clvs-core.example.com',
            Alias = 'clvsbyp',
            TimeZoneSidKey = UserInfo.getTimeZone().getID(),
            LocaleSidKey = UserInfo.getLocale(),
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = UserInfo.getLanguage()
        );
        // User·PermissionSetAssignment 는 Setup 객체 — 실행 사용자 컨텍스트로 분리해 넣는다
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert migrationUser;
            PermissionSet bypassSet = [SELECT Id FROM PermissionSet WHERE Name = 'PS_TriggerBypass' LIMIT 1];
            insert new PermissionSetAssignment(AssigneeId = migrationUser.Id, PermissionSetId = bypassSet.Id);
        }

        System.runAs(migrationUser) {
            Assert.isTrue(TriggerHandler.isBypassed('AnyHandler'), 'Bypass_Triggers 보유자는 모든 Handler 를 우회한다');
            sampleFor(System.TriggerOperation.BEFORE_INSERT).run();
        }
        Assert.isTrue(events.isEmpty(), '우회 사용자 컨텍스트에서는 실행되지 않는다');
        Assert.isFalse(TriggerHandler.isBypassed('AnyHandler'), '권한이 없는 실행 사용자는 우회하지 않는다');
    }
}
