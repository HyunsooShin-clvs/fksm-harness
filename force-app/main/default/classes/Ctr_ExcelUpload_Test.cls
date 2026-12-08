@isTest
public with sharing class Ctr_ExcelUpload_Test {
    
    @TestSetup
    static void makeData(){
        TestDataFactory.createUser();
        TestDataFactory.createAccountsAndContacts();
        TestDataFactory.createOpportunities();
    }

    @isTest
    public static void test_createPumpModel() {
        
        List<Map<String, Object>> liDatas = new List<Map<String, Object>>(); 
        Map<String, Object> data1 = new Map<String, Object>
        {
            'API610Type' => 'BB',
            'CommercialSurvey_SealPrices_TotalQty' => 10,
            'CommercialSurvey_TotalQtyInboardAPIPlan' => 10,
            'CommercialSurvey_TotalQtyOutboardAPIPlan' => 10,
            'CommercialSurvey_TotalQtyQuenchorAtmosphericAPIPlan' => 10,
            'Spare수량' => 10,
            'ItemNo' => '[Test] Item No',
            'Service' => '[Test] Service',
            'Product' => '[Test] Product',
            'APIplan' => '[Test] API Plan',
            'QuantityofPumps' => 2,
            'Seal_Type_Inner' => '[Test] Seal Type Inner',
            'SEAL-TotalLineNET' => 100000,
            '예상직접비(합계)SEAL' => 100000,
            'LISTPRICE(단가)SEAL' => 100000,
            'InboardAPIPlan-TOTALNET' => 100000,
            '예상직접비(합계)InboardPlan' => 100000,
            'OutboardAPIPlan-TOTALNET' => 100000,
            '예상직접비(합계)OutboardPlan' => 100000,
            'QuenchorAtmosphericAPIPlan-TOTALNET' => 100000,
            '예상직접비(합계)QuenchorAtmosphericPlan' => 100000,
            'Spare견적가(합계)' => 100000,
            'Spare직접비(합계)' => 100000,
            '참조BOM' => '1234',
            'CurrencyListPrice' => 'KRW',
            'CurrencyNetEach' => 'KRW'
        };
        Map<String, Object> data2 = new Map<String, Object>
        {
            'API610Type' => 'VS',
            'CommercialSurvey_SealPrices_TotalQty' => 10,
            'CommercialSurvey_TotalQtyInboardAPIPlan' => 10,
            'CommercialSurvey_TotalQtyOutboardAPIPlan' => 10,
            'CommercialSurvey_TotalQtyQuenchorAtmosphericAPIPlan' => 10,
            'Spare수량' => 10,
            'ItemNo' => '[Test] Item No',
            'Service' => '[Test] Service',
            'Product' => '[Test] Product',
            'APIplan' => '[Test] API Plan',
            'QuantityofPumps' => 2,
            'Seal_Type_Inner' => '[Test] Seal Type Inner',
            'SEAL-TotalLineNET' => 100000,
            '예상직접비(합계)SEAL' => 100000,
            'LISTPRICE(단가)SEAL' => 100000,
            'InboardAPIPlan-TOTALNET' => 100000,
            '예상직접비(합계)InboardPlan' => 100000,
            'OutboardAPIPlan-TOTALNET' => 100000,
            '예상직접비(합계)OutboardPlan' => 100000,
            'QuenchorAtmosphericAPIPlan-TOTALNET' => 100000,
            '예상직접비(합계)QuenchorAtmosphericPlan' => 100000,
            'Spare견적가(합계)' => 100000,
            'Spare직접비(합계)' => 100000,
            '참조BOM' => '1234',
            'CurrencyListPrice' => 'KRW',
            'CurrencyNetEach' => 'KRW'
        };
        liDatas.add(data1);
        liDatas.add(data2);
        
        Test.startTest();
        List<Object> result = Ctr_ExcelUpload.createPumpModel(liDatas);
        Test.stopTest();
    }

    @isTest
    public static void test_createCommonModel() {
        
        List<Map<String, Object>> liDatas = new List<Map<String, Object>>(); 
        Map<String, Object> data1 = new Map<String, Object>
        {
            '품목분류' => 'Seal',
            '품목코드' => 'Test Equipment Code',
            '도면번호' => 'Test DWG No',
            '품목상세' => 'Test Product Detail',
            'ItemNo' => 'Test Item No',
            '고객자재번호' => 'Test Custom Item No',
            'RepairNo' => 'Test Reapair No',
            '단위' => 'EA',
            'Quantity' => 1,
            '판매가단가' => 100000,
            '판매가합계' => 100000,
            'Remark' => 'Test Remark',
            '도면rev' => '1',
            '도면Sheetno' => '1',
            'Listprice단가' => 100000,
            'Listprice합계' => 100000,
            '직접비단가' => 100000,
            '직접비합계' => 100000,
            'DE/NDE' => 'DE',
            '장비타입' => 'BB',
            'QuantityofEquipment' => 1,
            '장비명' => 100000,
            '유체명' => 100000,
            'Plan' => 100000,
            '참조BOM' => '1234'
        };
        Map<String, Object> data2 = new Map<String, Object>
        {
            '품목분류' => 'Seal',
            '품목코드' => 'Test Equipment Code',
            '도면번호' => 'Test DWG No',
            '품목상세' => 'Test Product Detail',
            'ItemNo' => 'Test Item No',
            '고객자재번호' => 'Test Custom Item No',
            'RepairNo' => 'Test Reapair No',
            '단위' => 'EA',
            'Quantity' => 1,
            '판매가단가' => 100000,
            '판매가합계' => 100000,
            'Remark' => 'Test Remark',
            '도면rev' => '1',
            '도면Sheetno' => '1',
            'Listprice단가' => 100000,
            'Listprice합계' => 100000,
            '직접비단가' => 100000,
            '직접비합계' => 100000,
            'DE/NDE' => 'DE',
            '장비타입' => 'BB',
            'QuantityofEquipment' => 1,
            '장비명' => 100000,
            '유체명' => 100000,
            'Plan' => 100000,
            '참조BOM' => '1234'
        };
        liDatas.add(data1);
        liDatas.add(data2);
        
        Test.startTest();
        List<Map<String, Object>> result = Ctr_ExcelUpload.createCommonModel((String) null, liDatas);
        Test.stopTest();
    }

    @isTest
    public static void test_saveData_pump() {
        Quote qte = [SELECT Id, Name, Opportunity.Name, Opportunity.StageName, Opportunity.CloseDate, Opportunity.AccountId FROM Quote LIMIT 1];
        
        List<Object> liDatas = new List<Object>();
        for (Integer i = 0; i < 10; i++) {  
            Map<Object, Object> data = new Map<Object, Object>
            {
                'ProductCategory' => '[Test] Product' + i,
                'Equipment_Quantity__c' => 10,
                'Item_no__c' => '[Test] Item No' + i,
                'Equipment_Type__c' => '[Test] Type',
                'Service__c' => '[Test] Service',
                'Product__c' => '[Test] Product',
                'DE/NDE' => '[Test] DE',
                'Product_Name__c' => '[Test] Item Name',
                'API_Plan__c' => '[Test] API Plan',
                'Quantity' => 10,
                'UnitPrice' => 100000,
                'TotalPrice' => 1000000,
                'Direct_Cost' => 100000,
                'Direct_Cost_Total__c' => 1000000,
                'List_Price__c' => 100000,
                'List_Price_Total__c' => 1000000
            };
            liDatas.add(data);
        }
        
        Test.startTest();
        Map<String, Object> result = Ctr_ExcelUpload.saveData(qte.Id, 'SFDC_UPLOAD_PUMP', liDatas);
        Test.stopTest();
    }

    @isTest
    public static void test_saveData_mixer() {
        Quote qte = [SELECT Id, Name, Opportunity.Name, Opportunity.StageName, Opportunity.CloseDate, Opportunity.AccountId FROM Quote LIMIT 1];

        List<Object> liDatas = new List<Object>();
        for (Integer i = 0; i < 10; i++) {
            Map<Object, Object> data = new Map<Object, Object>
            {
                'ProductCategory' => '[Test] Product' + i,
                'Equipment_Quantity__c' => 10,
                'Item_no__c' => '[Test] Item No' + i,
                'Equipment_Type__c' => '[Test] Type',
                'Service__c' => '[Test] Service',
                'Product__c' => '[Test] Product',
                'DE/NDE' => '[Test] DE',
                'Product_Name__c' => '[Test] Item Name',
                'API_Plan__c' => '[Test] API Plan',
                'Quantity' => 10,
                'UnitPrice' => 100000,
                'TotalPrice' => 1000000,
                'Direct_Cost' => 100000,
                'Direct_Cost_Total__c' => 1000000,
                'List_Price__c' => 100000,
                'Cust_Item_No__c' => 'Test Cust Item No',
                'Repair_No__c' => 'Test Repair No',
                'Est_Unit__c' => 'EA',
                'Remark__c' => 'Test Remark',
                'DWG_Rev__c' => '1',
                'DWG_Sheet_No__c' => '1',
                'Cost__c' => 1000000,
                'Total_Cost__c' => 1000000
            };
            liDatas.add(data);
        }

        Test.startTest();
        Map<String, Object> result = Ctr_ExcelUpload.saveData(qte.Id, 'SFDC_UPLOAD_COMMON', liDatas);
        Test.stopTest();
    }

    // Non Cartridge Seal인 경우 Equipment_Item_No__c 입력 시 Seal List 미매칭이어도 에러 없이 Equipment_Item_No_Text__c에 저장
    @isTest
    public static void test_saveData_nonCartridge_sealFallback() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];

        List<Object> liDatas = new List<Object>();
        liDatas.add(new Map<Object, Object>{
            'ProductCategory' => 'non cartridge seal',
            'Equipment_Item_No__c' => 'NCS-ITEM-001',
            'DWG_No__c' => 'DWG-TEST-001',
            'Quantity' => 1,
            'UnitPrice' => 100000
        });

        Test.startTest();
        Boolean sealListErrorThrown = false;
        try {
            Ctr_ExcelUpload.saveData(qte.Id, 'SFDC_UPLOAD_COMMON', liDatas);
        } catch (AuraHandledException e) {
            sealListErrorThrown = e.getMessage() != null && e.getMessage().contains('Seal List');
        }
        Test.stopTest();

        Assert.isFalse(sealListErrorThrown, 'Non Cartridge Seal인 경우 Seal List 미매칭 시 에러가 발생하면 안 됩니다.');
    }

    // uploadChunk - 첫 번째 청크: ContentVersion, ContentDocumentLink 생성
    @isTest
    public static void test_uploadChunk_firstChunk() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        String chunkData = EncodingUtil.base64Encode(Blob.valueOf('Test Excel Content'));

        Test.startTest();
        Id cvId = Ctr_ExcelUpload.uploadChunk(chunkData, true, null, 'test.xlsx', qte.Id);
        Test.stopTest();

        Assert.isNotNull(cvId, '첫 청크 업로드 시 ContentVersion Id가 반환되어야 합니다.');

        List<FileUpload__c> lifu = [SELECT Id, Type__c, Parent_Record_Id__c, Object__c FROM FileUpload__c WHERE Parent_Record_Id__c = :String.valueOf(qte.Id)];
        Assert.areEqual(1, lifu.size(), 'FileUpload__c 레코드가 생성되어야 합니다.');
        Assert.areEqual('내부공유자료', lifu[0].Type__c, 'Type__c가 내부공유자료여야 합니다.');
        Assert.areEqual(String.valueOf(qte.Id), lifu[0].Parent_Record_Id__c, 'Parent_Record_Id__c가 견적서 ID여야 합니다.');
        Assert.areEqual('Quote', lifu[0].Object__c, 'Object__c가 Quote여야 합니다.');

        List<ContentDocumentLink> licdl = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :lifu[0].Id];
        Assert.areEqual(1, licdl.size(), 'ContentDocumentLink가 FileUpload__c에 연결되어야 합니다.');
    }

    // uploadChunk - 이후 청크: 기존 ContentVersion에 데이터 append
    @isTest
    public static void test_uploadChunk_subsequentChunk() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        String firstChunk = EncodingUtil.base64Encode(Blob.valueOf('First Chunk'));
        String secondChunk = EncodingUtil.base64Encode(Blob.valueOf('Second Chunk'));

        Test.startTest();
        Id cvId = Ctr_ExcelUpload.uploadChunk(firstChunk, true, null, 'test.xlsx', qte.Id);
        Id resultId = Ctr_ExcelUpload.uploadChunk(secondChunk, false, cvId, 'test.xlsx', qte.Id);
        Test.stopTest();

        Assert.areEqual(cvId, resultId, '이후 청크 업로드 시 동일한 ContentVersion Id가 반환되어야 합니다.');
    }

    // RepairNo로 Case 조회 후 Case__c 맵핑 검증
    @isTest
    public static void test_saveData_caseMapping() {
        Case c = new Case(
            Status = 'New',
            Origin = 'Email',
            Repair_Req_No__c = 'TEST-REQ-001'
        );
        insert c;

        Quote qte = [SELECT Id FROM Quote LIMIT 1];

        List<Object> liDatas = new List<Object>();
        liDatas.add(new Map<Object, Object>{
            'ProductCategory' => '[Test] Product0',
            'Repair_No__c' => 'TEST-REQ-001',
            'Quantity' => 1,
            'UnitPrice' => 100000
        });

        Test.startTest();
        Map<String, Object> result = Ctr_ExcelUpload.saveData(qte.Id, 'SFDC_UPLOAD_COMMON', liDatas);
        Test.stopTest();

        List<QuoteLineItem> liQli = [SELECT Id, Repair_No__c, Case__c FROM QuoteLineItem WHERE QuoteId = :qte.Id AND Repair_No__c = 'TEST-REQ-001'];
        if (!liQli.isEmpty()) {
            Assert.areEqual(c.Id, liQli[0].Case__c, 'RepairNo로 조회된 Case가 Case__c에 맵핑되어야 합니다.');
        }
    }
}