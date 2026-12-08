@isTest
private class Ctr_CopyQuoteToOpportunity_Test {

    @testSetup
    static void setup() {
        Account acc = new Account(
            Name = '[Test] Account',
            President_Nm__c = '테스트',
            Cust_Div__c = 'C',
            Biz_Type__c = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c = '테',
            Cust_Cat__c = '1',
            Region_Cd__c = '00',
            Cust_Cd__c = '10000',
            Vat_Type__c = 'J',
            Pay_Unit__c = 'A',
            Pay_Cond_Cd__c = '0',
            Road_Addr__c = '서울시 강남구 테스트로 123',
            Zip_Cd__c = '12345'
        );
        insert acc;

        Product2 product = new Product2(
            Name = '[Test] Product',
            ProductCode = 'TEST001',
            Product_Code__c = 'P99999',
            Is_Basic__c = true
        );
        insert product;

        Id pricebookId = Test.getStandardPricebookId();
        List<PricebookEntry> existingPbes = [
            SELECT Id FROM PricebookEntry
            WHERE Pricebook2Id = :pricebookId AND Product2Id = :product.Id AND IsActive = TRUE
            LIMIT 1
        ];
        PricebookEntry pbe;
        if (existingPbes.isEmpty()) {
            pbe = new PricebookEntry(
                Pricebook2Id = pricebookId,
                Product2Id = product.Id,
                UnitPrice = 10000,
                IsActive = true,
                CurrencyIsoCode = 'KRW'
            );
            insert pbe;
        } else {
            pbe = existingPbes[0];
        }

        Opportunity opp = new Opportunity(
            AccountId = acc.Id,
            Name = '[Test] Opportunity',
            StageName = '검토',
            CloseDate = Date.today().addDays(30),
            Pricebook2Id = pricebookId,
            CurrencyIsoCode = 'KRW',
            Type = '일반'
        );
        insert opp;

        Quote quote = new Quote(
            Name = '[Test] Quote',
            OpportunityId = opp.Id,
            Pricebook2Id = pricebookId,
            CurrencyIsoCode = 'KRW',
            Quote_Received_Date__c = Date.today(),
            Est_Reg_Dt__c = Date.today().addDays(7),
            Currency__c = 'USD',
            Last_Applied_Exchange_Rate__c = '1300'
        );
        insert quote;

        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = quote.Id,
            Product2Id = product.Id,
            PricebookEntryId = pbe.Id,
            UnitPrice = 10000,
            Quantity = 1
        );
        insert qli;

        QuoteLineDetail__c qld = new QuoteLineDetail__c(
            QuoteLineItem__c = qli.Id,
            Quantity__c = 1,
            Unit_Price__c = 10000,
            Detail_Product_Code__c = 'TEST-DETAIL-001',
            Detail_Name__c = '[Test] Detail'
        );
        insert qld;
    }

    // checkSyncing: SyncedQuote__c 없는 경우 → null 반환
    @isTest
    static void testCheckSyncing_NoSyncedQuote() {
        Quote quote = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Map<String, String> result = Ctr_CopyQuoteToOpportunity.checkSyncing(quote.Id);
        Test.stopTest();

        Assert.isNull(result);
    }

    // checkSyncing: SyncedQuote__c == quoteId → null 반환
    @isTest
    static void testCheckSyncing_SameSyncedQuote() {
        Quote quote = [SELECT Id, OpportunityId FROM Quote LIMIT 1];
        Opportunity opp = [SELECT Id FROM Opportunity WHERE Id = :quote.OpportunityId LIMIT 1];
        opp.SyncedQuote__c = quote.Id;
        update opp;

        Test.startTest();
        Map<String, String> result = Ctr_CopyQuoteToOpportunity.checkSyncing(quote.Id);
        Test.stopTest();

        Assert.isNull(result);
    }


    // checkSyncing: 유효하지 않은 ID → AuraHandledException 발생
    @isTest
    static void testCheckSyncing_InvalidId() {
        Boolean exceptionThrown = false;
        Test.startTest();
        try {
            Ctr_CopyQuoteToOpportunity.checkSyncing(null);
        } catch (Exception e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        Assert.isTrue(exceptionThrown);
    }

    // copyToOpp: 정상 복사 - OLI/OLD 생성, CustomIsSyncing__c 체크
    @isTest
    static void testCopyToOpp_Positive() {
        Quote quote = [SELECT Id, OpportunityId FROM Quote LIMIT 1];

        Test.startTest();
        Boolean result = Ctr_CopyQuoteToOpportunity.copyToOpp(quote.Id);
        Test.stopTest();

        Assert.isTrue(result);

        Quote updated = [SELECT Id, CustomIsSyncing__c FROM Quote WHERE Id = :quote.Id];
        Assert.isTrue(updated.CustomIsSyncing__c);

        List<OpportunityLineItem> oliList = [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :quote.OpportunityId];
        Assert.isFalse(oliList.isEmpty());

        List<OpportunityLineDetail__c> oldList = [SELECT Id FROM OpportunityLineDetail__c WHERE OpportunityLineItem__c IN :oliList];
        Assert.isFalse(oldList.isEmpty());
    }


    // copyToOpp: 기존 동기화 견적이 있는 경우 → 이전 견적의 CustomIsSyncing__c 해제


   

 
}