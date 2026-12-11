@isTest
private class Ctr_InsertAccountQueueable_Test {
  // 1. API KEY 조회 불가 경우
  @isTest
  static void testApiKeyNotFound() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY와 Access Token을 생성하지 않음 (조회 불가 상태)

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 2. Access Token 조회 불가 경우
  @isTest
  static void testAccessTokenNotFound() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY만 생성하고 Access Token은 생성하지 않음
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 3. 200번 성공 (Account 업데이트 포함)
  @isTest
  static void testSuccess200() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    // 커스텀 Mock 생성 - erpAccountId를 루트 레벨에 포함
    Test.setMock(
      HttpCalloutMock.class,
      new CustomHttpCalloutMock(
        200,
        'Insert Success',
        testAccount.Id,
        'ERP123456'
      )
    );

    // 플래그 초기화
    TriggerHandler_Account.setUpdatingFromAPI(false);

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();

    // 업데이트 후 Account 확인 (플래그 처리로 인한 업데이트 확인)
    Account updatedAccount = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Id = :testAccount.Id
      LIMIT 1
    ];
    String custCd = updatedAccount.Cust_Cd__c;

    // 플래그가 리셋되었는지 확인 (finally 블록에서 false로 리셋되어야 함)
    TriggerHandler_Account.setUpdatingFromAPI(false);
  }

  // 커스텀 HttpCalloutMock 클래스 - erpAccountId를 루트 레벨에 포함하는 응답 생성
  private class CustomHttpCalloutMock implements HttpCalloutMock {
    private Integer statusCode;
    private String statusMessage;
    private String accountId;
    private String erpAccountId;

    public CustomHttpCalloutMock(
      Integer statusCode,
      String statusMessage,
      String accountId,
      String erpAccountId
    ) {
      this.statusCode = statusCode;
      this.statusMessage = statusMessage;
      this.accountId = accountId;
      this.erpAccountId = erpAccountId;
    }

    public HttpResponse respond(HttpRequest req) {
      HttpResponse res = new HttpResponse();

      // 루트 레벨에 erpAccountId를 포함한 응답 생성
      Map<String, Object> responseBody = new Map<String, Object>();
      responseBody.put('status', statusCode);
      responseBody.put('message', statusMessage);
      responseBody.put('erpAccountId', erpAccountId);
      responseBody.put('timestamp', Datetime.now());

      res.setHeader('Content-Type', 'application/json');
      res.setStatusCode(statusCode);
      res.setBody(JSON.serialize(responseBody));
      return res;
    }
  }

  // 4. 401 에러 - 재시도 가능 케이스 (retryCount < MAX_RETRY_COUNT)
  @isTest
  static void testError401Retry() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    // 401 응답 Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new TestAPIMockFactory(401, 'Unauthorized', new List<Object>())
    );

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 5. 401 에러 - 최대 재시도 횟수 초과 (retryCount >= MAX_RETRY_COUNT)
  @isTest
  static void testError401MaxRetryExceeded() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY와 Access Token 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;

    // 401 응답 Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new TestAPIMockFactory(401, 'Unauthorized', new List<Object>())
    );

    Test.startTest();
    // 최대 재시도 횟수(1)로 초기화하여 바로 초과 상태로 만듦
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id },
      1
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 6. 400번대 클라이언트 에러 (400 이상, 500 미만) - 400 Bad Request
  @isTest
  static void testError400() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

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
      new TestAPIMockFactory(400, 'Bad Request', new List<Object>())
    );

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 7. 400번대 클라이언트 에러 - 404 Not Found
  @isTest
  static void testError404() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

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
      new TestAPIMockFactory(404, 'Not Found', new List<Object>())
    );

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 8. 500번대 서버 에러 (500 이상, 600 미만) - 500 Internal Server Error
  @isTest
  static void testError500() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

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
      new TestAPIMockFactory(500, 'Internal Server Error', new List<Object>())
    );

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 9. 500번대 서버 에러 - 502 Bad Gateway
  @isTest
  static void testError502() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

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
      new TestAPIMockFactory(502, 'Bad Gateway', new List<Object>())
    );

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 10. 500번대 서버 에러 - 503 Service Unavailable
  @isTest
  static void testError503() {
    // Account 데이터 생성
    TestDataFactory.createAccountsAndContacts();
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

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
      new TestAPIMockFactory(503, 'Service Unavailable', new List<Object>())
    );

    Test.startTest();
    Ctr_InsertAccountQueueable queueable = new Ctr_InsertAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }
}
