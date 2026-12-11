@isTest
private class Ctr_RepairSearch_Test {
  // 1. API KEY 조회 불가 경우
  @isTest
  static void testApiKeyNotFound() {
    // API KEY와 Access Token을 생성하지 않음 (조회 불가 상태)

    Test.startTest();
    try {
      Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    } catch (AuraHandledException e) {
      // 예상된 예외 - API KEY가 없을 때 예외 발생이 정상
      System.debug('Expected exception: ' + e.getMessage());
    }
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

    Test.startTest();
    try {
      Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    } catch (AuraHandledException e) {
      // 예상된 예외 - Access Token이 없을 때 예외 발생이 정상
      System.debug('Expected exception: ' + e.getMessage());
    }
    Test.stopTest();
  }

  // 3. 200번 성공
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

    // 200 응답 Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        200,
        'Success',
        new Map<String, Object>{
          'CoCd' => 'TEST_CO',
          'RepairReqNo' => 'TEST_REPAIR',
          'result' => 'success'
        }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 4. 401 에러 - 재시도 가능 케이스
  @isTest
  static void testError401() {
    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    // 401 응답 Mock 설정 (Access Token 갱신도 Mock 필요)
    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        401,
        'Unauthorized',
        new Map<String, Object>{ 'error' => 'Unauthorized' }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 5. 400번대 클라이언트 에러 - 400 Bad Request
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

    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        400,
        'Bad Request',
        new Map<String, Object>{ 'error' => 'Invalid request' }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 6. 400번대 클라이언트 에러 - 404 Not Found
  @isTest
  static void testError404() {
    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        404,
        'Not Found',
        new Map<String, Object>{ 'error' => 'Repair not found' }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 7. 500번대 서버 에러 - 500 Internal Server Error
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

    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        500,
        'Internal Server Error',
        new Map<String, Object>{ 'error' => 'Server error' }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 8. 500번대 서버 에러 - 502 Bad Gateway
  @isTest
  static void testError502() {
    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        502,
        'Bad Gateway',
        new Map<String, Object>{ 'error' => 'Gateway error' }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 9. 500번대 서버 에러 - 503 Service Unavailable
  @isTest
  static void testError503() {
    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    Test.setMock(
      HttpCalloutMock.class,
      new RepairSearchHttpCalloutMock(
        503,
        'Service Unavailable',
        new Map<String, Object>{ 'error' => 'Service unavailable' }
      )
    );

    Test.startTest();
    Ctr_RepairSearch.getRepairSearch('TEST_CO', 'TEST_REPAIR');
    Test.stopTest();
  }

  // 10. searchCaseByRepairReqNo - 빈 값 입력 시 found false 반환
  @isTest
  static void testSearchCaseBlankInput() {
    Test.startTest();
    Ctr_RepairSearch.searchCaseByRepairReqNo('');
    Test.stopTest();
  }

  // 11. searchCaseByRepairReqNo - 일치하는 Case 없을 때 found false 반환
  @isTest
  static void testSearchCaseNotFound() {
    Test.startTest();
    Ctr_RepairSearch.searchCaseByRepairReqNo('NONEXISTENT_REPAIR_99');
    Test.stopTest();
  }

  // 12. searchCaseByRepairReqNo - 일치하는 Case 있을 때 found true 반환
  @isTest
  static void testSearchCaseFound() {
    TestDataFactory.createAccountsAndContacts();
    Account acc = [SELECT Id FROM Account LIMIT 1];

    Case c = new Case();
    c.AccountId = acc.Id;
    c.Subject = '[Test] Repair Subject';
    c.Status = 'New';
    c.Origin = 'Email';
    c.Repair_Req_No__c = 'TEST_REPAIR_001';
    insert c;

    Test.startTest();
    Ctr_RepairSearch.searchCaseByRepairReqNo('TEST_REPAIR_001');
    Test.stopTest();
  }

  // Repair Search API용 커스텀 HttpCalloutMock 클래스
  private class RepairSearchHttpCalloutMock implements HttpCalloutMock {
    private Integer statusCode;
    private String statusMessage;
    private Map<String, Object> responseData;

    public RepairSearchHttpCalloutMock(
      Integer statusCode,
      String statusMessage,
      Map<String, Object> responseData
    ) {
      this.statusCode = statusCode;
      this.statusMessage = statusMessage;
      this.responseData = responseData;
    }

    public HttpResponse respond(HttpRequest req) {
      HttpResponse res = new HttpResponse();
      String endpoint = req.getEndpoint();

      // Access Token 갱신 요청인 경우
      if (endpoint.contains('/auth/token')) {
        res.setHeader('Content-Type', 'application/json');
        res.setStatusCode(200);
        Map<String, Object> tokenResponse = new Map<String, Object>();
        tokenResponse.put('access_token', 'new_test_access_token');
        tokenResponse.put('token_type', 'Bearer');
        tokenResponse.put('expires_in', 3600);
        res.setBody(JSON.serialize(tokenResponse));
        return res;
      }

      // Repair Search API 요청인 경우
      Map<String, Object> responseBody = new Map<String, Object>();
      responseBody.put('status', statusCode);
      responseBody.put('message', statusMessage);
      if (responseData != null && !responseData.isEmpty()) {
        responseBody.putAll(responseData);
      }

      res.setHeader('Content-Type', 'application/json');
      res.setStatusCode(statusCode);
      res.setBody(JSON.serialize(responseBody));
      return res;
    }
  }
}
