@isTest
public with sharing class Ctr_UpdateCase_Test {
    
    @TestSetup
    static void makeData(){
        
        // 사용자 생성
        TestDataFactory.createUser();
        // 거래처 생성
        TestDataFactory.createAccountsAndContacts();
        // 기회 & 기회제품 생성
        TestDataFactory.createOpportunities();
        // 수주 생성
        TestDataFactory.createOrders();

        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;

        List<OrderProduct__c> liOrderProducts = new List<OrderProduct__c>();
        liOrderProducts.add(new OrderProduct__c(
            Item_Cd__c = 'P1234',
            Cust_Item_Cd__c = 'CP1234',
            So_Qty__c = 10,
            So_No__c = 'SO1234',
            So_Seq__c = 1,
            PK__c = 'SO12341'
        ));
        insert liOrderProducts;

        Project__c prj = new Project__c(
            Name = 'Test Project',
            Use_Cust__c = accountId,
            Project_Type__c = 'Major',
            Project_Cd__c = '123'
        );
        insert prj;

        Asset ast = new Asset(
            Name = 'Test Asset',
            AccountId = accountId,
            Item_No__c = 'P1234',
            BoM__c = 'TEST1234',
            Dwg_No__c = 'TEST1234',
            Company__c = 'FKSM'
        );
        insert ast;

        Case cs = new Case(
            Subject = 'test',
            AccountId = accountId
        );
        insert cs;
    }

    @isTest
    static void test_updateCase_insert() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        Id caseId = [SELECT Id FROM Case LIMIT 1].Id;
        OrderProduct__c op = [SELECT Id, So_No__c, So_Seq__c FROM OrderProduct__c LIMIT 1];
        Product2 pr = [SELECT Id, Product_Code__c FROM Product2 WHERE Product_Code__c != null LIMIT 1];

        List<Object> liReqBody = new List<Object>();

        Map<String, Object> mReqBody = new Map<String, Object>();
        mReqBody.put('CoCd', '1000');
        mReqBody.put('CRMCustClaimId', null);
        mReqBody.put('RepairReqNo', 'RS251030-001');
        mReqBody.put('SaleStatus', '110');
        mReqBody.put('RepairStatus', '210');
        mReqBody.put('SaleItemGroup', 'B');
        mReqBody.put('ItemCd', pr.Product_Code__c);
        mReqBody.put('EquipItemNo', 'P1234');
        mReqBody.put('ReqQty', 1);
        mReqBody.put('ReqType', 'G');
        // mReqBody.put('AnalysysDeptName', 'Test');
        // mReqBody.put('DeptNm', 'Test');
        mReqBody.put('DeptCd', '100000');
        mReqBody.put('AsDuty', '20101');
        mReqBody.put('CustCd', accountCd);
        mReqBody.put('UseCustCd', accountCd);
        mReqBody.put('ReqDt', '2025-10-30');
        mReqBody.put('DueDt', '2025-10-30');
        mReqBody.put('SendDt', '2025-10-30');
        mReqBody.put('RcptDt', '2025-10-30');
        mReqBody.put('DisasmDt', '2025-10-30');
        mReqBody.put('DisasmNm', '홍길동');
        mReqBody.put('ItemCleanDt', '2025-10-30');
        mReqBody.put('ItemCleanNm', '홍길동');
        mReqBody.put('BomPlanDt', '2025-10-30');
        mReqBody.put('BomInDt', '2025-10-30');
        mReqBody.put('BomInNm', '홍길동');
        mReqBody.put('RSoNo', op.So_No__c);
        mReqBody.put('RSoSeq', op.So_Seq__c);
        mReqBody.put('ReportYn', 'Y');
        mReqBody.put('ReportDueDt', '2025-10-30');
        mReqBody.put('ReportAttachDt', '2025-10-30');
        mReqBody.put('ClaimContents', 'Test');
        mReqBody.put('FailDept', 'Test');
        mReqBody.put('FailReasonNotes', 'Test');
        mReqBody.put('FailComments', 'Test');
        mReqBody.put('FinalAsType', 'Test');
        mReqBody.put('Improvement', 'Test');
        mReqBody.put('ImproveResultDt', '2025-10-30');

        mReqBody.put('AnalysysDeptCd', '150400');
        mReqBody.put('DeptCd', '150110');
        
        mReqBody.put('ItemReqRcptDt', '2025-10-30');
        mReqBody.put('PreJobNo', '1000');
        mReqBody.put('PreJobSeq', 1);
        mReqBody.put('DeliveryDt', '2025-10-30');
        mReqBody.put('RefDeliveryDt', '2025-10-30');
        mReqBody.put('RequalificationTestYn', 'Y');
        mReqBody.put('RequalificationTestCost', 1000);
        mReqBody.put('ToxidadeYn', 'Y');
        mReqBody.put('InventoryYn', 'Y');
        mReqBody.put('RepairReturnYn', 'Y');
        mReqBody.put('UseDt', '0');
        mReqBody.put('PreDnDt', '2025-10-30');
        mReqBody.put('WarrantyFlag', '1');
        mReqBody.put('FluidName', 'test');
        mReqBody.put('PhotoYn', 'Y');
        mReqBody.put('AsEndAssignYn', 'Y');
        mReqBody.put('ClaimType', '0');
        mReqBody.put('ClaimRcptFrom', '1');
        mReqBody.put('ClaimIssueTime', '1');
        mReqBody.put('ClaimSeriousDegree', '0');
        mReqBody.put('ClaimRemark', 'test');
        mReqBody.put('CustVisitReq', '0');
        mReqBody.put('TripPersonNum', 1);
        mReqBody.put('TripDay', 1);
        mReqBody.put('OfficeJobYn', 'N');
        mReqBody.put('TripType', 'D');
        mReqBody.put('ChargeYn', 'Y');
        mReqBody.put('CustTel', '01011111111');
        mReqBody.put('CustDeptNm', 'test');
        mReqBody.put('CustDuty', 'test');
        mReqBody.put('CustEtcRemark', 'test');
        mReqBody.put('SalesMgrComment', 'test');
        mReqBody.put('SalesMgrCommentDt', '2025-10-30');
        mReqBody.put('CopyCRMCustClaimId', '');
        mReqBody.put('AttachLink', '');
        mReqBody.put('AsAssignYn', 'Y');

        liReqBody.add(mReqBody);

        Test.startTest();
        Ctr_UpdateCase_Test.callout(liReqBody);
        Ctr_UpdateCase.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateCase_update() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        Id caseId = [SELECT Id FROM Case LIMIT 1].Id;
        OrderProduct__c op = [SELECT Id, So_No__c, So_Seq__c FROM OrderProduct__c LIMIT 1];
        Product2 pr = [SELECT Id, Product_Code__c FROM Product2 WHERE Product_Code__c != null LIMIT 1];


        List<Object> liReqBody = new List<Object>();

        Map<String, Object> mReqBody = new Map<String, Object>();
        mReqBody.put('CoCd', '1000');
        mReqBody.put('CRMCustClaimId', caseId);
        mReqBody.put('RepairReqNo', 'RS251030-001');
        mReqBody.put('SaleStatus', '110');
        mReqBody.put('RepairStatus', '210');
        mReqBody.put('SaleItemGroup', 'B');
        mReqBody.put('ItemCd', pr.Product_Code__c);
        mReqBody.put('EquipItemNo', 'P1234');
        mReqBody.put('ReqQty', 1);
        mReqBody.put('ReqType', 'G');
        // mReqBody.put('AnalysysDeptName', 'Test');
        // mReqBody.put('DeptNm', 'Test');
        mReqBody.put('DeptCd', '100000');
        mReqBody.put('AsDuty', '20101');
        mReqBody.put('CustCd', accountCd);
        mReqBody.put('UseCustCd', accountCd);
        mReqBody.put('ReqDt', '2025-10-30');
        mReqBody.put('DueDt', '2025-10-30');
        mReqBody.put('SendDt', '2025-10-30');
        mReqBody.put('RcptDt', '2025-10-30');
        mReqBody.put('DisasmDt', '2025-10-30');
        mReqBody.put('DisasmNm', '홍길동');
        mReqBody.put('ItemCleanDt', '2025-10-30');
        mReqBody.put('ItemCleanNm', '홍길동');
        mReqBody.put('BomPlanDt', '2025-10-30');
        mReqBody.put('BomInDt', '2025-10-30');
        mReqBody.put('BomInNm', '홍길동');
        mReqBody.put('RSoNo', op.So_No__c);
        mReqBody.put('RSoSeq', op.So_Seq__c);
        mReqBody.put('ReportYn', 'Y');
        mReqBody.put('ReportDueDt', '2025-10-30');
        mReqBody.put('ReportAttachDt', '2025-10-30');
        mReqBody.put('ClaimContents', 'Test');
        mReqBody.put('FailDept', 'Test');
        mReqBody.put('FailReasonNotes', 'Test');
        mReqBody.put('FailComments', 'Test');
        mReqBody.put('FinalAsType', 'Test');
        mReqBody.put('Improvement', 'Test');
        mReqBody.put('ImproveResultDt', '2025-10-30');

        mReqBody.put('AnalysysDeptCd', '150400');
        mReqBody.put('DeptCd', '150110');
        
        mReqBody.put('ItemReqRcptDt', '2025-10-30');
        mReqBody.put('PreJobNo', '1000');
        mReqBody.put('PreJobSeq', 1);
        mReqBody.put('DeliveryDt', '2025-10-30');
        mReqBody.put('RefDeliveryDt', '2025-10-30');
        mReqBody.put('RequalificationTestYn', 'Y');
        mReqBody.put('RequalificationTestCost', 1000);
        mReqBody.put('ToxidadeYn', 'Y');
        mReqBody.put('InventoryYn', 'Y');
        mReqBody.put('RepairReturnYn', 'Y');
        mReqBody.put('UseDt', '0');
        mReqBody.put('PreDnDt', '2025-10-30');
        mReqBody.put('WarrantyFlag', '1');
        mReqBody.put('FluidName', 'test');
        mReqBody.put('PhotoYn', 'Y');
        mReqBody.put('AsEndAssignYn', 'Y');
        mReqBody.put('ClaimType', '0');
        mReqBody.put('ClaimRcptFrom', '1');
        mReqBody.put('ClaimIssueTime', '1');
        mReqBody.put('ClaimSeriousDegree', '0');
        mReqBody.put('ClaimRemark', 'test');
        mReqBody.put('CustVisitReq', '0');
        mReqBody.put('TripPersonNum', 1);
        mReqBody.put('TripDay', 1);
        mReqBody.put('OfficeJobYn', 'N');
        mReqBody.put('TripType', 'D');
        mReqBody.put('ChargeYn', 'Y');
        mReqBody.put('CustTel', '01011111111');
        mReqBody.put('CustDeptNm', 'test');
        mReqBody.put('CustDuty', 'test');
        mReqBody.put('CustEtcRemark', 'test');
        mReqBody.put('SalesMgrComment', 'test');
        mReqBody.put('SalesMgrCommentDt', '2025-10-30');
        mReqBody.put('CopyCRMCustClaimId', '');
        mReqBody.put('AttachLink', '');
        mReqBody.put('AsAssignYn', 'Y');
        liReqBody.add(mReqBody);

        Test.startTest();
        Ctr_UpdateCase_Test.callout(liReqBody);
        Ctr_UpdateCase.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateCase_exception() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        Id caseId = [SELECT Id FROM Case LIMIT 1].Id;
        OrderProduct__c op = [SELECT Id, So_No__c, So_Seq__c FROM OrderProduct__c LIMIT 1];
        Product2 pr = [SELECT Id, Product_Code__c FROM Product2 WHERE Product_Code__c != null LIMIT 1];


        List<Object> liReqBody = new List<Object>();

        Map<String, Object> mReqBody = new Map<String, Object>();
        mReqBody.put('CoCd', '1000');
        mReqBody.put('CRMCustClaimId', '');
        mReqBody.put('RepairReqNo', 'RS251030-001');
        mReqBody.put('SaleStatus', '110');
        mReqBody.put('RepairStatus', '210');
        mReqBody.put('SaleItemGroup', 'B');
        mReqBody.put('ItemCd', pr.Product_Code__c);
        mReqBody.put('EquipItemNo', 'P1234');
        mReqBody.put('ReqQty', 1);
        mReqBody.put('ReqType', 'G');
        // mReqBody.put('AnalysysDeptName', 'Test');
        // mReqBody.put('DeptNm', 'Test');
        mReqBody.put('DeptCd', '100000');
        mReqBody.put('AsDuty', '20101');
        mReqBody.put('CustCd', accountCd);
        mReqBody.put('UseCustCd', accountCd);
        mReqBody.put('ReqDt', 'Test');
        mReqBody.put('DueDt', '2025-10-30');
        mReqBody.put('SendDt', '2025-10-30');
        mReqBody.put('RcptDt', '2025-10-30');
        mReqBody.put('DisasmDt', '2025-10-30');
        mReqBody.put('DisasmNm', '홍길동');
        mReqBody.put('ItemCleanDt', '2025-10-30');
        mReqBody.put('ItemCleanNm', '홍길동');
        mReqBody.put('BomPlanDt', '2025-10-30');
        mReqBody.put('BomInDt', '2025-10-30');
        mReqBody.put('BomInNm', '홍길동');
        mReqBody.put('RSoNo', op.So_No__c);
        mReqBody.put('RSoSeq', op.So_Seq__c);
        mReqBody.put('ReportYn', 'Y');
        mReqBody.put('ReportDueDt', '2025-10-30');
        mReqBody.put('ReportAttachDt', '2025-10-30');
        mReqBody.put('ClaimContents', 'Test');
        mReqBody.put('FailDept', 'Test');
        mReqBody.put('FailReasonNotes', 'Test');
        mReqBody.put('FailComments', 'Test');
        mReqBody.put('FinalAsType', 'Test');
        mReqBody.put('Improvement', 'Test');
        mReqBody.put('ImproveResultDt', '2025-10-30');

        mReqBody.put('AnalysysDeptCd', '150400');
        mReqBody.put('DeptCd', '150110');
        
        mReqBody.put('ItemReqRcptDt', '2025-10-30');
        mReqBody.put('PreJobNo', '1000');
        mReqBody.put('PreJobSeq', 1);
        mReqBody.put('DeliveryDt', '2025-10-30');
        mReqBody.put('RefDeliveryDt', '2025-10-30');
        mReqBody.put('RequalificationTestYn', 'Y');
        mReqBody.put('RequalificationTestCost', 1000);
        mReqBody.put('ToxidadeYn', 'Y');
        mReqBody.put('InventoryYn', 'Y');
        mReqBody.put('RepairReturnYn', 'Y');
        mReqBody.put('UseDt', '0');
        mReqBody.put('PreDnDt', '2025-10-30');
        mReqBody.put('WarrantyFlag', '1');
        mReqBody.put('FluidName', 'test');
        mReqBody.put('PhotoYn', 'Y');
        mReqBody.put('AsEndAssignYn', 'Y');
        mReqBody.put('ClaimType', '0');
        mReqBody.put('ClaimRcptFrom', '1');
        mReqBody.put('ClaimIssueTime', '1');
        mReqBody.put('ClaimSeriousDegree', '0');
        mReqBody.put('ClaimRemark', 'test');
        mReqBody.put('CustVisitReq', '0');
        mReqBody.put('TripPersonNum', 1);
        mReqBody.put('TripDay', 1);
        mReqBody.put('OfficeJobYn', 'N');
        mReqBody.put('TripType', 'D');
        mReqBody.put('ChargeYn', 'Y');
        mReqBody.put('CustTel', '01011111111');
        mReqBody.put('CustDeptNm', 'test');
        mReqBody.put('CustDuty', 'test');
        mReqBody.put('CustEtcRemark', 'test');
        mReqBody.put('SalesMgrComment', 'test');
        mReqBody.put('SalesMgrCommentDt', '2025-10-30');
        mReqBody.put('CopyCRMCustClaimId', '');
        mReqBody.put('AttachLink', '');
        mReqBody.put('AsAssignYn', 'Y');
        liReqBody.add(mReqBody);

        Test.startTest();
        Ctr_UpdateCase_Test.callout(liReqBody);
        Ctr_UpdateCase.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateCase_validation() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        OrderProduct__c op = [SELECT Id, So_No__c, So_Seq__c FROM OrderProduct__c LIMIT 1];
        Product2 pr = [SELECT Id, Product_Code__c FROM Product2 WHERE Product_Code__c != null LIMIT 1];

        List<Object> liReqBody = new List<Object>();
        for (Integer i = 0; i < 12; i ++) {
            Map<String, Object> mReqBody = new Map<String, Object>();
            mReqBody.put('CoCd', '1000');
            mReqBody.put('CRMCustClaimId', '');
            mReqBody.put('RepairReqNo', 'RS251030-001');
            mReqBody.put('SaleStatus', '110');
            mReqBody.put('RepairStatus', '210');
            mReqBody.put('SaleItemGroup', 'B');
            mReqBody.put('EquipItemNo', 'P1234');
            mReqBody.put('ReqQty', 1);
            mReqBody.put('ReqType', 'G');
            // mReqBody.put('AnalysysDeptName', 'Test');
            // mReqBody.put('DeptNm', 'Test');
            mReqBody.put('DeptCd', '100000');
            mReqBody.put('ReqDt', '2025-10-30');
            mReqBody.put('DueDt', '2025-10-30');
            mReqBody.put('SendDt', '2025-10-30');
            mReqBody.put('RcptDt', '2025-10-30');
            mReqBody.put('DisasmDt', '2025-10-30');
            mReqBody.put('DisasmNm', '홍길동');
            mReqBody.put('ItemCleanDt', '2025-10-30');
            mReqBody.put('ItemCleanNm', '홍길동');
            mReqBody.put('BomPlanDt', '2025-10-30');
            mReqBody.put('BomInDt', '2025-10-30');
            mReqBody.put('BomInNm', '홍길동');
            mReqBody.put('RSoNo', op.So_No__c);
            mReqBody.put('RSoSeq', op.So_Seq__c);
            mReqBody.put('ReportYn', 'Y');
            mReqBody.put('ReportDueDt', '2025-10-30');
            mReqBody.put('ReportAttachDt', '2025-10-30');
            mReqBody.put('ClaimContents', 'Test');
            mReqBody.put('FailDept', 'Test');
            mReqBody.put('FailReasonNotes', 'Test');
            mReqBody.put('FailComments', 'Test');
            mReqBody.put('FinalAsType', 'Test');
            mReqBody.put('Improvement', 'Test');
            mReqBody.put('ImproveResultDt', '2025-10-30');
            mReqBody.put('ItemCd', pr.Product_Code__c);
            mReqBody.put('CustCd', accountCd);
            mReqBody.put('UseCustCd', accountCd);

            mReqBody.put('AnalysysDeptCd', '150400');
            mReqBody.put('DeptCd', '150110');
            
            mReqBody.put('ItemReqRcptDt', '2025-10-30');
            mReqBody.put('PreJobNo', '1000');
            mReqBody.put('PreJobSeq', 1);
            mReqBody.put('DeliveryDt', '2025-10-30');
            mReqBody.put('RefDeliveryDt', '2025-10-30');
            mReqBody.put('RequalificationTestYn', 'Y');
            mReqBody.put('RequalificationTestCost', 1000);
            mReqBody.put('ToxidadeYn', 'Y');
            mReqBody.put('InventoryYn', 'Y');
            mReqBody.put('RepairReturnYn', 'Y');
            mReqBody.put('UseDt', '0');
            mReqBody.put('PreDnDt', '2025-10-30');
            mReqBody.put('WarrantyFlag', '1');
            mReqBody.put('FluidName', 'test');
            mReqBody.put('PhotoYn', 'Y');
            mReqBody.put('AsEndAssignYn', 'Y');
            mReqBody.put('ClaimType', '0');
            mReqBody.put('ClaimRcptFrom', '1');
            mReqBody.put('ClaimIssueTime', '1');
            mReqBody.put('ClaimSeriousDegree', '0');
            mReqBody.put('ClaimRemark', 'test');
            mReqBody.put('CustVisitReq', '0');
            mReqBody.put('TripPersonNum', 1);
            mReqBody.put('TripDay', 1);
            mReqBody.put('OfficeJobYn', 'N');
            mReqBody.put('TripType', 'D');
            mReqBody.put('ChargeYn', 'Y');
            mReqBody.put('CustTel', '01011111111');
            mReqBody.put('CustDeptNm', 'test');
            mReqBody.put('CustDuty', 'test');
            mReqBody.put('CustEtcRemark', 'test');
            mReqBody.put('SalesMgrComment', 'test');
            mReqBody.put('SalesMgrCommentDt', '2025-10-30');
            mReqBody.put('CopyCRMCustClaimId', '');
            mReqBody.put('AttachLink', '');
            mReqBody.put('AsAssignYn', 'Y');
            
            switch on i {
                when 0 { mReqBody.put('CustCd', 'random'); }
                when 1 { mReqBody.put('UseCustCd', 'random'); }
                when 2 { mReqBody.put('ItemCd', 'random'); }
                when 3 { mReqBody.put('AsDuty', 'random'); }
                when 4 { mReqBody.put('RSoNo', 'random'); mReqBody.put('RSoSeq', 99);}
                when 5 { mReqBody.put('RepairReqNo', null); }
                when 6 { mReqBody.put('SaleStatus', null); }
                when 7 { mReqBody.put('RepairStatus', null); }
                when 8 { mReqBody.put('SaleItemGroup', null); }
                when 9 { mReqBody.put('ItemCd', null); }
                when 10 { mReqBody.put('EquipItemNo', null); }
                when 11 { mReqBody.put('ReqQty', null); }
                when 12 { mReqBody.put('ReqType', null); }
            }
            
            liReqBody.add(mReqBody);
            System.debug('mReqBody === ');
            System.debug(mReqBody);
        }

        System.debug(liReqBody);

        Test.startTest();
        Ctr_UpdateCase_Test.callout(liReqBody);
        Ctr_UpdateCase.doPost();
        Test.stopTest();
    }

    private static void callout(List<Object> liReqBody) {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/case/update';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(liReqBody));
        RestContext.request = req;
        RestContext.response = res;
    }
}