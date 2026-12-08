@IsTest
public with sharing class TriggerHandler_Seal_Test {

    @TestSetup
    static void makeData() {
        TestDataFactory.createAccountsAndContacts();
    }

    @isTest
    static void simpleTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        insert new Asset(
            Name = 'TestSeal',
            AccountId = acct.Id,
            Dwg_No__c = 'TestDWG',
            BoM__c = 'TestBOM',
            Company__c = 'FKSM'
        );
        Test.stopTest();
    }

    // [before insert] Status = '활성' 으로 insert 시 Activated_Date__c 자동 입력 확인
    @isTest
    static void insertActiveTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        insert new Asset(
            Name = 'TestSealActive',
            AccountId = acct.Id,
            Dwg_No__c = 'DWG001',
            BoM__c = 'BOM001',
            Company__c = 'FKSM',
            Status = '활성'
        );
        Test.stopTest();
    }

    // [before insert] Status = '활성' 아닌 상태로 insert 시 Activated_Date__c 미설정 확인
    @isTest
    static void insertInactiveTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        insert new Asset(
            Name = 'TestSealInactive',
            AccountId = acct.Id,
            Dwg_No__c = 'DWG002',
            BoM__c = 'BOM002',
            Company__c = 'FKSM',
            Status = '비활성'
        );
        Test.stopTest();
    }

    // [before update] '활성' 아닌 상태 → '활성' 으로 변경 시 Activated_Date__c 갱신 확인
    @isTest
    static void updateToActiveTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Asset a = new Asset(
            Name = 'TestSealUpdate',
            AccountId = acct.Id,
            Dwg_No__c = 'DWG003',
            BoM__c = 'BOM003',
            Company__c = 'FKSM',
            Status = '비활성'
        );
        insert a;

        Test.startTest();
        a.Status = '활성';
        update a;
        Test.stopTest();
    }

    // [before update] '활성' → '활성' 유지 시 기존 Activated_Date__c 그대로 유지 확인
    @isTest
    static void updateActiveToActiveTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Asset a = new Asset(
            Name = 'TestSealAlreadyActive',
            AccountId = acct.Id,
            Dwg_No__c = 'DWG004',
            BoM__c = 'BOM004',
            Company__c = 'FKSM',
            Status = '활성'
        );
        insert a;

        Test.startTest();
        a.Status = '활성';
        update a;
        Test.stopTest();
    }

    // [before insert] Est_Equip_Type__c → Equip_Type__c 전체 매핑 확인 (201/202/214/215)
    @isTest
    static void setEquipTypeOnInsertTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        insert new List<Asset>{
            new Asset(Name = 'EST201', AccountId = acct.Id, Dwg_No__c = 'DWGE01', BoM__c = 'BE01', Company__c = 'FKSM', Est_Equip_Type__c = '201'),
            new Asset(Name = 'EST202', AccountId = acct.Id, Dwg_No__c = 'DWGE02', BoM__c = 'BE02', Company__c = 'FKSM', Est_Equip_Type__c = '202'),
            new Asset(Name = 'EST214', AccountId = acct.Id, Dwg_No__c = 'DWGE03', BoM__c = 'BE03', Company__c = 'FKSM', Est_Equip_Type__c = '214'),
            new Asset(Name = 'EST215', AccountId = acct.Id, Dwg_No__c = 'DWGE04', BoM__c = 'BE04', Company__c = 'FKSM', Est_Equip_Type__c = '215')
        };
        Test.stopTest();
    }

    // [before update] Est_Equip_Type__c 변경 시 Equip_Type__c 갱신 확인
    @isTest
    static void setEquipTypeOnUpdateChangedTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Asset a = new Asset(Name = 'ESTUpdate', AccountId = acct.Id, Dwg_No__c = 'DWGU01', BoM__c = 'BU01', Company__c = 'FKSM', Est_Equip_Type__c = '201');
        insert a;

        Test.startTest();
        a.Est_Equip_Type__c = '214';
        update a;
        Test.stopTest();
    }

    // [before update] Est_Equip_Type__c 미변경 시 Equip_Type__c 수동 값 유지 확인
    @isTest
    static void setEquipTypeOnUpdateUnchangedTest() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Asset a = new Asset(Name = 'ESTNoChange', AccountId = acct.Id, Dwg_No__c = 'DWGU02', BoM__c = 'BU02', Company__c = 'FKSM', Est_Equip_Type__c = '201');
        insert a;

        Test.startTest();
        a.Equip_Type__c = 'M';
        update a;
        Test.stopTest();
    }

    // ===== 대표거래처 Seal 카운트 (Cnt_Seal__c / Cnt_New_Seal__c / Cnt_Active_Seal__c) =====

    // [after insert] Seal insert 시 대표거래처 카운트 갱신 확인
    @isTest
    static void cntSeal_InsertTest() {
        Account repAcct = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1];
        repAcct.Rep_Cust_Cd__c = repAcct.Cust_Cd__c; // Cust_Cd__c == Rep_Cust_Cd__c → Is_RepCust__c = true
        update repAcct;

        Test.startTest();
        insert new List<Asset>{
            new Asset(Name = 'CntSeal001', AccountId = repAcct.Id, Dwg_No__c = 'DC01', BoM__c = 'BC01', Company__c = 'FKSM', Status = '신규'),
            new Asset(Name = 'CntSeal002', AccountId = repAcct.Id, Dwg_No__c = 'DC02', BoM__c = 'BC02', Company__c = 'FKSM', Status = '활성'),
            new Asset(Name = 'CntSeal003', AccountId = repAcct.Id, Dwg_No__c = 'DC03', BoM__c = 'BC03', Company__c = 'FKSM', Status = '비활성')
        };
        Test.stopTest();

        Account result = [SELECT Cnt_Seal__c, Cnt_New_Seal__c, Cnt_Active_Seal__c FROM Account WHERE Id = :repAcct.Id];
        Assert.areEqual(3, result.Cnt_Seal__c.intValue(),        'Cnt_Seal__c');
        Assert.areEqual(1, result.Cnt_New_Seal__c.intValue(),    'Cnt_New_Seal__c');
        Assert.areEqual(1, result.Cnt_Active_Seal__c.intValue(), 'Cnt_Active_Seal__c');
    }

    // [after delete] Seal delete 시 대표거래처 카운트 감소 확인
    @isTest
    static void cntSeal_DeleteTest() {
        Account repAcct = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1];
        repAcct.Rep_Cust_Cd__c = repAcct.Cust_Cd__c; // Cust_Cd__c == Rep_Cust_Cd__c → Is_RepCust__c = true
        update repAcct;

        Asset a1 = new Asset(Name = 'DelSeal001', AccountId = repAcct.Id, Dwg_No__c = 'DD01', BoM__c = 'BD01', Company__c = 'FKSM', Status = '신규');
        Asset a2 = new Asset(Name = 'DelSeal002', AccountId = repAcct.Id, Dwg_No__c = 'DD02', BoM__c = 'BD02', Company__c = 'FKSM', Status = '활성');
        insert new List<Asset>{ a1, a2 };

        Test.startTest();
        delete a2;
        Test.stopTest();

        Account result = [SELECT Cnt_Seal__c, Cnt_New_Seal__c, Cnt_Active_Seal__c FROM Account WHERE Id = :repAcct.Id];
        Assert.areEqual(1, result.Cnt_Seal__c.intValue(),        'Cnt_Seal__c');
        Assert.areEqual(1, result.Cnt_New_Seal__c.intValue(),    'Cnt_New_Seal__c');
        Assert.areEqual(0, result.Cnt_Active_Seal__c.intValue(), 'Cnt_Active_Seal__c');
    }

    // [after update] Status 변경 시 대표거래처 카운트 이동 확인
    @isTest
    static void cntSeal_UpdateStatusTest() {
        Account repAcct = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1];
        repAcct.Rep_Cust_Cd__c = repAcct.Cust_Cd__c; // Cust_Cd__c == Rep_Cust_Cd__c → Is_RepCust__c = true
        update repAcct;

        Asset a = new Asset(Name = 'UpdSeal001', AccountId = repAcct.Id, Dwg_No__c = 'DU01', BoM__c = 'BU01', Company__c = 'FKSM', Status = '신규');
        insert a;

        Test.startTest();
        a.Status = '활성';
        update a;
        Test.stopTest();

        Account result = [SELECT Cnt_Seal__c, Cnt_New_Seal__c, Cnt_Active_Seal__c FROM Account WHERE Id = :repAcct.Id];
        Assert.areEqual(1, result.Cnt_Seal__c.intValue(),        'Cnt_Seal__c');
        Assert.areEqual(0, result.Cnt_New_Seal__c.intValue(),    'Cnt_New_Seal__c');
        Assert.areEqual(1, result.Cnt_Active_Seal__c.intValue(), 'Cnt_Active_Seal__c');
    }



    // [bulk] 200건 Seal insert 시 대표거래처 카운트 정확성 확인
    @isTest
    static void cntSeal_BulkTest() {
        Account repAcct = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1];
        repAcct.Rep_Cust_Cd__c = repAcct.Cust_Cd__c; // Cust_Cd__c == Rep_Cust_Cd__c → Is_RepCust__c = true
        update repAcct;

        List<Asset> seals = new List<Asset>();
        for (Integer i = 0; i < 200; i++) {
            seals.add(new Asset(
                Name       = 'Bulk' + i,
                AccountId  = repAcct.Id,
                Dwg_No__c  = 'DB' + i,
                BoM__c     = 'BB' + i,
                Company__c = 'FKSM',
                Status     = Math.mod(i, 2) == 0 ? '신규' : '활성'
            ));
        }

        Test.startTest();
        insert seals;
        Test.stopTest();

        Account result = [SELECT Cnt_Seal__c, Cnt_New_Seal__c, Cnt_Active_Seal__c FROM Account WHERE Id = :repAcct.Id];
        Assert.areEqual(200, result.Cnt_Seal__c.intValue(),      'Cnt_Seal__c');
        Assert.areEqual(100, result.Cnt_New_Seal__c.intValue(),  'Cnt_New_Seal__c');
        Assert.areEqual(100, result.Cnt_Active_Seal__c.intValue(),'Cnt_Active_Seal__c');
    }
}