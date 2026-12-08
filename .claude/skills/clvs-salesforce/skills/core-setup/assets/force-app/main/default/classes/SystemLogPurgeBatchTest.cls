/**
 * CLVS Core — SystemLogPurgeBatch 테스트
 */
@IsTest
private class SystemLogPurgeBatchTest {
    @IsTest
    static void deletesOnlyLogsOlderThanRetention() {
        List<SystemLog__c> logs = new List<SystemLog__c>{
            new SystemLog__c(Level__c = Logger.LEVEL_INFO, Source__c = 'old'),
            new SystemLog__c(Level__c = Logger.LEVEL_INFO, Source__c = 'recent')
        };
        // 테스트 데이터 — 실행 사용자의 필드 권한과 무관하게 넣는다
        Database.insert(logs, true, AccessLevel.SYSTEM_MODE);
        Test.setCreatedDate(logs[0].Id, DateTime.now().addDays(-100));

        Test.startTest();
        Database.executeBatch(new SystemLogPurgeBatch(90));
        Test.stopTest();

        // 검증용 조회
        List<SystemLog__c> remaining = [SELECT Source__c FROM SystemLog__c WITH SYSTEM_MODE];
        Assert.areEqual(1, remaining.size(), '보관 기간이 지난 로그만 지운다');
        Assert.areEqual('recent', remaining[0].Source__c);
    }

    @IsTest
    static void schedulesWithDefaultRetention() {
        Test.startTest();
        Id jobId = System.schedule('CLVS SystemLog 정리 테스트', '0 0 3 * * ?', new SystemLogPurgeBatch(0));
        Test.stopTest();

        // 검증용 조회
        CronTrigger job = [SELECT CronExpression FROM CronTrigger WHERE Id = :jobId WITH SYSTEM_MODE];
        Assert.areEqual('0 0 3 * * ?', job.CronExpression);
        Assert.areEqual(90, SystemLogPurgeBatch.DEFAULT_RETENTION_DAYS, '잘못된 보관 기간(0)은 기본값으로 바꾼다');
    }
}
