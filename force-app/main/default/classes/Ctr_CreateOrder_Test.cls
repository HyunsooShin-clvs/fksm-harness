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
*파일명: Ctr_CreateOrder_Test
*작성자: hsshin
*생성일자: 2025-09-23
*파일설명: Ctr_CreateOrder 테스트 클래스
*테스트 항목:
    [getOpportunity]
    - test_getOpportunity_positive  : 정상 조회 (포지티브)
    - test_getOpportunity_null      : null recordId 입력 (네거티브)

    [createRecord]
    - test_createRecord_withProducts : 수주 + 수주항목 생성 (포지티브)
    - test_createRecord_orderOnly    : 수주항목 없이 수주만 생성 (포지티브)
    - test_bulk_createRecord         : 200건 수주항목 생성 (벌크)

    [requestAPI]
    - test_requestAPI_success_v1     : 수주항목 있음, HTTP 200 (포지티브)
    - test_requestAPI_success_v2     : 수주항목 없음, HTTP 200 (포지티브)
    - test_requestAPI_error_validation : HTTP 400 (네거티브)
    - test_requestAPI_error_clientRange : HTTP 403 (네거티브, 미커버 분기)
    - test_requestAPI_error_server   : HTTP 500 (네거티브)
    - test_requestAPI_error_auth     : HTTP 401 (네거티브)
    - test_bulk_requestAPI           : 200건 수주항목, HTTP 200 (벌크)

    [getCaseByRepairNo]
    - test_getCaseByRepairNo_positive     : 정상 조회 (포지티브)
    - test_getCaseByRepairNo_blank_repairNo : repairNo 빈값 (네거티브)
    - test_getCaseByRepairNo_blank_quoteId  : quoteId 빈값 (네거티브)
    - test_getCaseByRepairNo_quote_no_coCd  : 견적에 Co_Cd__c 없음 (네거티브)
    - test_getCaseByRepairNo_case_not_found : 일치하는 Case 없음 (네거티브)

    [getCaseAnalysisDept]
    - test_getCaseAnalysisDept_positive    : 정상 조회 (포지티브)
    - test_getCaseAnalysisDept_null_caseId : null caseId 입력 (네거티브)
    - test_getCaseAnalysisDept_no_dept_code : Analysys_Dept_Cd2__c 미설정 (네거티브)

*수정일자 : 2026-05-28
*수정자 : hsshin
*수정사항:
    - makeData: Project_No__c 추가 (없으면 Major 프로젝트 유효성 검사 실패)
    - makeData: 미사용 User 쿼리 및 System.debug 제거
    - 전체 테스트 메서드에 Assert 추가
    - 누락 테스트 케이스 추가 (null, orderOnly, clientRange, bulk)
    - getCaseByRepairNo 테스트 5건 추가
    - getCaseAnalysisDept 테스트 3건 추가
