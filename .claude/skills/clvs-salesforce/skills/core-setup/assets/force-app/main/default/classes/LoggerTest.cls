/**
 * CLVS Core — Logger · SystemLogEventTrigger 테스트
 * SystemLog__c 확인 조회는 실행 사용자의 필드 권한과 무관하게 저장 결과를 보기 위해 WITH SYSTEM_MODE 로 한다.
 */
@IsTest
private class LoggerTest {
    private class SampleException extends Exception {
    }

    @IsTest
    static void errorWithExceptionIsSavedAsSystemLog() {
        Test.startTest();
        try {
            throw new SampleException('ERP 응답 없음', new SampleException('timeout'));
        } catch (SampleException e) {
            Logger.error('LoggerTest.errorWithException', e, new List<Id>{ UserInfo.getUserId() });
        }
        Test.stopTest(); // 발행한 Platform Event 를 전달 → SystemLogEventTrigger 실행

        // 검증용 조회 — 필드 권한과 무관하게 저장 결과를 본다
        List<SystemLog__c> logs = [SELECT Level__c, Source__c, Message__c, ExceptionType__c, StackTrace__c, RecordIds__c, RequestId__c, Quiddity__c, User__c FROM SystemLog__c WITH SYSTEM_MODE];
        Assert.areEqual(1, logs.size(), '로그 1건이 저장되어야 한다');
        SystemLog__c log = logs[0];
        Assert.areEqual(Logger.LEVEL_ERROR, log.Level__c);
        Assert.areEqual('LoggerTest.errorWithException', log.Source__c);
        Assert.isTrue(log.ExceptionType__c.endsWith('SampleException'), log.ExceptionType__c);
        Assert.isTrue(log.Message__c.contains('ERP 응답 없음'), log.Message__c);
        Assert.isTrue(log.Message__c.contains('timeout'), '원인 예외(cause)도 메시지에 남는다');
        Assert.isTrue(log.RecordIds__c.contains(UserInfo.getUserId()));
        Assert.areEqual(UserInfo.getUserId(), log.User__c);
        Assert.isNotNull(log.RequestId__c);
        Assert.isNotNull(log.Quiddity__c);
    }

    @IsTest
    static void everyOverloadPublishesOnce() {
        Test.startTest();
        Logger.error('A', 'message');
        Logger.error('B', new SampleException('x'));
        Logger.warn('C', 'message');
        Logger.warn('D', 'message', new List<Id>{ UserInfo.getUserId() });
        Logger.info('E', 'message');
        Assert.areEqual(5, Logger.publishCount, '호출 1번 = 발행 1번');
        Test.stopTest();

        Map<String, String> levelBySource = new Map<String, String>();
        // 검증용 조회
        for (SystemLog__c log : [SELECT Source__c, Level__c FROM SystemLog__c WITH SYSTEM_MODE]) {
            levelBySource.put(log.Source__c, log.Level__c);
        }
        Assert.areEqual(Logger.LEVEL_ERROR, levelBySource.get('A'));
        Assert.areEqual(Logger.LEVEL_ERROR, levelBySource.get('B'));
        Assert.areEqual(Logger.LEVEL_WARN, levelBySource.get('C'));
        Assert.areEqual(Logger.LEVEL_WARN, levelBySource.get('D'));
        Assert.areEqual(Logger.LEVEL_INFO, levelBySource.get('E'));
    }

    @IsTest
    static void entriesArePublishedTogetherAndLevelsNormalized() {
        Test.startTest();
        Logger.log(
            new List<Logger.Entry>{
                new Logger.Entry('warning', 'Bulk', 'first'),
                new Logger.Entry('INFO', 'Bulk', 'second'),
                new Logger.Entry(null, 'Bulk', 'third'),
                new Logger.Entry('Error', 'Bulk', 'x'.repeat(40000))
            }
        );
        Assert.areEqual(1, Logger.publishCount, '여러 건이어도 발행은 1번');
        Test.stopTest();

        Map<String, Integer> countByLevel = new Map<String, Integer>();
        Integer longest = 0;
        // 검증용 조회
        for (SystemLog__c log : [SELECT Level__c, Message__c FROM SystemLog__c WITH SYSTEM_MODE]) {
            Integer count = countByLevel.containsKey(log.Level__c) ? countByLevel.get(log.Level__c) : 0;
            countByLevel.put(log.Level__c, count + 1);
            longest = Math.max(longest, log.Message__c.length());
        }
        Assert.areEqual(1, countByLevel.get(Logger.LEVEL_WARN));
        Assert.areEqual(1, countByLevel.get(Logger.LEVEL_INFO));
        Assert.areEqual(2, countByLevel.get(Logger.LEVEL_ERROR), '레벨이 없으면 Error');
        Assert.areEqual(32768, longest, '긴 메시지는 필드 길이에 맞춰 자른다');
    }

