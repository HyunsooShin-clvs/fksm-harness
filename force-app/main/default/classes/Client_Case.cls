// 재사용을 위한 ERP 연동 클래스
public with sharing class Client_Case {
  public static Datetime requestTime;
  public static Datetime responseTime;
  public static String recordTypeId = Schema.getGlobalDescribe()
    .get('Log__c')
    .getDescribe()
    .getRecordTypeInfosByName()
    .get('Outbound API')
    .getRecordTypeId();
  public static final String CLASSNAME = 'Client_Case';
  public static final String SYNC_SUCCESS = '연동 성공';
  public static final String SYNC_FAIL = '연동 실패';

  private class CaseRequestDto {
    // ── 필수 ──────────────────────────────────────────
    public String CoCd; // 법인코드
    public String CRMCustClaimId; // CRM 고객불만 ID
    public String SaleItemGroup; // 영업품목그룹
    public String ItemCd; // 품목코드
    public String EquipItemNo; // Equip Item No
    public String AnalysysDeptCd; // 분석처, Analysys_Dept_Cd2__c
    public String DeptCd; // 부서, Dept_Cd__c
    public String AsDuty; // 담당자 사번으로
    public String CustCd; // 거래처 거래처코드로
    public String UseCustCd; // 사용처 거래처코드로
    public String DueDt; // 요구납기 YYYY-MM-DD
    public String DeliveryDt; // 제품출고 최초요구납기 YYYY-MM-DD
    public String ToxidadeYn; // 유독성
    public String InventoryYn; // 고객 Spare Seal 보유여부
    public String UseDt; // 사용기간
    public String CRMIFFlag; // 연동 플래그 (C: 생성, 수정 / D: 삭제)

    // AS 관련 필수 (ReqType = 'A' 일 경우)
    public String ClaimContents; // 불만내용
    public String ClaimType; // 불만내용구분
    public String ClaimRcptFrom; // 불만접수원
    public String ClaimIssueTime; // 불만발생시점
    public String ClaimSeriousDegree; // 불만심각도
    public String CustVisitReq; // AS 출장요구여부
    public String ChargeYn; // 비용정산여부

    public String ReqQty; // 수량
    public String ReportYn; // Report 여부
    public String RepairReturnYn; // Repair 반납
    public String PhotoYn; // 사진필요여부

    // ── 선택 ──────────────────────────────────────────
    public String ReqType; // 요청구분 (G: 일반, A: AS)
    public String PreSoNo; // 기 수주번호
    public String PreSoSeq; // 기 수주순번
    public String ReqDt; // 요청일 YYYY-MM-DD
    public String ItemReqRcptDt; // 현품도착일 YYYY-MM-DD
    public String ItemReqId; // 접수자
    public String PreJobNo; // ER JOB NO
    public String PreJobSeq; // ER JOB SEQ
    public String ReportDueDt; // Report 요구납기 YYYY-MM-DD
    public String RefDeliveryDt; // 제품출고 최종요구납기 YYYY-MM-DD
    public String RequalificationTestYn; // Requalification Test 여부
    public String RequalificationTestCost; // Requalification Test Cost
    public String PreDnDt; // 기수주 Job 출고일 YYYY-MM-DD
    public String WarrantyFlag; // Warranty 대상여부
    public String FluidName; // 유체명
    public String CopyCRMCustClaimId;
    public String AttachLink;
    public String AsAssignYn;
    public String AnalysisRequiredYn; // 원인분석필요유무 by HS

    // AS 관련 선택
    public String ClaimRemark; // 특기사항
    public Integer TripPersonNum; // 출장인원
    public Integer TripDay; // 출장일수
    public String OfficeJobYn; // 출장인원구분
    public String TripType; // 출장구분
    public String CustTel; // 고객전화번호 //
    public String CustDeptNm; // 고객담당부서
    public String CustDuty; // 고객담당자명
    public String CustEtcRemark; // 기타요구사항
    public String SalesMgrComment; // 영업팀장 의견
    public String SalesMgrCommentDt; // 의견등록일
    public String SalesMgrCommentId; // 의견등록자

    private CaseRequestDto fromRecord(Case record, String flag) {
      this.CoCd = '1000'; // 법인코드는 고정값으로 전달
      this.CRMCustClaimId = record.Id;
      this.SaleItemGroup = record.Sale_Item_Group__c;
      this.ItemCd = record.Item_Cd__c;
      this.EquipItemNo = record.Equip_Item_No__c;
      this.AnalysysDeptCd = record.Analysys_Dept_Cd2__c;
      this.DeptCd = record.Dept_Cd__c;
      this.AsDuty = record.SalesManager__r?.Emp_No__c;
      this.CustCd = record.Account.Cust_Cd__c;
      this.UseCustCd = record.Use_Cust__r.Cust_Cd__c;
      this.DueDt = String.valueOf(record.Due_Dt__c); // 날짜형식 yyyy-mm-dd로 전달
      this.DeliveryDt = String.valueOf(record.Delivery_Dt__c);
      this.ToxidadeYn = record.Toxidade_Yn__c;
      this.InventoryYn = record.Inventory_Yn__c;
      this.UseDt = String.valueOf(record.Use_Dt__c);

      this.ReqQty = String.valueOf(record.Req_Qty__c);
      this.ReportYn = record.Report_Yn2__c;
      this.RepairReturnYn = record.Repair_Return_Yn__c;
      this.PhotoYn = record.Photo_Yn__c;
      this.CRMIFFlag = flag;

      // 선택 필드
      this.ReqType = record.Req_Type__c; // 요청구분 (G: 일반, A: AS)
      this.PreSoNo = record.Pre_So_No__c;
      this.PreSoSeq = String.valueOf(record.Pre_So_Seq__c);
      this.ReqDt = String.valueOf(record.Req_Dt__c);
      this.ItemReqRcptDt = String.valueOf(record.Item_Req_Rcpt_Dt__c);
      this.ItemReqId = record.Item_Req__r.Emp_No__c;
      this.PreJobNo = record.Pre_Job_No__c;
      this.PreJobSeq = String.valueOf(record.Pre_Job_Seq__c);
      this.ReportDueDt = String.valueOf(record.Report_Due_Dt__c);
      this.RefDeliveryDt = String.valueOf(record.Ref_Delivery_Dt__c);
      this.RequalificationTestYn = record.Requalification_Test_Yn__c;
      this.RequalificationTestCost = String.valueOf(
        record.Requalification_Test_Cost__c
      );
      this.PreDnDt = String.valueOf(record.Pre_Dn_Dt__c);
      this.WarrantyFlag = record.Warranty_Flag__c;
      this.FluidName = record.Fluid_Name__c;
      this.AsAssignYn = record.AsAssignYn__c;
      this.CopyCRMCustClaimId = record.CopyCRMCustClaimId__c;
      this.AttachLink = record.MSDS__c;
      this.AnalysisRequiredYn = record.AnalysisRequiredYn__c;

      if (record.Req_Type__c == 'A') {
        this.ClaimContents = record.Claim_Contents__c;
        this.ClaimType = record.Claim_Type__c;
        this.ClaimRcptFrom = record.Claim_Rcpt_From__c;
        this.ClaimIssueTime = record.Claim_Issue_Time__c;
        this.ClaimSeriousDegree = record.Claim_Serious_Degree__c;
        this.CustVisitReq = record.Cust_Visit_Req__c;
        this.ChargeYn = record.Charge_Yn__c;
        // AS 관련 선택 필드
        this.ClaimRemark = record.Claim_Remark__c;
        this.TripPersonNum = Integer.valueOf(record.Trip_Person_Num__c);
        this.TripDay = Integer.valueOf(record.Trip_Day__c);
        this.OfficeJobYn = record.Office_Job_Yn__c;
        this.TripType = record.Trip_Type__c;
        this.CustTel = record.Cust_Tel__c;
        this.CustDeptNm = record.Cust_Dept_Nm__c;
        this.CustDuty = record.Cust_Duty__c;
        this.CustEtcRemark = record.Cust_Etc_Remark__c;
        this.SalesMgrComment = record.Sales_Mgr_Comment__c;
        this.SalesMgrCommentDt = String.valueOf(record.Sales_Mgr_Comment_Dt__c);
        this.SalesMgrCommentId = record.Sales_Mgr__r.Emp_No__c;
      }

      return this;
    }
  }

  private class CaseResponseDto {
    public String status; // HTTP 상태코드
    public String message; // 처리결과 메시지
    public String caseResult; // 처리구분 (INSERT / UPDATE)
    public String CRMCustClaimId; // CRM 고객불만 ID
    public String RepairReqNo; // 수리요청번호
    public String timestamp; // 처리일시
  }

  public static Map<String, Object> requestApi(Id caseId, String flag) {
    Log.LogWrapper logWrapper = new Log.LogWrapper();
    logWrapper.recordTypeId = recordTypeId;
    Map<String, Object> mResponse = null;
    CaseRequestDto request = null;

    try {
      // [STEP1] DB에 저장된 Case 정보 조회
      Case savedCase = findCase(caseId);

      // [STEP2] CaseRequestDto 객체로 변환
      request = new CaseRequestDto().fromRecord(savedCase, flag);

      // [STEP3] 필수값 검증 (삭제시에는 검증 안 함)
      if (flag != 'D') {
        validateRequest(request);
      }

      String apiKey = getApiKey();
      String accessToken = getAccessToken();
      String endpoint = apiKey + '/api/custclaim';

      Http http = new Http();
      HttpRequest req = new HttpRequest();
      HttpResponse res = new HttpResponse();
      Integer statusCode;

      // [STEP4] ERP API 호출
      req.setEndpoint(endpoint);
      req.setHeader('Content-Type', 'application/json');
      req.setHeader('Authorization', 'Bearer ' + accessToken);
      req.setMethod('POST');
      req.setBody(JSON.serialize(request));
      requestTime = Datetime.now();

      res = http.send(req);
      responseTime = Datetime.now();
      statusCode = res.getStatusCode();

      logWrapper.method = 'POST';
      logWrapper.statusCode = String.valueOf(res.getStatusCode());
      logWrapper.endpoint = endpoint;
      logWrapper.requestBody = JSON.serialize(request);
      logWrapper.requestTime = requestTime;
      logWrapper.responseBody = res.getBody();
      logWrapper.responseTime = responseTime;
      logWrapper.relatedObject = 'Case';
      logWrapper.relatedRecordId = new List<String>{ caseId };
      logWrapper.className = CLASSNAME;

      if (statusCode >= 200 && statusCode < 300) {
        if (flag != 'D') {
          /**
          [STEP5]
            SFDC에서 Case 최초 생성 시에는 요청서 번호 null임.
            ERP 연동 성공 시, Case에 요청서번호와 ERP 연동여부(Confirm, syncStatus) 필드 업데이트
             */
          Boolean isFirstSync = savedCase.Repair_Req_No__c == null;

          if (isFirstSync) {
            String body = res.getBody().replace('"Case"', '"caseResult"'); // Case 필드명은 예약어라 Key 이름 전환
            CaseResponseDto responseDto = (CaseResponseDto) JSON.deserialize(
              body,
              CaseResponseDto.class
            );

            savedCase.Repair_Req_No__c = responseDto.RepairReqNo;
          }
          savedCase.Confirm__c = true;
          savedCase.syncStatus__c = SYNC_SUCCESS;

          TriggerHandler_Case.bypassErpSync = true;
          try {
            update savedCase;
          } finally {
            TriggerHandler_Case.bypassErpSync = false;
          }

          if (isFirstSync && !savedCase.Case__r.isEmpty()) {
            List<Id> remarkIds = new List<Id>();
            for (Case_Remark__c remark : savedCase.Case__r) {
              remarkIds.add(remark.Id);
            }
            System.enqueueJob(
              new Que_CaseRemarkErpSync(caseId, remarkIds, 'C')
            );
          }
        }

        logWrapper.status = 'Success';
        Log.createLog(logWrapper);
        mResponse = apiResponse(
          'success',
          statusCode,
          '고객불만 ERP 연동에 성공했습니다'
        );
      } else {
        if (flag != 'D') {
          savedCase.syncStatus__c = SYNC_FAIL;
          TriggerHandler_Case.bypassErpSync = true;
          try {
            update savedCase;
          } finally {
            TriggerHandler_Case.bypassErpSync = false;
          }
        }

        if (statusCode == 401) {
          Ctr_GetAccessToken.getAccessToken();
          logWrapper.status = 'Error';
          logWrapper.errorMessage = '401 Unauthorized - Access Token 갱신';
          Log.createLog(logWrapper);
          mResponse = apiResponse(
            'error',
            statusCode,
            '고객불만 연동을 실패하였습니다. 다시 시도해 주세요.'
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
      }

      return mResponse;
    } catch (Exception e) {
      // Exception 발생 시, 연동플래그 실패로 업데이트 by HS
      List<Case> currentCs = [SELECT Id FROM Case WHERE Id = :caseId];
      if (!currentCs.isEmpty() && flag != 'D') {
        TriggerHandler_Case.bypassErpSync = true;
        update new Case(Id = caseId, syncStatus__c = SYNC_FAIL);
        TriggerHandler_Case.bypassErpSync = false;
      }

      logWrapper.method = 'POST';
      logWrapper.status = 'Error';
      logWrapper.endpoint = 'http://CRMIF.ksm.co.kr:8080/api/custclaim';
      logWrapper.requestBody = request != null ? JSON.serialize(request) : null;
      logWrapper.requestTime = requestTime;
      logWrapper.relatedObject = 'Case';
      logWrapper.relatedRecordId = new List<String>{ caseId };
      logWrapper.className = CLASSNAME;
      logWrapper.errorMessage = 'API Exception';
      logWrapper.exceptionMessage = e.getCause() + '/' + e.getMessage();
      Log.createLog(logWrapper);

      return apiResponse('error', 400, e.getMessage());
    }
  }

  public class ValidationException extends Exception {
  }
  public class CustomException extends Exception {
  }

  private static Case findCase(Id caseId) {
    List<Case> caseRecord = [
      SELECT
        Id,
        Sale_Item_Group__c,
        Item_Cd__c,
        Equip_Item_No__c,
        Analysys_Dept_Cd2__c,
        Dept_Cd__c,
        SalesManager__c,
        SalesManager__r.Emp_No__c,
        AccountId,
        Account.Cust_Cd__c,
        Use_Cust__c,
        Use_Cust__r.Cust_Cd__c,
        Due_Dt__c,
        Delivery_Dt__c,
        Toxidade_Yn__c,
        Inventory_Yn__c,
        Use_Dt__c,
        Claim_Contents__c,
        Claim_Type__c,
        Claim_Rcpt_From__c,
        Claim_Issue_Time__c,
        Claim_Serious_Degree__c,
        Cust_Visit_Req__c,
        Charge_Yn__c,
        Req_Qty__c,
        Req_Type__c,
        Pre_So_No__c,
        Pre_So_Seq__c,
        Req_Dt__c,
        Item_Req_Rcpt_Dt__c,
        Item_Req__c,
        Item_Req__r.Emp_No__c,
        Pre_Job_No__c,
        Pre_Job_Seq__c,
        Report_Yn2__c,
        Report_Due_Dt__c,
        Ref_Delivery_Dt__c,
        Requalification_Test_Yn__c,
        Requalification_Test_Cost__c,
        Repair_Return_Yn__c,
        Pre_Dn_Dt__c,
        Warranty_Flag__c,
        Fluid_Name__c,
        Photo_Yn__c,
        Claim_Remark__c,
        Trip_Person_Num__c,
        Trip_Day__c,
        Office_Job_Yn__c,
        Trip_Type__c,
        Cust_Tel__c,
        Cust_Dept_Nm__c,
        Cust_Duty__c,
        Cust_Etc_Remark__c,
        Sales_Mgr_Comment__c,
        Sales_Mgr_Comment_Dt__c,
        Sales_Mgr__c,
        Sales_Mgr__r.Emp_No__c,
        Confirm__c,
        syncStatus__c,
        Repair_Req_No__c,
        AsAssignYn__c,
        CopyCRMCustClaimId__c,
        MSDS__c,
        AnalysisRequiredYn__c,
        (
          SELECT Id, Name, Remark__c, Div__c, F_Repair_Req_No__c, In_Dept_Cd__c
          FROM Case__r
          ORDER BY CreatedDate ASC
        )
      FROM Case
      WHERE Id = :caseId
      WITH USER_MODE
      ALL ROWS
    ];

    if (caseRecord.isEmpty()) {
      throw new ValidationException('존재하지 않는 Case Id입니다: ' + caseId);
    }

    return caseRecord.get(0);
  }

  private static void validateRequest(CaseRequestDto request) {
    List<String> missingFields = new List<String>();

    if (String.isBlank(request.CoCd))
      missingFields.add('법인코드(CoCd)');
    if (String.isBlank(request.CRMCustClaimId))
      missingFields.add('CRM 고객불만 ID(CRMCustClaimId)');
    if (String.isBlank(request.SaleItemGroup))
      missingFields.add('영업품목그룹(SaleItemGroup)');
    if (String.isBlank(request.ItemCd))
      missingFields.add('품목코드(ItemCd)');
    if (String.isBlank(request.EquipItemNo))
      missingFields.add('고객제출용 Item No(EquipItemNo)');
    if (String.isBlank(request.AnalysysDeptCd))
      missingFields.add('분석처(AnalysysDeptCd)');
    if (String.isBlank(request.DeptCd))
      missingFields.add('부서(DeptCd)');
    if (String.isBlank(request.AsDuty))
      missingFields.add('영업담당자(AsDuty)');
    if (String.isBlank(request.CustCd))
      missingFields.add('거래처(CustCd)');
    if (String.isBlank(request.UseCustCd))
      missingFields.add('사용처(UseCustCd)');
    if (String.isBlank(request.DueDt))
      missingFields.add('요구납기(DueDt)');
    if (String.isBlank(request.DeliveryDt))
      missingFields.add('제품출고 최초요구납기(DeliveryDt)');
    if (String.isBlank(request.ToxidadeYn))
      missingFields.add('유독성(ToxidadeYn)');
    if (String.isBlank(request.InventoryYn))
      missingFields.add('고객 Spare Seal 보유여부(InventoryYn)');
    if (String.isBlank(request.UseDt))
      missingFields.add('사용기간(UseDt)');

    // AS 관련 필수 (ReqType = 'A' 일 경우)
    if (request.ReqType == 'A') {
      if (String.isBlank(request.ClaimContents))
        missingFields.add('불만내용(ClaimContents)');
      if (String.isBlank(request.ClaimType))
        missingFields.add('불만내용구분(ClaimType)');
      if (String.isBlank(request.ClaimRcptFrom))
        missingFields.add('불만접수원(ClaimRcptFrom)');
      if (String.isBlank(request.ClaimIssueTime))
        missingFields.add('불만발생시점(ClaimIssueTime)');
      if (String.isBlank(request.ClaimSeriousDegree))
        missingFields.add('불만심각도(ClaimSeriousDegree)');
      if (String.isBlank(request.CustVisitReq))
        missingFields.add('AS 출장요구여부(CustVisitReq)');
      if (String.isBlank(request.ChargeYn))
        missingFields.add('비용정산여부(ChargeYn)');
    }

    if (!missingFields.isEmpty()) {
      throw new ValidationException(
        '필수값이 누락되었습니다 : ' + String.join(missingFields, ', ')
      );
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

  private static String getApiKey() {
    List<FKSM_API_KEY__c> apiKeyList = [
      SELECT Id, endpoint__c
      FROM FKSM_API_KEY__c
      LIMIT 1
    ];

    if (apiKeyList.isEmpty()) {
      Log.LogWrapper errorLog = new Log.LogWrapper();
      errorLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      errorLog.className = 'Client_Case';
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
      errorLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      errorLog.className = 'Client_Case';
      errorLog.status = 'Error';
      errorLog.errorMessage = 'Access Token을 가져올 수 없습니다.';
      errorLog.startTime = Datetime.now();
      Log.createLog(errorLog);
      throw new CustomException('Access Token을 가져올 수 없습니다.');
    }

    return accessTokenList[0].access_token__c;
  }
}
