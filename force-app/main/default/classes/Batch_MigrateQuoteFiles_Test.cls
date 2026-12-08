@isTest
private class Batch_MigrateQuoteFiles_Test {

    @testSetup
    static void setup() {
        Account acc = new Account(
            Name                  = '[Test] Account',
            President_Nm__c       = '테스트',
            Cust_Div__c           = 'C',
            Biz_Type__c           = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c         = '테',
            Cust_Cat__c           = '1',
            Region_Cd__c          = '00',
            Cust_Cd__c            = 'TEST_MIGRATE_001',
            Vat_Type__c           = 'J',
            Pay_Unit__c           = 'A',
            Pay_Cond_Cd__c        = '0',
            Road_Addr__c          = '서울시 강남구 테스트로 123',
            Zip_Cd__c             = '12345'
        );
        insert acc;

        Opportunity opp = new Opportunity(
            AccountId       = acc.Id,
            Name            = '[Test] Opportunity',
            StageName       = '검토',
            CloseDate       = Date.today(),
            Pricebook2Id    = Test.getStandardPricebookId(),
            CurrencyIsoCode = 'KRW',
            Type            = '일반'
        );
        insert opp;

        List<Quote> quotes = new List<Quote>{
            new Quote(Name = '[Test] Quote0', OpportunityId = opp.Id, Pricebook2Id = Test.getStandardPricebookId(), CurrencyIsoCode = 'KRW'),
            new Quote(Name = '[Test] Quote1', OpportunityId = opp.Id, Pricebook2Id = Test.getStandardPricebookId(), CurrencyIsoCode = 'KRW')
        };
        insert quotes;
    }

    // ───────────────────────────────────────────────────────────────
    // Helpers
    // ───────────────────────────────────────────────────────────────

    private static List<Quote> getQuotes() {
        return [SELECT Id, Name FROM Quote ORDER BY Name];
    }

    private static void createFiles(Id quoteId, List<String> titles) {
        List<ContentVersion> cvs = new List<ContentVersion>();
        for (String title : titles) {
            cvs.add(new ContentVersion(
                Title                  = title,
                PathOnClient           = title + '.pdf',
                VersionData            = Blob.valueOf('test'),
                FirstPublishLocationId = quoteId
            ));
        }
        insert cvs;
    }

    // ───────────────────────────────────────────────────────────────
    // 1. 정상 마이그레이션
    // ───────────────────────────────────────────────────────────────
    @isTest
    static void testMigrate_normal() {
        List<Quote> quotes = getQuotes();
        createFiles(quotes[0].Id, new List<String>{ '파일A', '파일B', '파일C' });

        Test.startTest();
        Database.executeBatch(new Batch_MigrateQuoteFiles(), 200);
        Test.stopTest();

        // FileUpload__c 3건 생성
        List<FileUpload__c> fus = [
            SELECT Id, Name, Object__c, Type__c, Parent_Record_Id__c, Is_Migrated__c, OwnerId
            FROM FileUpload__c
            WHERE Is_Migrated__c = true
        ];
        Assert.areEqual(3, fus.size(), 'FileUpload__c 3건 생성');
        Assert.areEqual('Quote',     fus[0].Object__c,   'Object__c = Quote');
        Assert.areEqual('내부공유자료', fus[0].Type__c,     'Type__c = 내부공유자료');
        Assert.areEqual(String.valueOf(quotes[0].Id), fus[0].Parent_Record_Id__c, 'Parent_Record_Id__c = Quote Id');
        Assert.isTrue(fus[0].Is_Migrated__c, 'Is_Migrated__c = true');
        Assert.areEqual(UserInfo.getUserId(), fus[0].OwnerId, 'OwnerId = 파일 업로더');

        // 새 CDL이 FileUpload__c에 연결됐는지 확인
        Set<Id> fuIds = new Map<Id, FileUpload__c>(fus).keySet();
        List<ContentDocumentLink> newCdls = [
            SELECT Id, ShareType, Visibility
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN :fuIds
        ];
        Assert.areEqual(3, newCdls.size(), '새 CDL 3건 생성');
        Assert.areEqual('V',        newCdls[0].ShareType,   'ShareType = V');
        Assert.areEqual('AllUsers', newCdls[0].Visibility,  'Visibility = AllUsers');

        // 기존 Quote CDL 삭제 확인
        List<ContentDocumentLink> quoteCdls = [
            SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :quotes[0].Id
        ];
        Assert.areEqual(0, quoteCdls.size(), '기존 Quote CDL 삭제');

        // CSV 생성 확인
        List<ContentVersion> csv = [SELECT Id, Title FROM ContentVersion WHERE Title = '견적파일_마이그레이션_결과'];
        Assert.areEqual(1, csv.size(), '결과 CSV 생성');
    }

    // ───────────────────────────────────────────────────────────────
    // 2. 파일명 80자 초과 → 자름
    // ───────────────────────────────────────────────────────────────
    @isTest
    static void testMigrate_longFileName() {
        List<Quote> quotes = getQuotes();
        String longTitle = '파일명테스트'.repeat(15); // 6 * 15 = 90자, 확실히 80자 초과
        createFiles(quotes[1].Id, new List<String>{ longTitle });

        Test.startTest();
        Database.executeBatch(new Batch_MigrateQuoteFiles(), 200);
        Test.stopTest();

        List<FileUpload__c> fus = [SELECT Id, Name FROM FileUpload__c WHERE Is_Migrated__c = true];
        Assert.areEqual(1, fus.size(), 'FileUpload__c 1건 생성');
        Assert.areEqual(longTitle.left(80), fus[0].Name, '파일명 80자로 잘림');
    }

    // ───────────────────────────────────────────────────────────────
    // 3. 마이그레이션 대상 없음 → CSV만 생성
    // ───────────────────────────────────────────────────────────────
    @isTest
    static void testMigrate_noFiles() {
        Test.startTest();
        Database.executeBatch(new Batch_MigrateQuoteFiles(), 200);
        Test.stopTest();

        List<FileUpload__c> fus = [SELECT Id FROM FileUpload__c WHERE Is_Migrated__c = true];
        Assert.areEqual(0, fus.size(), 'FileUpload__c 생성 없음');

        List<ContentVersion> csv = [SELECT Id FROM ContentVersion WHERE Title = '견적파일_마이그레이션_결과'];
        Assert.areEqual(1, csv.size(), '파일 없어도 CSV는 생성');
    }

    // ───────────────────────────────────────────────────────────────
    // 4. 벌크 (200건)
    // ───────────────────────────────────────────────────────────────
    @isTest
    static void testMigrate_bulk() {
        List<Quote> quotes = getQuotes();
        List<String> titles = new List<String>();
        for (Integer i = 0; i < 200; i++) titles.add('벌크파일_' + i);
        createFiles(quotes[0].Id, titles);

        Test.startTest();
        Database.executeBatch(new Batch_MigrateQuoteFiles(), 200);
        Test.stopTest();

        List<FileUpload__c> fus = [SELECT Id FROM FileUpload__c WHERE Is_Migrated__c = true];
        Assert.areEqual(200, fus.size(), 'FileUpload__c 200건 생성');

        List<ContentDocumentLink> quoteCdls = [
            SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :quotes[0].Id
        ];
        Assert.areEqual(0, quoteCdls.size(), '기존 Quote CDL 200건 삭제');
    }
}