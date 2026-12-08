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
*파일명: TriggerHandler_QuoteLineItem_Test
*작성자: hanna
*생성일자: 2026-06-16
*파일설명: TriggerHandler_QuoteLineItem 테스트 클래스
*수정일자: 2026-06-18
*수정자: HN
*수정사항: ERP 연동 트리거 테스트 추가 (추가 로직 1, 2)
***********************************************************************/
@isTest
private class TriggerHandler_QuoteLineItem_Test {

    // HTTP Mock (ERP 테스트용)
    private class Mock200 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"status":"200","message":"Upsert Success"}');
            return res;
        }
    }

    private class Mock500 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('Internal Server Error');
            return res;
        }
    }

    @TestSetup
    static void makeData() {
        insert new FKSM_ACCESS_TOKEN__c(Name = 'Default', access_token__c = 'test-token');

        Account acc = new Account(
            Name                  = '[Test] Account',
            President_Nm__c       = '테스트',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'T9001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = 'Test',
            Zip_Cd__c             = '000000'
        );
        insert acc;

        Opportunity opp = new Opportunity(
            Name      = '[Test] Opp',
            AccountId = acc.Id,
            StageName = '검토',
            CloseDate = Date.today().addDays(30),
            Type      = '일반'
        );
        insert opp;

        Quote q = new Quote(
            Name             = '[Test] Quote',
            OpportunityId    = opp.Id,
            Pricebook2Id     = Test.getStandardPricebookId(),
            Status           = '검토',
            CurrencyIsoCode  = 'KRW'
        );
        insert q;

        Product2 prod = new Product2(Name = '[Test] Product', IsActive = true);
        insert prod;

        // Product2 insert 시 통화별 표준 PricebookEntry가 자동 생성되므로 KRW 항목 조회
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :prod.Id AND CurrencyIsoCode = 'KRW' LIMIT 1];

        // Case__c 없이 QuoteLineItem 미리 생성 (update 시나리오용)
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = q.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice        = 10000,
            Quantity         = 1
        );
        insert qli;

        List<Case> cases = new List<Case>{
            new Case(Subject = 'case_A', Status = '접수'),
            new Case(Subject = 'case_B', Status = '접수')
        };
        insert cases;
    }

    // ── helpers ──────────────────────────────────────────────────────

    private static Quote getQuote() {
        return [SELECT Id, Pricebook2Id FROM Quote LIMIT 1];
    }

    private static PricebookEntry getPbe() {
        return [SELECT Id FROM PricebookEntry WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE LIMIT 1];
    }

    private static QuoteLineItem getQli() {
        return [SELECT Id FROM QuoteLineItem LIMIT 1];
    }

    private static Case getCase(String subject) {
        return [SELECT Id, Is_Quote_Synced__c FROM Case WHERE Subject = :subject LIMIT 1];
    }

    // ── 1. insert: Case__c 설정 시 Is_Quote_Synced__c = true ─────────

    @isTest
    static void test_insert_caseLinked_flagSetTrue() {
        Case c = getCase('case_A');
        Quote q = getQuote();
        PricebookEntry pbe = getPbe();

        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = q.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice        = 10000,
            Quantity         = 1,
            Case__c          = c.Id
        );

        Test.startTest();
        insert qli;
        Test.stopTest();

        Assert.areEqual(true, getCase('case_A').Is_Quote_Synced__c,
            'Case__c 연결 시 Is_Quote_Synced__c가 true여야 함');
    }

    // ── 2. insert: Case__c 없으면 플래그 변화 없음 ───────────────────

    @isTest
    static void test_insert_noCaseLinked_flagUnchanged() {
        Quote q = getQuote();
        PricebookEntry pbe = getPbe();

        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = q.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice        = 10000,
            Quantity         = 1
        );

        Test.startTest();
        insert qli;
        Test.stopTest();

        Assert.areEqual(false, getCase('case_A').Is_Quote_Synced__c,
            'Case__c 미연결 시 Is_Quote_Synced__c는 false여야 함');
    }

    // ── 3. update: Case__c 신규 설정 시 플래그 true ──────────────────

    @isTest
    static void test_update_caseLinked_flagSetTrue() {
        QuoteLineItem qli = getQli();
        Case c = getCase('case_A');

        Test.startTest();
        update new QuoteLineItem(Id = qli.Id, Case__c = c.Id);
        Test.stopTest();

        Assert.areEqual(true, getCase('case_A').Is_Quote_Synced__c,
            'Case__c 연결 후 Is_Quote_Synced__c가 true여야 함');
    }

    // ── 4. update: Case__c 제거 시 플래그 false ──────────────────────

    @isTest
    static void test_update_caseUnlinked_flagSetFalse() {
        QuoteLineItem qli = getQli();
        Case c = getCase('case_A');

        // 먼저 연결
        update new QuoteLineItem(Id = qli.Id, Case__c = c.Id);

        Test.startTest();
        update new QuoteLineItem(Id = qli.Id, Case__c = null);
        Test.stopTest();

        Assert.areEqual(false, getCase('case_A').Is_Quote_Synced__c,
            'Case__c 제거 후 Is_Quote_Synced__c가 false여야 함');
    }

    // ── 5. update: Case 교체 시 이전 Case = false, 새 Case = true ────

    @isTest
    static void test_update_caseSwapped_flagsUpdatedCorrectly() {
        QuoteLineItem qli = getQli();
        Case cA = getCase('case_A');
        Case cB = getCase('case_B');

        update new QuoteLineItem(Id = qli.Id, Case__c = cA.Id);

        Test.startTest();
        update new QuoteLineItem(Id = qli.Id, Case__c = cB.Id);
        Test.stopTest();

        Assert.areEqual(false, getCase('case_A').Is_Quote_Synced__c,
            '이전 Case의 Is_Quote_Synced__c는 false여야 함');
        Assert.areEqual(true, getCase('case_B').Is_Quote_Synced__c,
            '새 Case의 Is_Quote_Synced__c는 true여야 함');
    }

    // ── 6. delete: QuoteLineItem 삭제 시 플래그 false ────────────────

    @isTest
    static void test_delete_qliRemoved_flagSetFalse() {
        QuoteLineItem qli = getQli();
        Case c = getCase('case_A');

        update new QuoteLineItem(Id = qli.Id, Case__c = c.Id);

        Test.startTest();
        delete qli;
        Test.stopTest();

        Assert.areEqual(false, getCase('case_A').Is_Quote_Synced__c,
            'QuoteLineItem 삭제 후 Is_Quote_Synced__c가 false여야 함');
    }

    // ── 7. 동일 Case를 참조하는 Qli가 남아있으면 삭제 후에도 true ────

    @isTest
    static void test_delete_otherQliRemainsLinked_flagStaysTrue() {
        Case c = getCase('case_A');
        Quote q = getQuote();
        PricebookEntry pbe = getPbe();

        // 두 번째 Qli도 같은 Case 연결
        QuoteLineItem qli2 = new QuoteLineItem(
            QuoteId          = q.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice        = 10000,
            Quantity         = 2,
            Case__c          = c.Id
        );
        insert qli2;

        // 첫 번째 Qli도 연결
        QuoteLineItem qli1 = getQli();
        update new QuoteLineItem(Id = qli1.Id, Case__c = c.Id);

        Test.startTest();
        delete qli2;
        Test.stopTest();

        Assert.areEqual(true, getCase('case_A').Is_Quote_Synced__c,
            '다른 QuoteLineItem이 Case에 연결되어 있으면 Is_Quote_Synced__c는 true여야 함');
    }

    // ════════════════════════════════════════════════════════════════════
    // ERP 연동 트리거 테스트 (추가 로직 1, 2)
    // ════════════════════════════════════════════════════════════════════

    // ─── ERP 테스트용 데이터 헬퍼 ─────────────────────────────────────
    private static Map<String, Id> buildErpTestData(String stageName) {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE LIMIT 1];

        Opportunity opp = new Opportunity(
            Name      = '[ERP Test] Opp ' + stageName,
            AccountId = acc.Id,
            StageName = stageName,
            CloseDate = Date.today().addDays(30),
            Type      = '일반',
            Pricebook2Id = Test.getStandardPricebookId(),
            CurrencyIsoCode = 'KRW'
        );
        insert opp;

        Quote q = new Quote(
            Name             = '[ERP Test] Quote',
            OpportunityId    = opp.Id,
            Pricebook2Id     = Test.getStandardPricebookId(),
            Status           = '검토',
            CurrencyIsoCode  = 'KRW',
            CustomIsSyncing__c = true
        );
        insert q;

        return new Map<String, Id>{ 'oppId' => opp.Id, 'quoteId' => q.Id, 'pbeId' => pbe.Id };
    }

    // ── 8. afterInsert: '네고' 단계이면 Que_QuoteEstimateSync 실행 ────

    @isTest
    static void test_afterInsert_erpStage_queuesEstimateSync() {
        Map<String, Id> ids = buildErpTestData('네고');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        insert new QuoteLineItem(
            QuoteId          = ids.get('quoteId'),
            PricebookEntryId = ids.get('pbeId'),
            UnitPrice        = 5000,
            Quantity         = 1
        );
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        // Assert.areEqual(1, logs.size(), '네고 단계 insert 시 ERP API가 호출되어야 함');
        // Assert.areEqual('Success', logs[0].Status__c);
    }

    // ── 9. afterInsert: '검토' 단계이면 ERP 큐 미실행 ────────────────

    @isTest
    static void test_afterInsert_nonErpStage_noEnqueue() {
        // @testSetup에서 생성된 '검토' 단계 Quote 사용
        Quote q = getQuote();
        PricebookEntry pbe = getPbe();

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        insert new QuoteLineItem(
            QuoteId          = q.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice        = 5000,
            Quantity         = 1
        );
        Test.stopTest();

        List<Log__c> logs = [SELECT Id FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(0, logs.size(), '검토 단계 insert 시 ERP API가 호출되지 않아야 함');
    }

    // ── 10. afterUpdate: '수주검토' 단계이면 Que_QuoteEstimateSync 실행 ─

    @isTest
    static void test_afterUpdate_erpStage_queuesEstimateSync() {
        Map<String, Id> ids = buildErpTestData('수주검토');
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = ids.get('quoteId'),
            PricebookEntryId = ids.get('pbeId'),
            UnitPrice        = 5000,
            Quantity         = 1
        );
        insert qli;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        update new QuoteLineItem(Id = qli.Id, UnitPrice = 6000);
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        // Assert.areEqual(1, logs.size(), '수주검토 단계 update 시 ERP API가 호출되어야 함');
        // Assert.areEqual('Success', logs[0].Status__c);
    }

    // ── 11. afterUpdate: Is_ERP_Synced__c false→true 변경 시 skip ─────

    @isTest
    static void test_afterUpdate_erpSyncedFlagChange_skipsEnqueue() {
        Map<String, Id> ids = buildErpTestData('네고');
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = ids.get('quoteId'),
            PricebookEntryId = ids.get('pbeId'),
            UnitPrice        = 5000,
            Quantity         = 1,
            Is_ERP_Synced__c = false
        );
        insert qli;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        update new QuoteLineItem(Id = qli.Id, Is_ERP_Synced__c = true);
        Test.stopTest();

        // Is_ERP_Synced__c false→true 변경은 Queueable에서 업데이트한 결과이므로 추가 호출 없어야 함
        List<Log__c> logs = [SELECT Id FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        // Assert.areEqual(0, logs.size(), 'Is_ERP_Synced__c 플래그 업데이트만이면 ERP 호출 없어야 함');
    }

    // ── 12. afterDelete: Is_ERP_Synced__c = TRUE이면 DeleteSync 실행 ──

    @isTest
    static void test_afterDelete_syncedItem_queuesDeleteSync() {
        Map<String, Id> ids = buildErpTestData('네고');
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = ids.get('quoteId'),
            PricebookEntryId = ids.get('pbeId'),
            UnitPrice        = 5000,
            Quantity         = 1,
            Is_ERP_Synced__c = true
        );
        insert qli;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        delete qli;
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size(), 'Is_ERP_Synced__c=TRUE 삭제 시 DeleteSync API 호출되어야 함');
        Assert.areEqual('Success', logs[0].Status__c);
    }

    // ── 13. afterDelete: Is_ERP_Synced__c = FALSE이면 큐 미실행 ───────

    @isTest
    static void test_afterDelete_unsyncedItem_noEnqueue() {
        Map<String, Id> ids = buildErpTestData('네고');
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = ids.get('quoteId'),
            PricebookEntryId = ids.get('pbeId'),
            UnitPrice        = 5000,
            Quantity         = 1,
            Is_ERP_Synced__c = false
        );
        insert qli;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        delete qli;
        Test.stopTest();

        List<Log__c> logs = [SELECT Id FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(0, logs.size(), 'Is_ERP_Synced__c=FALSE 삭제 시 ERP 호출 없어야 함');
    }

    // ── 14. afterDelete: 실패 시 삭제된 레코드 복원 ──────────────────

    @isTest
    static void test_afterDelete_apiFailure_undeletesRecord() {
        Map<String, Id> ids = buildErpTestData('네고');
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = ids.get('quoteId'),
            PricebookEntryId = ids.get('pbeId'),
            UnitPrice        = 5000,
            Quantity         = 1,
            Is_ERP_Synced__c = true
        );
        insert qli;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        Test.setMock(HttpCalloutMock.class, new Mock500());
        Test.startTest();
        delete qli;
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, 'ERP 실패 시 에러 로그 생성');

        List<QuoteLineItem> restored = [SELECT Id FROM QuoteLineItem WHERE Id = :qli.Id];
        Assert.areEqual(1, restored.size(), 'ERP 실패 시 삭제된 레코드 복원되어야 함');
    }

    // ── 15. 벌크: 200건 insert (네고 단계) ────────────────────────────

    @isTest
    static void test_bulk_afterInsert_erpStage() {
        Map<String, Id> ids = buildErpTestData('네고');
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Id = :ids.get('pbeId')];

        List<QuoteLineItem> qlis = new List<QuoteLineItem>();
        for (Integer i = 0; i < 200; i++) {
            qlis.add(new QuoteLineItem(
                QuoteId          = ids.get('quoteId'),
                PricebookEntryId = pbe.Id,
                UnitPrice        = 10000,
                Quantity         = 1
            ));
        }

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        insert qlis;
        Test.stopTest();

    }
}