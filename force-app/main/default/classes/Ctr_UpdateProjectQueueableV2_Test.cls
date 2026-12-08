@isTest
private class Ctr_UpdateProjectQueueableV2_Test {

    @testSetup static void setup () {
        TestDataFactory.createAccountsAndContacts();
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
        Account testAccount = accounts[0];

        List<Project__c> projectsForInsert = new List<Project__c>();
        for (Integer i = 0; i < 3; i++) {
            Project__c prj = new Project__c(
                Name = 'Test Project' + i,
                Co_Cd__c = '1000',
                Use_Cust__c = testAccount.Id,
                Exp_So_Amt__c = 50000,
                Flowserve_Compensation_Amount__c = 3000,
                Contribution_Profit__c = 2000,
                Total_Sales_Profit__c = 10000,
                Construction_Period__c = 'Test Construction Period',
                AM_Estimated_Period__c = 'Test AM Estimated Period',
                Sales_Oem__c = 'Test Sales OEM',
                Operating_Dt__c = Date.today(),
                Assign_Yn__c = 'Y',
                Use_Yn__c = 'Y',
                Profitability_Yn__c = 'DCD',
                Special_Margin_Yn__c = 'Y',
                Purpose__c = 'S',
                Remark__c = 'Test Remark',
                Project_Type__c = 'Major',
                IsErpCode_Yn__c = 'Y',
                Project_St_Nm__c = 'test',
                Spare_Year__c = Date.today(),
                Spare_Exp_Cost__c = 10000

            );
            projectsForInsert.add(prj);
        }
        insert projectsForInsert;
    }

    // 성공 HttpCalloutMock 클래스
    private class SuccessHttpCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"status": "200", "ProjectCd": "ERP12345"}');
            return res;
        }
    }

    // 실패 HttpCalloutMock 클래스
    private class FailHttpCalloutMock implements HttpCalloutMock {
        private Integer status;
        private String message;

        public FailHttpCalloutMock(Integer status, String message) {
            this.status = status;
            this.message = message;
        }
        
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();

            Map<String, Object> responseBody = new Map<String, Object>();
            responseBody.put('status', status);
            responseBody.put('message', message);

            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(status);
            res.setBody(JSON.serialize(responseBody));
            return res;
        }
    }

    // 1. API KEY 조회 불가 경우
    @isTest
    static void testApiKeyNotFound() {
        // API KEY와 Access Token을 생성하지 않음 (조회 불가 상태)
        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 2. Access Token 조회 불가 경우
    @isTest
    static void testAccessTokenNotFound() {
        // API KEY만 생성하고 Access Token은 생성하지 않음
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;
        
        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 3. 200번 성공 (Account 업데이트 포함)
    @isTest
    static void testSuccess200() {
        // API KEY와 Access Token 생성
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;

        FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
        accessToken.access_token__c = 'test_access_token';
        insert accessToken;

        Test.setMock(HttpCalloutMock.class, new SuccessHttpCalloutMock());

        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 4. 401 에러 - 재시도 가능 케이스 (retryCount < MAX_RETRY_COUNT)
    @isTest
    static void testError401Retry() {
        // API KEY와 Access Token 생성
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;

        FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
        accessToken.access_token__c = 'test_access_token';
        insert accessToken;

        Test.setMock(HttpCalloutMock.class, new FailHttpCalloutMock(401, 'Unauthorized'));

        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 5. 401 에러 - 최대 재시도 횟수 초과 (retryCount >= MAX_RETRY_COUNT)
    @isTest
    static void testError401MaxRetryExceeded() {
        // API KEY와 Access Token 생성
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;

        FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
        accessToken.access_token__c = 'test_access_token';
        insert accessToken;

        Test.setMock(HttpCalloutMock.class, new FailHttpCalloutMock(401, 'Unauthorized'));

        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id }, 1);
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 6. 400번대 클라이언트 에러 (400 이상, 500 미만) - 400 Bad Request
    @isTest
    static void testError400() {
        // API KEY와 Access Token 생성
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;

        FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
        accessToken.access_token__c = 'test_access_token';
        insert accessToken;

        Test.setMock(HttpCalloutMock.class, new FailHttpCalloutMock(400, 'Bad Request'));

        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 7. 500번대 서버 에러 (500 이상, 600 미만) - 500 Internal Server Error
    @isTest
    static void testError500() {
        // API KEY와 Access Token 생성
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;

        FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
        accessToken.access_token__c = 'test_access_token';
        insert accessToken;

        Test.setMock(HttpCalloutMock.class, new FailHttpCalloutMock(500, 'Internal Server Error'));

        List<Project__c> prj = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testPrj = prj[0];

        Test.startTest();
        Ctr_UpdateProjectQueueableV2 queueable = new Ctr_UpdateProjectQueueableV2(new Map<String, Object>{ 'CRMProjectID' => testPrj.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }
}