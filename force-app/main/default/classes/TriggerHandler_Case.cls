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
 *파일명: TriggerHandler_Case
 *작성자: hsshin
 *생성일자: 2026-05-28
 *파일설명: 케이스 Trigger 핸들러
 *주요기능:
1. 명세작성일(Bom_In_Dt__c) 변경 시 Status를 '협의'로 자동 전환
    - '협의', '완료' 상태에서는 변경하지 않음
    2. 완료 조건 충족 시 Status '완료' 및 Complete_Type__c 자동 설정
    - Is_Order_Completed__c = true
    - Report_Yn2__c 조건 충족 (T/F: Report_Attach_Dt__c != null, N: 조건없음)
    - Req_Type__c == 'G': Complete_Type__c = '수주성공_유상'
    - Req_Type__c == 'A': Final_Charge_Yn__c에 따라 유상/무상 분기
    3. Complete_Type__c == '폐기종결' 시 처리
    - 폐기종결사유(Reason_Disuse__c) 필수 입력
    - Reason_Disuse__c 입력 시 Status '완료' 자동 전환 ('분석' 이상 단계에서만)
    
 *수정일자 : 2026-06-16
 *수정자 : hsshin
 *수정사항: 완료 조건 자동화 로직 추가 (autoCompleteStatus), 폐기종결 처리 추가 (handleDisuseCompletion)
 ***********************************************************************/
public class TriggerHandler_Case extends TriggerHandler {
    private static final String GENERAL_REPAIR = 'G';
    private static final String AS_REPAIR = 'A';
    private static final String APPROVAL_COMPLETED = 'Approved';
    private static final String DISUSE_COMPLETE = '폐기종결';
    private static final String FLAG_UPSERT = 'C'; // create, update
    private static final String FLAG_DELETE = 'D'; // delete
    
    private static final String API_PROFILE = 'Minimum Access - API Only Integrations';
    private static final String ADMIN_PROFILE = '시스템 관리자';
    private static Boolean isCalledByIntegrationUser;
    private static Boolean isCalledBySystemAdministrator;
    
    public static Boolean bypassErpSync = false;
    
    // '협의', '완료' 상태는 Bom_In_Dt__c 변경 시에도 Status를 되돌리지 않음
    private static final Set<String> STATUSES_AFTER_ANALYSIS = new Set<String>{
        '협의',
        '완료'
    };
    
    // 폐기종결 처리 불가 단계 ('분석' 미만)
    private static final Set<String> STATUSES_BLOCK_DISUSE = new Set<String>{
        '접수',
        '결재'
    };
    
    private List<Case> oldList;
    private List<Case> newList;
    private Map<Id, Case> oldMap;
    private Map<Id, Case> newMap;
    
    public TriggerHandler_Case() {
        this.oldList = (List<Case>) Trigger.old;
        this.newList = (List<Case>) Trigger.new;
        this.oldMap = (Map<Id, Case>) Trigger.oldMap;
        this.newMap = (Map<Id, Case>) Trigger.newMap;
    }
    
