public with sharing class Client_Case_Remark {
  public static Datetime requestTime;
  public static Datetime responseTime;
  public static String recordTypeId = Schema.getGlobalDescribe()
    .get('Log__c')
    .getDescribe()
    .getRecordTypeInfosByName()
    .get('Outbound API')
    .getRecordTypeId();
  public static final String CLASSNAME = 'Client_Case_Remark';

  public class RemarkRequestDto {
    public String CoCd; // 법인코드
    public String CRMRemarkId; // CRM Remark Id
    public String RepairReqNo; // 요청서번호
    public String RemarkSeq; // 순번
    public String RemarkDiv; // 구분
    public String Remark; // Remark
    public String InDeptCd; // 입력부서
    public String InId; // 입력자
    public String UpId; // 수정자
    // public String flag;         // UPSERT / DELETE
    public String CRMIFFlag; // UPSERT / DELETE
  }

  public class RemarkResponseDto {
    public String status; // HTTP 상태 코드
    public String message; // 결과 메시지
    // public String caseResult;             // 처리 결과 설명
    // public Integer processedCount;  // 처리된 건수
    // public List<ResponseItem> items; // 처리된 항목 목록
    public String timestamp; // 처리 일시
    public String CRMRemarkId;
    public String RepairReqNo;
    public String RemarkSeq;
  }

  // public class ResponseItem {
  //   public String CRMRemarkId;      // 처리된 CRM Remark Id
  // }

  public class ValidationException extends Exception {
  }
  public class CustomException extends Exception {
  }

  public static Map<String, Object> requestApi(
    Id caseId,
    Id remarkId,
    String flag
  ) {
    Log.LogWrapper logWrapper = new Log.LogWrapper();
    logWrapper.recordTypeId = recordTypeId;
    Map<String, Object> mResponse = null;
    RemarkRequestDto requestDto = new RemarkRequestDto();

    try {
      // [STEP1] Case와 하위 Remark 조회
      Case savedCase = findCase(caseId, remarkId);
      if (savedCase.Case__r == null || savedCase.Case__r.isEmpty()) {
        throw new ValidationException('Case Remark를 찾을 수 없습니다.');
      }

      // [STEP2] Request DTO 리스트 생성
      requestDto = buildRequestDto(requestDto, savedCase, flag);

      String apiKey = getApiKey();
      String accessToken = getAccessToken();
      String endpoint = apiKey + '/api/custclaimremark';

      Http http = new Http();
      HttpRequest req = new HttpRequest();
      HttpResponse res = new HttpResponse();
      Integer statusCode;

      // [STEP3] ERP API 호출
      req.setEndpoint(endpoint);
      req.setHeader('Content-Type', 'application/json');
      req.setHeader('Authorization', 'Bearer ' + accessToken);
      req.setMethod('POST');
      req.setBody(JSON.serialize(requestDto));
      requestTime = Datetime.now();

      res = http.send(req);
      responseTime = Datetime.now();
      statusCode = res.getStatusCode();

      logWrapper.method = 'POST';
      logWrapper.statusCode = String.valueOf(statusCode);
      logWrapper.endpoint = endpoint;
      logWrapper.requestBody = JSON.serialize(requestDto);
      logWrapper.requestTime = requestTime;
      logWrapper.responseBody = res.getBody();
      logWrapper.responseTime = responseTime;
      logWrapper.relatedObject = 'Case_Remark__c';
      logWrapper.relatedRecordId = new List<String>{ remarkId };
      logWrapper.className = CLASSNAME;

      if (statusCode >= 200 && statusCode < 300) {
        RemarkResponseDto responseDto = (RemarkResponseDto) JSON.deserialize(
          res.getBody(),
          RemarkResponseDto.class
        );
        if (flag != 'D')
          updateSyncStatus(responseDto, true);

        logWrapper.status = 'Success';
        Log.createLog(logWrapper);
        mResponse = apiResponse(
          'success',
          statusCode,
          '고객불만 Remark 연동에 성공했습니다'
        );
      } else {
        if (statusCode == 401) {
          Ctr_GetAccessToken.getAccessToken();
          logWrapper.status = 'Error';
          logWrapper.errorMessage = '401 Unauthorized - Access Token 갱신';
          Log.createLog(logWrapper);
          mResponse = apiResponse(
            'error',
            statusCode,
            '고객불만 Remark 연동을 실패하였습니다. 다시 시도해 주세요.'
          );
        } else if (statusCode == 400) {
          logWrapper.status = 'Error';
          logWrapper.errorMessage = 'Validation Error';
          Log.createLog(logWrapper);
          mResponse = apiResponse(
            'error',
            statusCode,
            '필수값이 누락되었습니다.'
          );
        } else if (statusCode > 400 && statusCode < 500) {
          logWrapper.status = 'Error';
          logWrapper.errorMessage = 'Client Error';
          Log.createLog(logWrapper);
          mResponse = apiResponse(
            'error',
            statusCode,
            '시스템 에러가 발생하였습니다. 관리자에게 문의해주세요. Error = ' +
            res.getBody()
          );
        } else if (statusCode >= 500 && statusCode < 600) {
          logWrapper.status = 'Error';
          logWrapper.errorMessage = 'Server Error';
          Log.createLog(logWrapper);
          mResponse = apiResponse(
            'error',
            statusCode,
            '서버 에러가 발생하였습니다. 관리자에게 문의하세요. Error = ' +
            res.getBody()
          );
        }

        if (flag != 'D') {
          updateSyncStatusById(remarkId, false);
        }
      }
      return mResponse;
    } catch (Exception e) {
      logWrapper.method = 'POST';
      logWrapper.status = 'Error';
      logWrapper.requestBody = requestDto != null
        ? JSON.serialize(requestDto)
        : null;
      logWrapper.requestTime = requestTime;
      logWrapper.relatedObject = 'Case_Remark__c';
      logWrapper.relatedRecordId = new List<String>{ caseId };
      logWrapper.className = CLASSNAME;
      logWrapper.errorMessage = 'API Exception';
      logWrapper.exceptionMessage = e.getMessage();
      Log.createLog(logWrapper);

      return apiResponse('error', 400, e.getMessage());
    }
  }

  private static Case findCase(Id caseId, Id remarkId) {
    List<Case> caseList = [
      SELECT
        Id,
        Repair_Req_No__c,
        (
          SELECT
            Id,
            Name,
            Remark__c,
            Div__c,
            F_Repair_Req_No__c,
            In_Dept_Cd__c,
            RemarkSeq__c,
            CreatedById,
            CreatedBy.Emp_No__c,
            LastModifiedBy.Emp_No__c
          FROM Case__r
          WHERE Id = :remarkId
          ORDER BY CreatedDate ASC
        )
      FROM Case
      WHERE Id = :caseId
      WITH USER_MODE
      ALL ROWS
    ];

    if (caseList.isEmpty()) {
      throw new ValidationException('존재하지 않는 Case Id입니다: ' + caseId);
    }

    return caseList[0];
  }

  private static RemarkRequestDto buildRequestDto(
    RemarkRequestDto dto,
    Case savedCase,
    String flag
  ) {
    Integer seq = 1;

    Case_Remark__c remark = savedCase.Case__r[0];
    dto.CoCd = '1000';
    dto.CRMRemarkId = remark.Id;
    dto.RepairReqNo = savedCase.Repair_Req_No__c;
    dto.RemarkSeq = remark.RemarkSeq__c != null
      ? String.valueOf(remark.RemarkSeq__c)
      : '';
    dto.RemarkDiv = remark.Div__c;
    dto.Remark = remark.Remark__c;
    dto.InDeptCd = remark.In_Dept_Cd__c;
    dto.InId = remark.CreatedBy.Emp_No__c;
    dto.UpId = remark.LastModifiedBy.Emp_No__c;
    dto.CRMIFFlag = flag;

    return dto;
  }

  private static String getApiKey() {
    List<FKSM_API_KEY__c> apiKeyList = [
      SELECT Id, endpoint__c
      FROM FKSM_API_KEY__c
      LIMIT 1
    ];

    if (apiKeyList.isEmpty()) {
      Log.LogWrapper errorLog = new Log.LogWrapper();
      errorLog.className = CLASSNAME;
      errorLog.status = 'Error';
      errorLog.errorMessage = 'Endpoint를 찾을 수 없습니다.';
      errorLog.startTime = Datetime.now();
      Log.createLog(errorLog);
      throw new CustomException('Endpoint를 찾을 수 없습니다.');
    }

    return apiKeyList[0].endpoint__c;
  }

  private static String getAccessToken() {
    List<FKSM_ACCESS_TOKEN__c> accessTokenList = [
      SELECT Id, access_token__c
      FROM FKSM_ACCESS_TOKEN__c
      LIMIT 1
    ];

    if (accessTokenList.isEmpty()) {
      Log.LogWrapper errorLog = new Log.LogWrapper();
      errorLog.className = CLASSNAME;
      errorLog.status = 'Error';
      errorLog.errorMessage = 'Access Token을 가져올 수 없습니다.';
      errorLog.startTime = Datetime.now();
      Log.createLog(errorLog);
      throw new CustomException('Access Token을 가져올 수 없습니다.');
    }

    return accessTokenList[0].access_token__c;
  }

  private static void updateSyncStatus(
    RemarkResponseDto dto,
    Boolean isSuccess
  ) {
    Case_Remark__c toUpdate = new Case_Remark__c(
      Id = dto.CRMRemarkId,
      RemarkSeq__c = dto.RemarkSeq != null
        ? Integer.valueOf(dto.RemarkSeq)
        : null,
      syncStatus__c = isSuccess ? '연동 성공' : '연동 실패'
    );
    TriggerHandler_CaseRemark.bypassErpSync = true;
    try {
      update toUpdate;
    } finally {
      TriggerHandler_CaseRemark.bypassErpSync = false;
    }
  }

  private static void updateSyncStatusById(Id remarkId, Boolean isSuccess) {
    Case_Remark__c toUpdate = new Case_Remark__c(
      Id = remarkId,
      syncStatus__c = isSuccess ? '연동 성공' : '연동 실패'
    );
    TriggerHandler_CaseRemark.bypassErpSync = true;
    try {
      update toUpdate;
    } finally {
      TriggerHandler_CaseRemark.bypassErpSync = false;
    }
  }

  public static Map<String, Object> apiResponse(
    String status,
    Integer statusCode,
    String message
  ) {
    return new Map<String, Object>{
      'label' => status == 'success' ? '성공' : '실패',
      'status' => status,
      'statusCode' => statusCode,
      'message' => message
    };
  }
}
