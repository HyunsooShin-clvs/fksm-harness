/**
 * CLVS Core — FlowLogAction 테스트
 */
@IsTest
private class FlowLogActionTest {
    private static FlowLogAction.LogRequest newRequest(String source, String recordId, String level) {
        FlowLogAction.LogRequest request = new FlowLogAction.LogRequest();
        request.source = source;
        request.message = source + ' 실패';
        request.recordId = recordId;
        request.level = level;
        return request;
    }

    @IsTest
    static void logsAllRequestsWithOnePublish() {
        List<FlowLogAction.LogRequest> requests = new List<FlowLogAction.LogRequest>{
            newRequest('Opportunity_AS_CreateFollowUpTask', UserInfo.getUserId(), null),
            newRequest('Quote_AS_NotifyApprover', 'not-an-id', 'warn'),
            newRequest('Case_SCH_Escalation', null, 'Info')
        };

        Test.startTest();
        FlowLogAction.log(requests);
        Assert.areEqual(1, Logger.publishCount, 'Flow 일괄 실패도 발행은 1번');
        Test.stopTest();

        Map<String, SystemLog__c> bySource = new Map<String, SystemLog__c>();
        // 검증용 조회
        for (SystemLog__c log : [SELECT Source__c, Level__c, Message__c, RecordIds__c FROM SystemLog__c WITH SYSTEM_MODE]) {
            bySource.put(log.Source__c, log);
        }
        Assert.areEqual(3, bySource.size());
        SystemLog__c failed = bySource.get('Opportunity_AS_CreateFollowUpTask');
        Assert.areEqual(Logger.LEVEL_ERROR, failed.Level__c, '레벨이 없으면 Error');
        Assert.areEqual(UserInfo.getUserId(), failed.RecordIds__c);
        SystemLog__c warned = bySource.get('Quote_AS_NotifyApprover');
        Assert.areEqual(Logger.LEVEL_WARN, warned.Level__c);
        Assert.isNull(warned.RecordIds__c, 'Id 형식이 아니면 레코드 Id 로 남기지 않는다');
        Assert.isTrue(warned.Message__c.contains('not-an-id'), '대신 메시지에 원문을 붙인다');
        Assert.areEqual(Logger.LEVEL_INFO, bySource.get('Case_SCH_Escalation').Level__c);
    }
}