    public override void beforeUpdate() {
        Set<Id> ids = newMap.keySet();
        Set<Id> accountIds = new Set<Id>();
        Set<Id> sealIds = new Set<Id>();
        Set<Id> asDutyIds = new Set<Id>();
        Set<Id> preOrderIds = new Set<Id>();
        
        for (Case c : newList) {
            accountIds.add(c.Use_Cust__c);
            sealIds.add(c.AssetId);
            asDutyIds.add(c.SalesManager__c);
            preOrderIds.add(c.Pre_OrderProduct__c);
        }
        
        Map<Id, Account> mapUseCusts = new Map<Id, Account>();
        if (!accountIds.isEmpty()) mapUseCusts= new Map<Id, Account> ([SELECT Id, Use_Cust_Qrc_Div__c FROM Account WHERE Id IN :accountIds]);
        
        Map<Id, Asset> mapSeals = new Map<Id, Asset>();
        if (!sealIds.isEmpty()) mapSeals= new Map<Id, Asset> ([SELECT Id FROM Asset WHERE Id IN :sealIds]);
        
        Map<Id, User> mapUsers = new Map<Id, User>();
        if (!asDutyIds.isEmpty()) mapUsers= new Map<Id, User> ([SELECT Id, Department__c FROM User WHERE Id IN :asDutyIds]);
        
        Map<Id, OrderProduct__c> mapOrders = new Map<Id, OrderProduct__c>();
        if (!preOrderIds.isEmpty()) mapOrders = new Map<Id, OrderProduct__c>([
                SELECT So_No__c, So_Seq__c, Dn_Dt__c, Er_Job_No__c, F_Product_Name__c, Item_Cd__c, F_Sales_Item_Group__c
                FROM OrderProduct__c
                WHERE Id IN :preOrderIds
            ]);
        
        
        Map<String, String> itemGroupMap = Clvs_Util.getPicklistLabelValueMap('Case', 'Sale_Item_Group__c');
        if (itemGroupMap == null) itemGroupMap = new Map<String, String>();
        
        for (Case c : newList) {
            Case oldCase = oldMap.get(c.Id);
            Case newCase = newMap.get(c.Id);
            
            if (mapUseCusts.get(oldCase.Use_Cust__c) != mapUseCusts.get(newCase.Use_Cust__c)) {
                c.Use_Cust_Qrc_Div__c = mapUseCusts.get(newCase.Use_Cust__c).Use_Cust_Qrc_Div__c;
            }
            
            if (mapUsers.get(oldCase.SalesManager__c) != mapUsers.get(newCase.SalesManager__c)) {
                c.Dept_Cd__c = mapUsers.get(newCase.SalesManager__c).Department__c;
            }
            
            if (oldCase.Pre_OrderProduct__c != newCase.Pre_OrderProduct__c) {
                OrderProduct__c op = mapOrders.get(newCase.Pre_OrderProduct__c);
                
                if (op != null) {
                    c.Pre_So_No__c          = op.So_No__c;
                    c.Pre_So_Seq__c         = op.So_Seq__c;
                    c.Pre_Dn_Dt__c          = op.Dn_Dt__c;
                    c.Pre_Job_No__c         = op.Er_Job_No__c;
                    if (String.isEmpty(c.Item_Name__c))         c.Item_Name__c       = op.F_Product_Name__c;
                    if (String.isEmpty(c.Item_Cd__c))           c.Item_Cd__c         = op.Item_Cd__c;
                    if (String.isEmpty(c.Sale_Item_Group__c))   c.Sale_Item_Group__c = String.isNotEmpty(op.F_Sales_Item_Group__c) ? itemGroupMap.get(op.F_Sales_Item_Group__c.left(1)) : null;
                    
                } else {
                    c.Pre_So_No__c          = null;
                    c.Pre_So_Seq__c         = null;
                    c.Pre_Dn_Dt__c          = null;
                    c.Pre_Job_No__c         = null;
                    // c.Item_Name__c          = null;
                    // c.Item_Cd__c            = null;
                    // c.Sale_Item_Group__c    = null;
                }
                c.Warranty_Flag__c = calcWarrantyFlag(op, c);
            }
            
            // 2. 수주완료 조건 자동화 — '협의' 로직보다 먼저 실행해 Status '완료'를 보호
            autoCompleteStatus(c, oldCase);
            
            // 3. 폐기종결 처리 — 검증 및 Status '완료' 자동 전환
            handleDisuseCompletion(c, oldCase);
            
            // 1. Bom_In_Dt__c 가 실제로 변경되었고, null 이 아닌 값으로 설정된 경우에만 처리
            if (c.Bom_In_Dt__c != oldCase.Bom_In_Dt__c || c.Bom_In_Dt__c != null) {
                
                // '협의', '완료' 상태는 Status 변경 금지
                if (STATUSES_AFTER_ANALYSIS.contains(c.Status)) {
                    continue;
                }
                c.Status = '협의';
            }
        }
    }
    
