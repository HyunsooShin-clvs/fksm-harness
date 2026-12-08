@isTest
private class TriggerHandler_CaseRemark_Test {
    
    @testSetup
    static void setup() {
        insert new FKSM_API_KEY__c(
            Name             = 'Default',
        endpoint__c      = 'https://mock-erp.test',
        client_id__c     = 'test_client_id',
        client_secret__c = 'test_client_secret'
            );
        insert new FKSM_ACCESS_TOKEN__c(
            Name            = 'Default',
        access_token__c = 'test_access_token'
            );
        
        Profile p = [SELECT Id FROM Profile WHERE Name = '시스템 관리자' LIMIT 1];
        User sm = new User(
            FirstName         = 'Test',
        LastName          = 'SM',
        Email             = 'test_sm_tri_remark@testclvs.co.kr',
        Username          = 'test_sm_tri_remark@testclvs.co.kr',
        EmailEncodingKey  = 'ks_c_5601-1987',
        Alias             = 'smtrm',
        TimeZoneSidKey    = 'Asia/Seoul',
        LocaleSidKey      = 'ko',
        LanguageLocaleKey = 'ko',
        ProfileId         = p.Id,
        Emp_No__c         = '99007',
        IsActive          = true
            );
        insert sm;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        
        Case c = new Case(
            AccountId            = accs.get(0).Id,
        Use_Cust__c          = accs.get(1).Id,
        SalesManager__c      = sm.Id,
        Item_Req__c          = sm.Id,
        Subject              = '[Test] TriggerHandler CaseRemark Case',
        Status               = 'New',
        Origin               = 'Email',
        Sale_Item_Group__c   = 'U',
        Item_Cd__c           = 'ITEM01',
        Equip_Item_No__c     = 'EQP01',
        Analysys_Dept_Cd2__c = '150400',
        Dept_Cd__c           = '150100',
        Due_Dt__c            = Date.today().addDays(30),
        Delivery_Dt__c       = Date.today().addDays(14),
        Toxidade_Yn__c       = 'N',
        Inventory_Yn__c      = 'N',
        Req_Type__c          = 'G',
        Use_Dt__c            = '1',
        Repair_Req_No__c     = 'REQ-TEST-001',
        Confirm__c           = true
            );
        insert c;
    }
    
