@isTest
private class Ctr_GetListPrice_Test {
  // 1. API KEY 조회 불가 경우
  @isTest
  static void testApiKeyNotFound() {
    // API KEY와 Access Token을 생성하지 않음 (조회 불가 상태)

    Test.startTest();
    try {
      Ctr_GetListPrice.getListPrice(
        'TEST_CO',
        'TEST_CUST',
        'TEST_ITEM',
        'TEST_DWG',
        'TEST_PRICE',
        'TEST_REP',
        'TEST_REF',
        'TEST_ORING',
        'TEST_FACE',
        'TEST_MATL'
      );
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
      Ctr_GetListPrice.getListPrice(
        'TEST_CO',
        'TEST_CUST',
        'TEST_ITEM',
        'TEST_DWG',
        'TEST_PRICE',
        'TEST_REP',
        'TEST_REF',
        'TEST_ORING',
        'TEST_FACE',
        'TEST_MATL'
      );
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
      new ListPriceHttpCalloutMock(
        200,
        'Success',
        new Map<String, Object>{
          'CoCd' => 'TEST_CO',
          'CustCd' => 'TEST_CUST',
          'ItemCd' => 'TEST_ITEM',
          'price' => 1000
        }
      )
    );

    Test.startTest();
    Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'TEST_PRICE',
      'TEST_REP',
      'TEST_REF',
      'TEST_ORING',
      'TEST_FACE',
      'TEST_MATL'
    );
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
      new ListPriceHttpCalloutMock(
        401,
        'Unauthorized',
        new Map<String, Object>{}
      )
    );

    Test.startTest();
    try {
      Ctr_GetListPrice.getListPrice(
        'TEST_CO',
        'TEST_CUST',
        'TEST_ITEM',
        'TEST_DWG',
        'TEST_PRICE',
        'TEST_REP',
        'TEST_REF',
        'TEST_ORING',
        'TEST_FACE',
        'TEST_MATL'
      );
    } catch (AuraHandledException e) {
      // Access Token 갱신 실패 시 예상된 예외
      System.debug('Expected exception: ' + e.getMessage());
    }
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
      new ListPriceHttpCalloutMock(
        400,
        'Bad Request',
        new Map<String, Object>{ 'error' => 'Invalid request' }
      )
    );

    Test.startTest();
    Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'TEST_PRICE',
      'TEST_REP',
      'TEST_REF',
      'TEST_ORING',
      'TEST_FACE',
      'TEST_MATL'
    );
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
      new ListPriceHttpCalloutMock(
        404,
        'Not Found',
        new Map<String, Object>{ 'error' => 'Price not found' }
      )
    );

    Test.startTest();
    Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'TEST_PRICE',
      'TEST_REP',
      'TEST_REF',
      'TEST_ORING',
      'TEST_FACE',
      'TEST_MATL'
    );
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
      new ListPriceHttpCalloutMock(
        500,
        'Internal Server Error',
        new Map<String, Object>{ 'error' => 'Server error' }
      )
    );

    Test.startTest();
    Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'TEST_PRICE',
      'TEST_REP',
      'TEST_REF',
      'TEST_ORING',
      'TEST_FACE',
      'TEST_MATL'
    );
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
      new ListPriceHttpCalloutMock(
        502,
        'Bad Gateway',
        new Map<String, Object>{ 'error' => 'Gateway error' }
      )
    );

    Test.startTest();
    Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'TEST_PRICE',
      'TEST_REP',
      'TEST_REF',
      'TEST_ORING',
      'TEST_FACE',
      'TEST_MATL'
    );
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
      new ListPriceHttpCalloutMock(
        503,
        'Service Unavailable',
        new Map<String, Object>{ 'error' => 'Service unavailable' }
      )
    );

    Test.startTest();
    Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'TEST_PRICE',
      'TEST_REP',
      'TEST_REF',
      'TEST_ORING',
      'TEST_FACE',
      'TEST_MATL'
    );
    Test.stopTest();
  }

  // List Price API용 커스텀 HttpCalloutMock 클래스
  private class ListPriceHttpCalloutMock implements HttpCalloutMock {
    private Integer statusCode;
    private String statusMessage;
    private Map<String, Object> responseData;

    public ListPriceHttpCalloutMock(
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
      if (endpoint.endsWith('/auth/token')) {
        res.setHeader('Content-Type', 'application/json');
        res.setStatusCode(200);
        Map<String, Object> tokenResponse = new Map<String, Object>();
        tokenResponse.put('access_token', 'new_test_access_token');
        tokenResponse.put('token_type', 'Bearer');
        tokenResponse.put('expires_in', 3600);
        res.setBody(JSON.serialize(tokenResponse));
        return res;
      }

      // List Price API 요청인 경우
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