    private void autoCompleteStatus(Case c, Case oldCase) {
        
        // A. Is_Order_Completed__c = true 필수
        if (!c.Is_Order_Completed__c) {
            return;
        }
        
        // B. Report 조건 확인
        if (c.Report_Yn2__c == 'T' || c.Report_Yn2__c == 'F') {
            if (c.Report_Attach_Dt__c == null) {
                return;
            }
        }
        
        // C. Req_Type__c == 'G': 수주성공_유상
        if (c.Req_Type__c == GENERAL_REPAIR) {
            c.Complete_Type__c = '수주성공_유상';
            c.Status = '완료';
            
            // D. Req_Type__c == 'A': 최종비용정산여부에 따라 분기
        } else if (c.Req_Type__c == AS_REPAIR) {
            if (c.Final_Charge_Yn__c == 'Y') {
                c.Complete_Type__c = '수주성공_유상';
                c.Status = '완료';
            } else if (c.Final_Charge_Yn__c == 'N') {
                c.Complete_Type__c = '수주성공_무상';
                c.Status = '완료';
            }
        }
    }
    
    /** 기수주 Job 출고일(Dn_Dt__c) 기준으로 보증 플래그 계산
     * 출고일 미존재 → 2,
     * 출고일 존재 → 18개월 미만 && 사용기간 1년 미만(Use_Dt__c='1') → 2, 그 외 → 1
     */
    private static String calcWarrantyFlag(OrderProduct__c op, Case c) {
        if (op == null || op.Dn_Dt__c == null) {
            return '2';
        }
        Integer months = Math.abs(op.Dn_Dt__c.monthsBetween(Date.today()));
        if (months < 18 && c.Use_Dt__c == '1') {
            return '2';
        }
        return '1';
    }
    
    private void handleDisuseCompletion(Case c, Case oldCase) {
        
        if (c.Complete_Type__c != DISUSE_COMPLETE) {
            return;
        }
        
        // '접수', '결재' 단계에서는 폐기종결 처리 불가
        if (STATUSES_BLOCK_DISUSE.contains(c.Status)) {
            c.addError('분석 이상의 단계에서만 폐기종결 처리가 가능합니다.');
            return;
        }
        
        // 폐기종결사유 필수 입력 검증
        if (c.Reason_Disuse__c == null) {
            c.addError('폐기종결 시 폐기종결사유를 반드시 입력해야 합니다.');
            return;
        }
        
        // 폐기종결사유가 변경(입력)된 경우 Status '완료' 자동 전환
        if (c.Reason_Disuse__c != oldCase.Reason_Disuse__c) {
            c.Status = '완료';
        }
    }
    
    
    public override void beforeInsert() {
        for (Case c : newList) {
            if (c.Req_Type__c == 'G') {
                c.Status = '분석';
                c.AsAssignYn__c = 'Y';
                c.Item_Req__c = c.OwnerId;
            }
        }
    }
    
    public override void afterInsert() {
        if (isCalledByIntegrationUser()) return;
        
        List<Id> ids = new List<Id>();
        for (Case newCase : newList) {
            ids.add(newCase.Id);
        }
        
        System.enqueueJob(new Que_CaseErpSync(ids, FLAG_UPSERT));
    }
    
    public override void afterUpdate() {
        if (isCalledByIntegrationUser()) return;
        if (bypassErpSync) return;
        
        List<Id> ids = new List<Id>();
        for (Case newCase : newList) {
            Case oldCase = oldMap.get(newCase.Id);
            if (!isPassIntegration(newCase, oldCase)) {
                System.debug('continue대상임');
                continue;
            }
            
            ids.add(newCase.Id);
        }
        
        if (ids.isEmpty()) return;
        System.enqueueJob(new Que_CaseErpSync(ids, FLAG_UPSERT));
    }
    