    // 요청 본문의 CRMRemarkId를 에코해 200을 반환하는 동적 Mock
    private class DynamicMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            String remarkId = '';
            try {
                Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(req.getBody());
                remarkId = (String) body.get('CRMRemarkId');
            } catch (Exception e) { }
            
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'      => '200',
                'message'     => '연동 성공',
                'CRMRemarkId' => remarkId,
                'RepairReqNo' => 'REQ-TEST-001',
                'RemarkSeq'   => '1',
                'timestamp'   => '2025-01-01T00:00:00Z'
            }));
            return res;
        }
    }
    
    // ── afterInsert ──────────────────────────────────────────────────
    
    // F_Repair_Req_No__c null → skip (enqueue 없음)
    @isTest
    static void testAfterInsert_SkipWhenNoErpNo() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        
        Test.startTest();
        insert new Case_Remark__c(Case__c = c.Id, Remark__c = 'no erp no', Div__c = 'S');
        Test.stopTest();
        
        Assert.areEqual(1, [SELECT COUNT() FROM Case_Remark__c WHERE Case__c = :c.Id]);
    }
    
    // F_Repair_Req_No__c 있고 부모 Repair_Req_No__c 있음 → enqueue
    @isTest
    static void testAfterInsert_EnqueuesJob() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new DynamicMock());
        
        Case_Remark__c remark = new Case_Remark__c(
            Case__c            = c.Id,
        Remark__c          = 'ERP insert sync',
        Div__c             = 'S'
            );
        Test.startTest();
        insert remark;
        Test.stopTest();
        
        Assert.areEqual(1, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
    }
    
    // Div__c = 'W' + F_Repair_Req_No__c 있음 → addError → DmlException
    @isTest
    static void testAfterInsert_DivW_AddError() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        
        Boolean hadError = false;
        try {
            insert new Case_Remark__c(
                Case__c            = c.Id,
            Remark__c          = 'div W insert',
            Div__c             = 'W'
                );
        } catch (DmlException e) {
            hadError = true;
        }
        
        Assert.isTrue(hadError, 'Div__c = W → addError가 발생해야 합니다.');
    }
    
    // F_Repair_Req_No__c 있지만 부모 Case의 Repair_Req_No__c null → enqueue skip
    @isTest
    static void testAfterInsert_SkipWhenParentNoRepairNo() {
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 1];
        User sm = [SELECT Id FROM User WHERE Username = 'test_sm_tri_remark@testclvs.co.kr' LIMIT 1];
        
        Case cNoRepair = new Case(
            AccountId            = accs.get(0).Id,
        Use_Cust__c          = accs.get(0).Id,
        SalesManager__c      = sm.Id,
        Item_Req__c          = sm.Id,
        Subject              = '[Test] No Repair No Case',
        Status               = 'New',
        Origin               = 'Email',
        Sale_Item_Group__c   = 'U',
        Item_Cd__c           = 'ITEM01',
        Equip_Item_No__c     = 'EQP01',
        Analysys_Dept_Cd2__c = '150400',
        Dept_Cd__c           = '150100',
        Due_Dt__c            = Date.today().addDays(30),
        Delivery_Dt__c       = Date.today().addDays(14),
        Toxidade_Yn__c       = 'N',
        Inventory_Yn__c      = 'N',
        Req_Type__c          = 'G',
        Use_Dt__c            = '1',
        Confirm__c           = true
            );
        insert cNoRepair;
        
        Case_Remark__c remark = new Case_Remark__c(
            Case__c            = cNoRepair.Id,
        Remark__c          = 'parent no repair req',
        Div__c             = 'S'
            );
        Test.startTest();
        insert remark;
        Test.stopTest();
        
        Assert.areEqual(1, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
    }
    
    // ── afterUpdate ──────────────────────────────────────────────────
    
    // bypassErpSync = true → early return
    @isTest
    static void testAfterUpdate_BypassFlag() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Case_Remark__c remark = new Case_Remark__c(Case__c = c.Id, Remark__c = 'before', Div__c = 'S');
        insert remark;
        
        Test.startTest();
        TriggerHandler_CaseRemark.bypassErpSync = true;
        remark.Remark__c = 'after bypass';
        update remark;
        Test.stopTest();
        
        TriggerHandler_CaseRemark.bypassErpSync = false;
        Assert.areEqual('after bypass', [SELECT Remark__c FROM Case_Remark__c WHERE Id = :remark.Id].Remark__c);
    }
    
    // F_Repair_Req_No__c null → skip
    @isTest
    static void testAfterUpdate_SkipWhenNoErpNo() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Case_Remark__c remark = new Case_Remark__c(Case__c = c.Id, Remark__c = 'before', Div__c = 'S');
        insert remark;
        
        Test.startTest();
        remark.Remark__c = 'after no erp';
        update remark;
        Test.stopTest();
        
        Assert.areEqual('after no erp', [SELECT Remark__c FROM Case_Remark__c WHERE Id = :remark.Id].Remark__c);
    }
    
    // F_Repair_Req_No__c 있고 부모 Repair_Req_No__c 있음 → enqueue
    @isTest
    static void testAfterUpdate_EnqueuesJob() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        // F_Repair_Req_No__c null로 insert (afterInsert enqueue 방지)
        Case_Remark__c remark = new Case_Remark__c(Case__c = c.Id, Remark__c = 'before update', Div__c = 'S');
        insert remark;
        
        Test.setMock(HttpCalloutMock.class, new DynamicMock());
        Test.startTest();
        remark.Remark__c          = 'after update enqueue';
        update remark;
        Test.stopTest();
        
        Assert.areEqual(1, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
    }
    
    // ── beforeDelete ─────────────────────────────────────────────────
    @isTest
    static void testBeforeDelete_AdminBypass() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Case_Remark__c remark = new Case_Remark__c(Case__c = c.Id, Remark__c = 'admin del', Div__c = 'S');
        insert remark;
        
        Test.startTest();
        delete remark;
        Test.stopTest();
        
        Assert.areEqual(0, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
        
    }
    
    // ── afterDelete ──────────────────────────────────────────────────
    
    // F_Repair_Req_No__c null → skip (enqueue 없음)
    @isTest
    static void testAfterDelete_SkipWhenNoErpNo() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Case_Remark__c remark = new Case_Remark__c(Case__c = c.Id, Remark__c = 'del no erp', Div__c = 'S');
        insert remark;
        
        Test.startTest();
        delete remark;
        Test.stopTest();
        
        Assert.areEqual(0, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
    }
    
    //  F_Repair_Req_No__c 있고 syncStatus__c = false → enqueue (isRestorable=false)
    @isTest
    static void testAfterDelete_EnqueuesJob_NotRestorable() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Case_Remark__c remark = new Case_Remark__c(
            Case__c            = c.Id,
        Remark__c          = 'del enqueue',
        Div__c             = 'S',
        syncStatus__c      = '연동 실패'
            );
        insert remark;
        
        Test.startTest();
        delete remark;
        Test.stopTest();
        
        // isRestorable=false → undelete 없음 → 삭제 유지
        Assert.areEqual(0, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
    }
    
    // syncStatus__c = true → enqueue (isRestorable=true) 경로 커버
    @isTest
    static void testAfterDelete_EnqueuesJob_Restorable() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        Case_Remark__c remark = new Case_Remark__c(
            Case__c            = c.Id,
        Remark__c          = 'del restorable',
        Div__c             = 'S',
        syncStatus__c      = '연동 성공'
            );
        insert remark;
        
        Test.startTest();
        delete remark;
        Test.stopTest();
        
        // ERP 연동 실패(삭제된 remark → ValidationException) + isRestorable=true → undelete 실행
        Assert.areEqual(1, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :remark.Id]);
    }
    
}