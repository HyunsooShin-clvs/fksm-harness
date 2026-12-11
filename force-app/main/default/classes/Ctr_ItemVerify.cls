/**
 * Item Verify 조회를 위한 API 호출 클래스
 * 외부 API로부터 품목 정보를 조회하여 반환
 */
public with sharing class Ctr_ItemVerify {
  /**
   * Item Search 조회 메서드 (배열 반환)
   */
  @AuraEnabled(cacheable=false)
  public static Map<String, Object> getItemSearch(
    String coCd,
    String searchType,
    String itemCd
  ) {
    try {
      // API KEY와 ENDPOINT 가져오기
      List<FKSM_API_KEY__c> apiKeyList = [
        SELECT Id, endpoint__c
        FROM FKSM_API_KEY__c
        LIMIT 1
      ];
      if (apiKeyList.size() == 0) {
        Log.LogWrapper errorLog = new Log.LogWrapper();
        errorLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        errorLog.className = 'Ctr_ItemVerify.getItemSearch';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Endpoint를 찾을 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        throw new AuraHandledException('Endpoint를 찾을 수 없습니다.');
      }

      String endpoint = apiKeyList[0].endpoint__c + '/api/itemsearch';

      // Access Token 가져오기
      List<FKSM_ACCESS_TOKEN__c> accessTokenList = [
        SELECT Id, access_token__c
        FROM FKSM_ACCESS_TOKEN__c
        LIMIT 1
      ];
      String accessToken = null;
      if (accessTokenList.size() > 0) {
        accessToken = accessTokenList[0].access_token__c;
      }

      if (accessToken == null) {
        Log.LogWrapper errorLog = new Log.LogWrapper();
        errorLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        errorLog.className = 'Ctr_ItemVerify.getItemSearch';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Access Token을 가져올 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        throw new AuraHandledException('Access Token을 가져올 수 없습니다.');
      }

      // API 호출
      try {
        // HTTP Request 생성
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Authorization', 'Bearer ' + accessToken);
        req.setMethod('GET');

        // 요청 데이터 생성
        Map<String, Object> requestData = new Map<String, Object>{
          'CoCd' => coCd,
          'SearchType' => searchType,
          'SearchKey' => itemCd
        };
        System.debug('requestData ---');
        System.debug(JSON.serializePretty(requestData));
        System.debug('requestData ---');

        req.setBody(JSON.serialize(requestData));
        req.setTimeout(120000); // 2분 타임아웃

        // HTTP 요청 실행
        Http http = new Http();
        HttpResponse res = http.send(req);

        // API 호출 로그 생성
        Log.LogWrapper apiLog = new Log.LogWrapper();
        apiLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        apiLog.method = 'GET';
        apiLog.endpoint = endpoint;
        apiLog.requestBody = JSON.serialize(requestData);
        apiLog.requestTime = Datetime.now();
        apiLog.responseBody = res.getBody();
        apiLog.responseTime = Datetime.now();
        apiLog.statusCode = String.valueOf(res.getStatusCode());
        apiLog.className = 'Ctr_ItemVerify.getItemSearch';
        apiLog.relatedObject = 'QuoteLineItem';

        // HTTP 상태코드별 처리
        Integer statusCode = res.getStatusCode();

        // statusCode 처리 - 200, 400번대, 500번대 모두 응답값 반환
        if (statusCode == 200) {
          // 200번대 성공 처리
          apiLog.status = 'Success';
          Log.createLog(apiLog);
          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else if (statusCode == 401) {
          // 401 Unauthorized - 응답값 반환
          apiLog.status = 'Error';
          apiLog.errorMessage = '401 Unauthorized - 인증 오류';
          Log.createLog(apiLog);

          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else if (statusCode >= 400 && statusCode < 500) {
          // 400번대 클라이언트 에러 (400이상, 500미만) - 응답값 반환
          apiLog.status = 'Error';
          apiLog.errorMessage =
            '400번대 클라이언트 에러: Status Code ' + statusCode;
          Log.createLog(apiLog);

          // 400번대 에러도 응답값 반환
          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else if (statusCode >= 500 && statusCode < 600) {
          // 500번대 서버 에러 (500이상, 600미만) - 응답값 반환
          apiLog.status = 'Error';
          apiLog.errorMessage = '500번대 서버 에러: Status Code ' + statusCode;
          Log.createLog(apiLog);

          // 500번대 에러도 응답값 반환
          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else {
          // 기타 에러
          apiLog.status = 'Error';
          apiLog.errorMessage = '기타 에러: Status Code ' + statusCode;
          Log.createLog(apiLog);
          return null;
        }
      } catch (Exception e) {
        Log.LogWrapper exceptionLog = new Log.LogWrapper();
        exceptionLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        exceptionLog.className = 'Ctr_ItemVerify.getItemSearch';
        exceptionLog.status = 'Error';
        exceptionLog.exceptionMessage = e.getMessage();
        exceptionLog.startTime = Datetime.now();
        Log.createLog(exceptionLog);
        throw new AuraHandledException(
          '품목 조회 중 오류가 발생했습니다: ' + e.getMessage()
        );
      }
    } catch (Exception e) {
      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      exceptionLog.className = 'Ctr_ItemVerify.getItemSearch';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
      throw new AuraHandledException(
        '품목 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * BoM 코드(ProductCode)로 Product2 Id 조회
   * 없으면 null 반환
   */
  @AuraEnabled(cacheable=true)
  public static Id getProductByBoM(String productCode) {
    if (String.isBlank(productCode))
      return null;
    try {
      List<Product2> products = [
        SELECT Id
        FROM Product2
        WHERE Product_Code__c = :productCode
        LIMIT 1
      ];
      return products.isEmpty() ? null : products[0].Id;
    } catch (Exception e) {
      throw new AuraHandledException(
        'Product2 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * Item Verify 조회 메서드 (단건)
   */
  @AuraEnabled(cacheable=false)
  public static Map<String, Object> getItemVerify(String coCd, String itemCd) {
    try {
      // API KEY와 ENDPOINT 가져오기
      List<FKSM_API_KEY__c> apiKeyList = [
        SELECT Id, endpoint__c
        FROM FKSM_API_KEY__c
        LIMIT 1
      ];
      if (apiKeyList.size() == 0) {
        Log.LogWrapper errorLog = new Log.LogWrapper();
        errorLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        errorLog.className = 'Ctr_ItemVerify.getItemVerify';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Endpoint를 찾을 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        throw new AuraHandledException('Endpoint를 찾을 수 없습니다.');
      }

      String endpoint = apiKeyList[0].endpoint__c + '/api/itemverify';

      // Access Token 가져오기
      List<FKSM_ACCESS_TOKEN__c> accessTokenList = [
        SELECT Id, access_token__c
        FROM FKSM_ACCESS_TOKEN__c
        LIMIT 1
      ];
      String accessToken = null;
      if (accessTokenList.size() > 0) {
        accessToken = accessTokenList[0].access_token__c;
      }

      if (accessToken == null) {
        Log.LogWrapper errorLog = new Log.LogWrapper();
        errorLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        errorLog.className = 'Ctr_ItemVerify.getItemVerify';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Access Token을 가져올 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        throw new AuraHandledException('Access Token을 가져올 수 없습니다.');
      }

      // API 호출
      try {
        // HTTP Request 생성
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Authorization', 'Bearer ' + accessToken);
        req.setMethod('GET');

        // 요청 데이터 생성
        Map<String, Object> requestData = new Map<String, Object>{
          'CoCd' => coCd,
          'ItemCd' => itemCd
        };
        System.debug('requestData ---');
        System.debug(JSON.serializePretty(requestData));
        System.debug('requestData ---');

        req.setBody(JSON.serialize(requestData));
        req.setTimeout(120000); // 2분 타임아웃

        // HTTP 요청 실행
        Http http = new Http();
        HttpResponse res = http.send(req);

        // API 호출 로그 생성
        Log.LogWrapper apiLog = new Log.LogWrapper();
        apiLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        apiLog.method = 'GET';
        apiLog.endpoint = endpoint;
        apiLog.requestBody = JSON.serialize(requestData);
        apiLog.requestTime = Datetime.now();
        apiLog.responseBody = res.getBody();
        apiLog.responseTime = Datetime.now();
        apiLog.statusCode = String.valueOf(res.getStatusCode());
        apiLog.className = 'Ctr_ItemVerify.getItemVerify';
        apiLog.relatedObject = 'QuoteLineItem';

        // HTTP 상태코드별 처리
        Integer statusCode = res.getStatusCode();

        // statusCode 처리 - 200, 400번대, 500번대 모두 응답값 반환
        if (statusCode == 200) {
          // 200번대 성공 처리
          apiLog.status = 'Success';
          Log.createLog(apiLog);
          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else if (statusCode == 401) {
          // 401 Unauthorized - 응답값 반환
          apiLog.status = 'Error';
          apiLog.errorMessage = '401 Unauthorized - 인증 오류';
          Log.createLog(apiLog);

          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else if (statusCode >= 400 && statusCode < 500) {
          // 400번대 클라이언트 에러 (400이상, 500미만) - 응답값 반환
          apiLog.status = 'Error';
          apiLog.errorMessage =
            '400번대 클라이언트 에러: Status Code ' + statusCode;
          Log.createLog(apiLog);

          // 400번대 에러도 응답값 반환
          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else if (statusCode >= 500 && statusCode < 600) {
          // 500번대 서버 에러 (500이상, 600미만) - 응답값 반환
          apiLog.status = 'Error';
          apiLog.errorMessage = '500번대 서버 에러: Status Code ' + statusCode;
          Log.createLog(apiLog);

          // 500번대 에러도 응답값 반환
          Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug(JSON.serializePretty(response));
          return response;
        } else {
          // 기타 에러
          apiLog.status = 'Error';
          apiLog.errorMessage = '기타 에러: Status Code ' + statusCode;
          Log.createLog(apiLog);
          return null;
        }
      } catch (Exception e) {
        Log.LogWrapper exceptionLog = new Log.LogWrapper();
        exceptionLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        exceptionLog.className = 'Ctr_ItemVerify.getItemVerify';
        exceptionLog.status = 'Error';
        exceptionLog.exceptionMessage = e.getMessage();
        exceptionLog.startTime = Datetime.now();
        Log.createLog(exceptionLog);
        throw new AuraHandledException(
          '품목 조회 중 오류가 발생했습니다: ' + e.getMessage()
        );
      }
    } catch (Exception e) {
      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      exceptionLog.className = 'Ctr_ItemVerify.getItemVerify';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
      throw new AuraHandledException(
        '품목 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