    @IsTest
    static void saveResultFailuresAreLoggedAsOneEntry() {
        List<SystemLog__c> records = new List<SystemLog__c>{
            new SystemLog__c(Level__c = 'NotALevel', Source__c = 'invalid'),
            new SystemLog__c(Level__c = Logger.LEVEL_INFO, Source__c = 'valid')
        };
        // 테스트 데이터 — 제한 Picklist 에 없는 값으로 1건만 실패시킨다 (필드 권한과 무관하게 실행)
        List<Database.SaveResult> results = Database.insert(records, false, AccessLevel.SYSTEM_MODE);

        Test.startTest();
        Integer failed = Logger.logSaveResults('LoggerTest.saveResults', results, records);
        Assert.areEqual(0, Logger.logSaveResults('LoggerTest.empty', new List<Database.SaveResult>(), null));
        Test.stopTest();

        Assert.areEqual(1, failed);
        Assert.areEqual(1, Logger.publishCount, '실패가 없으면 발행하지 않는다');
        // 검증용 조회
        SystemLog__c log = [SELECT Message__c FROM SystemLog__c WHERE Source__c = 'LoggerTest.saveResults' WITH SYSTEM_MODE];
        Assert.isTrue(log.Message__c.startsWith('1/2건 저장 실패'), log.Message__c);
        Assert.isTrue(log.Message__c.contains('[0]'), '실패한 행 번호를 남긴다');
    }

    @IsTest
    static void dropsLogsBeyondPublishLimitWithoutThrowing() {
        Logger.maxPublishPerTransaction = 1;
        Logger.info('Limit', 'first');
        Logger.info('Limit', 'second');
        Assert.areEqual(1, Logger.publishCount);
        Assert.areEqual(1, Logger.droppedCount, '한도를 넘은 로그는 버리고 예외를 던지지 않는다');
    }

    @IsTest
    static void standardUserCanPublishLogs() {
        User standardUser = new User(
            ProfileId = standardProfileId(),
            LastName = 'CLVS Core Logger',
            Email = 'clvs.core.logger@example.com',
            Username = UserInfo.getOrganizationId() + '.' + System.currentTimeMillis() + '.logger@clvs-core.example.com',
            Alias = 'clvslog',
            TimeZoneSidKey = UserInfo.getTimeZone().getID(),
            LocaleSidKey = UserInfo.getLocale(),
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = UserInfo.getLanguage()
        );
        // User 는 Setup 객체 — 실행 사용자 컨텍스트로 분리해 넣는다
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert standardUser;
        }

        Test.startTest();
        System.runAs(standardUser) {
            Logger.warn('LoggerTest.standardUser', '관리자 권한이 없는 사용자도 로그를 남긴다');
        }
        Test.stopTest();

        // 검증용 조회
        SystemLog__c log = [SELECT User__c FROM SystemLog__c WHERE Source__c = 'LoggerTest.standardUser' WITH SYSTEM_MODE];
        Assert.areEqual(standardUser.Id, log.User__c, 'API 67.0 user mode 에서도 일반 사용자 로그가 저장되어야 한다');
    }

    @IsTest
    static void nonTriggerContextDoesNothing() {
        new SystemLogEventTriggerHandler().run();
        // 검증용 조회
        Assert.areEqual(0, [SELECT COUNT() FROM SystemLog__c WITH SYSTEM_MODE], 'Trigger 밖에서 호출하면 아무것도 하지 않는다');
    }

    /** 관리자 권한(Modify All Data)이 없는 Salesforce 라이선스 Profile. Profile 이름은 Org 언어마다 달라 권한으로 찾는다. */
    private static Id standardProfileId() {
        List<Profile> profiles = [
            SELECT Id
            FROM Profile
            WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE AND PermissionsViewAllData = FALSE
            ORDER BY Name
            LIMIT 1
        ];
        return profiles.isEmpty() ? UserInfo.getProfileId() : profiles[0].Id;
    }
}
