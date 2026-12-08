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
*파일명: Que_QuoteEstimateSync_Test
*작성자: HN
*생성일자: 2026-06-17
*파일설명: Que_QuoteEstimateSync 테스트 클래스
*주요기능:
*          1. 성공 케이스 (HTTP 200)
*          2. QuoteLineItem 없는 경우 조기 종료
*          3. HTTP 오류 케이스 (400, 401, 4xx, 500)
*          4. 예외 케이스
*          5. QuoteSyncYn 'Y'/'N' 매핑 검증
*          6. 벌크 케이스 (200건)
*          7. CRMIFFlag 'C' 포함 검증
*          8. 성공 시 Is_ERP_Synced__c = TRUE 업데이트 검증

*수정일자 : 2026-06-18
*수정자 : HN
*수정사항: CRMIFFlag, Is_ERP_Synced__c 업데이트 테스트 추가
***********************************************************************/
@isTest
private class Que_QuoteEstimateSync_Test {

    private static final Id PRICEBOOK_ID = Test.getStandardPricebookId();

    // ─── HTTP Mock 클래스 ─────────────────────────────────────────────
    private class Mock200 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"result":"ok"}');
            return res;
        }
    }

    private class Mock400 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(400);
            res.setBody('Bad Request');
            return res;
        }
    }

    private class Mock401 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(401);
            res.setBody('Unauthorized');
            return res;
        }
    }

    private class Mock403 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(403);
            res.setBody('Forbidden');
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

    private class MockThrow implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            throw new CalloutException('Connection refused');
        }
    }

    // ─── 테스트 데이터 셋업 ──────────────────────────────────────────
    @testSetup
    static void setup() {
        FKSM_ACCESS_TOKEN__c token = new FKSM_ACCESS_TOKEN__c(
            Name = 'Default',
            access_token__c = 'test-access-token'
        );
        insert token;

        Product2 product = new Product2(
            Name = '[Test] Product',
            ProductCode = '[Test] ProductCode',
            Product_Code__c = 'P12345',
            Is_Basic__c = true
        );
        insert product;

        PricebookEntry pbe = [
            SELECT Id FROM PricebookEntry
            WHERE Product2Id = :product.Id AND Pricebook2Id = :PRICEBOOK_ID AND CurrencyIsoCode = 'KRW'
            LIMIT 1
        ];

        Account acc = new Account(
            Name = '[Test] Account',
            Phone = '02-1234-1234',
            President_Nm__c = '테스트',
            Cust_Div__c = 'C',
            Biz_Type__c = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c = '테',
            Cust_Cat__c = '1',
            Region_Cd__c = '00',
            Cust_Cd__c = '99999',
            Vat_Type__c = 'J',
            Pay_Unit__c = 'A',
            Pay_Cond_Cd__c = '0',
            Road_Addr__c = '서울시 강남구 테스트로 123',
            Zip_Cd__c = '12345'
        );
        insert acc;

        Opportunity opp = new Opportunity(
            AccountId = acc.Id,
            Name = '[Test] Opportunity',
            StageName = '네고',
            CloseDate = Date.today(),
            Type = '일반',
            Pricebook2Id = PRICEBOOK_ID,
            CurrencyIsoCode = 'KRW'
        );
        insert opp;

        Quote q = new Quote(
            Name = '[Test] Quote',
            OpportunityId = opp.Id,
            Pricebook2Id = PRICEBOOK_ID,
            CurrencyIsoCode = 'KRW',
            Status = 'Draft',
            CustomIsSyncing__c = true
        );
        insert q;

        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id,
            Product2Id = product.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice = 8000,
            Quantity = 2,
            Unit_Price__c = 8000,
            List_Price__c = 10000,
            Total_Price__c = 16000
        );
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        insert qli;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');
    }

    // ─── 테스트 케이스 ───────────────────────────────────────────────

    @isTest
    static void testSuccess() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size(), '로그 1건 생성');
        Assert.areEqual('Success', logs[0].Status__c, 'HTTP 200 성공 로그');
    }

    @isTest
    static void testNoLineItems() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Opportunity emptyOpp = new Opportunity(
            AccountId = acc.Id,
            Name = '[Test] Empty Opp',
            StageName = '네고',
            CloseDate = Date.today(),
            Type = '일반',
            Pricebook2Id = PRICEBOOK_ID,
            CurrencyIsoCode = 'KRW'
        );
        insert emptyOpp;

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ emptyOpp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(0, logs.size(), 'QuoteLineItem 없으면 로그 미생성');
    }

    @isTest
    static void testError400() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock400());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, 'HTTP 400 에러 로그');
    }

    @isTest
    static void testError401() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock401());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, 'HTTP 401 에러 로그');
    }

    @isTest
    static void testError4xx() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock403());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, 'HTTP 4xx 에러 로그');
    }

    @isTest
    static void testError500() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock500());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, 'HTTP 500 에러 로그');
    }

    @isTest
    static void testException() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new MockThrow());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, '예외 에러 로그');
    }

    @isTest
    static void testQuoteSyncYnTrue() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, RequestBody__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.isTrue(logs[0].RequestBody__c.contains('"QuoteSyncYn":"Y"'), 'CustomIsSyncing__c=true → QuoteSyncYn=Y');
    }

    @isTest
    static void testQuoteSyncYnFalse() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];
        q.CustomIsSyncing__c = false;
        update q;

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, RequestBody__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.isTrue(logs[0].RequestBody__c.contains('"QuoteSyncYn":"N"'), 'CustomIsSyncing__c=false → QuoteSyncYn=N');
    }

    @isTest
    static void testCRMIFFlagC() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, RequestBody__c FROM Log__c WHERE ClassName__c = :Que_QuoteEstimateSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.isTrue(logs[0].RequestBody__c.contains('"CRMIFFlag":"C"'), 'CRMIFFlag 값이 C여야 함');
    }

    @isTest
    static void testIsERPSyncedUpdatedOnSuccess() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id, Is_ERP_Synced__c FROM QuoteLineItem LIMIT 1];
        Assert.areEqual(false, qli.Is_ERP_Synced__c, '초기값은 false여야 함');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        QuoteLineItem updated = [SELECT Id, Is_ERP_Synced__c FROM QuoteLineItem LIMIT 1];
        Assert.areEqual(true, updated.Is_ERP_Synced__c, '성공(200) 시 Is_ERP_Synced__c가 true여야 함');
    }

    @isTest
    static void testIsERPSyncedNotUpdatedOnError() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock500());
        Test.startTest();
        System.enqueueJob(new Que_QuoteEstimateSync(new Set<Id>{ opp.Id }));
        Test.stopTest();

        QuoteLineItem qli = [SELECT Id, Is_ERP_Synced__c FROM QuoteLineItem LIMIT 1];
        Assert.areEqual(false, qli.Is_ERP_Synced__c, '실패 시 Is_ERP_Synced__c는 false 유지여야 함');
    }


}