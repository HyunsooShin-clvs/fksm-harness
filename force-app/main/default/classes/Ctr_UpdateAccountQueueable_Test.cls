@isTest
private class Ctr_UpdateAccountQueueable_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createAccountsAndContacts();
  }

  // 1. API KEY 조회 불가 경우
  @isTest
  static void testApiKeyNotFound() {
    // @TestSetup에서 생성된 Account 사용
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY와 Access Token을 생성하지 않음 (조회 불가 상태)

    Test.startTest();
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 2. Access Token 조회 불가 경우
  @isTest
  static void testAccessTokenNotFound() {
    // @TestSetup에서 생성된 Account 사용
    List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
    Account testAccount = accounts[0];

    // API KEY만 생성하고 Access Token은 생성하지 않음
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    Test.startTest();
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 3. 200번 성공
  @isTest
  static void testSuccess200() {
    // @TestSetup에서 생성된 Account 사용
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
      new TestAPIMockFactory(200, 'Update Success', new List<Object>())
    );

    Test.startTest();
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 4. 401 에러 - 재시도 가능 케이스 (retryCount < MAX_RETRY_COUNT)
  @isTest
  static void testError401Retry() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 5. 401 에러 - 최대 재시도 횟수 초과 (retryCount >= MAX_RETRY_COUNT)
  @isTest
  static void testError401MaxRetryExceeded() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id },
      1
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 6. 400번대 클라이언트 에러 (400 이상, 500 미만) - 400 Bad Request
  @isTest
  static void testError400() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 7. 400번대 클라이언트 에러 - 404 Not Found
  @isTest
  static void testError404() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 8. 500번대 서버 에러 (500 이상, 600 미만) - 500 Internal Server Error
  @isTest
  static void testError500() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 9. 500번대 서버 에러 - 502 Bad Gateway
  @isTest
  static void testError502() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 10. 500번대 서버 에러 - 503 Service Unavailable
  @isTest
  static void testError503() {
    // @TestSetup에서 생성된 Account 사용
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
    Ctr_UpdateAccountQueueable queueable = new Ctr_UpdateAccountQueueable(
      new Map<String, Object>{ 'CRMAccountID' => testAccount.Id }
    );
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // 11. TriggerHandler_Account의 afterUpdate 테스트 - 일반 Account 업데이트
  @isTest
  static void testTriggerHandlerAfterUpdate() {
    // @TestSetup에서 생성된 Account 사용
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 1];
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
      new TestAPIMockFactory(200, 'Update Success', new List<Object>())
    );

    Test.startTest();
    // Account 업데이트 시 trigger가 실행되어 Queueable이 호출됨
    testAccount.Name = 'Updated Account Name';
    update testAccount;
    Test.stopTest();

    // Queueable이 실행되었는지 확인 (비동기 실행이므로 로그나 상태 확인)
  }

  // 12. TriggerHandler_Account의 afterUpdate 테스트 - Cust_Cd__c 변경 시 API 호출 제외
  @isTest
  static void testTriggerHandlerAfterUpdateCustCdExcluded() {
    // @TestSetup에서 생성된 Account 사용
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

    Test.setMock(
      HttpCalloutMock.class,
      new TestAPIMockFactory(200, 'Update Success', new List<Object>())
    );

    Test.startTest();
    // Cust_Cd__c 필드 변경 시 trigger에서 API 호출 제외됨
    testAccount.Cust_Cd__c = 'NEW_ERP_CODE';
    update testAccount;
    Test.stopTest();
  }
}
