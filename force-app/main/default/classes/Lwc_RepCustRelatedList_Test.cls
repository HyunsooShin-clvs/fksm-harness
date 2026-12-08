@isTest
public with sharing class Lwc_RepCustRelatedList_Test {

    @TestSetup
    static void makeData() {
        Account repAcc = new Account(
            Name                  = '[Test] 대표거래처',
            Phone                 = '02-0000-0001',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '대표거래처',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'RC001',
            Rep_Cust_Cd__c        = 'RC001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        Account subAcc = new Account(
            Name                  = '[Test] 하위거래처',
            Phone                 = '02-0000-0002',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '하위거래처',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'SC001',
            Rep_Cust_Cd__c        = 'RC001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 456',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert new List<Account>{ repAcc, subAcc };

        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < 3; i++) {
            contacts.add(new Contact(
                LastName   = '대표연락처' + i,
                AccountId  = repAcc.Id,
                Email      = 'rep' + i + '@test.com',
                Phone      = '010-0000-000' + i,
                Birthdate  = Date.today().addYears(-30),
                LeadSource = 'Web',
                DoNotCall  = true
            ));
        }
        for (Integer i = 0; i < 2; i++) {
            contacts.add(new Contact(
                LastName   = '하위연락처' + i,
                AccountId  = subAcc.Id,
                Email      = 'sub' + i + '@test.com',
                LeadSource = 'Phone'
            ));
        }
        insert contacts;
    }

    // ─── 긍정: 대표거래처코드 기준 합산 조회 ─────────────────────────────────────
    @isTest
    static void test_positive_aggregateByRepCustCd() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5,          result.totalCount,           '총 5건이어야 합니다.');
        Assert.areEqual(5,          result.records.size(),       '반환 레코드 5건이어야 합니다.');
        Assert.areEqual(1,          result.columns.size(),       '컬럼 1개이어야 합니다.');
        Assert.areEqual('LastName', result.columns[0].fieldName, '컬럼 필드명이 LastName이어야 합니다.');
        Assert.isNotNull(result.records[0].get('recordUrl'),     'recordUrl이 포함되어야 합니다.');
    }

    // ─── 긍정: Rep_Cust_Cd__c 없을 때 현재 거래처만 조회 ─────────────────────────
    @isTest
    static void test_positive_noRepCustCd_fallbackToCurrentAccount() {
        Account noCodeAcc = new Account(
            Name                  = '[Test] 코드없는거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'NC001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert noCodeAcc;
        insert new Contact(LastName = '연락처', AccountId = noCodeAcc.Id);

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                noCodeAcc.Id, 'Contact', 'AccountId', 'LastName', 'LastName ASC', 5, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, 'Rep_Cust_Cd__c 없을 때 현재 거래처 1건만 반환되어야 합니다.');
    }

    // ─── 긍정: 페이지네이션 ────────────────────────────────────────────────────────
    @isTest
    static void test_positive_pagination() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult page1 =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate ASC', 3, 1
            );
        Lwc_RepCustRelatedList.RelatedListResult page2 =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate ASC', 3, 2
            );
        Test.stopTest();

        Assert.areEqual(5, page1.totalCount,     '1페이지: 총 건수 5');
        Assert.areEqual(3, page1.records.size(), '1페이지: 레코드 3건');
        Assert.areEqual(5, page2.totalCount,     '2페이지: 총 건수 5');
        Assert.areEqual(2, page2.records.size(), '2페이지: 나머지 2건');
    }

    // ─── 긍정: 다양한 필드 타입 (이메일·전화·날짜·불리언·픽리스트·조회·날짜시간) ──
    @isTest
    static void test_positive_multipleFieldTypes() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId',
                'LastName, Email, Phone, Birthdate, DoNotCall, AccountId, CreatedDate',
                'LastName ASC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, '총 5건이어야 합니다.');
        Assert.isTrue(result.columns.size() >= 1, '컬럼이 1개 이상이어야 합니다.');

        Map<String, Object> firstRow = result.records[0];
        Assert.isNotNull(firstRow.get('recordUrl'),    'recordUrl이 포함되어야 합니다.');
        Assert.isNotNull(firstRow.get('AccountId_url'), 'Lookup URL이 포함되어야 합니다.');
        Assert.isNotNull(firstRow.get('AccountId_name'), 'Lookup 이름이 포함되어야 합니다.');
    }

    // ─── 긍정: fieldsCSV 빈 문자열 → Name 컬럼 기본 반환 ────────────────────────
    @isTest
    static void test_positive_emptyFieldsCSV_fallbackToName() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', '', 'CreatedDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5,      result.totalCount,           '총 5건이어야 합니다.');
        Assert.areEqual(1,      result.columns.size(),       'Name 컬럼 1개가 기본 반환되어야 합니다.');
        Assert.areEqual('Name', result.columns[0].fieldName, '기본 컬럼이 Name이어야 합니다.');
    }

    // ─── 긍정: null pageSize·pageNumber → 10·1 정규화 ─────────────────────────
    @isTest
    static void test_positive_nullPageParams() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate DESC', null, null
            );
        Test.stopTest();

        Assert.areEqual(10, result.pageSize,   'null pageSize는 10으로 정규화되어야 합니다.');
        Assert.areEqual(1,  result.pageNumber, 'null pageNumber는 1로 정규화되어야 합니다.');
    }

    // ─── 긍정: pageSize 50 초과 → 50 클램핑 ────────────────────────────────────
    @isTest
    static void test_positive_pageSizeClamping() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate DESC', 999, 1
            );
        Test.stopTest();

        Assert.areEqual(50, result.pageSize, 'pageSize 999는 50으로 클램핑되어야 합니다.');
    }

    // ─── 긍정: orderBy 방향 생략 → DESC 기본 적용 ───────────────────────────────
    @isTest
    static void test_positive_orderBy_noDirection() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'LastName', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, '방향 없는 orderBy도 정상 조회되어야 합니다.');
    }

    // ─── 긍정: 유효하지 않은 정렬 방향 → DESC 폴백 ──────────────────────────────
    @isTest
    static void test_positive_orderBy_invalidDirection() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'LastName INVALID', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, '잘못된 정렬 방향도 DESC 폴백으로 정상 조회되어야 합니다.');
    }

    // ─── 긍정: 존재하지 않는 정렬 필드 → 기본 orderBy 폴백 ─────────────────────
    @isTest
    static void test_positive_orderBy_invalidField() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'NonExistentField123 ASC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, '잘못된 정렬 필드도 기본 정렬로 정상 조회되어야 합니다.');
    }

    // ─── 긍정: fieldsCSV에 Id 포함 시 컬럼에서 제외 ─────────────────────────────
    @isTest
    static void test_positive_fieldsCSV_skipId() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'Id, LastName', 'CreatedDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.columns.size(), 'Id는 컬럼에서 제외되어 LastName만 반환되어야 합니다.');
    }

    // ─── 긍정: 숫자·통화·URL 필드 타입 (Account 대상) ────────────────────────────
    // NumberOfEmployees(INTEGER), AnnualRevenue(CURRENCY), Website(URL) 커버
    @isTest
    static void test_positive_numericAndUrlFieldTypes() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];
        Account childAcc = new Account(
            Name                  = '[Test] 자식거래처',
            ParentId              = repAcc.Id,
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '자식거래처',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'CH001',
            Rep_Cust_Cd__c        = 'RC001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 999',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트',
            NumberOfEmployees     = 50,
            AnnualRevenue         = 100000,
            Website               = 'https://test.com'
        );
        insert childAcc;

        Test.startTest();
        // accountIds = {repAcc, subAcc, childAcc} (모두 Rep_Cust_Cd__c='RC001')
        // WHERE ParentId IN :accountIds → childAcc.ParentId = repAcc.Id ∈ accountIds → 1건 반환
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Account', 'ParentId',
                'Name, NumberOfEmployees, AnnualRevenue, Website',
                'CreatedDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, '자식 거래처 1건이어야 합니다.');
        Assert.isTrue(result.columns.size() >= 1, '컬럼이 반환되어야 합니다.');
    }

    // ─── 부정: offset 2000 초과 ──────────────────────────────────────────────────
    @isTest
    static void test_negative_offsetExceeded() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        try {
            // pageSize=10, pageNumber=202 → offset=2010 > 2000
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate DESC', 10, 202
            );
            Assert.fail('offset 2000 초과 시 예외가 발생해야 합니다.');
        } catch (AuraHandledException e) {
            // 예외 발생 확인
        }
        Test.stopTest();
    }

    // ─── 부정: 유효하지 않은 개체 이름 ────────────────────────────────────────────
    @isTest
    static void test_negative_invalidObjectApiName() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        try {
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'InvalidObject__xyz', 'AccountId', 'Name', 'CreatedDate DESC', 10, 1
            );
            Assert.fail('유효하지 않은 개체에 대해 예외가 발생해야 합니다.');
        } catch (AuraHandledException e) {
            // 예외 발생 확인
        }
        Test.stopTest();
    }

    // ─── 부정: 유효하지 않은 필드 이름 ────────────────────────────────────────────
    @isTest
    static void test_negative_invalidFieldName() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        try {
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'AccountId', 'NonExistentField__xyz', 'CreatedDate DESC', 10, 1
            );
            Assert.fail('유효하지 않은 필드에 대해 예외가 발생해야 합니다.');
        } catch (AuraHandledException e) {
            // 예외 발생 확인
        }
        Test.stopTest();
    }

    // ─── 부정: 유효하지 않은 조회 필드 ────────────────────────────────────────────
    @isTest
    static void test_negative_invalidLookupField() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        try {
            Lwc_RepCustRelatedList.getRelatedRecords(
                repAcc.Id, 'Contact', 'InvalidLookup__xyz', 'LastName', 'CreatedDate DESC', 10, 1
            );
            Assert.fail('유효하지 않은 조회 필드에 대해 예외가 발생해야 합니다.');
        } catch (AuraHandledException e) {
            // 예외 발생 확인
        }
        Test.stopTest();
    }

    // ─── 대용량: 연락처 200건 ─────────────────────────────────────────────────────
    @isTest
    static void test_bulk_200Contacts() {
        Account bulkAcc = new Account(
            Name                  = '[Test] 벌크거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '벌크테스트',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'BK001',
            Rep_Cust_Cd__c        = 'BK001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert bulkAcc;

        List<Contact> bulkContacts = new List<Contact>();
        for (Integer i = 0; i < 200; i++) {
            bulkContacts.add(new Contact(LastName = '벌크연락처' + i, AccountId = bulkAcc.Id));
        }
        insert bulkContacts;

        Test.startTest();
        Lwc_RepCustRelatedList.RelatedListResult result =
            Lwc_RepCustRelatedList.getRelatedRecords(
                bulkAcc.Id, 'Contact', 'AccountId', 'LastName', 'CreatedDate DESC', 50, 1
            );
        Test.stopTest();

        Assert.areEqual(200, result.totalCount,     '총 200건이어야 합니다.');
        Assert.areEqual(50,  result.records.size(), '1페이지 50건이어야 합니다.');
    }
}