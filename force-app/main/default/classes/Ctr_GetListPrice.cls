/**
 * List Price 조회를 위한 API 호출 클래스
 * 외부 API로부터 가격 정보를 조회하여 반환
 */
public with sharing class Ctr_GetListPrice {
  /**
   * List Price 조회 메서드
   */
  @AuraEnabled(cacheable=false)
  public static Map<String, Object> getListPrice(
    String coCd,
    String custCd,
    String itemCd,
    String dwgNo,
    String priceType,
    String repLevel,
    String reference,
    String surchargeOring,
    String surchargeFace,
    String surchargeMatl,
    String useCustCd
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
        errorLog.className = 'Ctr_GetListPrice';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Endpoint를 찾을 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        throw new AuraHandledException('Endpoint를 찾을 수 없습니다.');
      }

      String endpoint = apiKeyList[0].endpoint__c + '/api/listprice';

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
        errorLog.className = 'Ctr_GetListPrice';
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
        req.setMethod('POST');
        // 요청 데이터 생성

        // repLevel 값 Level1 => 1, Level2 => 2, Level3 => 3, Level4 => 4, Level5 => 5, 아니면 ''
        if (repLevel == 'Level1') {
          repLevel = '1';
        } else if (repLevel == 'Level2') {
          repLevel = '2';
        } else if (repLevel == 'Level3') {
          repLevel = '3';
        } else if (repLevel == 'Level4') {
          repLevel = '4';
        } else if (repLevel == 'Level5') {
          repLevel = '5';
        } else {
          repLevel = '';
        }

        //priceType 값 Refurbish => R  아니면 N
        if (priceType == 'Refurbish') {
          priceType = 'R';
        } else {
          priceType = 'N';
        }

        Map<String, Object> requestData = new Map<String, Object>{
          'CoCd' => coCd,
          'CustCd' => custCd,
          'ItemCd' => itemCd,
          'DwgNo' => dwgNo,
          'PriceType' => priceType,
          'RefLevel' => repLevel,
          'Reference' => reference,
          'SurchargeOring' => surchargeOring,
          'SurchargeFace' => surchargeFace,
          'SurchargeMatl' => surchargeMatl,
          // REQ-INT-001: 견적 사용처의 ERP 거래처코드. 사용여부와 무관하게 항상 전송, 없으면 '' (키 생략·null 아님)
          'UseCustCd' => (useCustCd == null ? '' : useCustCd)
        };
        System.debug('requestData ---');
        System.debug(JSON.serializePretty(requestData));
        System.debug('requestData ---');

        req.setBody(JSON.serialize(requestData));
        req.setTimeout(120000); // 2분 타임아웃

        // HTTP 요청 실행
        Http http = new Http();
        HttpResponse res = http.send(req);

        System.debug('res.getBody() === ');
        System.debug(res.getBody());
        System.debug('res.getStatusCode() === ');
        System.debug(res.getStatusCode());

        // API 호출 로그 생성
        Log.LogWrapper apiLog = new Log.LogWrapper();
        apiLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        apiLog.method = 'POST';
        apiLog.endpoint = endpoint;
        apiLog.requestBody = JSON.serialize(requestData);
        apiLog.requestTime = Datetime.now();
        apiLog.responseBody = res.getBody();
        apiLog.responseTime = Datetime.now();
        apiLog.statusCode = String.valueOf(res.getStatusCode());
        apiLog.className = 'Ctr_GetListPrice';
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
        exceptionLog.className = 'Ctr_GetListPrice';
        exceptionLog.status = 'Error';
        exceptionLog.exceptionMessage = e.getMessage();
        exceptionLog.startTime = Datetime.now();
        Log.createLog(exceptionLog);
        throw new AuraHandledException(
          '가격 조회 중 오류가 발생했습니다: ' + e.getMessage()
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
      exceptionLog.className = 'Ctr_GetListPrice';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
      throw new AuraHandledException(
        '가격 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
