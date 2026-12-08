@isTest
public with sharing class Ctr_UpdateOrderProduct_Test {
    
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

        List<OrderProduct__c> liOrderProducts = new List<OrderProduct__c>();
        for (Order o : [SELECT Id FROM Order]) {
            liOrderProducts.add(new OrderProduct__c(
                Order__c = o.Id,
                Item_Cd__c = 'test item cd',
                Cust_Item_Cd__c = 'test cust item cd',
                So_Qty__c = 10
            ));
            liOrderProducts.add(new OrderProduct__c(
                Order__c = o.Id,
                Item_Cd__c = 'test item cd',
                Cust_Item_Cd__c = 'test cust item cd',
                So_Qty__c = 10
            ));
        }
        insert liOrderProducts;

        Project__c prj = new Project__c(
            Name = 'Test Project',
            Use_Cust__c = [SELECT Id FROM Account LIMIT 1].Id,
            Project_Type__c = 'Major',
            Project_Cd__c = '123'
        );
        insert prj;

    }

    @isTest
    static void test_updateOrderProduct_success() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        Opportunity opp = [SELECT Id, Opportunity_No__c FROM Opportunity LIMIT 1];
        Id orderId = [SELECT Id FROM Order WHERE OpportunityId =: opp.Id LIMIT 1].Id;
        Id opId1 = [SELECT Id FROM OrderProduct__c WHERE Order__c =: orderId][0].Id;
        Id opId2 = [SELECT Id FROM OrderProduct__c WHERE Order__c =: orderId][1].Id;

        List<Object> liReqBody = new List<Object>();
        Map<String, Object> mReqBody1 = new Map<String, Object>();
        mReqBody1.put('CoCd', '1000');
        mReqBody1.put('CRMOpptyID', opp.Id);
        mReqBody1.put('OpptyNo', opp.Opportunity_No__c);
        mReqBody1.put('CRMSoID', orderId);
        mReqBody1.put('CRMSoProdID', opId1);
        mReqBody1.put('SoNo', 'SO202510220001');
        mReqBody1.put('SoSeq', 1);
        mReqBody1.put('SoType', '100');
        mReqBody1.put('SoldCust', accountCd);
        mReqBody1.put('MidCust', accountCd);
        mReqBody1.put('UseCust', accountCd);
        mReqBody1.put('Itemcd', 'P123451');
        mReqBody1.put('CustItemCd', 'CustItem001');
        mReqBody1.put('ErJobNo', 'ER123');
        mReqBody1.put('ErJobSeq', 1);
        mReqBody1.put('DwgNo', 'DWG001');
        mReqBody1.put('DwgSheet', 'A');
        mReqBody1.put('DwgRev', 'Rev01');
        // mReqBody1.put('ProjectCd', '123');
        mReqBody1.put('EntCd', '1');
        mReqBody1.put('SaleDuty', '20101');
        mReqBody1.put('SaleDeptCd', '150110');
        mReqBody1.put('SoAdmin', '20101');
        mReqBody1.put('SaleDiv', 'CON,PJT,ETC');
        mReqBody1.put('QrcDiv', '10');
        mReqBody1.put('ExchRate', 1.3);
        mReqBody1.put('Currency', 'KRW');
        mReqBody1.put('SoDt', '2025-09-22');
        mReqBody1.put('SoQty', '1');
        mReqBody1.put('SoStatus', '1');
        mReqBody1.put('DeliveryDt', '2025-09-30');
        mReqBody1.put('AdjDeliveyDt', '2025-10-01');
        mReqBody1.put('ConfirmDt', '2025-09-25');
        mReqBody1.put('EngCompDt', '2025-09-28');
        mReqBody1.put('ProdEndDt', '2025-09-30');
        mReqBody1.put('ProdQty', '1');
        mReqBody1.put('OutQty', '1');
        mReqBody1.put('OutDt', '2025-09-30');
        mReqBody1.put('SoPrice', '10000');
        mReqBody1.put('SoAmt', '10000');
        mReqBody1.put('SoAmtLoc', '10000');
        mReqBody1.put('VatAmt', '1000');
        mReqBody1.put('VatAmtLoc', '1000');
        mReqBody1.put('VatType', 'J');
        mReqBody1.put('CustPoNo', 'CP202510220001');
        mReqBody1.put('CustPoSeq', '1');
        mReqBody1.put('DirCost', '10000');
        mReqBody1.put('DiscountRate', '10');
        mReqBody1.put('Commision', '10000');
        mReqBody1.put('ERPIFFlag', 'CREATE');
        mReqBody1.put('Rev', '1');
        
        Map<String, Object> mReqBody2 = new Map<String, Object>();
        mReqBody2.put('CoCd', '1000');
        mReqBody2.put('CRMOpptyID', opp.Id);
        mReqBody2.put('OpptyNo', opp.Opportunity_No__c);
        mReqBody2.put('CRMSoID', orderId);
        mReqBody2.put('CRMSoProdID', opId2);
        mReqBody2.put('SoNo', 'SO202510220001');
        mReqBody2.put('SoSeq', 1);
        mReqBody2.put('SoType', '100');
        mReqBody2.put('SoldCust', accountCd);
        mReqBody2.put('MidCust', accountCd);
        mReqBody2.put('UseCust', accountCd);
        mReqBody2.put('Itemcd', 'P123452');
        mReqBody2.put('CustItemCd', 'CustItem001');
        mReqBody2.put('ErJobNo', 'ER123');
        mReqBody2.put('ErJobSeq', 1);
        mReqBody2.put('DwgNo', 'DWG001');
        mReqBody2.put('DwgSheet', 'A');
        mReqBody2.put('DwgRev', 'Rev01');
        // mReqBody2.put('ProjectCd', '123');
        mReqBody2.put('EntCd', '1');
        mReqBody2.put('SaleDuty', '20101');
        mReqBody2.put('SaleDeptCd', '150110');
        mReqBody2.put('SoAdmin', '20101');
        mReqBody2.put('SaleDiv', 'CON,PJT,ETC');
        mReqBody2.put('QrcDiv', '10');
        mReqBody2.put('ExchRate', '1.3');
        mReqBody2.put('Currency', 'KRW');
        mReqBody2.put('SoDt', '2025-09-22');
        mReqBody2.put('SoQty', '1');
        mReqBody2.put('SoStatus', '1');
        mReqBody2.put('DeliveryDt', '2025-09-30');
        mReqBody2.put('AdjDeliveyDt', '2025-10-01');
        mReqBody2.put('ConfirmDt', '2025-09-25');
        mReqBody2.put('EngCompDt', '2025-09-28');
        mReqBody2.put('ProdEndDt', '2025-09-30');
        mReqBody2.put('ProdQty', '1');
        mReqBody2.put('OutQty', '1');
        mReqBody2.put('OutDt', '2025-09-30');
        mReqBody2.put('SoPrice', '10000');
        mReqBody2.put('SoAmt', '10000');
        mReqBody2.put('SoAmtLoc', '10000');
        mReqBody2.put('VatAmt', '1000');
        mReqBody2.put('VatAmtLoc', '1000');
        mReqBody2.put('VatType', 'J');
        mReqBody2.put('CustPoNo', 'CP202510220001');
        mReqBody2.put('CustPoSeq', '1');
        mReqBody2.put('DirCost', '10000');
        mReqBody2.put('DiscountRate', '10');
        mReqBody2.put('Commision', '10000');
        mReqBody2.put('ERPIFFlag', 'DELETE');
        mReqBody2.put('Rev', '1');

        liReqBody.add(mReqBody1);
        liReqBody.add(mReqBody2);
        Test.startTest();
        Ctr_UpdateOrderProduct_Test.callout(liReqBody);
        Ctr_UpdateOrderProduct.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateOrderProduct_exception() {
        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        Id opptyId = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Id orderId = [SELECT Id FROM Order WHERE OpportunityId =: opptyId LIMIT 1].Id;
        Id opId1 = [SELECT Id FROM OrderProduct__c WHERE Order__c =: orderId][0].Id;
        Id opId2 = [SELECT Id FROM OrderProduct__c WHERE Order__c =: orderId][1].Id;

        List<Object> liReqBody = new List<Object>();
        Map<String, Object> mReqBody2 = new Map<String, Object>();
        mReqBody2.put('CoCd', '1000');
        mReqBody2.put('CRMOpptyID', opptyId);
        mReqBody2.put('CRMSoID', orderId);
        mReqBody2.put('CRMSoProdID', opId2);
        mReqBody2.put('SoNo', 'SO202510220001');
        mReqBody2.put('SoSeq', 1);
        mReqBody2.put('SoType', '100');
        mReqBody2.put('SoldCust', accountCd);
        mReqBody2.put('MidCust', accountCd);
        mReqBody2.put('UseCust', accountCd);
        mReqBody2.put('Itemcd', 'P123452');
        mReqBody2.put('CustItemCd', 'CustItem001');
        mReqBody2.put('ErJobNo', 'ER123');
        mReqBody2.put('ErJobSeq', 1);
        mReqBody2.put('DwgNo', 'DWG001');
        mReqBody2.put('DwgSheet', 'A');
        mReqBody2.put('DwgRev', 'Rev01');
        // mReqBody2.put('ProjectCd', '123');
        mReqBody2.put('EntCd', '1');
        mReqBody2.put('SaleDuty', '20101');
        mReqBody2.put('SaleDeptCd', '150110');
        mReqBody2.put('SoAdmin', '20101');
        mReqBody2.put('SaleDiv', 'CON,PJT,ETC');
        mReqBody2.put('QrcDiv', '10');
        mReqBody2.put('ExchRate', 1.3);
        mReqBody2.put('Currency', 'KRW');
        mReqBody2.put('SoDt', '2025-09-22');
        mReqBody2.put('SoQty', 'test');
        mReqBody2.put('SoStatus', '1');
        mReqBody2.put('DeliveryDt', '2025-09-30');
        mReqBody2.put('AdjDeliveyDt', '2025-10-01');
        mReqBody2.put('ConfirmDt', '2025-09-25');
        mReqBody2.put('EngCompDt', '2025-09-28');
        mReqBody2.put('ProdEndDt', '2025-09-30');
        mReqBody2.put('ProdQty', '1');
        mReqBody2.put('OutQty', '1');
        mReqBody2.put('OutDt', '2025-09-30');
        mReqBody2.put('SoPrice', '10000');
        mReqBody2.put('SoAmt', '10000');
        mReqBody2.put('SoAmtLoc', '10000');
        mReqBody2.put('VatAmt', '1000');
        mReqBody2.put('VatAmtLoc', '1000');
        mReqBody2.put('VatType', 'J');
        mReqBody2.put('CustPoNo', 'CP202510220001');
        mReqBody2.put('CustPoSeq', '1');
        mReqBody2.put('DirCost', '10000');
        mReqBody2.put('DiscountRate', '10');
        mReqBody2.put('Commision', '10000');
        mReqBody2.put('ERPIFFlag', 'Delete');

        liReqBody.add(mReqBody2);

        Test.startTest();
        Ctr_UpdateOrderProduct_Test.callout(liReqBody);
        Ctr_UpdateOrderProduct.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateOrderProduct_validation() {
        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;
        Id opptyId = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Id orderId = [SELECT Id FROM Order WHERE OpportunityId =: opptyId LIMIT 1].Id;
        Id opId1 = [SELECT Id FROM OrderProduct__c WHERE Order__c =: orderId][0].Id;
        Id opId2 = [SELECT Id FROM OrderProduct__c WHERE Order__c =: orderId][1].Id;

        List<Object> liReqBody = new List<Object>();
        for (Integer i = 0; i < 12; i ++) {
            Map<String, Object> mReqBody = new Map<String, Object>();
            mReqBody.put('CoCd', '1000');
            mReqBody.put('CRMOpptyID', opptyId);
            mReqBody.put('CRMSoID', orderId);
            mReqBody.put('CRMSoProdID', opId2);
            mReqBody.put('SoNo', 'SO202510220001');
            mReqBody.put('SoSeq', 1);
            mReqBody.put('SoType', '100');
            mReqBody.put('SoldCust', accountCd);
            mReqBody.put('UseCust', accountCd);
            mReqBody.put('EntCd', '1');
            mReqBody.put('SoAdmin', '20101');
            mReqBody.put('SaleDiv', 'CON');
            mReqBody.put('QrcDiv', '10');
            mReqBody.put('ExchRate', 1.3);
            mReqBody.put('SoDt', '2025-09-22');
            mReqBody.put('DeliveryDt', '2025-09-30');
            
            switch on i {
                when 0 { mReqBody.put('CRMOpptyID', null); }
                when 1 { mReqBody.put('CRMSoID', null); }
                when 2 { mReqBody.put('SoType', null); }
                when 3 { mReqBody.put('SoldCust', null); }
                when 4 { mReqBody.put('UseCust', null); }
                when 5 { mReqBody.put('EntCd', null); }
                when 6 { mReqBody.put('SoAdmin', null); }
                when 7 { mReqBody.put('SaleDiv', null); }
                when 8 { mReqBody.put('QrcDiv', null); }
                when 9 { mReqBody.put('ExchRate', null); }
                when 10 { mReqBody.put('SoDt', null); }
                when 11 { mReqBody.put('DeliveryDt', null); }
            }
            
            liReqBody.add(mReqBody);
            System.debug('mReqBody === ');
            System.debug(mReqBody);
        }

        System.debug(liReqBody);

        Test.startTest();
        Ctr_UpdateOrderProduct_Test.callout(liReqBody);
        Ctr_UpdateOrderProduct.doPost();
        Test.stopTest();
    }

    private static void callout(List<Object> liReqBody) {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/order/update';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(liReqBody));
        RestContext.request = req;
        RestContext.response = res;
    }
}