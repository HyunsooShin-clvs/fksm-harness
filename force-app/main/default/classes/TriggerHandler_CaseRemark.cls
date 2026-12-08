public class TriggerHandler_CaseRemark extends TriggerHandler {
    public static Boolean bypassErpSync = false;
    
    private List<Case_Remark__c> oldList;
    private List<Case_Remark__c> newList;
    private Map<Id, Case_Remark__c> oldMap;
    private Map<Id, Case_Remark__c> newMap;
    
    private static Boolean isCalledByIntegrationUser;
    private static Boolean isCalledBySystemAdministrator;
    private static final String FLAG_UPSERT = 'C';
    private static final String FLAG_DELETE = 'D';
    private static final String API_PROFILE = 'Minimum Access - API Only Integrations';
    private static final String ADMIN_PROFILE = '시스템 관리자';
    
    public TriggerHandler_CaseRemark() {
        this.oldList = (List<Case_Remark__c>) Trigger.old;
        this.newList = (List<Case_Remark__c>) Trigger.new;
        this.oldMap = (Map<Id, Case_Remark__c>) Trigger.oldMap;
        this.newMap = (Map<Id, Case_Remark__c>) Trigger.newMap;
    }
    
    public override void beforeInsert() {
        Map<Id, User> userMap = new Map<Id, User>([SELECT Id, Department__c FROM User]);
        for (Case_Remark__c remark : newList) {
            if (remark.In_Dept_Cd__c == null) {
                remark.In_Dept_Cd__c = userMap.get(remark.OwnerId).Department__c;
            }
        }
    }
    
    public override void afterInsert() {
        if (isCalledByIntegrationUser()) return;
        Map<Id, Set<Id>> caseToRemarkIds = new Map<Id, Set<Id>>();
        
        for (Case_Remark__c remark : newList) {
            if (remark.F_Repair_Req_No__c == null) continue;
            if (remark.Div__c == 'W') remark.addError('구분이 생산인 데이터는 CRM에서 생성할 수 없습니다.');
            
            if (!caseToRemarkIds.containsKey(remark.Case__c)) {
                caseToRemarkIds.put(remark.Case__c, new Set<Id>());
            }
            caseToRemarkIds.get(remark.Case__c).add(remark.Id);
        }
        
        if (caseToRemarkIds.isEmpty()) {
            return;
        }
        
        Map<Id, Case> parentCases = new Map<Id, Case>(
            [SELECT Id, Repair_Req_No__c
            FROM Case
            WHERE Id IN :caseToRemarkIds.keySet()
            WITH USER_MODE]
            );
        
        for (Id caseId : caseToRemarkIds.keySet()) {
            Case parent = parentCases.get(caseId);
            if (parent == null || parent.Repair_Req_No__c == null) continue;
            System.enqueueJob(new Que_CaseRemarkErpSync(caseId, new List<Id>(caseToRemarkIds.get(caseId)), FLAG_UPSERT));
        }
    }
    
    public override void beforeUpdate() {
        Map<Id, User> userMap = new Map<Id, User>([SELECT Id, Department__c FROM User]);
        for (Case_Remark__c remark : newList) {
            if (remark.In_Dept_Cd__c == null) {
                remark.In_Dept_Cd__c = userMap.get(remark.OwnerId).Department__c;
            }
        }
    }
    
    public override void afterUpdate() {
        if (isCalledByIntegrationUser()) {
            return;
        }
        if (bypassErpSync) {
            return;
        }
        Map<Id, Set<Id>> caseToRemarkIds = new Map<Id, Set<Id>>();
        
        for (Case_Remark__c remark : newList) {
            if (remark.F_Repair_Req_No__c == null) continue;
            if (remark.Div__c == 'W') remark.addError('구분이 생산인 데이터는 CRM에서 생성할 수 없습니다.');
            
            if (!caseToRemarkIds.containsKey(remark.Case__c)) {
                caseToRemarkIds.put(remark.Case__c, new Set<Id>());
            }
            caseToRemarkIds.get(remark.Case__c).add(remark.Id);
        }
        
        if (caseToRemarkIds.isEmpty()) {
            return;
        }
        
        Map<Id, Case> parentCases = new Map<Id, Case>(
            [SELECT Id, Repair_Req_No__c
                FROM Case
                WHERE Id IN :caseToRemarkIds.keySet()
                WITH USER_MODE]
            );
        
        for (Id caseId : caseToRemarkIds.keySet()) {
            Case parent = parentCases.get(caseId);
            if (parent == null || parent.Repair_Req_No__c == null) continue;
            System.enqueueJob(new Que_CaseRemarkErpSync(caseId, new List<Id>(caseToRemarkIds.get(caseId)), FLAG_UPSERT));
        }
        
    }
    
    
    public override void beforeDelete() {
        if (isCalledBySystemAdministrator()) return;
        if (isCalledByIntegrationUser()) return;
        for (Case_Remark__c remark : oldList) {
            if (remark.Div__c == 'W') remark.addError('구분이 생산인 데이터는 CRM에서 삭제할 수 없습니다.');
        }
    }
    
    
    public override void afterDelete() {
        if (isCalledByIntegrationUser()) return;
        Map<Id, List<Id>> caseToRestorableIds    = new Map<Id, List<Id>>();
        Map<Id, List<Id>> caseToNonRestorableIds = new Map<Id, List<Id>>();
        
        for (Case_Remark__c remark : oldList) {
            if (remark.F_Repair_Req_No__c == null) continue;
            if (remark.Div__c == 'W') continue;
            
            Map<Id, List<Id>> target = remark.syncStatus__c == '연동 성공' ? caseToRestorableIds : caseToNonRestorableIds;
            if (!target.containsKey(remark.Case__c)) target.put(remark.Case__c, new List<Id>());
            target.get(remark.Case__c).add(remark.Id);
        }
        
        for (Id cId : caseToRestorableIds.keySet()) {
            System.enqueueJob(new Que_CaseRemarkErpSync(cId, caseToRestorableIds.get(cId), FLAG_DELETE, true));
        }
        for (Id cId : caseToNonRestorableIds.keySet()) {
            System.enqueueJob(new Que_CaseRemarkErpSync(cId, caseToNonRestorableIds.get(cId), FLAG_DELETE, false));
        }
    }
    
    private static Boolean isCalledByIntegrationUser() {
        if (isCalledByIntegrationUser == null) {
            Profile p = [
                SELECT Name
                FROM Profile
                WHERE Id = :UserInfo.getProfileId()
                LIMIT 1
            ];
            isCalledByIntegrationUser = (p.Name == API_PROFILE);
        }
        return isCalledByIntegrationUser;
    }
    
    private static Boolean isCalledBySystemAdministrator() {
        if (isCalledBySystemAdministrator == null) {
            Profile p = [
                SELECT Name
                FROM Profile
                WHERE Id = :UserInfo.getProfileId()
                LIMIT 1
            ];
            isCalledBySystemAdministrator = (p.Name == ADMIN_PROFILE);
        }
        return isCalledBySystemAdministrator;
    }
    
}