@isTest
public with sharing class Ctr_UpdateSeal_Test {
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
    }

    @isTest
    static void test_updateSeal_success() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;

        List<Object> liReqBody = new List<Object>();
        Map<String, Object> mReqBody = new Map<String, Object>();
        mReqBody.put('CRMSealId', '');
        mReqBody.put('CoCd', '1000');
        mReqBody.put('Plant', 'test');
        mReqBody.put('Unit', 'test');
        mReqBody.put('ItemNo', 'test');
        mReqBody.put('Dende', 'test');
        mReqBody.put('EquipQty', 1);
        mReqBody.put('SealQty', 2);
        mReqBody.put('PumpQty', 1);
        mReqBody.put('MixerQty', 2);
        mReqBody.put('OEM', 'test');
        mReqBody.put('PumpType', 'test');
        mReqBody.put('Model', 'test');
        mReqBody.put('BOM', 'test');
        mReqBody.put('DwgNo', 'test');
        mReqBody.put('DwgRev', 'test');
        mReqBody.put('InnerSealType', 'test');
        mReqBody.put('OuterSealType', 'test');
        mReqBody.put('InnerSealSize', 1);
        mReqBody.put('InnerSealSizeUnit', 'MM');
        mReqBody.put('OuterSealSize', 1);
        mReqBody.put('OuterSealSizeUnit', 'MM');
        mReqBody.put('InnerSealMatl', 'test');
        mReqBody.put('OuterSealMatl', 'test');
        mReqBody.put('PipePlan', 'test');
        mReqBody.put('Service', 'test');
        mReqBody.put('Product', 'test');
        mReqBody.put('SG', 'test');
        mReqBody.put('Viscosty', 'test');
        mReqBody.put('CviscostyUnit', '	12');
        mReqBody.put('TempRtd', 'test');
        mReqBody.put('TempMin', 'test');
        mReqBody.put('TempMax', 'test');
        mReqBody.put('VaporPressure', 'test');
        mReqBody.put('VaporPressureUnit', '10');
        mReqBody.put('SuctionPressure', 'test');
        mReqBody.put('SuctionPressureMin', 'test');
        mReqBody.put('SuctionPressureMax', 'test');
        mReqBody.put('SuctionPressureUnit', '10');
        mReqBody.put('DischargePressure', 'test');
        mReqBody.put('DischargePressureMin', 'test');
        mReqBody.put('DischargePressureMax', 'test');
        mReqBody.put('DischargePressureUnit', '10');
        mReqBody.put('ChamberPressureRtd', 'test');
        mReqBody.put('ChamberPressureMin', 'test');
        mReqBody.put('ChamberPressureMax', 'test');
        mReqBody.put('ChamberPressureUnit', '10');
        mReqBody.put('RPM', 'test');
        mReqBody.put('Rotation', 'test');
        mReqBody.put('ShaftSize', 1);
        mReqBody.put('ShaftSizeUnit', 'MM');
        mReqBody.put('Company', 'test');
        mReqBody.put('CustRemark', 'test');
        mReqBody.put('ERJobNo', 'test');
        mReqBody.put('ERJobSeq', 1);
        mReqBody.put('CustCd', accountCd);
        mReqBody.put('UseCust', accountCd);
        // mReqBody.put('UseCustQrcDiv', '150501');
        mReqBody.put('SoNo', 'test');
        mReqBody.put('SoSeq', 1);
        mReqBody.put('SealListName', 'Test Name');
        mReqBody.put('CompetitorYn', 'Y');
        mReqBody.put('Competitor', 'test');
        mReqBody.put('CompetitorEtcDetail', 'test');

        liReqBody.add(mReqBody);
        Test.startTest();
        Ctr_UpdateSeal_Test.callout(liReqBody);
        Ctr_UpdateSeal.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateOrderProduct_exception() {
    
        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;

        List<Object> liReqBody = new List<Object>();
        Map<String, Object> mReqBody = new Map<String, Object>();
        mReqBody.put('CRMSealId', '');
        mReqBody.put('CoCd', '1000');
        mReqBody.put('Plant', 'test');
        mReqBody.put('Unit', 'test');
        mReqBody.put('ItemNo', 'test');
        mReqBody.put('Dende', 'test');
        mReqBody.put('EquipQty', 1);
        mReqBody.put('SealQty', 2);
        mReqBody.put('PumpQty', 1);
        mReqBody.put('MixerQty', 2);
        mReqBody.put('OEM', 'test');
        mReqBody.put('PumpType', 'test');
        mReqBody.put('Model', 'test');
        mReqBody.put('BOM', 'test');
        mReqBody.put('DwgNo', 'test');
        mReqBody.put('DwgRev', 'test');
        mReqBody.put('InnerSealType', 'test');
        mReqBody.put('OuterSealType', 'test');
        mReqBody.put('InnerSealSize', 1);
        mReqBody.put('InnerSealSizeUnit', 'MM');
        mReqBody.put('OuterSealSize', 1);
        mReqBody.put('OuterSealSizeUnit', 'MM');
        mReqBody.put('InnerSealMatl', 'test');
        mReqBody.put('OuterSealMatl', 'test');
        mReqBody.put('PipePlan', 'test');
        mReqBody.put('Service', 'test');
        mReqBody.put('Product', 'test');
        mReqBody.put('SG', 'test');
        mReqBody.put('Viscosty', 'test');
        mReqBody.put('CviscostyUnit', '	12');
        mReqBody.put('TempRtd', 'test');
        mReqBody.put('TempMin', 'test');
        mReqBody.put('TempMax', 'test');
        mReqBody.put('VaporPressure', 'test');
        mReqBody.put('VaporPressureUnit', '10');
        mReqBody.put('SuctionPressure', 'test');
        mReqBody.put('SuctionPressureMin', 'test');
        mReqBody.put('SuctionPressureMax', 'test');
        mReqBody.put('SuctionPressureUnit', '10');
        mReqBody.put('DischargePressure', 'test');
        mReqBody.put('DischargePressureMin', 'test');
        mReqBody.put('DischargePressureMax', 'test');
        mReqBody.put('DischargePressureUnit', '10');
        mReqBody.put('ChamberPressureRtd', 'test');
        mReqBody.put('ChamberPressureMin', 'test');
        mReqBody.put('ChamberPressureMax', 'test');
        mReqBody.put('ChamberPressureUnit', '10');
        mReqBody.put('RPM', 'test');
        mReqBody.put('Rotation', 'test');
        mReqBody.put('ShaftSize', 1);
        mReqBody.put('ShaftSizeUnit', 'MM');
        mReqBody.put('Company', 'test');
        mReqBody.put('CustRemark', 'test');
        mReqBody.put('ERJobNo', 1);
        mReqBody.put('ERJobSeq', 'test');
        mReqBody.put('CustCd', accountCd);
        mReqBody.put('UseCust', accountCd);
        // mReqBody.put('UseCustQrcDiv', '150501');
        mReqBody.put('SoNo', 'test');
        mReqBody.put('SoSeq', 1);
        mReqBody.put('SealListName', 'Test Name');
        mReqBody.put('CompetitorYn', 'Y');
        mReqBody.put('Competitor', 'test');
        mReqBody.put('CompetitorEtcDetail', 'test');

        liReqBody.add(mReqBody);

        Test.startTest();
        Ctr_UpdateSeal_Test.callout(liReqBody);
        Ctr_UpdateSeal.doPost();
        Test.stopTest();
    }

    @isTest
    static void test_updateCase_validation() {

        String accountCd = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1].Cust_Cd__c;

        List<Object> liReqBody = new List<Object>();
        for (Integer i = 0; i < 5; i++) {
            Map<String, Object> mReqBody = new Map<String, Object>();
            mReqBody.put('CRMSealId', '');
            mReqBody.put('CoCd', '1000');
            mReqBody.put('Plant', 'test');
            mReqBody.put('Unit', 'test');
            mReqBody.put('ItemNo', 'test');
            mReqBody.put('Dende', 'test');
            mReqBody.put('EquipQty1', 1);
            mReqBody.put('EquipQty2', 2);
            mReqBody.put('PumpQty', 1);
            mReqBody.put('MixerQty', 2);
            mReqBody.put('OEM', 'test');
            mReqBody.put('PumpType', 'test');
            mReqBody.put('Model', 'test');
            mReqBody.put('BOM', 'test');
            mReqBody.put('DwgNo', 'test');
            mReqBody.put('DwgRev', 'test');
            mReqBody.put('InnerSealType', 'test');
            mReqBody.put('OuterSealType', 'test');
            mReqBody.put('InnerSealSize', 1);
            mReqBody.put('InnerSealSizeUnit', 'MM');
            mReqBody.put('OuterSealSize', 1);
            mReqBody.put('OuterSealSizeUnit', 'MM');
            mReqBody.put('InnerSealMatl', 'test');
            mReqBody.put('OuterSealMatl', 'test');
            mReqBody.put('PipePlan', 'test');
            mReqBody.put('Service', 'test');
            mReqBody.put('Product', 'test');
            mReqBody.put('SG', 'test');
            mReqBody.put('Viscosty', 'test');
            mReqBody.put('CviscostyUnit', '	12');
            mReqBody.put('TempRtd', 'test');
            mReqBody.put('TempMin', 'test');
            mReqBody.put('TempMax', 'test');
            mReqBody.put('VaporPressure', 'test');
            mReqBody.put('VaporPressureUnit', '10');
            mReqBody.put('SuctionPressure', 'test');
            mReqBody.put('SuctionPressureMin', 'test');
            mReqBody.put('SuctionPressureMax', 'test');
            mReqBody.put('SuctionPressureUnit', '10');
            mReqBody.put('DischargePressure', 'test');
            mReqBody.put('DischargePressureMin', 'test');
            mReqBody.put('DischargePressureMax', 'test');
            mReqBody.put('DischargePressureUnit', '10');
            mReqBody.put('ChamberPressureRtd', 'test');
            mReqBody.put('ChamberPressureMin', 'test');
            mReqBody.put('ChamberPressureMax', 'test');
            mReqBody.put('ChamberPressureUnit', '10');
            mReqBody.put('RPM', 'test');
            mReqBody.put('Rotation', 'test');
            mReqBody.put('ShaftSize', 1);
            mReqBody.put('ShaftSizeUnit', 'MM');
            mReqBody.put('Company', 'test');
            mReqBody.put('CustRemark', 'test');
            mReqBody.put('ERJobNo', 'test');
            mReqBody.put('ERJobSeq', 1);
            mReqBody.put('CustCd', accountCd);
            mReqBody.put('UseCust', accountCd);
            // mReqBody.put('UseCustQrcDiv', '150501');
            mReqBody.put('SoNo', 'test');
            mReqBody.put('SoSeq', 1);
            mReqBody.put('SealListName', 'Test Name');
            mReqBody.put('CompetitorYn', 'Y');
            mReqBody.put('Competitor', 'test');
            mReqBody.put('CompetitorEtcDetail', 'test');

            switch on i {
                when 0 { mReqBody.put('CustCd', null); }
                when 1 { mReqBody.put('UseCust', null); }
                when 2 { mReqBody.put('BOM', null); }
                when 3 { mReqBody.put('CoCd', null); }
                when 4 { mReqBody.put('ItemNo', null); }
                when 5 { mReqBody.put('DwgNo', null); }
            }
            liReqBody.add(mReqBody);
        }

        Test.startTest();
        Ctr_UpdateSeal_Test.callout(liReqBody);
        Ctr_UpdateSeal.doPost();
        Test.stopTest();
    }

    private static void callout(List<Object> liReqBody) {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/seal/update';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(liReqBody));
        RestContext.request = req;
        RestContext.response = res;
    }
}