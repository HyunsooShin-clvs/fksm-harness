@isTest
private class Lwc_Case_Test {
    
    @testSetup
    static void setup() {
        Profile p = [SELECT Id FROM Profile WHERE Name = '시스템 관리자' LIMIT 1];
        User sm = new User(
            FirstName         = 'Test',
        LastName          = 'LwcCase',
        Email             = 'test_sm_lwccase@testclvs.co.kr',
        Username          = 'test_sm_lwccase@testclvs.co.kr',
        EmailEncodingKey  = 'ks_c_5601-1987',
        Alias             = 'smlc',
        TimeZoneSidKey    = 'Asia/Seoul',
        LocaleSidKey      = 'ko',
        LanguageLocaleKey = 'ko',
        ProfileId         = p.Id,
        Emp_No__c         = '99010',
        Department__c     = '150110',
        IsActive          = true
            );
        insert sm;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        
        Case c = new Case(
            AccountId   = accs.get(0).Id,
        Use_Cust__c = accs.get(1).Id,
        Subject     = '[Test] Lwc Case',
        Status      = 'New',
        Origin      = 'Email'
            );
        insert c;
        
        Case_Remark__c remark = new Case_Remark__c(
            Case__c   = c.Id,
        Div__c    = 'W',
        Remark__c = '테스트 비고');
        insert remark;
        
        Product2 prod = new Product2(
            Name                = '[Test] Product',
        ProductCode         = 'PROD001',
        Product_Code__c     = 'ITEM_CODE_01',
        Sales_Item_Group__c = 'U',
        IsActive            = true
            );
        insert prod;
    }
    
    // ── getCaseData ───────────────────────────────────────────────────────
    
    @isTest
    static void testGetCaseData_withRemarks() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Lwc Case' LIMIT 1];
        
        Test.startTest();
        Map<String, Object> result = Lwc_Case.getCaseData(c.Id);
        Test.stopTest();
        
        Assert.isNotNull(result);
        Assert.isTrue(result.containsKey('caseRecord'));
        Assert.isTrue(result.containsKey('remarks'));
        
        List<Object> remarks = (List<Object>) result.get('remarks');
        Assert.areEqual(1, remarks.size());
        Map<String, Object> row = (Map<String, Object>) remarks.get(0);
        Assert.areEqual('W', row.get('Div__c'));
        Assert.areEqual('테스트 비고', row.get('Remark__c'));
        Assert.isNotNull(row.get('sfId'));
        Assert.isNotNull(row.get('In_Dept_Cd__c'));
    }
    
    @isTest
    static void testGetCaseData_noRemarks() {
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 1];
        Case c = new Case(
            AccountId = accs.get(0).Id,
        Subject   = '[Test] No Remarks Case',
        Status    = 'New',
        Origin    = 'Email'
            );
        insert c;
        
        Test.startTest();
        Map<String, Object> result = Lwc_Case.getCaseData(c.Id);
        Test.stopTest();
        
        Assert.isNotNull(result);
        List<Object> remarks = (List<Object>) result.get('remarks');
        Assert.areEqual(0, remarks.size());
    }
    
    @isTest
    static void testGetCaseData_exception() {
        Case temp = new Case(Subject = '[Test] Temp', Status = 'New', Origin = 'Email');
        insert temp;
        Id tempId = temp.Id;
        delete temp;
        
        Test.startTest();
        try {
            Lwc_Case.getCaseData(tempId);
            Assert.fail('AuraHandledException이 발생해야 합니다');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e);
        }
        Test.stopTest();
    }
    
    // ── createRecord ──────────────────────────────────────────────────────
    
    @isTest
    static void testCreateRecord_withRemarks() {
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        User sm = [SELECT Id FROM User WHERE Emp_No__c = '99010' LIMIT 1];
        
        Map<String, Object> dataMap = new Map<String, Object>{
            'AccountId'       => accs.get(0).Id,
            'Use_Cust__c'     => accs.get(1).Id,
            'Subject'         => '[Test] Created Case',
            'Origin'          => 'Email',
            'SalesManager__c' => sm.Id
        };
        List<Map<String, Object>> remarksList = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Div__c'      => 'S',
                'Remark__c'   => '신규 비고',
                'CreatedById' => sm.Id
            }
        };
        
        Test.startTest();
        Id newId = Lwc_Case.createRecord(JSON.serialize(dataMap), JSON.serialize(remarksList));
        Test.stopTest();
        
        Assert.isNotNull(newId);
        Case created = [SELECT Status, Subject FROM Case WHERE Id = :newId];
        Assert.areEqual('접수', created.Status);
        Assert.areEqual('[Test] Created Case', created.Subject);
        
        List<Case_Remark__c> remarks = [SELECT Div__c, OwnerId FROM Case_Remark__c WHERE Case__c = :newId];
        Assert.areEqual(1, remarks.size());
        Assert.areEqual('S', remarks.get(0).Div__c);
        Assert.areEqual(sm.Id, remarks.get(0).OwnerId);
    }
    
    @isTest
    static void testCreateRecord_noRemarks() {
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 1];
        
        Map<String, Object> dataMap = new Map<String, Object>{
            'AccountId' => accs.get(0).Id,
            'Subject'   => '[Test] No Remark Create',
            'Origin'    => 'Email'
        };
        
        Test.startTest();
        Id newId = Lwc_Case.createRecord(JSON.serialize(dataMap), null);
        Test.stopTest();
        
        Assert.isNotNull(newId);
        Assert.areEqual(0, [SELECT Id FROM Case_Remark__c WHERE Case__c = :newId].size());
    }
    
    @isTest
    static void testCreateRecord_blankStringToNull() {
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 1];
        
        Map<String, Object> dataMap = new Map<String, Object>{
            'AccountId'   => accs.get(0).Id,
            'Subject'     => '[Test] Blank Create',
            'Origin'      => 'Email',
            'Description' => '   '
        };
        
        Test.startTest();
        Id newId = Lwc_Case.createRecord(JSON.serialize(dataMap), null);
        Test.stopTest();
        
        Assert.isNull([SELECT Description FROM Case WHERE Id = :newId].Description);
    }
    
    @isTest
    static void testCreateRecord_invalidJson() {
        Test.startTest();
        try {
            Lwc_Case.createRecord('INVALID_JSON', null);
            Assert.fail('AuraHandledException이 발생해야 합니다');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e);
        }
        Test.stopTest();
    }
    
    // ── updateCaseItemFields ──────────────────────────────────────────────
    
    @isTest
    static void testUpdateCaseItemFields_withSaleItemGroup() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] Lwc Case' LIMIT 1];
        Product2 prod = [SELECT Product_Code__c, Name, Sales_Item_Group__c FROM Product2 WHERE ProductCode = 'PROD001' LIMIT 1];
        
        Test.startTest();
        Lwc_Case.updateCaseItemFields(c.Id, prod.Product_Code__c, prod.Name, prod.Sales_Item_Group__c);
        Test.stopTest();
        
        Case updated = [SELECT Item_Cd__c, Item_Name__c, Sale_Item_Group__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual(prod.Product_Code__c, updated.Item_Cd__c);
        Assert.areEqual(prod.Name, updated.Item_Name__c);
        Assert.areEqual(prod.Sales_Item_Group__c, updated.Sale_Item_Group__c);
    }
}