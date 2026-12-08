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
*파일명: Que_QuoteLineItemDeleteSync_Test
*작성자: HN
*생성일자: 2026-06-18
*파일설명: Que_QuoteLineItemDeleteSync 테스트 클래스
*주요기능:
*          1. 성공 케이스 (HTTP 200) - 로그 생성 검증
*          2. 실패 케이스 (HTTP 500) - Undelete + 로그 생성 검증
*          3. 예외 케이스 - Undelete + 로그 생성 검증
*          4. payload 없는 경우 조기 종료 검증
*          5. CRMIFFlag 'D' 포함 검증
*          6. 벌크 케이스 (200건)

*수정일자 :
*수정자 :
*수정사항:
***********************************************************************/
@isTest
private class Que_QuoteLineItemDeleteSync_Test {

    private static final Id PRICEBOOK_ID = Test.getStandardPricebookId();

    // ─── HTTP Mock 클래스 ─────────────────────────────────────────────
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

    private class Mock400 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(400);
            res.setBody('Bad Request');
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
            access_token__c = 'test-token'
        );
        insert token;

        Product2 product = new Product2(
            Name = '[Test] Product',
            ProductCode = 'P-TEST',
            Product_Code__c = 'P-TEST',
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
            Cust_Cd__c = '99998',
            Vat_Type__c = 'J',
            Pay_Unit__c = 'A',
            Pay_Cond_Cd__c = '0',
            Road_Addr__c = '서울시 테스트로 1',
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

    // ─── 헬퍼: 삭제된 QueueLineItem payload 빌드 ────────────────────
    private static List<Map<String, Object>> buildTestPayload(Id qliId, Id oppId) {
        Map<String, Object> item = new Map<String, Object>();
        item.put('CoCd', '1000');
        item.put('CRMIFFlag', 'D');
        item.put('QuoteLineItemID', qliId);
        item.put('QuoteLineItemSeq', 1);
        item.put('OpportunityID', oppId);
        return new List<Map<String, Object>>{ item };
    }

    // ─── 테스트 케이스 ───────────────────────────────────────────────

    @isTest
    static void testSuccess() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem LIMIT 1];

        List<Map<String, Object>> payload = buildTestPayload(qli.Id, opp.Id);
        List<Id> deletedIds = new List<Id>{ qli.Id };

        delete qli;

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size(), '로그 1건 생성');
        Assert.areEqual('Success', logs[0].Status__c, 'HTTP 200 성공 로그');
    }

    @isTest
    static void testSuccessDoesNotUndelete() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem LIMIT 1];

        List<Map<String, Object>> payload = buildTestPayload(qli.Id, opp.Id);
        List<Id> deletedIds = new List<Id>{ qli.Id };

        delete qli;

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<QuoteLineItem> restored = [SELECT Id, IsDeleted FROM QuoteLineItem WHERE Id = :qli.Id ALL ROWS];
        Assert.areEqual(true, restored[0].IsDeleted, '성공 시 복원되지 않아야 함');
    }

    @isTest
    static void testFailureUndeletesRecord() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem LIMIT 1];

        List<Map<String, Object>> payload = buildTestPayload(qli.Id, opp.Id);
        List<Id> deletedIds = new List<Id>{ qli.Id };

        delete qli;

        Test.setMock(HttpCalloutMock.class, new Mock500());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, 'HTTP 500 에러 로그');

        List<QuoteLineItem> restored = [SELECT Id FROM QuoteLineItem WHERE Id = :qli.Id];
        Assert.areEqual(1, restored.size(), '실패 시 레코드가 복원되어야 함');
    }

    @isTest
    static void testFailure400UndeletesRecord() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem LIMIT 1];

        List<Map<String, Object>> payload = buildTestPayload(qli.Id, opp.Id);
        List<Id> deletedIds = new List<Id>{ qli.Id };

        delete qli;

        Test.setMock(HttpCalloutMock.class, new Mock400());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<QuoteLineItem> restored = [SELECT Id FROM QuoteLineItem WHERE Id = :qli.Id];
        Assert.areEqual(1, restored.size(), '400 실패 시 레코드가 복원되어야 함');
    }

    @isTest
    static void testExceptionUndeletesRecord() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem LIMIT 1];

        List<Map<String, Object>> payload = buildTestPayload(qli.Id, opp.Id);
        List<Id> deletedIds = new List<Id>{ qli.Id };

        delete qli;

        Test.setMock(HttpCalloutMock.class, new MockThrow());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Error', logs[0].Status__c, '예외 에러 로그');

        List<QuoteLineItem> restored = [SELECT Id FROM QuoteLineItem WHERE Id = :qli.Id];
        Assert.areEqual(1, restored.size(), '예외 발생 시 레코드가 복원되어야 함');
    }

    @isTest
    static void testEmptyPayloadSkips() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id },
            new List<Map<String, Object>>(),
            new List<Id>(),
            UserInfo.getUserId()
        ));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(0, logs.size(), 'payload 없으면 로그 미생성');
    }

    @isTest
    static void testCRMIFFlagD() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        QuoteLineItem qli = [SELECT Id FROM QuoteLineItem LIMIT 1];

        List<Map<String, Object>> payload = buildTestPayload(qli.Id, opp.Id);
        List<Id> deletedIds = new List<Id>{ qli.Id };

        delete qli;

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, RequestBody__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.isTrue(logs[0].RequestBody__c.contains('"CRMIFFlag":"D"'), 'CRMIFFlag 값이 D여야 함');
    }

    @isTest
    static void testBulk() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        Quote q = [SELECT Id FROM Quote LIMIT 1];
        Product2 product = [SELECT Id FROM Product2 LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE Product2Id = :product.Id LIMIT 1];

        List<QuoteLineItem> qlis = new List<QuoteLineItem>();
        for (Integer i = 0; i < 200; i++) {
            qlis.add(new QuoteLineItem(
                QuoteId = q.Id,
                Product2Id = product.Id,
                PricebookEntryId = pbe.Id,
                UnitPrice = 10000,
                Quantity = 1,
                Is_ERP_Synced__c = true
            ));
        }
        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        insert qlis;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        List<Map<String, Object>> payload = new List<Map<String, Object>>();
        List<Id> deletedIds = new List<Id>();
        for (QuoteLineItem qli : qlis) {
            payload.addAll(buildTestPayload(qli.Id, opp.Id));
            deletedIds.add(qli.Id);
        }

        TriggerHandler.bypass('TriggerHandler_QuoteLineItem');
        delete qlis;
        TriggerHandler.clearBypass('TriggerHandler_QuoteLineItem');

        Test.setMock(HttpCalloutMock.class, new Mock200());
        Test.startTest();
        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            new Set<Id>{ opp.Id }, payload, deletedIds, UserInfo.getUserId()
        ));
        Test.stopTest();

        List<Log__c> logs = [SELECT Id, Status__c FROM Log__c WHERE ClassName__c = :Que_QuoteLineItemDeleteSync.CLASSNAME];
        Assert.areEqual(1, logs.size());
        Assert.areEqual('Success', logs[0].Status__c, '200건 벌크 성공');
    }
}