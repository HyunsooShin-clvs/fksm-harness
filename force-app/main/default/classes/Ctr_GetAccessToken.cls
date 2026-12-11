/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
*파일명: Ctr_GetAccessToken
*작성자: hnryu
*생성일자: 2025-10-16
*파일설명: Access Token 재발급
*주요기능: Access Token 재발급 클래스


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/

public with sharing class Ctr_GetAccessToken implements Queueable, Database.AllowsCallouts {
  @AuraEnabled
  public static void getAccessToken() {
    try {
      //client_id, client_secret, endpoint 가져오기
      List<FKSM_API_KEY__c> API_KEY = [
        SELECT Id, client_id__c, client_secret__c, endpoint__c
        FROM FKSM_API_KEY__c
        LIMIT 1
      ];
      //기존 ACCESS TOKEN 가져오기
      List<FKSM_ACCESS_TOKEN__c> LI_ACCESS_TOKEN = [
        SELECT Id, access_token__c
        FROM FKSM_ACCESS_TOKEN__c
        LIMIT 1
      ];
      String accessToken = LI_ACCESS_TOKEN[0].access_token__c;

      System.debug('기존 AccessToken 정보 === ' + LI_ACCESS_TOKEN);
      System.debug('accessToken 값 === ' + accessToken);
      System.debug('API_KEY 정보 === ' + API_KEY);
      if (API_KEY.size() > 0) {
        String clientId = API_KEY[0].client_id__c;
        String clientSecret = API_KEY[0].client_secret__c;
        String endpoint = API_KEY[0].endpoint__c + '/auth/token';
        String requestBody =
          'grant_type=client_credentials&client_id=' +
          clientId +
          '&client_secret=' +
          clientSecret;

        //HTTP Request 생성
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        req.setMethod('POST');
        req.setBody(requestBody);

        // Request 헤더 디버그 출력
        System.debug('Request Headers === ' + req.getHeader('Content-Type'));
        System.debug('Request Method === ' + req.getMethod());
        System.debug('Request Endpoint === ' + req.getEndpoint());

        //HTTP 요청 생성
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
        apiLog.method = 'POST';
        apiLog.endpoint = endpoint;
        apiLog.requestBody = requestBody;
        apiLog.requestTime = Datetime.now();
        apiLog.responseBody = res.getBody();
        apiLog.responseTime = Datetime.now();
        apiLog.relatedObject = 'FKSM_ACCESS_TOKEN__c';
        apiLog.statusCode = String.valueOf(res.getStatusCode());
        apiLog.className = 'Ctr_GetAccessToken';
        System.debug(res.getBody());

        if (res.getStatusCode() == 200) {
          Map<String, Object> mResBody = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug('mResBody === ' + mResBody);
          // 새로운 access token 추출
          String newAccessToken = (String) mResBody.get('access_token');
          System.debug('newAccessToken === ' + newAccessToken);

          LI_ACCESS_TOKEN[0].access_token__c = newAccessToken;
          update LI_ACCESS_TOKEN;

          // API 호출 성공 로그
          apiLog.status = 'Success';
          apiLog.errorMessage = 'Access Token 재발급 성공';
          Log.createLog(apiLog);
        } else {
          // API 호출 실패 로그
          apiLog.status = 'Error';
          apiLog.errorMessage =
            'API 호출 실패: Status Code ' + res.getStatusCode();
          Log.createLog(apiLog);
        }
      } else {
        // API 키 없음 로그
        Log.LogWrapper errorLog = new Log.LogWrapper();
        errorLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        errorLog.className = 'Ctr_GetAccessToken';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'client_id, client_secret, endpoint is null';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
      }
    } catch (Exception e) {
      // 예외 발생 로그
      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      exceptionLog.className = 'Ctr_GetAccessToken';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
    }
  }

  @AuraEnabled(cacheable=false)
  public static void refreshAccessTokenViaLwc() {
    getAccessToken();
  }

  public void execute(QueueableContext context) {
    try {
      //client_id, client_secret, endpoint 가져오기
      List<FKSM_API_KEY__c> API_KEY = [
        SELECT Id, client_id__c, client_secret__c, endpoint__c
        FROM FKSM_API_KEY__c
        LIMIT 1
      ];
      //기존 ACCESS TOKEN 가져오기
      List<FKSM_ACCESS_TOKEN__c> LI_ACCESS_TOKEN = [
        SELECT Id, access_token__c
        FROM FKSM_ACCESS_TOKEN__c
        LIMIT 1
      ];
      String accessToken = LI_ACCESS_TOKEN[0].access_token__c;

      System.debug('기존 AccessToken 정보 === ' + LI_ACCESS_TOKEN);
      System.debug('accessToken 값 === ' + accessToken);
      System.debug('API_KEY 정보 === ' + API_KEY);
      if (API_KEY.size() > 0) {
        String clientId = API_KEY[0].client_id__c;
        String clientSecret = API_KEY[0].client_secret__c;
        String endpoint = API_KEY[0].endpoint__c + '/auth/token';
        String requestBody =
          'grant_type=client_credentials&client_id=' +
          clientId +
          '&client_secret=' +
          clientSecret;

        //HTTP Request 생성
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        req.setMethod('POST');
        req.setBody(requestBody);

        // Request 헤더 디버그 출력
        System.debug('Request Headers === ' + req.getHeader('Content-Type'));
        System.debug('Request Method === ' + req.getMethod());
        System.debug('Request Endpoint === ' + req.getEndpoint());

        //HTTP 요청 생성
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
        apiLog.method = 'POST';
        apiLog.endpoint = endpoint;
        apiLog.requestBody = requestBody;
        apiLog.requestTime = Datetime.now();
        apiLog.responseBody = res.getBody();
        apiLog.responseTime = Datetime.now();
        apiLog.relatedObject = 'FKSM_ACCESS_TOKEN__c';
        apiLog.statusCode = String.valueOf(res.getStatusCode());
        apiLog.className = 'Ctr_GetAccessToken';
        System.debug(res.getBody());

        if (res.getStatusCode() == 200) {
          Map<String, Object> mResBody = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
          );
          System.debug('mResBody === ' + mResBody);
          // 새로운 access token 추출
          String newAccessToken = (String) mResBody.get('access_token');
          System.debug('newAccessToken === ' + newAccessToken);

          LI_ACCESS_TOKEN[0].access_token__c = newAccessToken;
          update LI_ACCESS_TOKEN;

          // API 호출 성공 로그
          apiLog.status = 'Success';
          apiLog.errorMessage = 'Access Token 재발급 성공';
          Log.createLog(apiLog);
        } else {
          // API 호출 실패 로그
          apiLog.status = 'Error';
          apiLog.errorMessage =
            'API 호출 실패: Status Code ' + res.getStatusCode();
          Log.createLog(apiLog);
        }
      } else {
        // API 키 없음 로그
        Log.LogWrapper errorLog = new Log.LogWrapper();
        errorLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        errorLog.className = 'Ctr_GetAccessToken';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'client_id, client_secret, endpoint is null';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
      }
    } catch (Exception e) {
      // 예외 발생 로그
      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      exceptionLog.className = 'Ctr_GetAccessToken';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
    }
  }
}