    // 연동되어야하는 필드만 확인
    private static Boolean isPassIntegration(Case newCase, Case oldCase) {
        
        return
            newCase.Sale_Item_Group__c          != oldCase.Sale_Item_Group__c           ||
            newCase.Item_Cd__c                  != oldCase.Item_Cd__c                   ||
            newCase.Equip_Item_No__c            != oldCase.Equip_Item_No__c             ||
            newCase.Analysys_Dept_Cd2__c        != oldCase.Analysys_Dept_Cd2__c         ||
            newCase.Dept_Cd__c                  != oldCase.Dept_Cd__c                   ||
            newCase.SalesManager__c             != oldCase.SalesManager__c              ||
            newCase.AccountId                   != oldCase.AccountId                    ||
            newCase.Use_Cust__c                 != oldCase.Use_Cust__c                  ||
            newCase.Due_Dt__c                   != oldCase.Due_Dt__c                    ||
            newCase.Delivery_Dt__c              != oldCase.Delivery_Dt__c               ||
            newCase.Toxidade_Yn__c              != oldCase.Toxidade_Yn__c               ||
            newCase.Inventory_Yn__c             != oldCase.Inventory_Yn__c              ||
            newCase.Use_Dt__c                   != oldCase.Use_Dt__c                    ||
            newCase.Claim_Contents__c           != oldCase.Claim_Contents__c            ||
            newCase.Claim_Type__c               != oldCase.Claim_Type__c                ||
            newCase.Claim_Rcpt_From__c          != oldCase.Claim_Rcpt_From__c           ||
            newCase.Claim_Issue_Time__c         != oldCase.Claim_Issue_Time__c          ||
            newCase.Claim_Serious_Degree__c     != oldCase.Claim_Serious_Degree__c      ||
            newCase.Cust_Visit_Req__c           != oldCase.Cust_Visit_Req__c            ||
            newCase.Charge_Yn__c                != oldCase.Charge_Yn__c                 ||
            newCase.Req_Qty__c                  != oldCase.Req_Qty__c                   ||
            newCase.Req_Type__c                 != oldCase.Req_Type__c                  ||
            newCase.Pre_So_No__c                != oldCase.Pre_So_No__c                 ||
            newCase.Pre_So_Seq__c               != oldCase.Pre_So_Seq__c                ||
            newCase.Req_Dt__c                   != oldCase.Req_Dt__c                    ||
            newCase.Item_Req_Rcpt_Dt__c         != oldCase.Item_Req_Rcpt_Dt__c          ||
            newCase.OwnerId                     != oldCase.OwnerId                      ||
            newCase.Pre_Job_No__c               != oldCase.Pre_Job_No__c                ||
            newCase.Pre_Job_Seq__c              != oldCase.Pre_Job_Seq__c               ||
            newCase.Report_Due_Dt__c            != oldCase.Report_Due_Dt__c             ||
            newCase.Ref_Delivery_Dt__c          != oldCase.Ref_Delivery_Dt__c           ||
            newCase.Requalification_Test_Yn__c  != oldCase.Requalification_Test_Yn__c   ||
            newCase.Requalification_Test_Cost__c!= oldCase.Requalification_Test_Cost__c ||
            newCase.Repair_Return_Yn__c         != oldCase.Repair_Return_Yn__c          ||
            newCase.Pre_Dn_Dt__c                != oldCase.Pre_Dn_Dt__c                 ||
            newCase.Warranty_Flag__c            != oldCase.Warranty_Flag__c             ||
            newCase.Fluid_Name__c               != oldCase.Fluid_Name__c                ||
            newCase.Photo_Yn__c                 != oldCase.Photo_Yn__c                  ||
            newCase.Claim_Remark__c             != oldCase.Claim_Remark__c              ||
            newCase.Trip_Person_Num__c          != oldCase.Trip_Person_Num__c           ||
            newCase.Trip_Day__c                 != oldCase.Trip_Day__c                  ||
            newCase.Office_Job_Yn__c            != oldCase.Office_Job_Yn__c             ||
            newCase.Trip_Type__c                != oldCase.Trip_Type__c                 ||
            newCase.Cust_Tel__c                 != oldCase.Cust_Tel__c                  ||
            newCase.Cust_Dept_Nm__c             != oldCase.Cust_Dept_Nm__c              ||
            newCase.Cust_Duty__c                != oldCase.Cust_Duty__c                 ||
            newCase.Cust_Etc_Remark__c          != oldCase.Cust_Etc_Remark__c           ||
            newCase.Sales_Mgr_Comment__c        != oldCase.Sales_Mgr_Comment__c         ||
            newCase.Sales_Mgr_Comment_Dt__c     != oldCase.Sales_Mgr_Comment_Dt__c      ||
            newCase.Sales_Mgr__c                != oldCase.Sales_Mgr__c                 ||
            newCase.Confirm__c                  != oldCase.Confirm__c                   ||
            newCase.Repair_Req_No__c            != oldCase.Repair_Req_No__c             ||
            newCase.CopyCRMCustClaimId__c       != oldCase.CopyCRMCustClaimId__c        ||
            newCase.MSDS__c                     != oldCase.MSDS__c                      ||
            newCase.AnalysisRequiredYn__c       != oldCase.AnalysisRequiredYn__c        ||
            newCase.AsAssignYn__c               != oldCase.AsAssignYn__c;
    }
    
