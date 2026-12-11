/*
 *파일명: Ctr_RepairSearch.cls
 *파일설명: Repair No 조회 및 고객불만(Case) 연동 Controller
 *주요기능:
 *           1. Repair No API 조회 (getRepairSearch)
 *           2. Repair_Req_No__c 기준 고객불만(Case) 조회 (searchCaseByRepairReqNo)
 *
 *변경이력:
 * 2026-05-27 | HN | [REQ] REPAIR NO 모달 개선 — 고객불만(Case) 연동 추가
 *                    searchCaseByRepairReqNo 메서드 추가
 *                    Case.Repair_Req_No__c = 입력값 조건으로 고객불만 조회 후 caseId/caseNumber/subject 반환
 */
public with sharing class Ctr_RepairSearch {
  /**
   * Repair_Req_No__c 기준으로 고객불만(Case) 조회
   */
  @AuraEnabled(cacheable=false)
  public static Map<String, Object> searchCaseByRepairReqNo(
    String repairReqNo
  ) {
    try {
      if (String.isBlank(repairReqNo)) {
        return new Map<String, Object>{ 'found' => false };
      }
      List<Case> cases = [
        SELECT
          Id,
          CaseNumber,
          Repair_Req_No__c,
          Account.Name,
          Use_Cust__r.Name,
          Owner.Name,
          toLabel(Dept_Cd__c),
          toLabel(Sale_Status__c),
          toLabel(Repair_Status__c)
        FROM Case
        WHERE Repair_Req_No__c = :repairReqNo
        WITH USER_MODE
        LIMIT 1
      ];
      if (cases.size() > 0) {
        Case c = cases[0];
        return new Map<String, Object>{
          'found' => true,
          'caseId' => c.Id,
          'caseNumber' => c.CaseNumber,
          'accountName' => c.Account != null ? c.Account.Name : '',
          'useCustName' => c.Use_Cust__r != null ? c.Use_Cust__r.Name : '',
          'ownerName' => c.Owner != null ? c.Owner.Name : '',
          'deptNm' => c.Dept_Cd__c != null ? c.Dept_Cd__c : '',
          'saleStatus' => c.Sale_Status__c != null ? c.Sale_Status__c : '',
          'repairStatus' => c.Repair_Status__c != null ? c.Repair_Status__c : ''
        };
      }
      return new Map<String, Object>{ 'found' => false };
    } catch (Exception e) {
      throw new AuraHandledException(
        '고객불만 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * Repair No 조회 메서드 (배열 반환)
   */
  @AuraEnabled(cacheable=false)
  public static Map<String, Object> getRepairSearch(
    String coCd,
    String repairReqNo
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
        errorLog.className = 'Ctr_RepairSearch.getRepairSearch';
        errorLog.status = 'Error';
        errorLog.errorMessage = 'Endpoint를 찾을 수 없습니다.';
        errorLog.startTime = Datetime.now();
        Log.createLog(errorLog);
        throw new AuraHandledException('Endpoint를 찾을 수 없습니다.');
      }

      String endpoint = apiKeyList[0].endpoint__c + '/api/repairsearch';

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
        errorLog.className = 'Ctr_RepairSearch.getRepairSearch';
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
          'RepairReqNo' => repairReqNo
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
        apiLog.className = 'Ctr_RepairSearch.getRepairSearch';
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
          System.debug('response ---');
          System.debug(JSON.serializePretty(response));
          System.debug('response ---');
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
          System.debug('response ---');
          System.debug(JSON.serializePretty(response));
          System.debug('response ---');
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
          System.debug('response ---');
          System.debug(JSON.serializePretty(response));
          System.debug('response ---');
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
        exceptionLog.className = 'Ctr_RepairSearch.getRepairSearch';
        exceptionLog.status = 'Error';
        exceptionLog.exceptionMessage = e.getMessage();
        exceptionLog.startTime = Datetime.now();
        Log.createLog(exceptionLog);
        throw new AuraHandledException(
          'Repair No 조회 중 오류가 발생했습니다: ' + e.getMessage()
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
      exceptionLog.className = 'Ctr_RepairSearch.getRepairSearch';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
      throw new AuraHandledException(
        'Repair No 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
