@isTest
private class Ctr_InsertProjectQueueable_Test {

    @testSetup static void setup () {
        TestDataFactory.createAccountsAndContacts();
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
        Account testAccount = accounts[0];
        
        Project__c prj = new Project__c();
        prj.Name = 'Test Project';
        prj.Use_Cust__c = testAccount.Id;
        prj.Project_Type__c = 'Major';
        insert prj;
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
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

        // API KEY와 Access Token을 생성하지 않음 (조회 불가 상태)

        Test.startTest();
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 2. Access Token 조회 불가 경우
    @isTest
    static void testAccessTokenNotFound() {
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

        // API KEY만 생성하고 Access Token은 생성하지 않음
        FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
        apiKey.client_id__c = 'test_client_id';
        apiKey.client_secret__c = 'test_client_secret';
        apiKey.endpoint__c = 'https://test.api.com';
        insert apiKey;

        Test.startTest();
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 3. 200번 성공 (Account 업데이트 포함)
    @isTest
    static void testSuccess200() {
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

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

        Test.startTest();
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 4. 401 에러 - 재시도 가능 케이스 (retryCount < MAX_RETRY_COUNT)
    @isTest
    static void testError401Retry() {
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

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

        Test.startTest();
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 5. 401 에러 - 최대 재시도 횟수 초과 (retryCount >= MAX_RETRY_COUNT)
    @isTest
    static void testError401MaxRetryExceeded() {
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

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

        Test.startTest();
        // 최대 재시도 횟수(1)로 초기화하여 바로 초과 상태로 만듦
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id }, 1);
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 6. 400번대 클라이언트 에러 (400 이상, 500 미만) - 400 Bad Request
    @isTest
    static void testError400() {
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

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

        Test.startTest();
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

    // 7. 500번대 서버 에러 (500 이상, 600 미만) - 500 Internal Server Error
    @isTest
    static void testError500() {
        List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
        Project__c testProject = projects[0];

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

        Test.startTest();
        Ctr_InsertProjectQueueable queueable = new Ctr_InsertProjectQueueable(new Map<String, Object>{ 'CRMProjectID' => testProject.Id });
        System.enqueueJob(queueable);
        Test.stopTest();
    }

}