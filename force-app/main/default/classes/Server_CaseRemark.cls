@RestResource(urlMapping='/caseremark/update')
global with sharing class Server_CaseRemark {
    
    public static Datetime requestTime;
    public static Datetime responseTime;
    public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap('Log__c').get('InboundAPI');
    public static Final String CLASSNAME = 'Server_CaseRemark';


    @HttpPost
    global static ApiResponse doPost() {

        requestTime = Datetime.now();
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        ApiResponse response = new ApiResponse();
        response.status = 200;
        response.message = 'Upsert processed';
        response.results = new List<ResultDetail>();
        response.timestamp = Datetime.now().format('yyyy-MM-dd HH:mm:ss');

        List<Case_Remark__c> liUpsertCaseRemarks = new List<Case_Remark__c>();
        List<Case_Remark__c> liDeleteCaseRemarks = new List<Case_Remark__c>();
        try {

            List<CaseRemarkDTO> liCaseRemarkDTO = (List<CaseRemarkDTO>)JSON.deserialize(req.requestBody.toString(), List<CaseRemarkDTO>.class);
            List<CaseRemarkDTO> liFilterDTO = new List<CaseRemarkDTO>();
            List<CaseRemarkDTO> liFilterDeleteDTO = new List<CaseRemarkDTO>();
            
            Set<String> sRepairReqNo = new Set<String>();
            // Set<String> sItemCd = new Set<String>();
            for (CaseRemarkDTO dto : liCaseRemarkDTO) {
                if (String.isNotEmpty(dto.RepairReqNo)) sRepairReqNo.add(dto.RepairReqNo);
            }

            /* 사용자정보 조회 */
            List<User> liUsers = [SELECT Id, Emp_No__c FROM User];
            Map<String, String> mExistingUsers = new Map<String, String>();
            for (User u : liUsers) { mExistingUsers.put(u.Emp_No__c, u.Id); }

            /* 자산정보 쿼리 */
            Map<String, Case> mExistingCase = new Map<String, Case>();
            for (Case cs : [SELECT Id, Repair_Req_No__c FROM Case WHERE Repair_Req_No__c IN :sRepairReqNo]) {
                mExistingCase.put(cs.Repair_Req_No__c, cs);
            }

            for (CaseRemarkDTO dto : liCaseRemarkDTO) {

                /* 관련 변수 할당 */
                Case cs = mExistingCase.get(dto.RepairReqNo);
                Id caseId = cs != null ? cs.Id : null;
                Id InId = mExistingUsers.get(dto.InId);

                /* Validation */
                if (
                    String.isEmpty(dto.CoCd) ||
                    (String.isNotEmpty(dto.RepairReqNo) && String.isEmpty(caseId)) ||
                    String.isEmpty(dto.RemarkDiv)
                ) {
                    
                    ResultDetail fail = new ResultDetail();
                    fail.RepairReqNo = dto.RepairReqNo;
                    fail.success = false;
                    fail.errors = new List<String>();
                    
                    if (String.isEmpty(dto.CoCd)) fail.errors.add('Required Field: CoCd is Not Null');
                    if (String.isNotEmpty(dto.RepairReqNo) && String.isEmpty(caseId)) fail.errors.add('Required Field: RepairReqNo is Not Null');
                    if (String.isEmpty(dto.RemarkDiv)) fail.errors.add('Required Field: RemarkDiv is Not Null');
                    response.results.add(fail);
                    
                    continue;
                }

                if (dto.ERPIFFlag == 'D') {
                    liDeleteCaseRemarks.add(new Case_Remark__c(Id=dto.CRMRemarkId));
                    liFilterDeleteDTO.add(dto);
                    continue;
                }

                Case_Remark__c cr = new Case_Remark__c();
                if (String.isNotEmpty(dto.CRMRemarkId)) cr.Id = dto.CRMRemarkId;
                cr.CoCd__c = dto.CoCd;
                cr.Case__c = caseId;
                cr.RemarkSeq__c = dto.RemarkSeq;
                cr.Div__c = dto.RemarkDiv;
                cr.Remark__c = dto.Remark;
                cr.In_Dept_Cd__c = dto.InDeptCd;

                liUpsertCaseRemarks.add(cr);
                liFilterDTO.add(dto);
            }

            /* 고객불만Remark Upsert */
            if (!liUpsertCaseRemarks.isEmpty()) {
                List<Database.UpsertResult> liUpsertResult = Database.upsert(liUpsertCaseRemarks, false);
                for (Integer i = 0; i < liUpsertResult.size(); i++) {
                    Database.UpsertResult dur = liUpsertResult[i];
                    ResultDetail rd = new ResultDetail();
                    CaseRemarkDTO dto = liFilterDTO[i];
                    rd.RepairReqNo = dto.RepairReqNo;
                    rd.RemarkSeq = dto.RemarkSeq;
                    rd.errors = new List<String>();
                    rd.operation = dto.CRMRemarkId == null ? 'insert' : 'update';

                    if (dur.isSuccess()) {
                        rd.success = true;
                        rd.CRMRemarkId = dur.getId();
                    } else {
                        rd.success = false;
                        rd.CRMRemarkId = dto.CRMRemarkId;
                        for (Database.Error err : dur.getErrors()) {
                            rd.errors.add(err.getMessage());
                        }
                    }
                    response.results.add(rd);
                }
            }

            /* 고객불만Remark Delete */
            if (!liDeleteCaseRemarks.isEmpty()) {
                List<Database.DeleteResult> liDeleteResult = Database.delete(liDeleteCaseRemarks, false);
                for (Integer i = 0; i < liDeleteResult.size(); i++) {
                    Database.DeleteResult ddr = liDeleteResult[i];
                    ResultDetail rd = new ResultDetail();
                    CaseRemarkDTO dto = liFilterDeleteDTO[i];
                    rd.RepairReqNo = dto.RepairReqNo;
                    rd.RemarkSeq = dto.RemarkSeq;
                    rd.errors = new List<String>();
                    rd.operation = 'delete';

                    if (ddr.isSuccess()) {
                        rd.success = true;
                        rd.CRMRemarkId = ddr.getId();
                    } else {
                        rd.success = false;
                        rd.CRMRemarkId = dto.CRMRemarkId;
                        for (Database.Error err : ddr.getErrors()) {
                            rd.errors.add(err.getMessage());
                        }
                    }
                    response.results.add(rd);
                }
            }
            
            /* Response Result Count */
            Integer successCount = 0;
            Integer failureCount = 0;
            for (ResultDetail r : response.results) {
                if (r.success) successCount++;
                else failureCount++;
            }
            response.successCount = successCount;
            response.failureCount = failureCount;

            /* Log 생성 */
            Log.LogWrapper lw = new Log.LogWrapper();
            lw.recordTypeId = recordTypeId;
            lw.method = req.httpMethod;
            lw.endpoint = req.requestURI;
            lw.requestBody = req.requestBody.toString();
            lw.requestTime = requestTime;
            lw.relatedObject = 'Case_Remark__c';
            lw.className = CLASSNAME;
            lw.status = 'Success';
            lw.statusCode = String.valueOf(response.status);
            lw.responseBody = response.toString();
            lw.responseTime = Datetime.now();
            Log.createLog(lw);
            
            return response;

        } catch(Exception e) {
            
            res.statusCode = 500;
            response.status = 500;
            response.message = 'Internal Server Error / ' + e.getMessage();
            response.timestamp = Datetime.now().format('yyyy-MM-dd HH:mm:ss');
            response.results = null;
            
            Log.LogWrapper lw = new Log.LogWrapper();
            lw.recordTypeId = recordTypeId;
            lw.method = req.httpMethod;
            lw.status = 'Error';
            lw.statusCode = String.valueOf(response.status);
            lw.endpoint = req.requestURI;
            lw.requestBody = req.requestBody.toString();
            lw.requestTime = requestTime;
            lw.responseBody = response.toString();
            lw.responseTime = Datetime.now();
            lw.relatedObject = 'Case_Remark__c';
            lw.errorMessage = 'System Exception';
            lw.exceptionMessage = e.getMessage();
            lw.className = CLASSNAME;
            Log.createLog(lw);
            
            return response;
        }

    }

    global class CaseRemarkDTO {
        public String CoCd;         // 법인코드
        public String CRMRemarkId;  // CRM Remark Id
        public String RepairReqNo;  // 요청서번호
        public Integer RemarkSeq;  // 요청서번호
        public String RemarkDiv;    // 구분
        public String Remark;       // Remark
        public String InDeptCd;     // 입력부서
        public String InId;         // 입력자
        public String UpId;         // 입력자
        public String CRMIFFlag;    
        public String ERPIFFlag;    
    }

    global class ApiResponse {
        public Integer status;
        public String message;
        public Long successCount;
        public Long failureCount;
        public List<ResultDetail> results;
        public String timestamp;
    }

    global class ResultDetail {
        public String RepairReqNo;
        public Boolean success;
        public String CRMRemarkId;
        public Integer RemarkSeq;
        public String operation;
        public List<String> errors;
    }
}