    public override void beforeDelete() {
        
        for (Case c : oldList) {
            if (c.Req_Type__c == 'G' && c.Is_Order_Completed__c == true) {
                c.addError('수주가 연결된 Repair는 삭제할 수 없습니다.');
            } else if (c.Req_Type__c == 'A' && (c.Is_Order_Completed__c == true || c.As_End_Assign_Yn__c == 'Y')) {
                c.addError('수주가 연결되고 \'AS 완료 결재\'가 완료된 AS는 삭제할 수 없습니다.');
            } else if (c.status == '완료') {
                c.addError('상태가 \'완료\'인 Repair/AS는 삭제할 수 없습니다.');
            } else if (c.Req_Type__c == 'A' && c.AsAssignYn__c == 'Y') {
                c.addError('AS 승인여부가 \'Y\'인 경우 삭제할 수 없습니다.'); // AS 승인여부가 'Y'인 경우 삭제 불가 추가 by JH (2026-08-10)
            }
            
        }
    }
    
    public override void afterDelete() {
        if (isCalledByIntegrationUser()) return;
        if (isCalledBySystemAdministrator()) return;
        
        List<Id> deleteIds = new List<Id>();
        List<String> deleteStrIds = new List<String>();
        for (Case c : oldList) {
            deleteIds.add(c.Id);
            deleteStrIds.add(c.Id);
        }
        
        // 1. 삭제된 Case와 연관된 FileUpload__c 조회
        List<FileUpload__c> fileUploads = [
                SELECT Id, Name
                FROM FileUpload__c
                WHERE Parent_Record_Id__c IN :deleteStrIds
            ];
        
        if (!fileUploads.isEmpty()) {
            // 2. ContentDocumentLink를 통해 ContentDocument ID + 파일명 수집
            Set<Id> fileUploadIds = new Map<Id, FileUpload__c>(fileUploads).keySet();
            List<ContentDocumentLink> cdls = [
                    SELECT ContentDocumentId, ContentDocument.Title
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId IN :fileUploadIds
                ];
            
            List<ContentDocument> docsToDelete = new List<ContentDocument>();
            Set<Id> docIds = new Set<Id>();
            for (ContentDocumentLink cdl : cdls) {
                if (docIds.add(cdl.ContentDocumentId)) {
                    docsToDelete.add(new ContentDocument(Id = cdl.ContentDocumentId));
                }
            }
            
            // 3.ContentDocument 삭제 후,  FileUpload__c 삭제 (ContentDocumentLink는 Cascade 삭제)
            if (!docsToDelete.isEmpty()) {
                delete docsToDelete;
            }
            
            delete fileUploads;
        }
        
        System.enqueueJob(new Que_CaseErpSync(deleteIds, FLAG_DELETE));
    }
    
