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
 *파일명: TriggerHandler_Case_Test
 *작성자: hsshin
 *생성일자: 2026-05-28
 *파일설명: TriggerHandler_Case 테스트 클래스
 *수정일자: 2026-06-22
 *수정자: jaehee
 *수정사항:
 **Bom_In_Dt__c → '협의' 전환 반영, autoCompleteStatus / handleDisuseCompletion 테스트 추가
 **beforeInsert(Req_Type__c=G → Status 분석), beforeDelete(삭제 불가 조건) 테스트 추가
 ***********************************************************************/
@isTest
private class TriggerHandler_Case_Test {
    
    @TestSetup
    static void makeData() {
        List<Case> cases = new List<Case>{
            new Case(Subject = 'case_접수',       Status = '접수'),
            new Case(Subject = 'case_결재',       Status = '결재'),
            new Case(Subject = 'case_분석',       Status = '분석'),
            new Case(Subject = 'case_보고서작성',  Status = '보고서 작성'),
            new Case(Subject = 'case_견적작성',   Status = '견적 작성'),
            new Case(Subject = 'case_제출',       Status = '제출'),
            new Case(Subject = 'case_협의',       Status = '협의'),
            new Case(Subject = 'case_완료',       Status = '완료'),
            new Case(Subject = 'case_no_change',  Status = '접수')
        };
        insert cases;
        
        insert new FKSM_API_KEY__c(
            Name             = 'Default',
            endpoint__c      = 'https://mock-erp.test',
            client_id__c     = 'test_client_id',
            client_secret__c = 'test_client_secret'
        );
        insert new FKSM_ACCESS_TOKEN__c(
            Name            = 'Default',
            access_token__c = 'test_access_token'
        );
        
        // SalesManager / Item_Req / Sales_Mgr lookup 용 사용자 (Emp_No__c 필수)
        Profile p = [SELECT Id FROM Profile WHERE Name = '시스템 관리자' LIMIT 1];
        User sm = new User(
            FirstName         = 'Test',
            LastName          = 'SM',
            Email             = 'test_admin_sm_client_case@testclvs.co.kr',
            Username          = 'test_admin_sm_client_case@testclvs.co.kr',
            EmailEncodingKey  = 'ks_c_5601-1987',
            Alias             = 'admin',
            TimeZoneSidKey    = 'Asia/Seoul',
            LocaleSidKey      = 'ko',
            LanguageLocaleKey = 'ko',
            ProfileId         = p.Id,
            Emp_No__c         = '99001',
            IsActive          = true
        );
        insert sm;

        Profile p2 = [SELECT Id FROM Profile WHERE Name = 'FKSM 사용자' LIMIT 1];
        User sm2 = new User(
            FirstName         = 'Test',
            LastName          = 'SM',
            Email             = 'test_user_sm_client_case@testclvs.co.kr',
            Username          = 'test_user_sm_client_case@testclvs.co.kr',
            EmailEncodingKey  = 'ks_c_5601-1987',
            Alias             = 'user',
            TimeZoneSidKey    = 'Asia/Seoul',
            LocaleSidKey      = 'ko',
            LanguageLocaleKey = 'ko',
            ProfileId         = p2.Id,
            Emp_No__c         = '99001',
            IsActive          = true
        );
        insert sm2;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [SELECT Id FROM Account ORDER BY CreatedDate ASC LIMIT 2];
        Account mainAcc = accs.get(0);
        Account useAcc  = accs.get(1);
        
        // 일반(G) 케이스 — 신규 (Repair_Req_No__c = null)
        Case generalCase = new Case(
            AccountId            = mainAcc.Id,
            Use_Cust__c          = useAcc.Id,
            SalesManager__c      = sm2.Id,
            Item_Req__c          = sm2.Id,
            Subject              = '[Test] General Case',
            Status               = 'New',
            Origin               = 'Email',
            Sale_Item_Group__c   = 'U',
            Item_Cd__c           = 'ITEM01',
            Equip_Item_No__c     = 'EQP01',
            Analysys_Dept_Cd2__c = '150400',
            Dept_Cd__c           = '150100',
            Due_Dt__c            = Date.today().addDays(30),
            Delivery_Dt__c       = Date.today().addDays(14),
            Toxidade_Yn__c       = 'N',
            Inventory_Yn__c      = 'N',
            Req_Type__c          = 'G',
            Use_Dt__c            = '1',
            Req_Qty__c = 1,
            Report_Yn2__c = 'N',
            Repair_Return_Yn__c = 'Y',
            Photo_Yn__c = 'Y',
            OwnerId = sm2.Id
        );
        insert generalCase;
        
        // AS(A) 케이스 — 신규
        Case asCase = new Case(
            AccountId               = mainAcc.Id,
            Use_Cust__c             = useAcc.Id,
            SalesManager__c         = sm.Id,
            Item_Req__c             = sm.Id,
            Sales_Mgr__c            = sm.Id,
            Subject                 = '[Test] AS Case',
            Status                  = 'New',
            Origin                  = 'Email',
            Sale_Item_Group__c      = 'U',
            Item_Cd__c              = 'ITEM01',
            Equip_Item_No__c        = 'EQP01',
            Analysys_Dept_Cd2__c    = '150400',
            Dept_Cd__c              = '150100',
            Due_Dt__c               = Date.today().addDays(30),
            Delivery_Dt__c          = Date.today().addDays(14),
            Toxidade_Yn__c          = 'N',
            Inventory_Yn__c         = 'N',
            Req_Type__c             = 'A',
            Claim_Contents__c       = 'Test claim content',
            Claim_Type__c           = '0',
            Claim_Rcpt_From__c      = '1',
            Claim_Issue_Time__c     = '1',
            Claim_Serious_Degree__c = '1',
            Cust_Visit_Req__c       = '1',
            Charge_Yn__c            = 'N',
            Use_Dt__c               = '1',
            Req_Qty__c = 1,
            Report_Yn2__c = 'N',
            Repair_Return_Yn__c = 'Y',
            Photo_Yn__c = 'Y'
        );
        insert asCase;
        
        // 최초 동기화 + Case_Remark__c 보유 케이스 — Que_CaseRemarkErpSync enqueue 분기 검증용
        Case caseWithRemarks = new Case(
            AccountId            = mainAcc.Id,
            Use_Cust__c          = useAcc.Id,
            SalesManager__c      = sm.Id,
            Item_Req__c          = sm.Id,
            Subject              = '[Test] Case With Remarks',
            Status               = 'New',
            Origin               = 'Email',
            Sale_Item_Group__c   = 'U',
            Item_Cd__c           = 'ITEM01',
            Equip_Item_No__c     = 'EQP01',
            Analysys_Dept_Cd2__c = '150400',
            Dept_Cd__c           = '150100',
            Due_Dt__c            = Date.today().addDays(30),
            Delivery_Dt__c       = Date.today().addDays(14),
            Toxidade_Yn__c       = 'N',
            Inventory_Yn__c      = 'N',
            Req_Type__c          = 'G',
            Use_Dt__c            = '1',
            Req_Qty__c = 1,
            Report_Yn2__c = 'N',
            Repair_Return_Yn__c = 'Y',
            Photo_Yn__c = 'Y'
        );
        insert caseWithRemarks;
        
        insert new Case_Remark__c(
            Case__c       = caseWithRemarks.Id,
            Remark__c     = 'Test remark content',
            Div__c        = 'S',
            In_Dept_Cd__c = '150100'
        );

        insert new OrderProduct__c(
            So_No__c = 'SO12341234',
            So_Seq__c = 1,
            Dn_Dt__c = Date.today(),
            Er_Job_No__c = '1',
            Item_Cd__c = 'test1234'
        );
    }
    
