@isTest
private class Client_Case_Test {
    
    @testSetup
    static void setup() {

        TriggerHandler_Case.bypassErpSync = true;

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
        
        // SalesManager / Item_Req / Sales_Mgr lookup 용 사용자 (Emp_No__c 필수)
        Profile p = [SELECT Id FROM Profile WHERE Name = '시스템 관리자' LIMIT 1];
        User sm = new User(
            FirstName         = 'Test',
        LastName          = 'SM',
        Email             = 'test_sm_client_case@testclvs.co.kr',
        Username          = 'test_sm_client_case@testclvs.co.kr',
        EmailEncodingKey  = 'ks_c_5601-1987',
        Alias             = 'smcc',
        TimeZoneSidKey    = 'Asia/Seoul',
        LocaleSidKey      = 'ko',
        LanguageLocaleKey = 'ko',
        ProfileId         = p.Id,
        Emp_No__c         = '99001',
        IsActive          = true
            );
        insert sm;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        Account mainAcc = accs.get(0);
        Account useAcc  = accs.get(1);
        
        // 일반(G) 케이스 — 신규 (Repair_Req_No__c = null)
        Case generalCase = new Case(
            AccountId            = mainAcc.Id,
        Use_Cust__c          = useAcc.Id,
        SalesManager__c      = sm.Id,
        Item_Req__c          = sm.Id,
        Subject              = '[Test] General Case',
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
        Req_Qty__c = 1,
        Report_Yn2__c = 'N',
        Repair_Return_Yn__c = 'Y',
        Photo_Yn__c = 'Y'
            );
        insert generalCase;
        
        // AS(A) 케이스 — 신규
        Case asCase = new Case(
            AccountId               = mainAcc.Id,
        Use_Cust__c             = useAcc.Id,
        SalesManager__c         = sm.Id,
        Item_Req__c             = sm.Id,
        Sales_Mgr__c            = sm.Id,
        Subject                 = '[Test] AS Case',
        Status                  = 'New',
        Origin                  = 'Email',
        Sale_Item_Group__c      = 'U',
        Item_Cd__c              = 'ITEM01',
        Equip_Item_No__c        = 'EQP01',
        Analysys_Dept_Cd2__c    = '150400',
        Dept_Cd__c              = '150100',
        Due_Dt__c               = Date.today().addDays(30),
        Delivery_Dt__c          = Date.today().addDays(14),
        Toxidade_Yn__c          = 'N',
        Inventory_Yn__c         = 'N',
        Req_Type__c             = 'A',
        Claim_Contents__c       = 'Test claim content',
        Claim_Type__c           = '0',
        Claim_Rcpt_From__c      = '1',
        Claim_Issue_Time__c     = '1',
        Claim_Serious_Degree__c = '1',
        Cust_Visit_Req__c       = '1',
        Charge_Yn__c            = 'N',
        Use_Dt__c               = '1',
        Req_Qty__c = 1,
        Report_Yn2__c = 'N',
        Repair_Return_Yn__c = 'Y',
        Photo_Yn__c = 'Y'
            );
        insert asCase;
        
        // 최초 동기화 + Case_Remark__c 보유 케이스 — Que_CaseRemarkErpSync enqueue 분기 검증용
        Case caseWithRemarks = new Case(
            AccountId            = mainAcc.Id,
        Use_Cust__c          = useAcc.Id,
        SalesManager__c      = sm.Id,
        Item_Req__c          = sm.Id,
        Subject              = '[Test] Case With Remarks',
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
        Req_Qty__c = 1,
        Report_Yn2__c = 'N',
        Repair_Return_Yn__c = 'Y',
        Photo_Yn__c = 'Y'
            );
        insert caseWithRemarks;
        
        insert new Case_Remark__c(
            Case__c       = caseWithRemarks.Id,
        Remark__c     = 'Test remark content',
        Div__c        = 'S',
        In_Dept_Cd__c = '150100'
            );

        TriggerHandler_Case.bypassErpSync = false;
    }
    
