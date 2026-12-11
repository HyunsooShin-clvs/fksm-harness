@isTest
private class Ctr_GetListPrice_Test {
  private static final String USE_CUST_CD = 'TEST_USECUST_01';
  // Mock 이 받은 마지막 List Price 요청 본문 (요청 값 확인용)
  private static String lastRequestBody;

  // 엔드포인트·토큰 Custom Setting 테스트 레코드
  private static void insertApiKey() {
    FKSM_API_KEY__c apiKey = new FKSM_API_KEY__c();
    apiKey.client_id__c = 'test_client_id';
    apiKey.client_secret__c = 'test_client_secret';
    apiKey.endpoint__c = 'https://test.api.com';
    insert apiKey;
  }

  private static void insertApiKeyAndToken() {
    insertApiKey();
    FKSM_ACCESS_TOKEN__c accessToken = new FKSM_ACCESS_TOKEN__c();
    accessToken.access_token__c = 'test_access_token';
    insert accessToken;
  }

  private static Map<String, Object> callListPrice(String useCustCd) {
    return Ctr_GetListPrice.getListPrice(
      'TEST_CO',
      'TEST_CUST',
      'TEST_ITEM',
      'TEST_DWG',
      'Refurbish',
      'Level2',
      'N',
      '0',
      '0',
      '0',
      useCustCd
    );
  }

  // Mock 이 받은 마지막 List Price 요청 본문
  private static Map<String, Object> lastRequest() {
    Assert.isNotNull(lastRequestBody, 'List Price API 요청이 나가야 합니다.');
    return (Map<String, Object>) JSON.deserializeUntyped(lastRequestBody);
  }

  private static Integer countLogs(String status) {
    return [
      SELECT COUNT()
      FROM Log__c
      WHERE ClassName__c = 'Ctr_GetListPrice' AND Status__c = :status
    ];
  }

  // 1. API KEY 조회 불가
  @isTest
  static void testApiKeyNotFound() {
    Boolean thrown = false;
    Test.startTest();
    try {
      callListPrice(USE_CUST_CD);
    } catch (AuraHandledException e) {
      thrown = true;
    }
    Test.stopTest();

    Assert.isTrue(thrown, 'Endpoint 설정이 없으면 예외가 나야 합니다.');
    Assert.isTrue(countLogs('Error') > 0, 'Error 로그가 남아야 합니다.');
  }

  // 2. Access Token 조회 불가
  @isTest
  static void testAccessTokenNotFound() {
    insertApiKey();

    Boolean thrown = false;
    Test.startTest();
    try {
      callListPrice(USE_CUST_CD);
    } catch (AuraHandledException e) {
      thrown = true;
    }
    Test.stopTest();

    Assert.isTrue(thrown, '토큰이 없으면 예외가 나야 합니다.');
    Assert.isTrue(countLogs('Error') > 0, 'Error 로그가 남아야 합니다.');
  }

  // 3. 200 성공 — 요청 본문에 UseCustCd 와 기존 10개 키가 실린다 (REQ-INT-001 #1)
  @isTest
  static void testSuccess200() {
    insertApiKeyAndToken();
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(
        200,
        'Success',
        new Map<String, Object>{ 'ListPrice' => '1,000' }
      )
    );

    Test.startTest();
    Map<String, Object> response = callListPrice(USE_CUST_CD);
    Test.stopTest();

