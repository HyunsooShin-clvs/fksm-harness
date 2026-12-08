@isTest
public with sharing class Lwc_RepCustActivityRelatedList_Test {

    // ─── 테스트 데이터 ────────────────────────────────────────────────────────────
    // - 대표거래처(RC001): Rep_Cust_Cd__c = 'RC001', Dist_Type__c = 'END'
    // - 하위거래처(SC001): Rep_Cust_Cd__c = 'RC001' (동일 그룹)
    // - 대표거래처 Task 3건 + 하위거래처 Task 2건 = Task 합계 5건
    // - 대표거래처 Event 2건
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
            Dist_Type__c          = 'END',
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
            Dist_Type__c          = 'END',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert new List<Account>{ repAcc, subAcc };

        List<Task> tasks = new List<Task>();
        for (Integer i = 0; i < 3; i++) {
            tasks.add(new Task(Subject = 'RepTask ' + i, WhatId = repAcc.Id, ActivityDate = Date.today().addDays(-i), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적'));
        }
        for (Integer i = 0; i < 2; i++) {
            tasks.add(new Task(Subject = 'SubTask ' + i, WhatId = subAcc.Id, ActivityDate = Date.today().addDays(-i - 3), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적'));
        }
        insert tasks;

        List<Event> events = new List<Event>();
        for (Integer i = 0; i < 2; i++) {
            events.add(new Event(
                Subject           = 'RepEvent ' + i,
                WhatId            = repAcc.Id,
                StartDateTime     = Datetime.now().addDays(-i),
                DurationInMinutes = 60,
                ActivityDate      = Date.today().addDays(-i),
                Activity_Purpose__c = '영업 활동',
                Purpose_Detail__c = '견적'
            ));
        }
        insert events;
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Task + Event 기본 합산 조회 (activityTypes = null → 모두 포함)
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_taskAndEvent_baseQuery() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, null, 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(7, result.totalCount,        'Task 5건 + Event 2건 합산 7건이어야 합니다.');
        Assert.isFalse(result.records.isEmpty(),     '레코드가 반환되어야 합니다.');
        Assert.isFalse(result.columns.isEmpty(),     '컬럼 메타데이터가 반환되어야 합니다.');
        Assert.isNotNull(result.records[0].get('recordUrl'), 'recordUrl이 포함되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: activityTypes = 'Task' → Task만 조회
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_taskOnly() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, 'Task 5건이어야 합니다.');
        for (Map<String, Object> rec : result.records) {
            Assert.areEqual('Task', rec.get('activityType'), 'activityType이 Task이어야 합니다.');
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: activityTypes = 'Event' → Event만 조회
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_eventOnly() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Event', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(2, result.totalCount, 'Event 2건이어야 합니다.');
        for (Map<String, Object> rec : result.records) {
            Assert.areEqual('Event', rec.get('activityType'), 'activityType이 Event이어야 합니다.');
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Rep_Cust_Cd__c 기준으로 대표+하위 거래처 Task 합산 조회
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_aggregateByRepCustCd() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, '대표+하위 거래처 Task 합산 5건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Rep_Cust_Cd__c 없을 때 현재 거래처만 조회 (fallback)
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_noRepCustCd_fallback() {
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
        insert new Task(Subject = '코드없는Task', WhatId = noCodeAcc.Id, ActivityDate = Date.today(), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적');

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                noCodeAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, 'Rep_Cust_Cd__c 없을 때 현재 거래처 Task 1건만 반환되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: 페이지네이션 (1페이지 3건, 2페이지 나머지 2건)
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_pagination() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult page1 =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Task', 'ActivityDate DESC', 3, 1
            );
        Lwc_RepCustActivityRelatedList.ActivityListResult page2 =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Task', 'ActivityDate DESC', 3, 2
            );
        Test.stopTest();

        Assert.areEqual(5, page1.totalCount,     '1페이지: 총 5건이어야 합니다.');
        Assert.areEqual(3, page1.records.size(), '1페이지: 레코드 3건이어야 합니다.');
        Assert.areEqual(5, page2.totalCount,     '2페이지: 총 5건이어야 합니다.');
        Assert.areEqual(2, page2.records.size(), '2페이지: 나머지 2건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: pageSize 초과(200) → MAX_PAGE_SIZE(50) 적용
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_pageSizeClamping() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, null, null, 200, 1
            );
        Test.stopTest();

        Assert.areEqual(50, result.pageSize, 'pageSize는 최대 50으로 제한되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: null pageSize/pageNumber → 기본값(10/1) 적용
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_nullParams_useDefaults() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, null, null, null, null
            );
        Test.stopTest();

        Assert.areEqual(1,  result.pageNumber, 'pageNumber 기본값은 1이어야 합니다.');
        Assert.areEqual(10, result.pageSize,   'pageSize 기본값은 10이어야 합니다.');
        Assert.isNotNull(result.records,       '결과가 반환되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: fieldsCSV에 WhatId 포함 → URL/Name 키 생성 확인
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_fieldsCSV_withWhatId() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, 'WhatId, ActivityDate', null, 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Boolean hasWhatIdCol = false;
        for (Lwc_RepCustActivityRelatedList.ColumnInfo col : result.columns) {
            if (col.fieldName == 'WhatId') { hasWhatIdCol = true; break; }
        }
        Assert.isTrue(hasWhatIdCol, 'WhatId 컬럼이 포함되어야 합니다.');
        if (!result.records.isEmpty()) {
            Assert.isTrue(result.records[0].containsKey('WhatId_name'), 'WhatId_name 키가 있어야 합니다.');
            Assert.isTrue(result.records[0].containsKey('WhatId_url'),  'WhatId_url 키가 있어야 합니다.');
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: fieldsCSV에 OwnerId, WhoId 포함 → 컬럼 메타데이터 확인
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_fieldsCSV_withOwnerAndWho() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, 'OwnerId, WhoId, ActivityDate, Type', 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Boolean hasOwnerIdCol = false;
        Boolean hasWhoIdCol   = false;
        for (Lwc_RepCustActivityRelatedList.ColumnInfo col : result.columns) {
            if (col.fieldName == 'OwnerId') hasOwnerIdCol = true;
            if (col.fieldName == 'WhoId')   hasWhoIdCol   = true;
        }
        Assert.isTrue(hasOwnerIdCol, 'OwnerId 컬럼이 포함되어야 합니다.');
        Assert.isTrue(hasWhoIdCol,   'WhoId 컬럼이 포함되어야 합니다.');
        if (!result.records.isEmpty()) {
            Assert.isTrue(result.records[0].containsKey('OwnerId_name'), 'OwnerId_name 키가 있어야 합니다.');
            Assert.isTrue(result.records[0].containsKey('WhoId_name'),   'WhoId_name 키가 있어야 합니다.');
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: fieldsCSV가 비어있을 때 기본 컬럼(ActivityDate, Type) 반환
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_emptyFieldsCSV_defaultColumns() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, '', null, 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        // 고정 컬럼(구분, 제목) + 기본 컬럼(ActivityDate, Type) = 최소 2개 이상
        Assert.isTrue(result.columns.size() >= 2, '기본 컬럼(구분/제목 포함)이 2개 이상이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: 정렬 방향 ASC 정상 동작
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_orderBy_asc() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Task', 'ActivityDate ASC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(5, result.totalCount, 'ASC 정렬 시 Task 5건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: 잘못된 orderByField → 기본값(ActivityDate DESC) 으로 정상 처리
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_invalidOrderBy_usesDefault() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, null, 'NonExistentField__xyz DESC', 10, 1
            );
        Test.stopTest();

        Assert.isNotNull(result, '잘못된 orderBy 필드여도 결과가 반환되어야 합니다.');
        Assert.areEqual(7, result.totalCount, '기본값으로 7건이 반환되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: 잘못된 정렬 방향 → DESC 기본값으로 처리
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_invalidSortDirection_usesDefault() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, null, 'ActivityDate INVALIDDIR', 10, 1
            );
        Test.stopTest();

        Assert.isNotNull(result, '잘못된 정렬 방향이어도 결과가 반환되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Dist_Type__c = 'END' → Opportunity에 연결된 Task 포함
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_distType_END_includesOpportunityTask() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Opportunity opp = new Opportunity(
            Name      = '[Test] END Opp',
            AccountId = repAcc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Type      = '일반'
        );
        insert opp;
        insert new Task(Subject = 'OppTask', WhatId = opp.Id, ActivityDate = Date.today(), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적');

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, 'Task', 'ActivityDate DESC', 50, 1
            );
        Test.stopTest();

        Boolean hasOppTask = false;
        for (Map<String, Object> rec : result.records) {
            if (rec.get('Subject') == 'OppTask') { hasOppTask = true; break; }
        }
        Assert.isTrue(hasOppTask, 'END 유통코드: 기회에 연결된 Task가 포함되어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Dist_Type__c = 'OEM' → AccountId 기준 Opportunity Task 포함
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_distType_OEM() {
        Account oemAcc = new Account(
            Name                  = '[Test] OEM거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = 'OEM',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'OEM001',
            Rep_Cust_Cd__c        = 'OEM001',
            Dist_Type__c          = 'OEM',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert oemAcc;

        Opportunity opp = new Opportunity(
            Name      = '[Test] OEM Opp',
            AccountId = oemAcc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Type      = '일반'
        );
        insert opp;
        insert new Task(Subject = 'OEM OppTask', WhatId = opp.Id, ActivityDate = Date.today(), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적');

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                oemAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, 'OEM 유통코드: 기회에 연결된 Task 1건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Dist_Type__c = 'EPC' → AccountId 기준 Opportunity Task 포함
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_distType_EPC() {
        Account epcAcc = new Account(
            Name                  = '[Test] EPC거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = 'EPC',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'EPC001',
            Rep_Cust_Cd__c        = 'EPC001',
            Dist_Type__c          = 'EPC',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert epcAcc;

        Opportunity opp = new Opportunity(
            Name      = '[Test] EPC Opp',
            AccountId = epcAcc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Type      = '일반'
        );
        insert opp;
        insert new Task(Subject = 'EPC OppTask', WhatId = opp.Id, ActivityDate = Date.today(), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적');

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                epcAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, 'EPC 유통코드: 기회에 연결된 Task 1건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Dist_Type__c = 'BRO' → AccountId 기준 Opportunity Task 포함
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_distType_middleman() {
        Account midAcc = new Account(
            Name                  = '[Test] 중간상거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = 'BRO',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'MID001',
            Rep_Cust_Cd__c        = 'MID001',
            Dist_Type__c          = 'BRO',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert midAcc;

        Opportunity opp = new Opportunity(
            Name      = '[Test] BRO Opp',
            AccountId = midAcc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Type      = '일반'
        );
        insert opp;
        insert new Task(Subject = '중간상Task', WhatId = opp.Id, ActivityDate = Date.today(), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적');

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                midAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, 'BRO 유통코드: 기회에 연결된 Task 1건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Dist_Type__c 미설정(null) → 기본 동작 (AccountId 기준 처리)
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_distType_default() {
        Account defAcc = new Account(
            Name                  = '[Test] 기본유통거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '기본',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'DEF001',
            Rep_Cust_Cd__c        = 'DEF001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345',
            President_Nm__c       = '테스트'
        );
        insert defAcc;

        Opportunity opp = new Opportunity(
            Name      = '[Test] Default Opp',
            AccountId = defAcc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Type      = '일반'
        );
        insert opp;
        insert new Task(Subject = '기본Task', WhatId = opp.Id, ActivityDate = Date.today(), Activity_Purpose__c = '영업 활동', Purpose_Detail__c = '견적');

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                defAcc.Id, null, 'Task', 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        Assert.areEqual(1, result.totalCount, 'Dist_Type__c 미설정: 기회에 연결된 Task 1건이어야 합니다.');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 긍정: Task + Event Merge Sort 정렬 검증 (DESC 순서 확인)
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_positive_mergeSortDesc() {
        Account repAcc = [SELECT Id FROM Account WHERE Cust_Cd__c = 'RC001' LIMIT 1];

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                repAcc.Id, null, null, 'ActivityDate DESC', 10, 1
            );
        Test.stopTest();

        // 반환된 레코드의 ActivityDate가 DESC 순서인지 확인
        Date prevDate = null;
        for (Map<String, Object> rec : result.records) {
            Object rawDate = rec.get('ActivityDate');
            if (rawDate == null) continue;
            Date currDate = Date.valueOf(String.valueOf(rawDate));
            if (prevDate != null) {
                Assert.isTrue(currDate <= prevDate, 'ActivityDate DESC 정렬이어야 합니다: ' + currDate + ' <= ' + prevDate);
            }
            prevDate = currDate;
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // 대용량: Task 200건 처리 (pageSize=50)
    // ─────────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_bulk_200Tasks() {
        Account bulkAcc = new Account(
            Name                  = '[Test] 벌크거래처',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '벌크',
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

        List<Task> bulkTasks = new List<Task>();
        for (Integer i = 0; i < 200; i++) {
            bulkTasks.add(new Task(
                Subject              = 'BulkTask ' + i,
                WhatId               = bulkAcc.Id,
                ActivityDate         = Date.today().addDays(-i),
                Activity_Purpose__c  = '영업 활동',
                Purpose_Detail__c    = '견적'
            ));
        }
        insert bulkTasks;

        Test.startTest();
        Lwc_RepCustActivityRelatedList.ActivityListResult result =
            Lwc_RepCustActivityRelatedList.getActivityRecords(
                bulkAcc.Id, null, 'Task', 'ActivityDate DESC', 50, 1
            );
        Test.stopTest();

        Assert.areEqual(200, result.totalCount,     '총 200건이어야 합니다.');
        Assert.areEqual(50,  result.records.size(), '1페이지 50건이어야 합니다.');
        Assert.areEqual(1,   result.pageNumber,     'pageNumber가 1이어야 합니다.');
        Assert.areEqual(50,  result.pageSize,       'pageSize가 50이어야 합니다.');
    }
}