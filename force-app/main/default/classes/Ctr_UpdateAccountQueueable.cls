/**
 * Account 데이터를 외부 API로 전송하는 Queueable 클래스 (Update 전용)
 * Update 시 Account 정보를 중계서버로 전송 (PATCH 메서드)
 */
public with sharing class Ctr_UpdateAccountQueueable implements Queueable, Database.AllowsCallouts {
  private static final Integer MAX_RETRY_COUNT = 1; //최대 시도 횟수

  private Integer retryCount; //현재 재시도 횟수
  private Map<String, Object> accountData; // 단일 데이터
  private String endpoint;

  /**
   * 생성자 - 단일 데이터로 PATCH 요청
   * @param accountData 단일 Account 데이터
   */
  public Ctr_UpdateAccountQueueable(Map<String, Object> accountData) {
    this.accountData = accountData;
    this.retryCount = 0;
  }

  /**
   * 생성자 - 단일 데이터 재시도용 생성자
   * @param accountData 단일 Account 데이터
   * @param retryCount 재시도 횟수
   */
  public Ctr_UpdateAccountQueueable(
    Map<String, Object> accountData,
    Integer retryCount
  ) {
    this.accountData = accountData;
    this.retryCount = retryCount;
  }

  /**
   * Queueable 실행 메서드
   * @param context QueueableContext
   */
  public void execute(QueueableContext context) {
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
        errorLog.className = 'Ctr_UpdateAccountQueueable';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Endpoint를 찾을 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        return;
      }

      this.endpoint = apiKeyList[0].endpoint__c + '/api/account';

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
        errorLog.className = 'Ctr_UpdateAccountQueueable';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Access Token을 가져올 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        return;
      }

      // API 호출
      // HTTP Request 생성
      HttpRequest req = new HttpRequest();
      req.setEndpoint(endpoint);
      req.setHeader('Content-Type', 'application/json');
      req.setHeader('Authorization', 'Bearer ' + accessToken);
      req.setMethod('PATCH');
      req.setBody(JSON.serialize(accountData));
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
      apiLog.method = 'PATCH';
      apiLog.endpoint = endpoint;
      apiLog.requestBody = JSON.serialize(accountData);
      apiLog.requestTime = Datetime.now();
      apiLog.responseBody = res.getBody();
      apiLog.responseTime = Datetime.now();
      apiLog.relatedObject = 'Account';
      apiLog.className = 'Ctr_UpdateAccountQueueable';

      //statusCode
      Integer statusCode = res.getStatusCode();
      apiLog.statusCode = String.valueOf(statusCode);

      //errorMessage
      String errorMessage = '';
      Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(
        res.getBody()
      );
      if (responseMap != null && responseMap.containsKey('message')) {
        errorMessage = (String) responseMap.get('message');
      }

      // HTTP 상태코드별 처리
      if (statusCode == 200) {
        // 200번대 성공 처리
        apiLog.status = 'Success';
        Log.createLog(apiLog);

        // 성공 응답 처리 (200, 201) - API 전송만 수행
        System.debug(
          'Account 데이터 API 전송 성공: ' + accountData.get('CRMAccountID')
        );
      } else if (statusCode == 401) {
        // 401 Unauthorized - Access Token 갱신 후 재시도
        System.debug('401 Unauthorized - Access Token 갱신 시도');

        if (retryCount < MAX_RETRY_COUNT) {
          // Access Token 갱신
          Ctr_GetAccessToken.getAccessToken();

          // 재시도용 Queueable 생성 및 실행
          Ctr_UpdateAccountQueueable retryQueueable = new Ctr_UpdateAccountQueueable(
            accountData,
            retryCount + 1
          );
          System.enqueueJob(retryQueueable, 1);
          // 로그에 재시도 정보 기록
          apiLog.status = 'In Progress';
          apiLog.errorMessage =
            '401 Unauthorized - Access Token 갱신 후 재시도 (시도 횟수: ' +
            (retryCount + 1) +
            ')';
          Log.createLog(apiLog);
          System.debug('재시도 예약 완료 - 시도 횟수: ' + (retryCount + 1));
        } else {
          // 최대 재시도 횟수 초과
          apiLog.status = 'Error';
          apiLog.errorMessage =
            '401 Unauthorized - 최대 재시도 횟수 초과 (' +
            MAX_RETRY_COUNT +
            '회)';
          Log.createLog(apiLog);
          System.debug('최대 재시도 횟수 초과: ' + MAX_RETRY_COUNT + '회');
        }
      } else if (statusCode >= 400 && statusCode < 500) {
        // 400번대 클라이언트 에러 (400이상, 500미만)
        apiLog.status = 'Error';
        apiLog.errorMessage = errorMessage;
        Log.createLog(apiLog);
      } else if (statusCode >= 500 && statusCode < 600) {
        // 500번대 서버 에러 (500이상, 600미만)
        apiLog.status = 'Error';
        apiLog.errorMessage = errorMessage;
        Log.createLog(apiLog);
      } else {
        // 기타 에러
        apiLog.status = 'Error';
        apiLog.errorMessage = errorMessage;
        Log.createLog(apiLog);
      }
    } catch (Exception e) {
      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      exceptionLog.className = 'Ctr_UpdateAccountQueueable';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
    }
  }
}
