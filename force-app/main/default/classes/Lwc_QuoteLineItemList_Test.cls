@isTest
private class Lwc_QuoteLineItemList_Test {

    @testSetup
    static void setup() {
        Id pricebookId = Test.getStandardPricebookId();

        Product2 prod = new Product2(Name = 'Test Product', IsActive = true);
        insert prod;

        // 일부 org에서는 Product2(IsActive=true) 삽입 시 Standard PricebookEntry가 자동 생성된다.
        // 이미 존재하면 조회해서 사용하고, 없으면 직접 삽입한다.
        List<PricebookEntry> existingPbes = [
            SELECT Id FROM PricebookEntry
            WHERE Pricebook2Id = :pricebookId AND Product2Id = :prod.Id
            LIMIT 1
        ];
        PricebookEntry pbe;
        if (existingPbes.isEmpty()) {
            pbe = new PricebookEntry(
                Pricebook2Id    = pricebookId,
                Product2Id      = prod.Id,
                UnitPrice       = 1000,
                IsActive        = true,
                CurrencyIsoCode = 'KRW'
            );
            insert pbe;
        } else {
            pbe = existingPbes[0];
        }

        Account acc = new Account(
            Name                 = 'Test Account',
            President_Nm__c      = '테스트',
            Pay_Unit__c          = 'A',
            Pay_Cond_Cd__c       = '0',
            Cust_Div__c          = 'C',
            Biz_Type__c          = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c        = '테',
            Cust_Cat__c          = '1',
            Vat_Type__c          = 'J',
            Region_Cd__c         = '00',
            Road_Addr__c = '주소값입니다.',
            Zip_Cd__c = '12345'

        );
        insert acc;

        Opportunity opp = new Opportunity(
            Name             = 'Test Opp',
            AccountId        = acc.Id,
            StageName        = 'Prospecting',
            CloseDate        = Date.today().addDays(30),
            Pricebook2Id     = pricebookId,
            CurrencyIsoCode  = 'KRW',
            Type             = '일반'
        );
        insert opp;

        Quote q = new Quote(
            Name          = 'Test Quote',
            OpportunityId = opp.Id,
            Pricebook2Id  = pricebookId,
            CurrencyIsoCode = 'KRW'
        );
        insert q;

        List<QuoteLineItem> qlis = new List<QuoteLineItem>();
        for (Integer i = 0; i < 3; i++) {
            qlis.add(new QuoteLineItem(
                QuoteId          = q.Id,
                Product2Id       = prod.Id,
                PricebookEntryId = pbe.Id,
                Quantity         = i + 1,
                UnitPrice        = 1000 * (i + 1)
            ));
        }
        insert qlis;
    }

    // ─── 긍정 케이스 ─────────────────────────────────────────────────────────────

