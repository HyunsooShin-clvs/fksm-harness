@isTest
public with sharing class TriggerHandler_Account_Test {

    @TestSetup
    static void makeData() {
        TestDataFactory.createAccountsAndContacts();
    }

    static void setupApiMock(Integer statusCode, String statusMessage) {
        insert new FKSM_API_KEY__c(
            client_id__c     = 'test_client_id',
            client_secret__c = 'test_client_secret',
            endpoint__c      = 'https://test.api.com'
        );
        insert new FKSM_ACCESS_TOKEN__c(
            access_token__c = 'test_access_token'
        );
        Test.setMock(HttpCalloutMock.class, new TestAPIMockFactory(statusCode, statusMessage, new List<Object>()));
    }

    static Account buildAccount(String name) {
        return new Account(
            Name                  = name,
            Cust_Div__c           = 'C',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Biz_Type__c           = 'A',
            Biz_Cat_Nm__c         = '테',
            President_Nm__c       = '테스트',
            Cust_Name_Official__c = '테스트',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345'
        );
    }

    // ──────────────────────────────────────────────────────────────────
    // afterInsert
    // ──────────────────────────────────────────────────────────────────

    @isTest
    static void test_afterInsert_normalFlow() {
        setupApiMock(200, 'Insert Success');

        Test.startTest();
        insert buildAccount('[Test] Insert Account');
        Test.stopTest();
    }

    @isTest
    static void test_afterInsert_withAllFields() {
        setupApiMock(200, 'Insert Success');

        Test.startTest();
        insert new Account(
            Name                  = '[Test] Full Fields',
            Co_Cd__c              = '1000',
            Cust_Cd__c            = 'T9999',
            Cust_Div__c           = 'C',
            Cust_Cat__c           = '1',
            Rep_Cust_Cd__c        = 'R001',
            Cust_Name_Official__c = '공식 테스트 거래처',
            Cust_Name_English__c  = 'Test Account',
            President_Nm__c       = '테스트',
            Biz_Reg_No__c         = '123-45-67890',
            Currency__c           = 'KRW',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Sales_Dept_Cd__c      = 'D001',
            Use_Main_Yn__c        = 'Y',
            Use_Cust_Use_Yn__c    = 'Y',
            Biz_Type__c           = 'A',
            Biz_Cat_Nm__c         = '제조업',
            Region_Cd__c          = '00',
            Country_Cd__c         = 'KOR',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            Addr_Det__c           = '101호',
            Assign_Yn__c          = 'Y',
            Phone                 = '02-1234-5678',
            Fax                   = '02-1234-5679',
            Rep_Email__c          = 'test@test.com',
            Website               = 'https://www.test.co.kr',
            Description           = '테스트 비고',
            Bn_Main_Cust_Yn__c    = 'Y'
        );
        Test.stopTest();
    }

    // Country_Cd__c = 'KOR' 검증규칙 통과 (Road_Addr__c + Zip_Cd__c 필수)
    @isTest
    static void test_afterInsert_korCountry_withRoadAddrAndZip() {
        setupApiMock(200, 'Insert Success');

        Account acc = buildAccount('[Test] KOR Account');
        acc.Country_Cd__c = 'KOR';
        acc.Road_Addr__c  = '서울시 강남구 테스트로 123';
        acc.Zip_Cd__c     = '12345';

        Test.startTest();
        insert acc;
        Test.stopTest();
    }

    // Bn_Main_Cust_Yn__c null → 기본값 'N' 처리 경로 커버
    @isTest
    static void test_afterInsert_bnMainCustYnNull() {
        setupApiMock(200, 'Insert Success');

        Account acc = buildAccount('[Test] BnMain Null');
        acc.Bn_Main_Cust_Yn__c = null;

        Test.startTest();
        insert acc;
        Test.stopTest();
    }

    // ──────────────────────────────────────────────────────────────────
    // afterUpdate
    // ──────────────────────────────────────────────────────────────────

    @isTest
    static void test_afterUpdate_normalFlow() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        setupApiMock(200, 'Update Success');

        Test.startTest();
        acc.Name = '[Test] Updated Account';
        update acc;
        Test.stopTest();
    }


    // isUpdatingFromSealCount = true → afterUpdate에서 Queueable 미실행
    @isTest
    static void test_afterUpdate_isUpdatingFromSealCount_skip() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        setupApiMock(200, 'Update Success');
        TriggerHandler_Account.setUpdatingFromSealCount(true);

        Test.startTest();
        acc.Name = '[Test] SealCount Flag Updated';
        update acc;
        Test.stopTest();

        TriggerHandler_Account.setUpdatingFromSealCount(false);
    }

    // Country_Cd__c = 'KOR' 검증규칙 통과 (Road_Addr__c + Zip_Cd__c 포함)
    @isTest
    static void test_afterUpdate_korCountry_withRoadAddrAndZip() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        setupApiMock(200, 'Update Success');

        Test.startTest();
        acc.Country_Cd__c = 'KOR';
        acc.Road_Addr__c  = '서울시 강남구 테스트로 999';
        acc.Zip_Cd__c     = '99999';
        update acc;
        Test.stopTest();
    }

    // Bn_Main_Cust_Yn__c null → 기본값 'N' 처리 경로 커버
    @isTest
    static void test_afterUpdate_bnMainCustYnNull() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        setupApiMock(200, 'Update Success');

        Test.startTest();
        acc.Bn_Main_Cust_Yn__c = null;
        acc.Description        = '[Test] Null BnMain Update';
        update acc;
        Test.stopTest();
    }

    // ──────────────────────────────────────────────────────────────────
    // Bulk (10건 — enqueueJob 트랜잭션 한도 고려)
    // ──────────────────────────────────────────────────────────────────

    @isTest
    static void test_bulk_afterInsert_10() {
        setupApiMock(200, 'Insert Success');

        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < 10; i++) {
            accounts.add(buildAccount('[Test] Bulk Insert ' + i));
        }

        Test.startTest();
        insert accounts;
        Test.stopTest();
    }

    @isTest
    static void test_bulk_afterUpdate_all() {
        List<Account> accounts = [SELECT Id FROM Account];
        setupApiMock(200, 'Update Success');

        List<Account> toUpdate = new List<Account>();
        for (Account acc : accounts) {
            toUpdate.add(new Account(Id = acc.Id, Description = '[Test] Bulk Updated'));
        }

        Test.startTest();
        update toUpdate;
        Test.stopTest();
    }



    
    // isUpdatingFromAPI = true → afterUpdate에서 Queueable 미실행
    @isTest
    static void test_afterUpdate_isUpdatingFromAPI_skip() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        setupApiMock(200, 'Update Success');
        TriggerHandler_Account.setUpdatingFromAPI(true);

        Test.startTest();
        acc.Name = '[Test] API Flag Updated';
        update acc;
        Test.stopTest();

        TriggerHandler_Account.setUpdatingFromAPI(false);
    }
}