***********************************************************************/
@isTest
public with sharing class Ctr_CreateOrder_Test {

    @TestSetup
    static void makeData() {
        TestDataFactory.createUser();
        TestDataFactory.createAccountsAndContacts();
        TestDataFactory.createOpportunities();
        TestDataFactory.createOrders();

        Project__c prj = new Project__c(
            Name = 'Test Project',
            Project_Type__c = 'Major',
            Use_Yn__c = 'Y',
            Project_Cd__c = 'test123456789',
            IsErpCode_Yn__c = 'Y',
            Use_Cust__c = [SELECT Id FROM Account LIMIT 1].Id,
            Purpose__c = 'S',
            Project_St_Nm__c = 'Test Site',
            Operating_Dt__c = Date.today(),
            Assign_Yn__c = 'Y',
            Spare_Exp_Cost__c = 1000,
            Spare_Year__c = Date.today(),
            Profitability_Yn__c = 'DCU'
        );
        insert prj;
    }

    // ──────────────────────────────────────────────
    // getOpportunity
    // ──────────────────────────────────────────────

    @isTest
    static void test_getOpportunity_positive() {
        Id recordId = [SELECT Id FROM Opportunity LIMIT 1].Id;

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getOpportunity(recordId);
        Test.stopTest();

        Assert.isNotNull(result, '결과가 null이어서는 안 됩니다');
        Assert.areEqual(recordId, (Id) result.get('OpportunityId'), '조회된 OpportunityId가 요청한 recordId와 일치해야 합니다');
        Assert.isNotNull(result.get('AccountId'), 'AccountId가 포함되어야 합니다');
        Assert.isNotNull(result.get('OwnerId'), 'OwnerId가 포함되어야 합니다');
    }

    @isTest
    static void test_getOpportunity_null() {
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getOpportunity(null);
        Test.stopTest();

        Assert.isNull(result, 'null recordId 입력 시 null을 반환해야 합니다');
    }

    // ──────────────────────────────────────────────
    // createRecord
    // ──────────────────────────────────────────────

    @isTest
    static void test_createRecord_withProducts() {
        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
        Id opptyId   = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Id projectId = [SELECT Id FROM Project__c LIMIT 1].Id;
        Id userId    = [SELECT Id FROM User WHERE IsActive = true AND Emp_No__c != null LIMIT 1].Id;

        List<Map<String, Object>> liDatas = buildCreateData(accountId, opptyId, projectId, userId, 2);

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.createRecord(liDatas);
        Test.stopTest();

        Assert.isNotNull(result, '결과가 null이어서는 안 됩니다');
        Assert.isTrue(result.containsKey('Order'), '수주 ID가 결과에 포함되어야 합니다');
        Assert.isNotNull(result.get('Order'), '수주 ID가 null이어서는 안 됩니다');
        Assert.isTrue(result.containsKey('OrderProduct__c'), '수주항목 ID 목록이 결과에 포함되어야 합니다');

        Set<Id> sOrderProductIds = (Set<Id>) result.get('OrderProduct__c');
        Assert.areEqual(2, sOrderProductIds.size(), '수주항목 2건이 생성되어야 합니다');
    }

    @isTest
    static void test_createRecord_orderOnly() {
        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
        Id opptyId   = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Id projectId = [SELECT Id FROM Project__c LIMIT 1].Id;
        Id userId    = [SELECT Id FROM User WHERE IsActive = true AND Emp_No__c != null LIMIT 1].Id;

        // 수주항목 없이 수주 데이터만 전달
        List<Map<String, Object>> liDatas = buildCreateData(accountId, opptyId, projectId, userId, 0);

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.createRecord(liDatas);
        Test.stopTest();

        Assert.isNotNull(result, '결과가 null이어서는 안 됩니다');
        Assert.isTrue(result.containsKey('Order'), '수주 ID가 결과에 포함되어야 합니다');
        Assert.isNotNull(result.get('Order'), '수주 ID가 null이어서는 안 됩니다');
        Assert.isFalse(result.containsKey('OrderProduct__c'), '수주항목 없이 생성 시 OrderProduct__c 키가 없어야 합니다');
    }

    @isTest
    static void test_bulk_createRecord() {
        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
        Id opptyId   = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Id projectId = [SELECT Id FROM Project__c LIMIT 1].Id;
        Id userId    = [SELECT Id FROM User WHERE IsActive = true AND Emp_No__c != null LIMIT 1].Id;

        List<Map<String, Object>> liDatas = buildCreateData(accountId, opptyId, projectId, userId, 200);

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.createRecord(liDatas);
        Test.stopTest();

        Assert.isNotNull(result, '결과가 null이어서는 안 됩니다');
        Set<Id> sOrderProductIds = (Set<Id>) result.get('OrderProduct__c');
        Assert.areEqual(200, sOrderProductIds.size(), '200건 수주항목이 모두 생성되어야 합니다');
    }

    // ──────────────────────────────────────────────
    // requestAPI
    // ──────────────────────────────────────────────

    @isTest
    static void test_requestAPI_success_v1() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;

        List<OrderProduct__c> liOrderProducts = new List<OrderProduct__c>();
        for (Order o : [SELECT Id FROM Order]) {
            liOrderProducts.add(new OrderProduct__c(
                Order__c = ordId,
                Item_Cd__c = 'ITEM001',
                Cust_Item_Cd__c = 'CUST001',
                So_Qty__c = 10
            ));
        }
        insert liOrderProducts;

        List<String> sOpId = new List<String>();
        for (OrderProduct__c op : liOrderProducts) { sOpId.add(op.Id); }

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId,
            'OrderProduct__c' => sOpId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(200));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('success', String.valueOf(result.get('status')), 'HTTP 200 응답 시 status가 success여야 합니다');
        Assert.areEqual('성공', String.valueOf(result.get('label')), 'HTTP 200 응답 시 label이 성공이어야 합니다');
        Assert.areEqual(200, (Integer) result.get('statusCode'), 'statusCode가 200이어야 합니다');
    }

    @isTest
    static void test_requestAPI_success_v2() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(200));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('success', String.valueOf(result.get('status')), 'HTTP 200 응답 시 status가 success여야 합니다');
        Assert.areEqual('성공', String.valueOf(result.get('label')), 'HTTP 200 응답 시 label이 성공이어야 합니다');
        Assert.areEqual(200, (Integer) result.get('statusCode'), 'statusCode가 200이어야 합니다');
    }

    @isTest
    static void test_requestAPI_error_client() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        List<String> sOpId = getOrderProductIds(ordId);

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId,
            'OrderProduct__c' => sOpId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(400));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('error', String.valueOf(result.get('status')), 'HTTP 400 응답 시 status가 error여야 합니다');
        Assert.areEqual('실패', String.valueOf(result.get('label')), 'HTTP 400 응답 시 label이 실패여야 합니다');
        Assert.areEqual(400, (Integer) result.get('statusCode'), 'statusCode가 400이어야 합니다');
    }

    @isTest
    static void test_requestAPI_error_clientRange() {
        // 401, 400 이외의 4xx 에러 (statusCode > 400 && statusCode < 500 분기)
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        List<String> sOpId = getOrderProductIds(ordId);

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId,
            'OrderProduct__c' => sOpId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(403));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('error', String.valueOf(result.get('status')), 'HTTP 403 응답 시 status가 error여야 합니다');
        Assert.areEqual('실패', String.valueOf(result.get('label')), 'HTTP 403 응답 시 label이 실패여야 합니다');
        Assert.areEqual(403, (Integer) result.get('statusCode'), 'statusCode가 403이어야 합니다');
    }

    @isTest
    static void test_requestAPI_error_server() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        List<String> sOpId = getOrderProductIds(ordId);

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId,
            'OrderProduct__c' => sOpId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(500));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('error', String.valueOf(result.get('status')), 'HTTP 500 응답 시 status가 error여야 합니다');
        Assert.areEqual('실패', String.valueOf(result.get('label')), 'HTTP 500 응답 시 label이 실패여야 합니다');
        Assert.areEqual(500, (Integer) result.get('statusCode'), 'statusCode가 500이어야 합니다');
    }

    @isTest
    static void test_requestAPI_error_auth() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        List<String> sOpId = getOrderProductIds(ordId);

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId,
            'OrderProduct__c' => sOpId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(401));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('error', String.valueOf(result.get('status')), 'HTTP 401 응답 시 status가 error여야 합니다');
        Assert.areEqual('실패', String.valueOf(result.get('label')), 'HTTP 401 응답 시 label이 실패여야 합니다');
        Assert.areEqual(401, (Integer) result.get('statusCode'), 'statusCode가 401이어야 합니다');
    }

    @isTest
    static void test_bulk_requestAPI() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;

        List<OrderProduct__c> liOrderProducts = new List<OrderProduct__c>();
        for (Integer i = 0; i < 200; i++) {
            liOrderProducts.add(new OrderProduct__c(
                Order__c = ordId,
                Item_Cd__c = 'ITEM' + String.valueOf(i).leftPad(3, '0'),
                Cust_Item_Cd__c = 'CUST' + String.valueOf(i).leftPad(3, '0'),
                So_Qty__c = 1
            ));
        }
        insert liOrderProducts;

        List<String> sOpId = new List<String>();
        for (OrderProduct__c op : liOrderProducts) { sOpId.add(op.Id); }

        Map<String, Object> mData = new Map<String, Object>{
            'Order' => ordId,
            'OrderProduct__c' => sOpId
        };

        Test.setMock(HttpCalloutMock.class, new MockHttpCallout(200));
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.requestAPI(mData);
        Test.stopTest();

        Assert.areEqual('success', String.valueOf(result.get('status')), '200건 수주항목 API 요청이 성공해야 합니다');
        Assert.areEqual(200, (Integer) result.get('statusCode'), 'statusCode가 200이어야 합니다');
    }

    // ──────────────────────────────────────────────
    // getCaseByRepairNo
    // ──────────────────────────────────────────────

    @isTest
    static void test_getCaseByRepairNo_positive() {
        Id opptyId    = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Id accountId  = [SELECT Id FROM Account LIMIT 1].Id;

        Quote q = new Quote(
            Name = '[Test] Quote RepairNo',
            OpportunityId = opptyId,
            Pricebook2Id = Test.getStandardPricebookId(),
            Co_Cd__c = '1000'
        );
        insert q;

        Case c = new Case(
            AccountId = accountId,
            Status = 'New',
            Origin = 'Email',
            Co_Cd__c = '1000',
            Repair_Req_No__c = 'REP001',
            Analysys_Dept_Cd2__c = '150400'
        );
        insert c;

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getCaseByRepairNo('REP001', q.Id);
        Test.stopTest();

        Assert.isNotNull(result, '일치하는 Case가 있을 때 null이어서는 안 됩니다');
        Assert.areEqual(c.Id, (Id) result.get('caseId'), 'caseId가 생성한 Case와 일치해야 합니다');
        Assert.areEqual('150400', (String) result.get('analysisDeptCd'), 'analysisDeptCd가 일치해야 합니다');
    }

    @isTest
    static void test_getCaseByRepairNo_blank_repairNo() {
        Id opptyId = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Quote q = new Quote(
            Name = '[Test] Quote',
            OpportunityId = opptyId,
            Pricebook2Id = Test.getStandardPricebookId(),
            Co_Cd__c = '1000'
        );
        insert q;

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getCaseByRepairNo('', q.Id);
        Test.stopTest();

        Assert.isNull(result, 'repairNo가 빈값이면 null을 반환해야 합니다');
    }

    @isTest
    static void test_getCaseByRepairNo_blank_quoteId() {
        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getCaseByRepairNo('REP001', '');
        Test.stopTest();

        Assert.isNull(result, 'quoteId가 빈값이면 null을 반환해야 합니다');
    }

    @isTest
    static void test_getCaseByRepairNo_quote_no_coCd() {
        Id opptyId = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Quote q = new Quote(
            Name = '[Test] Quote No CoCd',
            OpportunityId = opptyId,
            Pricebook2Id = Test.getStandardPricebookId()
            // Co_Cd__c 미설정
        );
        insert q;

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getCaseByRepairNo('REP001', q.Id);
        Test.stopTest();

        Assert.isNull(result, '견적에 Co_Cd__c가 없으면 null을 반환해야 합니다');
    }

    @isTest
    static void test_getCaseByRepairNo_case_not_found() {
        Id opptyId = [SELECT Id FROM Opportunity LIMIT 1].Id;
        Quote q = new Quote(
            Name = '[Test] Quote CaseNotFound',
            OpportunityId = opptyId,
            Pricebook2Id = Test.getStandardPricebookId(),
            Co_Cd__c = '1000'
        );
        insert q;

        Test.startTest();
        Map<String, Object> result = Ctr_CreateOrder.getCaseByRepairNo('NONEXISTENT_REP', q.Id);
        Test.stopTest();

        Assert.isNull(result, '일치하는 Case가 없으면 null을 반환해야 합니다');
    }

    // ──────────────────────────────────────────────
    // getCaseAnalysisDept
    // ──────────────────────────────────────────────

    @isTest
    static void test_getCaseAnalysisDept_positive() {
        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
        Case c = new Case(
            AccountId = accountId,
            Status = 'New',
            Origin = 'Email',
            Analysys_Dept_Cd2__c = '150400'
        );
        insert c;

        Test.startTest();
        String result = Ctr_CreateOrder.getCaseAnalysisDept(c.Id);
        Test.stopTest();

        Assert.areEqual('150400', result, 'Analysys_Dept_Cd2__c 값이 반환되어야 합니다');
    }

    @isTest
    static void test_getCaseAnalysisDept_null_caseId() {
        Test.startTest();
        String result = Ctr_CreateOrder.getCaseAnalysisDept(null);
        Test.stopTest();

        Assert.isNull(result, 'null caseId 입력 시 null을 반환해야 합니다');
    }

    @isTest
    static void test_getCaseAnalysisDept_no_dept_code() {
        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
        Case c = new Case(
            AccountId = accountId,
            Status = 'New',
            Origin = 'Email'
            // Analysys_Dept_Cd2__c 미설정
        );
        insert c;

        Test.startTest();
        String result = Ctr_CreateOrder.getCaseAnalysisDept(c.Id);
        Test.stopTest();

        Assert.isNull(result, 'Analysys_Dept_Cd2__c가 없는 Case는 null을 반환해야 합니다');
    }

    // ──────────────────────────────────────────────
    // 헬퍼 메서드
    // ──────────────────────────────────────────────

    private static List<Map<String, Object>> buildCreateData(Id accountId, Id opptyId, Id projectId, Id userId, Integer productCount) {
        Map<String, Object> mOrder = new Map<String, Object>{
            'OpportunityId' => opptyId,
            'AccountId'     => accountId,
            'Use_Cust__c'   => accountId,
            'Mid_Cust__c'   => accountId,
            'Project__c'    => projectId,
            'Sale_Div__c'   => 'CON',
            'Ent_Cd__c'     => '1',
            'QRC_Division__c' => '010',
            'So_Type__c'    => 'ESO',
            'OwnerId'       => userId,
            'Delivery_Dt__c' => Date.today(),
            'EffectiveDate' => Date.today(),
            'Status'        => 'Draft'
        };
        Map<String, Object> mData1 = new Map<String, Object>();
        mData1.put('apiName', 'Order');
        mData1.put('fields', mOrder);

        List<Map<String, Object>> liDatas = new List<Map<String, Object>>{ mData1 };

        if (productCount > 0) {
            List<Object> liOrderProducts = new List<Object>();
            for (Integer i = 0; i < productCount; i++) {
                liOrderProducts.add(new Map<String, Object>{
                    'Account__c'     => accountId,
                    'Use_Cust__c'    => accountId,
                    'Mid_Cust__c'    => accountId,
                    'Project__c'     => projectId,
                    'QRC_Division__c' => '010',
                    'Delivery_Dt__c' => Date.today()
                });
            }
            Map<String, Object> mData2 = new Map<String, Object>();
            mData2.put('apiName', 'OrderProduct__c');
            mData2.put('orderItems', liOrderProducts);
            liDatas.add(mData2);

            List<OpportunityLineItem> liOli = [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :opptyId];
            if (liOli.size() > 0) {
                Map<String, Object> mData3 = new Map<String, Object>();
                mData3.put('apiName', 'OpportunityLineItem');
                mData3.put('opptyItems', liOli);
                liDatas.add(mData3);
            }
        }

        return liDatas;
    }

    private static List<String> getOrderProductIds(Id ordId) {
        List<String> sOpId = new List<String>();
        for (OrderProduct__c op : [SELECT Id FROM OrderProduct__c WHERE Order__c = :ordId]) {
            sOpId.add(op.Id);
        }
        return sOpId;
    }

    // ──────────────────────────────────────────────
    // Mock
    // ──────────────────────────────────────────────

    private class MockHttpCallout implements HttpCalloutMock {
        private Integer statusCode;
        public MockHttpCallout(Integer statusCode) {
            this.statusCode = statusCode;
        }
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(statusCode);
            res.setBody(JSON.serialize(new Map<String, Object>{ 'status' => statusCode }));
            return res;
        }
    }
}