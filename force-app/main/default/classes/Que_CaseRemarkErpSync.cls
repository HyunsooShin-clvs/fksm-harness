public class Que_CaseRemarkErpSync implements Queueable, Database.AllowsCallouts {
    private Id caseId;
    private List<Id> remarkIds;
    private String flag;
    private Integer retryCount;
    private Boolean isRestorable;
    private static final Integer MAX_RETRY = 1;
    private static final String CLASSNAME = 'Que_CaseRemarkErpSync';
    private static final String AUTOMATION_RECORD_TYPE_ID = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Automation').getRecordTypeId();
    
    public Que_CaseRemarkErpSync(Id caseId, List<Id> remarkIds, String flag) {
        this(caseId, remarkIds, flag, 0, false);
    }
    
    public Que_CaseRemarkErpSync(Id caseId, List<Id> remarkIds, String flag, Boolean isRestorable) {
        this(caseId, remarkIds, flag, 0, isRestorable);
    }
    
    public Que_CaseRemarkErpSync(Id caseId, List<Id> remarkIds, String flag, Integer retryCount, Boolean isRestorable) {
        this.caseId = caseId;
        this.remarkIds = remarkIds;
        this.flag = flag;
        this.retryCount = retryCount;
        this.isRestorable = isRestorable;
    }
    
    public void execute(QueueableContext context) {
        if (remarkIds == null || remarkIds.isEmpty()) {
            return;
        }
        
        Id currentRemarkId = remarkIds[0];
        
        // 현재 ID 제거한 나머지 목록 — Queue 체이닝에 사용
        List<Id> remainingIds = new List<Id>(remarkIds);
        remainingIds.remove(0);
        
        Map<String, Object> result = Client_Case_Remark.requestApi(caseId, currentRemarkId, flag);
        
        Integer statusCode = (Integer) result.get('statusCode');
        String status = (String) result.get('status');
        
        if (status == 'error' && statusCode != null && (statusCode == 401 || statusCode >= 500) && retryCount < MAX_RETRY) {
            // 재시도: 현재 ID 포함한 전체 리스트 유지, retryCount만 증가
            if (!Test.isRunningTest()) {
                System.enqueueJob(new Que_CaseRemarkErpSync(caseId, remarkIds, flag, retryCount + 1, isRestorable));
            }
            return;
        } else if (status == 'error' && flag == 'D' && isRestorable) {
            Set<String> recipientIds = new Set<String>();
            List<Case_Remark__c> remarks = [
                SELECT Id, OwnerId
                FROM Case_Remark__c
                WHERE Id = :currentRemarkId
                WITH USER_MODE
                ALL ROWS
            ];
            for (Case_Remark__c re : remarks) {
                recipientIds.add(re.OwnerId);
            }
            
            String notificationTypeId = Clvs_Util.getCustomNotificationTypeIdUsingDeveloperName('Common_Notification');
            Clvs_Util.sendCustomNotification(notificationTypeId, recipientIds, currentRemarkId, '[Repair/AS Remark 알림]', 'Remark 삭제에 실패하여 레코드가 복원되었습니다.');
            
            List<Database.UndeleteResult> undeleteResults = Database.undelete(new List<Id>{ currentRemarkId }, false);
            if (!undeleteResults[0].isSuccess()) {
                Log.LogWrapper undeleteFailLog = new Log.LogWrapper();
                undeleteFailLog.recordTypeId = AUTOMATION_RECORD_TYPE_ID;
                undeleteFailLog.type = 'Queueable';
                undeleteFailLog.className = CLASSNAME;
                undeleteFailLog.status = 'Error';
                undeleteFailLog.errorMessage = 'ERP 연동 실패 후 복원(undelete) 실패';
                undeleteFailLog.relatedObject = 'Case_Remark__c';
                undeleteFailLog.relatedRecordId = new List<String>{ String.valueOf(currentRemarkId) };
                undeleteFailLog.startTime = Datetime.now();
                Log.createLog(undeleteFailLog);
            }
        }
        
        // 성공 또는 최종 실패 후 — 다음 remarkId 체이닝
        if (!remainingIds.isEmpty() && !Test.isRunningTest()) {
            System.enqueueJob(new Que_CaseRemarkErpSync(caseId, remainingIds, flag, 0, isRestorable));
        }
        
    }
}