@isTest
private class Client_Case_Remark_Test {
    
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
        User u = new User(
            FirstName         = 'Test',
        LastName          = 'RemarkUser',
        Email             = 'test_remark_user@testclvs.co.kr',
        Username          = 'test_remark_user@testclvs.co.kr',
        EmailEncodingKey  = 'ks_c_5601-1987',
        Alias             = 'rmku',
        TimeZoneSidKey    = 'Asia/Seoul',
        LocaleSidKey      = 'ko',
        LanguageLocaleKey = 'ko',
        ProfileId         = p.Id,
        Emp_No__c         = '99003',
        IsActive          = true
            );
        insert u;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        
        Case c = new Case(
            AccountId            = accs[0].Id,
        Use_Cust__c          = accs[1].Id,
        SalesManager__c      = u.Id,
        Item_Req__c          = u.Id,
        Subject              = '[Test] Remark Case',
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
        Repair_Req_No__c     = 'REQ-REMARK-001'
            );
        insert c;
        
        Case_Remark__c remark = new Case_Remark__c(
            Case__c          = c.Id,
        Remark__c        = 'Test Remark Content',
        Div__c           = 'S'
            );
        insert remark;
    }
    
    // ── Mocks ─────────────────────────────────────────────────────────────
    
    // 200 성공 Mock — CRMRemarkId에 실제 레코드 ID를 주입하여 updateSyncStatus DML 성공
    private class MockSuccess implements HttpCalloutMock {
        private String remarkId;
        MockSuccess(String remarkId) { this.remarkId = remarkId; }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'      => '200',
                'message'     => '연동 성공',
                'CRMRemarkId' => remarkId,
                'RepairReqNo' => 'REQ-REMARK-001',
                'RemarkSeq'   => '1',
                'timestamp'   => '2025-01-01T00:00:00Z'
            }));
            return res;
        }
    }
    
    // 401 → 두 번째 호출(Ctr_GetAccessToken)은 200
    private class Mock401 implements HttpCalloutMock {
        private String remarkId;
        private Integer callCount = 0;
        Mock401(String remarkId) { this.remarkId = remarkId; }
        public HttpResponse respond(HttpRequest req) {
            callCount++;
            HttpResponse res = new HttpResponse();
            if (callCount == 1) {
                res.setStatusCode(401);
                res.setBody(JSON.serialize(new Map<String, Object>{
                    'status'      => '401',
                    'message'     => 'Unauthorized',
                    'CRMRemarkId' => remarkId,
                    'RepairReqNo' => 'REQ-REMARK-001',
                    'RemarkSeq'   => '1'
                }));
            } else {
                res.setStatusCode(200);
                res.setBody('{"access_token":"new_token","token_type":"Bearer"}');
            }
            return res;
        }
    }
    
    // 임의 상태코드 에러 Mock — updateSyncStatus가 실행되도록 실제 ID 포함
    private class MockError implements HttpCalloutMock {
        private Integer code;
        private String  remarkId;
        MockError(Integer code, String remarkId) {
            this.code     = code;
            this.remarkId = remarkId;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'      => String.valueOf(code),
                'message'     => 'Error',
                'CRMRemarkId' => remarkId,
                'RepairReqNo' => 'REQ-REMARK-001',
                'RemarkSeq'   => '1'
            }));
            return res;
        }
    }
    
    // ── 헬퍼 ──────────────────────────────────────────────────────────────
    
    private static Case getTestCase() {
        return [SELECT Id FROM Case WHERE Subject = '[Test] Remark Case' LIMIT 1];
    }
    
    private static Case_Remark__c getTestRemark() {
        return [SELECT Id FROM Case_Remark__c LIMIT 1];
    }
    
    // ── 성공 케이스 ───────────────────────────────────────────────────────
    
    @isTest
    static void testSuccess_upsert() {
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        Test.setMock(HttpCalloutMock.class, new MockSuccess(remark.Id));
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
        Assert.areEqual('성공', result.get('label'));
        Assert.isTrue(((String) result.get('message')).contains('성공'));
    }
    
    // DELETE flag → updateSyncStatus 미실행 분기 커버
    @isTest
    static void testSuccess_delete() {
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        Test.setMock(HttpCalloutMock.class, new MockSuccess(remark.Id));
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'D');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
    }
    
    // ── 오류 상태코드 ──────────────────────────────────────────────────────
    
    @isTest
    static void test401Unauthorized() {
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        Test.setMock(HttpCalloutMock.class, new Mock401(remark.Id));
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual('실패', result.get('label'));
    }
    
    @isTest
    static void test400BadRequest() {
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        Test.setMock(HttpCalloutMock.class, new MockError(400, remark.Id));
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.isTrue(((String) result.get('message')).contains('필수값'));
    }
    
    @isTest
    static void test4xxClientError() {
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        Test.setMock(HttpCalloutMock.class, new MockError(403, remark.Id));
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.isTrue(((String) result.get('message')).contains('시스템 에러'));
    }
    
    @isTest
    static void test5xxServerError() {
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        Test.setMock(HttpCalloutMock.class, new MockError(500, remark.Id));
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.isTrue(((String) result.get('message')).contains('서버 에러'));
    }
    
    // ── 예외 케이스 ───────────────────────────────────────────────────────
    
    @isTest
    static void testCaseNotFound() {
        Case temp = new Case(Subject = '[Test] Temp Remark', Status = 'New', Origin = 'Email');
        insert temp;
        Id tempId = temp.Id;
        delete temp;
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(tempId, tempId, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
    }
    
    @isTest
    static void testMissingApiKey() {
        delete [SELECT Id FROM FKSM_API_KEY__c];
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('Endpoint를 찾을 수 없습니다'));
    }
    
    @isTest
    static void testMissingAccessToken() {
        delete [SELECT Id FROM FKSM_ACCESS_TOKEN__c];
        Case c = getTestCase();
        Case_Remark__c remark = getTestRemark();
        
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, remark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('Access Token을 가져올 수 없습니다'));
    }
    
    // 다른 케이스 소속 Remark ID 전달 → subquery 결과 없음 → null 반환
    @isTest
    static void testEmptyRemarks() {
        Case c = getTestCase();
        
        Case otherCase = new Case(Subject = '[Test] Other Remark Case', Status = 'New', Origin = 'Email');
        insert otherCase;
        
        Case_Remark__c otherRemark = new Case_Remark__c(
            Case__c   = otherCase.Id,
        Remark__c = 'Other Remark',
        Div__c    = 'S'
            );
        insert otherRemark;
        
        // c와 관련없는 remarkId → Case__r 서브쿼리 결과 없음 → requestList 비어있음
        Test.startTest();
        Map<String, Object> result = Client_Case_Remark.requestApi(c.Id, otherRemark.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
    }
    
    // ── apiResponse 헬퍼 ──────────────────────────────────────────────────
    
    @isTest
    static void testApiResponseSuccess() {
        Map<String, Object> result = Client_Case_Remark.apiResponse('success', 200, '성공 메시지');
        Assert.areEqual('성공', result.get('label'));
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
        Assert.areEqual('성공 메시지', result.get('message'));
    }
    
    @isTest
    static void testApiResponseError() {
        Map<String, Object> result = Client_Case_Remark.apiResponse('error', 500, '실패 메시지');
        Assert.areEqual('실패', result.get('label'));
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(500, result.get('statusCode'));
        Assert.areEqual('실패 메시지', result.get('message'));
    }
}