    public override void afterUndelete() {
        List<String> caseIds = new List<String>();
        for (Case c : newList) {
            caseIds.add(String.valueOf(c.Id));
        }
        
        // 1. 휴지통에서 FileUpload__c 조회
        List<FileUpload__c> deletedFileUploads = [
                SELECT Id, Name, Parent_Record_Id__c, SystemModstamp
                FROM FileUpload__c
                WHERE Parent_Record_Id__c IN :caseIds
                AND IsDeleted = true
                ALL ROWS
            ];
        
        if (deletedFileUploads.isEmpty()) {
            return;
        }
        
        // 이전에 독립적으로 삭제된 파일(오래된 SystemModstamp)은 복원 제외.
        Map<Id, DateTime> latestDeleteTimeByCase = new Map<Id, DateTime>();
        for (FileUpload__c fu : deletedFileUploads) {
            Id caseId = fu.Parent_Record_Id__c;
            if (!latestDeleteTimeByCase.containsKey(caseId) || fu.SystemModstamp > latestDeleteTimeByCase.get(caseId)) {
                latestDeleteTimeByCase.put(caseId, fu.SystemModstamp); // 최신 삭제된 데이터로 갈아끼우기
            }
        }
        
        List<FileUpload__c> toUndelete = new List<FileUpload__c>();
        for (FileUpload__c fu : deletedFileUploads) {
            if (fu.SystemModstamp == latestDeleteTimeByCase.get(fu.Parent_Record_Id__c)) {
                toUndelete.add(fu);
            }
        }
        
        if (toUndelete.isEmpty()) {
            return;
        }
        
        undelete toUndelete;
        
        // 2. 휴지통의 ContentDocumentLink에서 파일 ID 추적
        Set<Id> fileUploadIds = new Map<Id, FileUpload__c>(toUndelete).keySet();
        List<ContentDocumentLink> deletedCdls = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId IN :fileUploadIds
                AND IsDeleted = true
                ALL ROWS
            ];
        
        if (deletedCdls.isEmpty()) {
            return;
        }
        
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink cdl : deletedCdls) {
            docIds.add(cdl.ContentDocumentId);
        }
        
        // 3. 휴지통에서 ContentDocument 조회 후 복원 → CDL은 시스템이 자동 복원
        List<ContentDocument> deletedDocs = [
                SELECT Id, Title
                FROM ContentDocument
                WHERE Id IN :docIds
                AND IsDeleted = true
                ALL ROWS
            ];
        
        if (!deletedDocs.isEmpty()) {
            undelete deletedDocs;
        }
        
    }
    
    private static Boolean isCalledByIntegrationUser() {
        if (isCalledByIntegrationUser == null) {
            Profile p = [
                SELECT Name
                FROM Profile
                WHERE Id = :UserInfo.getProfileId()
                WITH USER_MODE
                LIMIT 1
        ];
            isCalledByIntegrationUser = (p.Name == API_PROFILE);
        }
        return isCalledByIntegrationUser;
    }
    
    private static Boolean isCalledBySystemAdministrator() {
        if (isCalledBySystemAdministrator == null) {
            Profile p = [
                SELECT Name
                FROM Profile
                WHERE Id = :UserInfo.getProfileId()
                LIMIT 1
            ];
            isCalledBySystemAdministrator = (p.Name == ADMIN_PROFILE);
        }
        return isCalledBySystemAdministrator;
    }
}