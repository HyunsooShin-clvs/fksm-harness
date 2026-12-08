@isTest
private class Ctr_SyncCaseErp_Test {
    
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
        Email             = 'test_sm_synccaseerp@testclvs.co.kr',
        Username          = 'test_sm_synccaseerp@testclvs.co.kr',
        EmailEncodingKey  = 'ks_c_5601-1987',
        Alias             = 'smce',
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
        
        Case c = new Case(
            AccountId            = accs.get(0).Id,
        Use_Cust__c          = accs.get(1).Id,
        SalesManager__c      = sm.Id,
        Item_Req__c          = sm.Id,
        Subject              = '[Test] SyncCaseErp Case',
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
        insert c;
    }
    
    // Flow Response
    
    
    // HTTP 200 성공 응답 Mock
    private class Mock200 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'         => '200',
                'message'        => '연동 성공',
                'Case'           => 'INSERT',
                'CRMCustClaimId' => 'test-id',
                'RepairReqNo'    => 'REQ-SYNC-001',
                'timestamp'      => '2025-01-01T00:00:00Z'
            }));
            return res;
        }
    }
    
    // 고정 상태코드 범용 Mock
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
    
    // ── null / empty 입력 ────────────────────────────────────────────────
    
    @isTest
    static void testNullRequests() {
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(null);
        Test.stopTest();
        
        Assert.isNotNull(results);
        Assert.areEqual(0, results.size());
    }
    
    @isTest
    static void testEmptyRequests() {
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
            new List<Ctr_SyncCaseErp.Request>()
            );
        Test.stopTest();
        
        Assert.isNotNull(results);
        Assert.areEqual(0, results.size());
    }
    
    // ── 성공 ─────────────────────────────────────────────────────────────
    
    @isTest
    static void testSuccess() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] SyncCaseErp Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = c.Id;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(new List<Ctr_SyncCaseErp.Request>{ req });
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(true,  res.isSuccess);
        Assert.areEqual(200,   res.statusCode);
        Assert.areEqual('고객불만 ERP 연동에 성공했습니다', res.message);
    }
    
    // ── 오류 상태코드 ────────────────────────────────────────────────────
    
    @isTest
    static void testError400() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] SyncCaseErp Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(400, '{"error":"bad request"}'));
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = c.Id;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
        new List<Ctr_SyncCaseErp.Request>{ req }
        );
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(false, res.isSuccess);
        Assert.areEqual(400,   res.statusCode);
        Assert.isTrue(res.message.contains('필수값'));
    }
    
    @isTest
    static void testError404() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] SyncCaseErp Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(404, '{"error":"not found"}'));
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = c.Id;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
        new List<Ctr_SyncCaseErp.Request>{ req }
        );
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(false, res.isSuccess);
        Assert.areEqual(404,   res.statusCode);
        Assert.isTrue(res.message.contains('시스템 에러가 발생하였습니다'));
    }
    
    @isTest
    static void testError500() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] SyncCaseErp Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(500, '{"error":"internal server error"}'));
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = c.Id;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
        new List<Ctr_SyncCaseErp.Request>{ req }
        );
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(false, res.isSuccess);
        Assert.areEqual(500,   res.statusCode);
        Assert.isTrue(res.message.contains('서버 에러가 발생하였습니다'));
    }
    
    // ── ValidationException → Client_Case 내부 처리 후 error 반환 ────────
    
    @isTest
    static void testCaseNotFound() {
        Case temp = new Case(Subject = '[Test] Temp Sync', Status = 'New', Origin = 'Email');
        insert temp;
        Id tempId = temp.Id;
        delete temp;
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = tempId;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
        new List<Ctr_SyncCaseErp.Request>{ req }
        );
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(false, res.isSuccess);
        Assert.areEqual(400,   res.statusCode);
    }
    
    @isTest
    static void testMissingApiKey() {
        delete [SELECT Id FROM FKSM_API_KEY__c];
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] SyncCaseErp Case' LIMIT 1];
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = c.Id;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
        new List<Ctr_SyncCaseErp.Request>{ req }
        );
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(false, res.isSuccess);
        Assert.areEqual(400,   res.statusCode);
        Assert.isTrue(res.message.contains('Endpoint를 찾을 수 없습니다'));
    }
    
    @isTest
    static void testMissingAccessToken() {
        delete [SELECT Id FROM FKSM_ACCESS_TOKEN__c];
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] SyncCaseErp Case' LIMIT 1];
        
        Ctr_SyncCaseErp.Request req = new Ctr_SyncCaseErp.Request();
        req.recordId = c.Id;
        
        Test.startTest();
        List<Ctr_SyncCaseErp.Response> results = Ctr_SyncCaseErp.caseToErp(
        new List<Ctr_SyncCaseErp.Request>{ req }
        );
        Test.stopTest();
        
        Assert.areEqual(1, results.size());
        Ctr_SyncCaseErp.Response res = results.get(0);
        Assert.areEqual(false, res.isSuccess);
        Assert.areEqual(400,   res.statusCode);
        Assert.isTrue(res.message.contains('Access Token을 가져올 수 없습니다'));
    }
}