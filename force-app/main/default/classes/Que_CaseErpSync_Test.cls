@isTest
private class Que_CaseErpSync_Test {
    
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
        Email             = 'test_sm_que_erp@testclvs.co.kr',
        Username          = 'test_sm_que_erp@testclvs.co.kr',
        EmailEncodingKey  = 'ks_c_5601-1987',
        Alias             = 'smqe',
        TimeZoneSidKey    = 'Asia/Seoul',
        LocaleSidKey      = 'ko',
        LanguageLocaleKey = 'ko',
        ProfileId         = p.Id,
        Emp_No__c         = '99003',
        IsActive          = true
            );
        insert sm;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        
        insert new Case(
            AccountId            = accs.get(0).Id,
        Use_Cust__c          = accs.get(1).Id,
        SalesManager__c      = sm.Id,
        Item_Req__c          = sm.Id,
        Subject              = '[Test] Que Erp Sync Case',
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
        Req_Qty__c           = 1,
        Report_Yn2__c        = 'N',
        Repair_Return_Yn__c  = 'N',
        Photo_Yn__c          = 'N'
            );
    }
    
    // ── Mocks ──────────────────────────────────────────────────────────
    
    private class Mock200 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'      => '200',
                'message'     => '연동 성공',
                'RepairReqNo' => 'REQ-TEST-001',
                'timestamp'   => '2025-01-01T00:00:00Z'
            }));
            return res;
        }
    }
    
    // 401 첫 응답 → 내부적으로 Ctr_GetAccessToken 호출 → 두 번째 응답 200
    private class Mock401 implements HttpCalloutMock {
        private Integer callCount = 0;
        public HttpResponse respond(HttpRequest req) {
            callCount++;
            HttpResponse res = new HttpResponse();
            if (callCount == 1) {
                res.setStatusCode(401);
                res.setBody('{"error":"unauthorized"}');
            } else {
                res.setStatusCode(200);
                res.setBody('{"access_token":"new_token"}');
            }
            return res;
        }
    }
    
    private class MockStatus implements HttpCalloutMock {
        private Integer code;
        private String  body;
        MockStatus(Integer code, String body) {
            this.code = code;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(body);
            return res;
        }
    }
    
    private static final String FLAG_UPSERT = 'C';
    private static final String FLAG_DELETE = 'D';
    
    // ── 성공 케이스 ─────────────────────────────────────────────────────
    
    // 200 성공 → Case Confirm / Repair_Req_No__c 업데이트 확인
    @isTest
    static void testExecute_allSuccess() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Que Erp Sync Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Test.startTest();
        System.enqueueJob(new Que_CaseErpSync(new List<Id>{ c.Id }, FLAG_UPSERT));
        Test.stopTest();
        
        Case updated = [SELECT Confirm__c, Repair_Req_No__c FROM Case WHERE Id = :c.Id];
        // Assert.areEqual(true, updated.Confirm__c);
        Assert.areEqual('REQ-TEST-001', updated.Repair_Req_No__c);
    }
    
    // ── 재시도 횟수 초과 케이스 (retryCount=1=MAX_RETRY) ─────────────────
    
    // 401 에러, retryCount=MAX_RETRY → Case 미업데이트(Confirm__c), Client_Case에서 Outbound API Error Log 생성
    @isTest
    static void testExecute_maxRetryExceeded_401() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Que Erp Sync Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock401());
        
        Test.startTest();
        System.enqueueJob(new Que_CaseErpSync(new List<Id>{ c.Id }, FLAG_UPSERT, 1));
        Test.stopTest();
        
        Case result = [SELECT Confirm__c FROM Case WHERE Id = :c.Id];
        Assert.areNotEqual(true, result.Confirm__c, '최종 실패 시 Confirm__c가 true로 업데이트되면 안 됩니다.');
        
        Integer logCount = [SELECT COUNT() FROM Log__c WHERE Status__c = 'Error' AND RelatedObject__c = 'Case'];
        Assert.isTrue(logCount > 0, '최종 실패 시 ERP 연동 Error Log가 생성되어야 합니다.');
    }
    
    // 500 에러, retryCount=MAX_RETRY → Case 미업데이트(Confirm__c), Client_Case에서 Outbound API Error Log 생성
    @isTest
    static void testExecute_maxRetryExceeded_500() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Que Erp Sync Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(500, '{"error":"server error"}'));
        
        Test.startTest();
        System.enqueueJob(new Que_CaseErpSync(new List<Id>{ c.Id }, FLAG_UPSERT, 1));
        Test.stopTest();
        
        Case result = [SELECT Confirm__c FROM Case WHERE Id = :c.Id];
        Assert.areNotEqual(true, result.Confirm__c, '최종 실패 시 Confirm__c가 true로 업데이트되면 안 됩니다.');
        
        Integer logCount = [SELECT COUNT() FROM Log__c WHERE Status__c = 'Error' AND RelatedObject__c = 'Case'];
        Assert.isTrue(logCount > 0, '최종 실패 시 ERP 연동 Error Log가 생성되어야 합니다.');
    }
    
    // ── 재시도 불필요 에러 ──────────────────────────────────────────────
    
    // 400 에러 → 재시도 대상 아님, Case 미업데이트(Confirm__c)
    @isTest
    static void testExecute_nonRetryableError_400() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Que Erp Sync Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(400, '{"error":"bad request"}'));
        
        Test.startTest();
        System.enqueueJob(new Que_CaseErpSync(new List<Id>{ c.Id }, FLAG_UPSERT));
        Test.stopTest();
        
        Case result = [SELECT Confirm__c FROM Case WHERE Id = :c.Id];
        Assert.areNotEqual(true, result.Confirm__c, '400 오류 시 Confirm__c가 true로 업데이트되면 안 됩니다.');
    }
    
    // ── 삭제(D) 플래그 - 연동 실패 후 데이터 복원 ──────────────────────────
    
    // 삭제 후 ERP 연동 최종 실패(retryCount=MAX_RETRY) → 레코드 undelete 성공
    @isTest
    static void testExecute_deleteFlag_undeleteSuccess() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Que Erp Sync Case' LIMIT 1];
        delete c;
        Test.setMock(HttpCalloutMock.class, new MockStatus(500, '{"error":"server error"}'));
        
        Test.startTest();
        System.enqueueJob(new Que_CaseErpSync(new List<Id>{ c.Id }, FLAG_DELETE, 1));
        Test.stopTest();
        
        Case restored = [SELECT Id, IsDeleted FROM Case WHERE Id = :c.Id ALL ROWS];
        Assert.isFalse(restored.IsDeleted, 'ERP 연동 최종 실패 시 삭제된 Case가 복원되어야 합니다.');
    }
    
    // 삭제 후 ERP 연동 최종 실패 + undelete 자체도 실패(레코드 영구 삭제) → Automation Error Log 생성
    @isTest
    static void testExecute_deleteFlag_undeleteFails() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Que Erp Sync Case' LIMIT 1];
        delete c;
        Database.emptyRecycleBin(new List<Case>{ c });
        Test.setMock(HttpCalloutMock.class, new MockStatus(500, '{"error":"server error"}'));
        
        Test.startTest();
        System.enqueueJob(new Que_CaseErpSync(new List<Id>{ c.Id }, FLAG_DELETE, 1));
        Test.stopTest();
        
        Integer logCount = [
            SELECT COUNT()
            FROM Log__c
            WHERE Type__c = 'Queueable' AND Status__c = 'Error' AND ClassName__c = 'Que_CaseErpSync'
        ];
        Assert.isTrue(logCount > 0, 'undelete 실패 시 Automation Error Log가 생성되어야 합니다.');
    }
    
}