    @isTest
    static void testGetLineItems_byQuoteId() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity,UnitPrice', 'Quantity ASC', 200
        );
        Test.stopTest();

        Assert.areEqual(3, result.totalCount, '3건의 QuoteLineItem이 조회되어야 합니다.');
        Assert.areEqual(3, result.records.size(), '3건의 레코드가 반환되어야 합니다.');
        Assert.isFalse(result.columns.isEmpty(), '컬럼 메타데이터가 반환되어야 합니다.');
    }

    @isTest
    static void testGetLineItems_withLookupField() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Product2Id', 'LineNumber ASC', 200
        );
        Test.stopTest();

        Assert.areEqual(3, result.totalCount, '3건이 조회되어야 합니다.');
        Boolean hasLookup = false;
        for (Lwc_QuoteLineItemList.ColumnInfo col : result.columns) {
            if (col.isLookup == true) {
                hasLookup = true;
                Assert.isNotNull(col.lookupUrlKey,   'lookupUrlKey가 설정되어야 합니다.');
                Assert.isNotNull(col.lookupLabelKey, 'lookupLabelKey가 설정되어야 합니다.');
                break;
            }
        }
        Assert.isTrue(hasLookup, 'Lookup 컬럼이 포함되어야 합니다.');
    }

    @isTest
    static void testGetLineItems_columnTypes() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity,UnitPrice,Description', 'LineNumber ASC', 200
        );
        Test.stopTest();

        Map<String, String> typeMap = new Map<String, String>();
        for (Lwc_QuoteLineItemList.ColumnInfo col : result.columns) {
            typeMap.put(col.fieldName, col.type);
        }
        Assert.areEqual('number',   typeMap.get('Quantity'),    'Quantity 컬럼 타입은 number여야 합니다.');
        Assert.areEqual('currency', typeMap.get('UnitPrice'),   'UnitPrice 컬럼 타입은 currency여야 합니다.');
    }

    @isTest
    static void testGetLineItems_defaultFields() {
        // fieldsCSV가 null인 경우 기본 필드(LineNumber)로 대체
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', null, null, null
        );
        Test.stopTest();

        Assert.isNotNull(result, '결과가 반환되어야 합니다.');
        Assert.isFalse(result.columns.isEmpty(), '기본 컬럼이 포함되어야 합니다.');
    }

    @isTest
    static void testGetLineItems_customOrderBy() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity,UnitPrice', 'UnitPrice DESC', 200
        );
        Test.stopTest();

        Assert.areEqual(3, result.totalCount, '3건이 조회되어야 합니다.');
        // 내림차순 정렬: 첫 번째 레코드의 UnitPrice가 가장 커야 함
        Decimal firstPrice = (Decimal) result.records[0].get('UnitPrice');
        Decimal lastPrice  = (Decimal) result.records[2].get('UnitPrice');
        Assert.isTrue(firstPrice >= lastPrice, '내림차순 정렬이 적용되어야 합니다.');
    }

    @isTest
    static void testGetLineItems_maxRecordsLimit() {
        // maxRecords가 MAX_RECORDS(200)를 초과하면 200으로 제한
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity', 'LineNumber ASC', 9999
        );
        Test.stopTest();

        Assert.areEqual(3, result.totalCount, '3건이 조회되어야 합니다.');
    }

    // ─── 벌크 케이스 (200건) ──────────────────────────────────────────────────────

    @isTest
    static void testGetLineItems_bulk() {
        Id     pricebookId = Test.getStandardPricebookId();
        Quote  q           = [SELECT Id FROM Quote LIMIT 1];
        PricebookEntry pbe = [SELECT Id FROM PricebookEntry WHERE CurrencyIsoCode = 'KRW' LIMIT 1];
        Product2 prod      = [SELECT Id FROM Product2 LIMIT 1];

        List<QuoteLineItem> qlis = new List<QuoteLineItem>();
        for (Integer i = 0; i < 197; i++) {
            qlis.add(new QuoteLineItem(
                QuoteId          = q.Id,
                Product2Id       = prod.Id,
                PricebookEntryId = pbe.Id,
                Quantity         = 1,
                UnitPrice        = 100
            ));
        }
        insert qlis;

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity,UnitPrice', 'LineNumber ASC', 200
        );
        Test.stopTest();

        Assert.areEqual(200, result.totalCount, '200건이 조회되어야 합니다.');
        Assert.areEqual(200, result.records.size(), '200건의 레코드가 반환되어야 합니다.');
    }

    // ─── 부정 케이스 ─────────────────────────────────────────────────────────────

    @isTest
    static void testGetLineItems_invalidField() {
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        try {
            Lwc_QuoteLineItemList.getLineItems(q.Id, 'Quote', 'NonExistentField__xyz', 'LineNumber ASC', 200);
            Assert.fail('AuraHandledException이 발생해야 합니다.');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e, 'AuraHandledException이 발생해야 합니다.');
        }
        Test.stopTest();
    }

    @isTest
    static void testGetLineItems_nullRecordId() {
        Test.startTest();
        try {
            Lwc_QuoteLineItemList.getLineItems(null, 'Quote', 'Quantity', 'LineNumber ASC', 200);
            Assert.fail('AuraHandledException이 발생해야 합니다.');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e.getMessage(), '오류 메시지가 있어야 합니다.');
        }
        Test.stopTest();
    }

    @isTest
    static void testGetLineItems_invalidOrderByDirection() {
        // 잘못된 정렬 방향은 기본값(ASC)으로 대체
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity', 'Quantity INVALID_DIR', 200
        );
        Test.stopTest();

        Assert.areEqual(3, result.totalCount, '잘못된 정렬 방향도 결과를 반환해야 합니다.');
    }

    @isTest
    static void testGetLineItems_invalidOrderByField() {
        // 잘못된 정렬 필드는 기본값(LineNumber ASC)으로 대체
        Quote q = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Lwc_QuoteLineItemList.LineItemResult result = Lwc_QuoteLineItemList.getLineItems(
            q.Id, 'Quote', 'Quantity', 'NonExistentSort__c DESC', 200
        );
        Test.stopTest();

        Assert.areEqual(3, result.totalCount, '잘못된 정렬 필드도 결과를 반환해야 합니다.');
    }
}