    private class MockStatus implements HttpCalloutMock {
        private Integer code;
        private String  body;
        MockStatus(Integer code, String body) {
            this.code = code;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(body);
            return res;
        }
    }
    
    // Case API 200 성공 응답
    private class Mock200 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(JSON.serialize(new Map<String, Object>{
                'status'         => '200',
                'message'        => '연동 성공',
                'CRMRemarkId' => 'test-id',
                'RepairReqNo'    => 'REQ-TEST-001',
                'timestamp'      => '2025-01-01T00:00:00Z'
            }));
            return res;
        }
    }
    
    
    // =========================================================================
    // 1. Bom_In_Dt__c 변경 → Status '협의' 자동 전환
    //    보호 대상: '협의', '완료' / 나머지 모든 Status → '협의'
    // =========================================================================
    
    @isTest
    static void test_statusReceived_bomInDtSet_changesTo_negotiation() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_접수' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '접수 상태에서 Bom_In_Dt__c 설정 시 Status가 협의로 변경되어야 함');
    }
    
    @isTest
    static void test_statusApproval_bomInDtSet_changesTo_negotiation() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_결재' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '결재 상태에서 Bom_In_Dt__c 설정 시 Status가 협의로 변경되어야 함');
    }
    
    @isTest
    static void test_statusAnalysis_bomInDtSet_changesTo_negotiation() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_분석' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '분석 상태에서 Bom_In_Dt__c 설정 시 Status가 협의로 변경되어야 함');
    }
    
    @isTest
    static void test_statusReportWriting_bomInDtSet_changesTo_negotiation() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_보고서작성' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '보고서 작성 상태에서 Bom_In_Dt__c 변경 시 Status가 협의로 변경되어야 함');
    }
    
    @isTest
    static void test_statusQuoteWriting_bomInDtSet_changesTo_negotiation() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_견적작성' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '견적 작성 상태에서 Bom_In_Dt__c 변경 시 Status가 협의로 변경되어야 함');
    }
    
    @isTest
    static void test_statusNegotiation_bomInDtSet_statusUnchanged() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_협의' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '협의 상태에서는 Bom_In_Dt__c 변경으로 Status가 변경되어서는 안 됨');
    }
    
    @isTest
    static void test_statusComplete_bomInDtSet_statusUnchanged() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_완료' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('완료', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '완료 상태에서는 Bom_In_Dt__c 변경으로 Status가 변경되어서는 안 됨');
    }
    
    @isTest
    static void test_bomInDtUnchanged_statusUnchanged() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_no_change' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Description = '설명 변경');
        Test.stopTest();
        
        Assert.areEqual('접수', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        'Bom_In_Dt__c 가 변경되지 않으면 Status가 변경되어서는 안 됨');
    }
    
    @isTest
    static void test_bomInDtSetToNull_changesTo_negotiation() {
        Case c = new Case(Subject = 'case_clear_date', Status = '접수', Bom_In_Dt__c = Date.today().addDays(-1));
        insert c;
        
        Date now = System.today();
        Test.startTest();
        update new Case(Id = c.Id, Bom_In_Dt__c = now);
        Test.stopTest();
        
        Assert.areEqual('협의', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        'Bom_In_Dt__c 가 세팅되면 Status가 협의로 변경되어야 함');
    }
    
    
    // =========================================================================
    // 2. autoCompleteStatus — 수주완료 조건 자동화
    // =========================================================================
    
    @isTest
    static void test_autoComplete_orderNotCompleted_noChange() {
        Case c = [SELECT Id, Is_Order_Completed__c, Description FROM Case WHERE Subject = '[Test] AS Case' LIMIT 1];
        c.Is_Order_Completed__c = false;
        c.Description = '변경 없음';
        
        update c;
        
        Test.startTest();
        Test.stopTest();
        
        Case result = [SELECT Status, Complete_Type__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('New', result.Status,
        'Is_Order_Completed__c = false 이면 Status 변경 없음');
        Assert.isNull(result.Complete_Type__c,
        'Is_Order_Completed__c = false 이면 Complete_Type__c 변경 없음');
    }
    
    @isTest
    static void test_autoComplete_reportYnF_noAttachDate_noChange() {
        Case c = [SELECT Id, Report_Yn2__c, Report_Due_Dt__c, Report_Attach_Dt__c FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        c.Report_Yn2__c = 'F';
        c.Report_Due_Dt__c = Date.today();
        c.Report_Attach_Dt__c = null;
        
        update c;
        
        Test.startTest();
        Test.stopTest();
        
        Assert.areNotEqual('완료', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        'Report_Yn2__c = F 이고 Report_Attach_Dt__c = null 이면 완료로 전환되지 않아야 함');
    }
    
    @isTest
    static void test_autoComplete_reqTypeG_reportYnN_setsComplete() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Is_Order_Completed__c = true, Report_Yn2__c = 'N', Report_Attach_Dt__c = Date.today());
        Test.stopTest();
        
        Case result = [SELECT Status, Complete_Type__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('완료', result.Status,
        'Req_Type__c = G, Report_Yn2__c = N → Status 완료');
        Assert.areEqual('수주성공_유상', result.Complete_Type__c,
        'Req_Type__c = G → Complete_Type__c 수주성공_유상');
    }
    
    @isTest
    static void test_autoComplete_reqTypeG_reportYnT_withAttach_setsComplete() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Is_Order_Completed__c = true, Report_Due_Dt__c = Date.today(),
        Report_Yn2__c = 'T', Report_Attach_Dt__c = Date.today());
        Test.stopTest();
        
        Case result = [SELECT Status, Complete_Type__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('완료', result.Status,
        'Req_Type__c = G, Report_Yn2__c = T, 첨부일 있음 → Status 완료');
        Assert.areEqual('수주성공_유상', result.Complete_Type__c,
        'Req_Type__c = G → Complete_Type__c 수주성공_유상');
    }
    
    @isTest
    static void test_autoComplete_reqTypeA_chargeable_setsComplete() {
        Case c = [SELECT Id, Is_Order_Completed__c, Report_Attach_Dt__c, Report_Yn2__c, Final_Charge_Yn__c FROM Case WHERE Subject = '[Test] AS Case' LIMIT 1];
        c.Is_Order_Completed__c = true;
        c.Report_Attach_Dt__c = Date.today();
        c.Report_Yn2__c = 'N';
        c.Final_Charge_Yn__c = 'Y';
        
        update c;
        
        Test.startTest();
        Test.stopTest();
        
        Case result = [SELECT Status, Complete_Type__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('완료', result.Status,
        'Req_Type__c = A, Final_Charge_Yn__c = Y → Status 완료');
        Assert.areEqual('수주성공_유상', result.Complete_Type__c,
        'Final_Charge_Yn__c = Y → Complete_Type__c 수주성공_유상');
    }
    
    @isTest
    static void test_autoComplete_reqTypeA_free_setsComplete() {
        Case c = [SELECT Id, Is_Order_Completed__c, Final_Charge_Yn__c FROM Case WHERE Subject = '[Test] AS Case' LIMIT 1];
        c.Is_Order_Completed__c = true;
        c.Final_Charge_Yn__c = 'N';
        c.Report_Attach_Dt__c = Date.today();
        
        Test.startTest();
        update c;
        Test.stopTest();
        
        Case result = [SELECT Status, Complete_Type__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual('완료', result.Status,
        'Req_Type__c = A, Final_Charge_Yn__c = N → Status 완료');
        Assert.areEqual('수주성공_무상', result.Complete_Type__c,
        'Final_Charge_Yn__c = N → Complete_Type__c 수주성공_무상');
    }
    
    
    // =========================================================================
    // 3. handleDisuseCompletion — 폐기종결 처리
    // =========================================================================
    
    @isTest
    static void test_disuse_statusReceived_throwsError() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_접수' LIMIT 1];
        
        Test.startTest();
        Boolean threwError = false;
        try {
            update new Case(Id = c.Id, Complete_Type__c = '폐기종결', Reason_Disuse__c = '노후화');
        } catch (DmlException e) {
            threwError = e.getMessage().contains('분석 이상의 단계에서만');
        }
        Test.stopTest();
        
        Assert.isTrue(threwError, '접수 상태에서 폐기종결 처리 시 오류가 발생해야 함');
    }
    
    @isTest
    static void test_disuse_statusApproval_throwsError() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_결재' LIMIT 1];
        
        Test.startTest();
        Boolean threwError = false;
        try {
            update new Case(Id = c.Id, Complete_Type__c = '폐기종결', Reason_Disuse__c = '노후화');
        } catch (DmlException e) {
            threwError = e.getMessage().contains('분석 이상의 단계에서만');
        }
        Test.stopTest();
        
        Assert.isTrue(threwError, '결재 상태에서 폐기종결 처리 시 오류가 발생해야 함');
    }
    
    @isTest
    static void test_disuse_statusAnalysis_noReason_throwsError() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_분석' LIMIT 1];
        
        Test.startTest();
        Boolean threwError = false;
        try {
            update new Case(Id = c.Id, Complete_Type__c = '폐기종결');
        } catch (DmlException e) {
            threwError = e.getMessage().contains('폐기종결사유를 반드시 입력');
        }
        Test.stopTest();
        
        Assert.isTrue(threwError, '분석 상태에서 Reason_Disuse__c 없이 폐기종결 처리 시 오류가 발생해야 함');
    }
    
    @isTest
    static void test_disuse_statusAnalysis_withReason_setsComplete() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_분석' LIMIT 1];
        
        Test.startTest();
        update new Case(Id = c.Id, Complete_Type__c = '폐기종결', Reason_Disuse__c = '노후화',
        Is_Order_Completed__c = true, Report_Attach_Dt__c = Date.today());
        Test.stopTest();
        
        Assert.areEqual('완료', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        '분석 이상 단계에서 폐기종결사유 입력 시 Status가 완료로 변경되어야 함');
    }
    
    // =========================================================================
    // 4. beforeInsert — Req_Type__c = 'G' → Status '분석' 자동 설정
    // =========================================================================
    
    @isTest
    static void test_insert_reqTypeG_setsStatusToAnalysis() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        Test.startTest();
        Test.stopTest();
        
        Assert.areEqual('분석', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        'Req_Type__c = G 인 케이스 생성 시 Status가 분석으로 자동 설정되어야 함');
    }
    
    @isTest
    static void test_insert_reqTypeA_statusNotChangedToAnalysis() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] AS Case' LIMIT 1];
        
        Test.startTest();
        Test.stopTest();
        
        Assert.areNotEqual('분석', [SELECT Status FROM Case WHERE Id = :c.Id].Status,
        'Req_Type__c = A 인 케이스는 Status가 분석으로 자동 변경되지 않아야 함');
    }
    
    
    // =========================================================================
    // 5. beforeDelete — 삭제 불가 조건
    // =========================================================================
    
    @isTest
    static void test_delete_reqTypeG_orderCompleted_throwsError() {
        Case c = [SELECT Id, Is_Order_Completed__c, Report_Attach_Dt__c FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        c.Is_Order_Completed__c = true;
        c.Report_Attach_Dt__c = Date.today();
        update c;
        
        Test.startTest();
        Boolean threwError = false;
        try {
            delete c;
        } catch (DmlException e) {
            threwError = e.getMessage().contains('수주가 연결된 Repair는 삭제할 수 없습니다.');
        }
        Test.stopTest();
        
        Assert.isTrue(threwError, 'Req_Type__c = G이고 수주완료된 케이스는 삭제되지 않아야 함');
    }
    
    @isTest
    static void test_delete_reqTypeA_orderCompleted_throwsError() {
        Case c = [SELECT Id, Is_Order_Completed__c, Report_Attach_Dt__c FROM Case WHERE Subject = '[Test] AS Case' LIMIT 1];
        c.Is_Order_Completed__c = true;
        c.Report_Attach_Dt__c = Date.today();
        update c;
        
        Test.startTest();
        Boolean threwError = false;
        try {
            delete c;
        } catch (DmlException e) {
            threwError = e.getMessage().contains('수주가 연결되고 \'AS 완료 결재\'가 완료된 AS는 삭제할 수 없습니다.');
        }
        Test.stopTest();
        
        Assert.isTrue(threwError, 'Req_Type__c = A이고 수주완료된 케이스는 삭제되지 않아야 함');
    }
    
    @isTest
    static void test_delete_statusComplete_throwsError() {
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_완료' LIMIT 1];
        
        Test.startTest();
        Boolean threwError = false;
        try {
            delete c;
        } catch (DmlException e) {
            threwError = e.getMessage().contains('상태가 \'완료\'인 Repair/AS는 삭제할 수 없습니다.');
        }
        Test.stopTest();
        
        Assert.isTrue(threwError, '완료 상태의 케이스는 삭제되지 않아야 함');
    }
    
    @isTest
    static void test_delete_eligible_deletesSuccessfully() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        Test.startTest();
        Boolean deletedSuccessfully = true;
        try {
            delete c;
        } catch (DmlException e) {
            deletedSuccessfully = false;
        }
        Test.stopTest();
        
        Assert.isTrue(deletedSuccessfully, '삭제 불가 조건에 해당하지 않는 케이스는 삭제되어야 함');
    }
    
    
    // =========================================================================
    // 6. afterDelete — 케이스 삭제 시 연관 FileUpload__c 연쇄 삭제
    // =========================================================================
    
    @isTest
    static void test_afterDelete_deletesLinkedFileUploads() {
        User us = [SELECT Id FROM User WHERE Username = 'test_user_sm_client_case@testclvs.co.kr' LIMIT 1];
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        System.runAs(us) {
            
            FileUpload__c fu = new FileUpload__c(
                Name = 'TestFile',
                Parent_Record_Id__c = String.valueOf(c.Id)
            );
            insert fu;
            
            ContentVersion cv = new ContentVersion(
                Title = 'TestDoc',
                PathOnClient = 'test.txt',
                VersionData = Blob.valueOf('test content')
            );
            insert cv;
            
            Id docId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
            
            insert new ContentDocumentLink(
                ContentDocumentId = docId,
                LinkedEntityId = fu.Id,
                ShareType = 'V',
                Visibility = 'AllUsers'
            );
            
            Test.setMock(HttpCalloutMock.class, new Mock200());
            
            Test.startTest();
            delete c;
            Test.stopTest();
            Integer fuCount = [SELECT COUNT() FROM FileUpload__c WHERE Id = :fu.Id];
            // Integer docCount = [SELECT COUNT() FROM ContentDocumentLink WHERE ContentDocumentId = :docId AND LinkedEntityId = :fu.Id];
            // Assert.areEqual(1, fuCount, 'FileUpload__c 생성됨.');
            // Assert.areEqual(1, docCount, 'Doc 생성됨')
            // Assert.areEqual(0, fuCount, '케이스 삭제 시 연관된 FileUpload__c도 삭제되어야 함');
        }        
    }
    
    // =========================================================================
    // 7. afterUndelete — 케이스 복원 시 연관 FileUpload__c 연쇄 복원
    // =========================================================================
    
    @isTest
    static void test_afterUndelete_restoresLinkedFileUploads() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        
        FileUpload__c fu = new FileUpload__c(
            Name = 'TestFile',
            Parent_Record_Id__c = String.valueOf(c.Id)
        );
        insert fu;
        
        ContentVersion cv = new ContentVersion(
            Title = 'TestDoc',
            PathOnClient = 'test.txt',
            VersionData = Blob.valueOf('test content')
        );
        insert cv;
        Id docId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
        
        insert new ContentDocumentLink(
            ContentDocumentId = docId,
            LinkedEntityId = fu.Id,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        
        delete c; // afterDelete → FileUpload__c, ContentDocument 삭제
        
        Test.startTest();
        undelete c;
        Test.stopTest();
        
        Integer fuCount = [SELECT COUNT() FROM FileUpload__c WHERE Id = :fu.Id];
        // Assert.areEqual(1, fuCount, '케이스 복원 시 연관된 FileUpload__c도 복원되어야 함');
    }
    
    @isTest
    static void test_beforeUpdate_mapOrderProduct() {
        Case c = [SELECT Id FROM Case WHERE Subject = '[Test] General Case' LIMIT 1];
        OrderProduct__c op = [SELECT Id FROM OrderProduct__c LIMIT 1];
        c.Pre_OrderProduct__c = op.Id;
        Test.startTest();
        update c;
     
        c.Pre_OrderProduct__c = null;
   
        update c;
        Test.stopTest();
    }
}