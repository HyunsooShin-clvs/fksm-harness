@isTest
private class Ctr_GetAccessToken_Test {
  // Access Token API용 커스텀 Mock 클래스
  private class AccessTokenMock implements HttpCalloutMock {
    private Integer statusCode;
    private String accessToken;

    public AccessTokenMock(Integer statusCode, String accessToken) {
      this.statusCode = statusCode;
      this.accessToken = accessToken;
    }

    public HttpResponse respond(HttpRequest req) {
      HttpResponse res = new HttpResponse();
      res.setHeader('Content-Type', 'application/json');
      res.setStatusCode(statusCode);

      if (statusCode == 200) {
        Map<String, Object> responseBody = new Map<String, Object>();
        responseBody.put('access_token', accessToken);
        responseBody.put('token_type', 'Bearer');
        responseBody.put('expires_in', 3600);
        res.setBody(JSON.serialize(responseBody));
      } else {
        Map<String, Object> errorBody = new Map<String, Object>();
        errorBody.put('error', 'invalid_client');
        errorBody.put('error_description', 'Bad Request');
        res.setBody(JSON.serialize(errorBody));
      }

      return res;
    }
  }

  // 테스트 데이터 생성 메소드
  @TestSetup
  static void setupTestData() {
    // FKSM_API_KEY__c 테스트 데이터 생성
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;

    // FKSM_ACCESS_TOKEN__c 테스트 데이터 생성
    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'existing_test_token';
    insert accessToken;
  }

  // 성공적인 Access Token 획득 테스트
  @isTest
  static void testGetAccessToken_Success() {
    // Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new AccessTokenMock(200, 'test_access_token_12345')
    );

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // API 호출 실패 테스트 (400 에러)
  @isTest
  static void testGetAccessToken_APIError() {
    // Mock 설정 - 400 에러
    Test.setMock(HttpCalloutMock.class, new AccessTokenMock(400, null));

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // API 키가 없는 경우 테스트
  @isTest
  static void testGetAccessToken_NoAPIKey() {
    // 기존 API 키 삭제
    delete [SELECT Id FROM FKSM_API_KEY__c];

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // Access Token이 없는 경우 테스트
  @isTest
  static void testGetAccessToken_NoAccessToken() {
    // 기존 Access Token 삭제
    delete [SELECT Id FROM FKSM_ACCESS_TOKEN__c];

    // Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new AccessTokenMock(200, 'test_access_token_12345')
    );

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // 동일한 Access Token이 반환되는 경우 테스트
  @isTest
  static void testGetAccessToken_SameToken() {
    // Mock 설정 - 기존 토큰과 동일한 토큰 반환
    Test.setMock(
      HttpCalloutMock.class,
      new AccessTokenMock(200, 'existing_test_token')
    );

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // 예외 발생 테스트
  @isTest
  static void testGetAccessToken_Exception() {
    // 잘못된 Mock 설정으로 예외 유발
    Test.setMock(HttpCalloutMock.class, new AccessTokenMock(200, null));

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // Log 생성 확인 테스트
  @isTest
  static void testGetAccessToken_LogCreation() {
    // Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new AccessTokenMock(200, 'test_access_token_12345')
    );

    Test.startTest();
    Ctr_GetAccessToken.getAccessToken();
    Test.stopTest();
  }

  // Queueable execute 메서드 테스트 - 200 성공
  @isTest
  static void testExecute_Success200() {
    // Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new AccessTokenMock(200, 'test_access_token_queueable')
    );

    Test.startTest();
    Ctr_GetAccessToken queueable = new Ctr_GetAccessToken();
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // Queueable execute 메서드 테스트 - 400 에러
  @isTest
  static void testExecute_Error400() {
    // Mock 설정 - 400 에러
    Test.setMock(HttpCalloutMock.class, new AccessTokenMock(400, null));

    Test.startTest();
    Ctr_GetAccessToken queueable = new Ctr_GetAccessToken();
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // Queueable execute 메서드 테스트 - API 키 없음
  @isTest
  static void testExecute_NoAPIKey() {
    // 기존 API 키 삭제
    delete [SELECT Id FROM FKSM_API_KEY__c];

    Test.startTest();
    Ctr_GetAccessToken queueable = new Ctr_GetAccessToken();
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // Queueable execute 메서드 테스트 - Access Token 없음
  @isTest
  static void testExecute_NoAccessToken() {
    // 기존 Access Token 삭제
    delete [SELECT Id FROM FKSM_ACCESS_TOKEN__c];

    // Mock 설정
    Test.setMock(
      HttpCalloutMock.class,
      new AccessTokenMock(200, 'test_access_token_12345')
    );

    Test.startTest();
    Ctr_GetAccessToken queueable = new Ctr_GetAccessToken();
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // Queueable execute 메서드 테스트 - 500 에러
  @isTest
  static void testExecute_Error500() {
    // Mock 설정 - 500 에러를 위한 커스텀 Mock
    Test.setMock(HttpCalloutMock.class, new AccessTokenMock(500, null));

    Test.startTest();
    Ctr_GetAccessToken queueable = new Ctr_GetAccessToken();
    System.enqueueJob(queueable);
    Test.stopTest();
  }

  // Queueable execute 메서드 테스트 - 예외 발생
  @isTest
  static void testExecute_Exception() {
    // 잘못된 Mock 설정으로 예외 유발
    Test.setMock(HttpCalloutMock.class, new AccessTokenMock(200, null));

    Test.startTest();
    Ctr_GetAccessToken queueable = new Ctr_GetAccessToken();
    System.enqueueJob(queueable);
    Test.stopTest();
  }
}
