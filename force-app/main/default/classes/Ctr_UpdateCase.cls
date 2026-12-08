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
 *파일명: Ctr_UpdateCase
 *작성자: hsshin
 *생성일자: 2025-10-23
 *파일설명: 고객불만 Upsert API Controller
 *주요기능: 중계서버로부터 전달받은 고객불만 정보 Upsert


 *수정일자 :
 *수정자 :
 *수정사항:
 ***********************************************************************/
@RestResource(urlMapping='/case/update')
global with sharing class Ctr_UpdateCase {
    
    public static Datetime requestTime;
    public static Datetime responseTime;
    public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap('Log__c').get('InboundAPI');
    public static Final String CLASSNAME = 'Ctr_UpdateCase';
    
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
        
        List<Case> liUpsertCase = new List<Case>();
        
        try {
            
            List<CaseDTO> liCaseDTO = (List<CaseDTO>)JSON.deserialize(req.requestBody.toString(), List<CaseDTO>.class);
            System.debug('liCaseDTO === ' + liCaseDTO);
            Set<String> sCustCd = new Set<String>();
            Set<String> sPK = new Set<String>();
            Set<String> sEquipItemNo = new Set<String>();
            Set<String> sCaseNo = new Set<String>();
            // Set<String> sItemCd = new Set<String>();
            for (CaseDTO dto : liCaseDTO) {
                if (String.isNotEmpty(dto.CustCd)) sCustCd.add(dto.CustCd);
                if (String.isNotEmpty(dto.UseCustCd)) sCustCd.add(dto.UseCustCd);
                if (String.isNotEmpty(dto.PreSoNo) && String.isNotEmpty(String.valueOf(dto.PreSoSeq))) sPK.add(dto.PreSoNo + String.valueOf(dto.PreSoSeq));
                if (String.isNotEmpty(dto.EquipItemNo)) sEquipItemNo.add(dto.EquipItemNo);
                if (String.isNotEmpty(dto.RepairReqNo)) sCaseNo.add(dto.RepairReqNo);
            }
            
            /* 사용자정보 조회 */
            List<User> liUsers = [SELECT Id, Emp_No__c FROM User];
            Map<String, String> mExistingUsers = new Map<String, String>();
            for (User u : liUsers) { mExistingUsers.put(u.Emp_No__c, u.Id); }
            
            /* 거래처정보 쿼리 */
            Map<String, Account> mExistingAccount = new Map<String, Account>();
            for (Account a : [SELECT Id, Rep_Cust_Cd__c, Cust_Cd__c FROM Account WHERE Cust_Cd__c IN :sCustCd]) {
                mExistingAccount.put(a.Cust_Cd__c, a);
            }
            
            /* 수주정보 쿼리(기수주) */
            Map<String, Id> mExistingOrderProduct = new Map<String, Id>();
            for (OrderProduct__c op : [SELECT Id, So_No__c, So_Seq__c, Rev__c FROM OrderProduct__c WHERE PK_Repair__c IN :sPK]) {
                mExistingOrderProduct.put(op.So_No__c + op.So_Seq__c, op.Id);
            }
            
            /* 자산정보 쿼리 */
            Map<String, Id> mExistingAsset = new Map<String, Id>();
            for (Asset ast : [SELECT Id, Item_No__c, Account.Cust_Cd__c FROM Asset WHERE Item_No__c IN :sEquipItemNo]) {
                mExistingAsset.put(ast.Item_No__c + ast.Account.Cust_Cd__c, ast.Id);
            }

            /* Repair/AS정보 쿼리 */
            Map<String, Id> mExistingCase = new Map<String, Id>();
            for (Case cs : [SELECT Id, Repair_Req_No__c FROM Case WHERE Repair_Req_No__c IN :sCaseNo]) {
                mExistingCase.put(cs.Repair_Req_No__c, cs.Id);
            }
            
            List<CaseDTO> liFilterDTO = new List<CaseDTO>();
            
            for (CaseDTO dto : liCaseDTO) {
                
                /* 관련 변수 할당 */
                Account cust = mExistingAccount.get(dto.CustCd);
                Account useCust = mExistingAccount.get(dto.UseCustCd);
                Id custId = cust != null ? cust.Id : null;
                Id useCustId = null;
                String repCustCd = null;
                if (useCust != null) {
                    useCustId = useCust.Id;
                    repCustCd = useCust.Rep_Cust_Cd__c != null ? useCust.Rep_Cust_Cd__c : null;
                }
                Id asDutyId = mExistingUsers.get(dto.AsDuty);
                // Id itemReqId = mExistingUsers.get(dto.ItemReqId);
                // Id salesMgrCommentId = mExistingUsers.get(dto.SalesMgrCommentId);
                Id preOrderProductId = mExistingOrderProduct.get(dto.PreSoNo + String.valueOf(dto.PreSoSeq));
                Id assetId = mExistingAsset.get(dto.EquipItemNo + repCustCd);
                Id caseId = mExistingCase.get(dto.RepairReqNo);
                
                /* Validation */
                if ((String.isNotEmpty(dto.CustCd) && String.isEmpty(custId)) ||
                    (String.isNotEmpty(dto.UseCustCd) && String.isEmpty(useCustId)) ||
                    (String.isNotEmpty(dto.AsDuty) && String.isEmpty(asDutyId)) ||
                    // (String.isNotEmpty(dto.ItemReqId) && String.isEmpty(itemReqId)) ||
                    String.isEmpty(dto.RepairReqNo) ||
                    String.isEmpty(dto.SaleStatus) ||
                    String.isEmpty(dto.RepairStatus) ||
                    String.isEmpty(dto.SaleItemGroup) ||
                    String.isEmpty(dto.ItemCd) ||
                    String.isEmpty(dto.CoCd) ||
                    String.isEmpty(dto.ReqType) ||
                    // dto.DeliveryDt == null ||
                    // String.isEmpty(dto.ToxidadeYn) ||
                    // String.isEmpty(dto.InventoryYn) ||
                    // String.isEmpty(dto.UseDt) ||
                    dto.ReqQty == null
                ) {
                    
                    ResultDetail fail = new ResultDetail();
                    fail.CRMCustClaimId = dto.CRMCustClaimId;
                    fail.RepairReqNo = dto.RepairReqNo;
                    fail.success = false;
                    fail.errors = new List<String>();
                    if (String.isNotEmpty(dto.CustCd) && String.isEmpty(custId)) fail.errors.add('Foreign key external ID: ' + dto.CustCd + ' not found for field Cust_Cd__c(CustCd) in entity Account');
                    if (String.isNotEmpty(dto.UseCustCd) && String.isEmpty(useCustId)) fail.errors.add('Foreign key external ID: ' + dto.UseCustCd + ' not found for field Cust_Cd__c(UseCustCd) in entity Account');
                    if (String.isNotEmpty(dto.AsDuty) && String.isEmpty(asDutyId)) fail.errors.add('Foreign key external ID: ' + dto.AsDuty + ' not found for field Emp_No__c(AsDuty) in entity User');
                    // if (String.isNotEmpty(dto.ItemReqId) && String.isEmpty(ItemReqId)) fail.errors.add('Foreign key external ID: ' + dto.ItemReqId + ' not found for field Emp_No__c(ItemReqId) in entity User');
                    if (String.isEmpty(dto.RepairReqNo)) fail.errors.add('Required Field: RepairReqNo is Not Null');
                    if (String.isEmpty(dto.SaleStatus)) fail.errors.add('Required Field: SaleStatus is Not Null');
                    if (String.isEmpty(dto.RepairStatus)) fail.errors.add('Required Field: RepairStatus is Not Null');
                    if (String.isEmpty(dto.SaleItemGroup) ) fail.errors.add('Required Field: SaleItemGroup is Not Null');
                    if (String.isEmpty(dto.ItemCd)) fail.errors.add('Required Field: ItemCd is Not Null');
                    if (String.isEmpty(dto.CoCd)) fail.errors.add('Required Field: CoCd is Not Null');
                    if (String.isEmpty(dto.ReqType)) fail.errors.add('Required Field: ReqType is Not Null');
                    // if (dto.DeliveryDt == null) fail.errors.add('Required Field: DeliveryDt is Not Null');
                    // if (String.isEmpty(dto.ToxidadeYn)) fail.errors.add('Required Field: ToxidadeYn is Not Null');
                    // if (String.isEmpty(dto.InventoryYn)) fail.errors.add('Required Field: InventoryYn is Not Null');
                    // if (String.isEmpty(dto.UseDt)) fail.errors.add('Required Field: UseDt is Not Null');
                    if (dto.ReqQty == null) fail.errors.add('Required Field: ReqQty is Not Null');
                    response.results.add(fail);
                    
                    continue;
                }
                
                Case cs = new Case();
                if (String.isNotEmpty(dto.CRMCustClaimId)) {
                    cs.Id = dto.CRMCustClaimId;
                } else if (String.isNotEmpty(caseId)) {
                    cs.Id = caseId;
                }
                cs.Co_Cd__c = dto.CoCd;
                cs.Repair_Req_No__c = dto.RepairReqNo;
                cs.Sale_Status__c = dto.SaleStatus;
                cs.Repair_Status__c = dto.RepairStatus;
                cs.Sale_Item_Group__c = dto.SaleItemGroup;
                cs.Item_Cd__c = dto.ItemCd;
                cs.Equip_Item_No__c = dto.EquipItemNo;
                // cs.AssetId = assetId;
                cs.Req_Qty__c = dto.ReqQty;
                cs.Req_Type__c = dto.ReqType;
                cs.SalesManager__c = asDutyId;
                cs.AccountId = custId;
                cs.Use_Cust__c = useCustId;
                cs.Req_Dt__c = dto.ReqDt;
                cs.Due_Dt__c = dto.DueDt;
                cs.Send_Dt__c = dto.SendDt;
                cs.Rcpt_Dt__c = dto.RcptDt;
                cs.Disasm_Dt__c = dto.DisasmDt;
                cs.Disasm_Nm__c = dto.DisasmNm;
                cs.Item_Clean_Dt__c = dto.ItemCleanDt;
                cs.Item_Clean_Nm__c = dto.ItemCleanNm;
                cs.Bom_Plan_Dt__c = dto.BomPlanDt;
                cs.Bom_In_Dt__c = dto.BomInDt;
                cs.Bom_In_Nm__c = dto.BomInNm;
                cs.Pre_So_No__c = dto.PreSoNo;
                cs.Pre_So_Seq__c = dto.PreSoSeq;
                cs.Pre_OrderProduct__c = preOrderProductId;
                cs.Report_Yn2__c = dto.ReportYn;
                cs.Report_Due_Dt__c = dto.ReportDueDt;
                cs.Report_Attach_Dt__c = dto.ReportAttachDt;
                cs.Claim_Contents__c = dto.ClaimContents != null ? dto.ClaimContents.replaceAll('\\\\r\\\\n', '\r\n') : '';
                cs.Fail_Dept__c = dto.FailDept;
                cs.Fail_Reason_Notes__c = dto.FailReasonNotes;
                cs.Fail_Comments__c = dto.FailComments;
                cs.Final_As_Type__c = dto.FinalAsType;
                cs.Improvement__c = dto.Improvement;
                cs.Improve_Result_Dt__c = dto.ImproveResultDt;
                cs.Sales_Remark__c	 = dto.SalesRemark != null ? dto.SalesRemark.replaceAll('\\\\r\\\\n', '\r\n') : '';
                
                // 추가 연동 컬럼
                cs.Analysys_Dept_Cd2__c = dto.AnalysysDeptCd;
                cs.Dept_Cd__c = dto.DeptCd;
                
                // cs.Item_Req_Rcpt_Dt__c = dto.ItemReqRcptDt;
                // cs.OwnerId = itemReqId;
                // cs.Pre_Job_No__c = dto.PreJobNo;
                // cs.Pre_Job_Seq__c = dto.PreJobSeq;
                // cs.Delivery_Dt__c = dto.DeliveryDt;
                cs.Ref_Delivery_Dt__c = dto.RefDeliveryDt;
                // cs.Requalification_Test_Yn__c = dto.RequalificationTestYn;
                // cs.Requalification_Test_Cost__c = dto.RequalificationTestCost;
                // cs.Toxidade_Yn__c = dto.ToxidadeYn;
                // cs.Inventory_Yn__c = dto.InventoryYn;
                // cs.Repair_Return_Yn__c = dto.RepairReturnYn;
                // cs.Use_Dt__c = dto.UseDt;
                // cs.Pre_Dn_Dt__c = dto.PreDnDt;
                // cs.Warranty_Flag__c = dto.WarrantyFlag;
                // cs.Fluid_Name__c = dto.FluidName;
                // cs.Photo_Yn__c = dto.PhotoYn;
                cs.As_End_Assign_Yn__c = dto.AsEndAssignYn;
                // cs.Claim_Type__c = dto.ClaimType;
                // cs.Claim_Rcpt_From__c = dto.ClaimRcptFrom;
                // cs.Claim_Issue_Time__c = dto.ClaimIssueTime;
                // cs.Claim_Serious_Degree__c = dto.ClaimSeriousDegree;
                // cs.Claim_Remark__c = dto.ClaimRemark;
                // cs.Cust_Visit_Req__c = dto.CustVisitReq;
                // cs.Trip_Person_Num__c = Integer.valueOf(dto.TripPersonNum);
                // cs.Trip_Day__c = Integer.valueOf(dto.TripDay);
                // cs.Office_Job_Yn__c = dto.OfficeJobYn;
                // cs.Trip_Type__c = dto.TripType;
                // cs.Charge_Yn__c = dto.ChargeYn;
                // cs.Cust_Tel__c = dto.CustTel;
                // cs.Cust_Dept_Nm__c = dto.CustDeptNm;
                // cs.Cust_Duty__c = dto.CustDuty;
                // cs.Cust_Etc_Remark__c = dto.CustEtcRemark;
                // cs.Sales_Mgr_Comment__c = dto.SalesMgrComment;
                // cs.Sales_Mgr_Comment_Dt__c = dto.SalesMgrCommentDt;
                // cs.Sales_Mgr__c = salesMgrCommentId;
                cs.syncStatus__c = '연동 성공';

                liUpsertCase.add(cs);
                liFilterDTO.add(dto);
            }
            liCaseDTO = liFilterDTO;
            
            /* 고객불만 Upsert */
            if (!liUpsertCase.isEmpty()) {
                List<Database.UpsertResult> liUpsertResult = Database.upsert(liUpsertCase, false);
                for (Integer i = 0; i < liUpsertResult.size(); i++) {
                    Database.UpsertResult dur = liUpsertResult[i];
                    ResultDetail rd = new ResultDetail();
                    CaseDTO dto = liCaseDTO[i];
                    rd.RepairReqNo = dto.RepairReqNo;
                    rd.errors = new List<String>();
                    rd.operation = dto.CRMCustClaimId != null || mExistingCase.get(dto.RepairReqNo) != null ? 'update' : 'insert';
                    
                    if (dur.isSuccess()) {
                        rd.success = true;
                        rd.CRMCustClaimId = dur.getId();
                    } else {
                        rd.success = false;
                        rd.CRMCustClaimId = dto.CRMCustClaimId;
                        for (Database.Error err : dur.getErrors()) {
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
            lw.relatedObject = 'Case';
            lw.className = CLASSNAME;
            lw.status = 'Success';
            lw.statusCode = String.valueOf(response.status);
            lw.responseBody = response.toString();
            lw.responseTime = Datetime.now();
            Log.createLog(lw);
            
            return response;
            
        } catch (Exception e) {
            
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
            lw.relatedObject = 'Case';
            lw.errorMessage = 'System Exception';
            lw.exceptionMessage = e.getMessage();
            lw.className = CLASSNAME;
            Log.createLog(lw);
            
            return response;
        }
    }
    
    global class CaseDTO {
        
        public String CoCd;
        public String CRMCustClaimId;
        public String RepairReqNo;
        public String SaleStatus;
        public String RepairStatus;
        public String SaleItemGroup;
        public String ItemCd;
        public String EquipItemNo;
        public Integer ReqQty;
        public String ReqType;
        public String DeptNm;
        public String AsDuty;
        public String CustCd;
        public String UseCustCd;
        public Date ReqDt;
        public Date DueDt;
        public Date SendDt;
        public Date RcptDt;
        public Date DisasmDt;
        public String DisasmNm;
        public Date ItemCleanDt;
        public String ItemCleanNm;
        public Date BomPlanDt;
        public Date BomInDt;
        public String BomInNm;
        public String ReportYn;
        public Date ReportDueDt;
        public Date ReportAttachDt;
        public String ClaimContents;
        public String FailDept;
        public String FailReasonNotes;
        public String FailComments;
        public String FinalAsType;
        public String Improvement;
        public Date ImproveResultDt;
        public String SalesRemark;
        public String PreSoNo;
        public Integer PreSoSeq;
        public String AnalysysDeptCd;
        public String DeptCd;
        // public Date ItemReqRcptDt;
        // public String ItemReqId;
        // public String PreJobNo;
        // public Integer PreJobSeq;
        // public Date DeliveryDt;
        public Date RefDeliveryDt;
        // public String RequalificationTestYn;
        // public Decimal RequalificationTestCost;
        // public String ToxidadeYn;
        // public String InventoryYn;
        // public String RepairReturnYn;
        // public String UseDt;
        // public Date PreDnDt;
        // public String WarrantyFlag;
        // public String FluidName;
        // public String PhotoYn;
        public String AsEndAssignYn;
        // public String ClaimType;
        // public String ClaimRcptFrom;
        // public String ClaimIssueTime;
        // public String ClaimSeriousDegree;
        // public String ClaimRemark;
        // public String CustVisitReq;
        // public Decimal TripPersonNum;
        // public Decimal TripDay;
        // public String OfficeJobYn;
        // public String TripType;
        // public String ChargeYn;
        // public String CustTel;
        // public String CustDeptNm;
        // public String CustDuty;
        // public String CustEtcRemark;
        // public String SalesMgrComment;
        // public Date SalesMgrCommentDt;
        // public String SalesMgrCommentId;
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
        public String CRMCustClaimId;
        public String operation;
        public List<String> errors;
    }
}