    Map<String, Object> body = lastRequest();
    Assert.areEqual(
      USE_CUST_CD,
      body.get('UseCustCd'),
      '요청 본문 UseCustCd 는 사용처 거래처코드여야 합니다.'
    );
    for (
      String key : new List<String>{
        'CoCd',
        'CustCd',
        'ItemCd',
        'DwgNo',
        'PriceType',
        'RefLevel',
        'Reference',
        'SurchargeOring',
        'SurchargeFace',
        'SurchargeMatl'
      }
    ) {
      Assert.isTrue(
        body.containsKey(key),
        '기존 요청 키가 유지되어야 합니다: ' + key
      );
    }
    Assert.areEqual(
      'R',
      body.get('PriceType'),
      'Refurbish 는 R 로 변환됩니다.'
    );
    Assert.areEqual('2', body.get('RefLevel'), 'Level2 는 2 로 변환됩니다.');
    Assert.areEqual(
      200,
      response.get('status'),
      '응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(
      '1,000',
      response.get('ListPrice'),
      '응답 값이 그대로 반환되어야 합니다.'
    );
    Assert.areEqual(
      1,
      countLogs('Success'),
      'Success 로그 1건이 남아야 합니다.'
    );
  }

  // 4. UseCustCd null → "" (키 생략·null 아님) (REQ-INT-001 #3)
  @isTest
  static void testUseCustCdNull() {
    insertApiKeyAndToken();
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(200, 'Success', null)
    );

    Test.startTest();
    callListPrice(null);
    Test.stopTest();

    Map<String, Object> body = lastRequest();
    Assert.isTrue(
      body.containsKey('UseCustCd'),
      'UseCustCd 키가 항상 있어야 합니다.'
    );
    Assert.areEqual(
      '',
      body.get('UseCustCd'),
      'null 은 빈 문자열로 보내야 합니다.'
    );
  }

  // 5. UseCustCd "" → "" (REQ-INT-001 #3)
  @isTest
  static void testUseCustCdEmpty() {
    insertApiKeyAndToken();
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(200, 'Success', null)
    );

    Test.startTest();
    callListPrice('');
    Test.stopTest();

    Assert.areEqual(
      '',
      lastRequest().get('UseCustCd'),
      '빈 값은 빈 문자열 그대로 보내야 합니다.'
    );
  }

  // 6. 401 — 응답 Map 반환, Error 로그
  @isTest
  static void testError401() {
    insertApiKeyAndToken();
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(401, 'Unauthorized', null)
    );

    Test.startTest();
    Map<String, Object> response = callListPrice(USE_CUST_CD);
    Test.stopTest();

    Assert.areEqual(
      401,
      response.get('status'),
      '401 응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  // 6-1. 응답 body 가 JSON 아님 — 사용자 예외, Error 로그
  @isTest
  static void testInvalidJsonResponse() {
    insertApiKeyAndToken();
    Test.setMock(HttpCalloutMock.class, new InvalidBodyCalloutMock());

    Boolean thrown = false;
    Test.startTest();
    try {
      callListPrice(USE_CUST_CD);
    } catch (AuraHandledException e) {
      thrown = true;
    }
    Test.stopTest();

    Assert.isTrue(thrown, 'JSON 이 아닌 응답은 사용자 예외로 바뀌어야 합니다.');
    Assert.isTrue(countLogs('Error') > 0, 'Error 로그가 남아야 합니다.');
  }

  // 7. 4xx·5xx — 응답 Map 반환, Error 로그, 요청 본문에 UseCustCd 포함 (REQ-INT-001 #4)
  // 로그 insert 뒤 같은 트랜잭션에서 다시 callout 할 수 없어 상태 코드마다 테스트를 나눈다
  private static Map<String, Object> callWithErrorStatus(Integer code) {
    insertApiKeyAndToken();
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(
        code,
        'Error',
        new Map<String, Object>{ 'error' => 'error ' + code }
      )
    );

    Test.startTest();
    Map<String, Object> response = callListPrice(USE_CUST_CD);
    Test.stopTest();
    return response;
  }

  @isTest
  static void testError400() {
    Map<String, Object> response = callWithErrorStatus(400);
    Assert.areEqual(
      400,
      response.get('status'),
      '오류 응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(
      USE_CUST_CD,
      lastRequest().get('UseCustCd'),
      '오류 응답이어도 요청에 UseCustCd 가 있어야 합니다.'
    );
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  @isTest
  static void testError404() {
    Map<String, Object> response = callWithErrorStatus(404);
    Assert.areEqual(
      404,
      response.get('status'),
      '오류 응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  @isTest
  static void testError500() {
    Map<String, Object> response = callWithErrorStatus(500);
    Assert.areEqual(
      500,
      response.get('status'),
      '오류 응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(
      USE_CUST_CD,
      lastRequest().get('UseCustCd'),
      '오류 응답이어도 요청에 UseCustCd 가 있어야 합니다.'
    );
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  @isTest
  static void testError502() {
    Map<String, Object> response = callWithErrorStatus(502);
    Assert.areEqual(
      502,
      response.get('status'),
      '오류 응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  @isTest
  static void testError503() {
    Map<String, Object> response = callWithErrorStatus(503);
    Assert.areEqual(
      503,
      response.get('status'),
      '오류 응답 Map 을 그대로 반환해야 합니다.'
    );
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  // 8. 그 밖 상태(3xx) — null 반환
  @isTest
  static void testOtherStatus() {
    insertApiKeyAndToken();
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(302, 'Found', null)
    );

    Test.startTest();
    Map<String, Object> response = callListPrice(USE_CUST_CD);
    Test.stopTest();

    Assert.isNull(response, '1xx·3xx 상태는 null 을 반환합니다.');
    Assert.areEqual(1, countLogs('Error'), 'Error 로그 1건이 남아야 합니다.');
  }

  // 9. 권한 — 영업 Profile 사용자로 같은 결과 (REQ-INT-001 #6)
  @isTest
  static void testSalesUser() {
    insertApiKeyAndToken();
    User salesUser = TestDataFactory.createUserByProfile(
      'FKSM 사용자',
      'test_int001_sales'
    );
    Test.setMock(
      HttpCalloutMock.class,
      new ListPriceHttpCalloutMock(
        200,
        'Success',
        new Map<String, Object>{ 'ListPrice' => '1,000' }
      )
    );

    Map<String, Object> response;
    Test.startTest();
    System.runAs(salesUser) {
      response = callListPrice(USE_CUST_CD);
    }
    Test.stopTest();

    Assert.areEqual(
      200,
      response.get('status'),
      '영업 사용자도 응답을 받아야 합니다.'
    );
    Assert.areEqual(
      USE_CUST_CD,
      lastRequest().get('UseCustCd'),
      '영업 사용자 요청에도 UseCustCd 가 있어야 합니다.'
    );
  }

  // JSON 이 아닌 body 를 돌려주는 Mock
  private class InvalidBodyCalloutMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest req) {
      HttpResponse res = new HttpResponse();
      res.setStatusCode(200);
      res.setBody('<html>not json</html>');
      return res;
    }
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
      lastRequestBody = req.getBody();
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