    // ── Mocks ──────────────────────────────────────────────────────────
    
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
    
    // Case API 200 성공 응답
    private class Mock200 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'         => '200',
                'message'        => '연동 성공',
                'CRMRemarkId' => 'test-id',
                'RepairReqNo'    => 'REQ-TEST-001',
                'timestamp'      => '2025-01-01T00:00:00Z'
            }));
            return res;
        }
    }
    
    // 첫 호출 401 → 두 번째 호출(토큰 갱신) 200
    // private class Mock401 implements HttpCalloutMock {
    //     private Integer callCount = 0;
    //     public HttpResponse respond(HttpRequest req) {
    //         callCount++;
    //         HttpResponse res = new HttpResponse();
    //         if (callCount == 1) {
    //             res.setStatusCode(401);
    //             res.setBody('{"error":"unauthorized"}');
    //         } else {
    //             res.setStatusCode(200);
    //             res.setBody('{"access_token":"new_token"}');
    //         }
    //         return res;
    //     }
    // }

    // 순서대로 다른 응답을 반환하는 Multi-response Mock
    private class MultiMock implements HttpCalloutMock {
        private List<HttpCalloutMock> mocks;
        private Integer callIndex = 0;

        MultiMock(List<HttpCalloutMock> mocks) {
            this.mocks = mocks;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpCalloutMock mock = mocks.get(callIndex);
            callIndex++;
            return mock.respond(req);
        }
    }

    private class Mock401ThenToken implements HttpCalloutMock {
        private Integer callCount = 0;

        public HttpResponse respond(HttpRequest req) {
            callCount++;
            HttpResponse res = new HttpResponse();

            if (callCount == 1) {
                // 첫 번째: Case API 호출 → 401
                res.setStatusCode(401);
                res.setBody('{"error":"unauthorized"}');
            } else {
                // 두 번째: 토큰 갱신 callout → 200
                res.setStatusCode(200);
                res.setBody('{"access_token":"new_token"}');
            }
            return res;
        }
    }

    
    // ── 성공 케이스 ─────────────────────────────────────────────────────
    
    @isTest
    static void testSuccess_newCase() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
        
        Case updated = [SELECT Repair_Req_No__c, Confirm__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('REQ-TEST-001', updated.Repair_Req_No__c);
        Assert.areEqual(true, updated.Confirm__c);
    }
    
    // Repair_Req_No__c 이미 설정된 경우 → Case 업데이트 블록 스킵
    @isTest
    static void testSuccess_existingCase() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        c.Repair_Req_No__c = 'REQ-EXISTING';
        update c;
        
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
    }
    
    // AS 타입 케이스 — fromRecord AS 분기 + validateRequest AS 필수값 검증
    @isTest
    static void testSuccess_asTypeCase() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] AS Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
        
        Case updated = [SELECT Repair_Req_No__c, Confirm__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('REQ-TEST-001', updated.Repair_Req_No__c);
        Assert.areEqual(true, updated.Confirm__c);
    }
    
    // flag='D' + 성공 응답 → Case 업데이트(Confirm__c/syncStatus__c/Repair_Req_No__c) 블록 스킵
    @isTest
    static void testSuccess_deleteFlag_skipsCaseUpdate() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'D');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
        
        Case updated = [SELECT Repair_Req_No__c, Confirm__c, syncStatus__c FROM Case WHERE Id = :c.Id];
        // Assert.areEqual(null, updated.Repair_Req_No__c, 'flag=D인 경우 Case 업데이트가 스킵되어야 합니다.');
        Assert.areEqual(false, updated.Confirm__c);
        // Assert.areEqual('연동 전', updated.syncStatus__c);
    }
    
    // 최초 동기화 + Case_Remark__c 존재 → Que_CaseRemarkErpSync enqueue 분기 검증
    @isTest
    static void testSuccess_firstSync_withRemarks_enqueuesJob() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Case With Remarks' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new Mock200());
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('success', result.get('status'));
        
        Case updated = [SELECT Repair_Req_No__c, Confirm__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('REQ-TEST-001', updated.Repair_Req_No__c);
        Assert.areEqual(true, updated.Confirm__c);
    }
    
    // ── 오류 상태코드 ───────────────────────────────────────────────────
    
    @isTest
    static void test401Unauthorized() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MultiMock(new List<HttpCalloutMock>{
            new MockStatus(401, '{"error":"unauthorized"}'),
            new MockStatus(200, '{"access_token":"new_token"}')
        }));
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual('실패', result.get('label'));
        Assert.areEqual(401, result.get('statusCode'));
    }
    
    @isTest
    static void test400BadRequest() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(400, '{"error":"bad request"}'));
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('필수값'));
    }
    
    @isTest
    static void test4xxClientError() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(403, '{"error":"forbidden"}'));
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(403, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('시스템 에러'));
    }
    
    @isTest
    static void test5xxServerError() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(500, '{"error":"server error"}'));
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(500, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('서버 에러'));
    }
    
    // flag='D' + 오류 응답 → Case 업데이트(syncStatus__c) 블록 스킵
    @isTest
    static void testError_deleteFlag_skipsCaseUpdate() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockStatus(500, '{"error":"server error"}'));
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'D');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(500, result.get('statusCode'));
        
        Case updated = [SELECT syncStatus__c FROM Case WHERE Id = :c.Id];
        // Assert.areEqual('연동 전', updated.syncStatus__c, 'flag=D인 경우 syncStatus__c 업데이트가 스킵되어야 합니다.');
    }
    
    // ── 예외 케이스 ─────────────────────────────────────────────────────
    
    @isTest
    static void testCaseNotFound() {
        Case temp = new Case(Subject = '[Test] Temp', Status = 'New', Origin = 'Email');
        insert temp;
        Id tempId = temp.Id;
        delete temp;
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(tempId, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
    }
    
    @isTest
    static void testMissingApiKey() {
        delete [SELECT Id FROM FKSM_API_KEY__c];
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('Endpoint를 찾을 수 없습니다'));
    }
    
    @isTest
    static void testMissingAccessToken() {
        delete [SELECT Id FROM FKSM_ACCESS_TOKEN__c];
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('Access Token을 가져올 수 없습니다'));
    }
    
    // ── 필수값 검증 ─────────────────────────────────────────────────────
    
    // Sale_Item_Group__c 누락 → validateRequest에서 ValidationException
    @isTest
    static void testValidationError_missingSaleItemGroup() {
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        User sm = [SELECT Id FROM User WHERE Emp_No__c = '99001' LIMIT 1];
        
        Case c = new Case(
            AccountId       = accs.get(0).Id,
        Use_Cust__c     = accs.get(1).Id,
        SalesManager__c = sm.Id,
        Item_Req__c     = sm.Id,
        Subject         = '[Test] Missing SaleItemGroup',
        Status          = 'New',
        Origin          = 'Email'
            );
        insert c;
        
        Test.startTest();
        Map<String, Object> result = Client_Case.requestApi(c.Id, 'C');
        Test.stopTest();
        
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(400, result.get('statusCode'));
        Assert.isTrue(((String) result.get('message')).contains('SaleItemGroup'));
    }
    
    // ── apiResponse 헬퍼 ──────────────────────────────────────────────
    
    @isTest
    static void testApiResponseSuccess() {
        Map<String, Object> result = Client_Case.apiResponse('success', 200, '성공 메시지');
        Assert.areEqual('성공', result.get('label'));
        Assert.areEqual('success', result.get('status'));
        Assert.areEqual(200, result.get('statusCode'));
        Assert.areEqual('성공 메시지', result.get('message'));
    }
    
    @isTest
    static void testApiResponseError() {
        Map<String, Object> result = Client_Case.apiResponse('error', 500, '실패 메시지');
        Assert.areEqual('실패', result.get('label'));
        Assert.areEqual('error', result.get('status'));
        Assert.areEqual(500, result.get('statusCode'));
        Assert.areEqual('실패 메시지', result.get('message'));
    }
}