@isTest
private class Ctr_RegisterCompetitorSealV2_Test {
  @testSetup
  static void setup() {
    Integer ACCOUNT_QUANTITY = 10;
    Integer PRODUCT_QUANTITY = 10;
    Id PRICEBOOKID = Test.getStandardPricebookId();

    // Product
    List<Product2> liProducts = new List<Product2>();
    for (Integer i = 0; i < PRODUCT_QUANTITY; i++) {
      Product2 p = new Product2();
      p.Name = 'Seal';
      p.ProductCode = '[Test] ProductCode' + i;
      p.Product_Code__c = 'P12345' + i;
      p.Is_Basic__c = true;
      liProducts.add(p);
    }
    insert liProducts;

    // Pricebook
    List<PricebookEntry> liPricebookEntries = [
      SELECT Id, UnitPrice, Product2Id, IsActive, CurrencyIsoCode
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
    ];

    // Account
    List<Account> liAccounts = new List<Account>();
    for (Integer i = 0; i < ACCOUNT_QUANTITY; i++) {
      Account a = new Account();
      a.Name = '[Test] Account' + i;
      a.Phone = '02-1234-1234';
      a.Website = 'https://www.test.co.kr';
      a.President_Nm__c = '테스트';
      a.Cust_Div__c = 'C';
      a.Biz_Type__c = 'A';
      a.Cust_Name_Official__c = '테스트';
      a.Biz_Cat_Nm__c = '테';
      a.Cust_Cat__c = '1';
      a.Region_Cd__c = '00';
      a.Vat_Type__c = 'J';
      a.Pay_Unit__c = 'A';
      a.Pay_Cond_Cd__c = '0';
      a.Road_Addr__c = '0';
      a.Zip_Cd__c = '0';
      a.Cust_Cd__c = '10000' + i;
      liAccounts.add(a);
    }
    insert liAccounts;

    // Account without Cust_Cd__c - used by the "missing customer code" negative test
    Account accountNoCustCd = new Account();
    accountNoCustCd.Name = '[Test] AccountNoCustCd';
    accountNoCustCd.Phone = '02-1234-1234';
    accountNoCustCd.Website = 'https://www.test.co.kr';
    accountNoCustCd.President_Nm__c = '테스트';
    accountNoCustCd.Cust_Div__c = 'C';
    accountNoCustCd.Biz_Type__c = 'A';
    accountNoCustCd.Cust_Name_Official__c = '테스트';
    accountNoCustCd.Biz_Cat_Nm__c = '테';
    accountNoCustCd.Cust_Cat__c = '1';
    accountNoCustCd.Region_Cd__c = '00';
    accountNoCustCd.Vat_Type__c = 'J';
    accountNoCustCd.Pay_Unit__c = 'A';
    accountNoCustCd.Pay_Cond_Cd__c = '0';
    accountNoCustCd.Road_Addr__c = '0';
    accountNoCustCd.Zip_Cd__c = '0';
    insert accountNoCustCd;

    Project__c prj = new Project__c();
    prj.Name = 'Test Project';
    prj.Use_Cust__c = liAccounts.get(0).Id;
    prj.Project_Type__c = 'Major';
    insert prj;

    // A separate Project whose Use_Cust__c has no Cust_Cd__c, for Opportunity4's "no customer code" scenario
    // (a validation rule requires Project.Use_Cust__c to match the Opportunity's Use_Cust__c).
    Project__c prj4 = new Project__c();
    prj4.Name = 'Test Project4';
    prj4.Use_Cust__c = accountNoCustCd.Id;
    prj4.Project_Type__c = 'Major';
    insert prj4;

    Package__c pkg = new Package__c();
    pkg.Name = 'Test Package';
    pkg.Project__c = prj.Id;
    pkg.Use_Cust__c = liAccounts.get(0).Id;
    pkg.EPC__c = liAccounts.get(1).Id;
    pkg.Type__c = 'OEM Bidding';
    pkg.Stage__c = '검토';

    // Opportunity3 needs its own package (a validation rule requires Project__c and Package__c
    // together) but must not share pkg.Id, or it would be counted as a sibling of Opportunity1/2.
    Package__c pkg3 = pkg.clone(false, true);
    pkg3.Name = 'Test Package3';

    Package__c pkg4 = pkg.clone(false, true);
    pkg4.Name = 'Test Package4';
    pkg4.Project__c = prj4.Id;
    pkg4.Use_Cust__c = accountNoCustCd.Id;

    insert new List<Package__c>{ pkg, pkg3, pkg4 };

    // Opportunity1 - the "current" opportunity used by the positive scenarios, has 2 Seal line items
    Opportunity o1 = newOpportunity(
      '[Test] Opportunity1',
      prj.Id,
      pkg.Id,
      liAccounts.get(0).Id,
      liAccounts.get(1).Id,
      liAccounts.get(2).Id,
      PRICEBOOKID
    );
    o1.StageName = '수주';
    o1.CloseType__c = '수주성공';
    o1.Reason_Success__c = 'FKSM 지정';

    // Opportunity2 - same package as o1, no Seal line items: sibling-update target & "no seal item" scenario
    Opportunity o2 = newOpportunity(
      '[Test] Opportunity2',
      prj.Id,
      pkg.Id,
      liAccounts.get(0).Id,
      liAccounts.get(1).Id,
      liAccounts.get(2).Id,
      PRICEBOOKID
    );

    // Opportunity3 - has a Seal line item with a blank Item No: "no item no" scenario
    Opportunity o3 = newOpportunity(
      '[Test] Opportunity3',
      prj.Id,
      pkg3.Id,
      liAccounts.get(0).Id,
      liAccounts.get(1).Id,
      liAccounts.get(2).Id,
      PRICEBOOKID
    );

    // Opportunity4 - Use_Cust__c has no Cust_Cd__c: "no customer code" scenario
    Opportunity o4 = newOpportunity(
      '[Test] Opportunity4',
      prj4.Id,
      pkg4.Id,
      accountNoCustCd.Id,
      liAccounts.get(1).Id,
      liAccounts.get(2).Id,
      PRICEBOOKID
    );

    insert new List<Opportunity>{ o1, o2, o3, o4 };

    // Opportunity Line Items
    List<OpportunityLineItem> liOpportunityLineItems = new List<OpportunityLineItem>();
    // getOppItems/saveCompetitorSeal both look up "the" Seal product with a plain
    // [SELECT Id FROM Product2 WHERE Name = 'Seal' LIMIT 1], so every line item below
    // must reference that same product/pricebook entry (liProducts.get(0)) to be found.
    liOpportunityLineItems.add(
      newSealLineItem(
        o1.Id,
        liProducts.get(0).Id,
        liPricebookEntries.get(0).Id,
        'Item-No-1'
      )
    );
    liOpportunityLineItems.add(
      newSealLineItem(
        o1.Id,
        liProducts.get(0).Id,
        liPricebookEntries.get(0).Id,
        'Item-No-2'
      )
    );
    liOpportunityLineItems.add(
      newSealLineItem(
        o3.Id,
        liProducts.get(0).Id,
        liPricebookEntries.get(0).Id,
        null
      )
    );
    liOpportunityLineItems.add(
      newSealLineItem(
        o4.Id,
        liProducts.get(0).Id,
        liPricebookEntries.get(0).Id,
        'Item-No-4'
      )
    );
    insert liOpportunityLineItems;
  }

  private static Opportunity newOpportunity(
    String name,
    Id projectId,
    Id packageId,
    Id useCustId,
    Id epcId,
    Id accountId,
    Id pricebookId
  ) {
    Opportunity o = new Opportunity();
    o.Name = name;
    o.AccountId = accountId;
    o.Project__c = projectId;
    o.Package__c = packageId;
    o.Use_Cust__c = useCustId;
    o.EPC__c = epcId;
    o.CurrencyIsoCode = 'KRW';
    o.Pricebook2Id = pricebookId;
    o.StageName = '수주검토';
    o.CloseDate = Date.today();
    o.Type = '프로젝트_구매용';
    o.Equipment_Type__c = '201';
    return o;
  }

  private static OpportunityLineItem newSealLineItem(
    Id opportunityId,
    Id productId,
    Id pricebookEntryId,
    String itemNoSurveySheet
  ) {
    OpportunityLineItem oi = new OpportunityLineItem();
    oi.OpportunityId = opportunityId;
    oi.Product2Id = productId;
    oi.PricebookEntryId = pricebookEntryId;
    oi.UnitPrice = 100;
    oi.Quantity = 1;
    oi.Quantity__c = 1;
    oi.Equipment_Quantity__c = 1;
    oi.Service__c = 'Test Service';
    oi.Product__c = 'Test Product';
    oi.DE_NDE__c = 'DE';
    oi.Equipment_Type__c = 'BB';
    oi.Equipment_Item_No_Text__c = itemNoSurveySheet;
    return oi;
  }

  private static Opportunity queryOpportunity(String name) {
    return [
      SELECT
        Id,
        Competitor__c,
        Competitor_ETC_Detail__c,
        C_Seal_Status__c,
        Package__c
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }

  // ==================== getOppItems ====================

  @isTest
  static void getOppItems_validOpportunity_doesNotThrow() {
    Opportunity o1 = queryOpportunity('[Test] Opportunity1');
    o1.Competitor__c = '존크레인코리아';
    update o1;

    Test.startTest();
    Ctr_RegisterCompetitorSealV2.getOppItems(o1.Id);
    Test.stopTest();
  }

  @isTest
  static void getOppItems_invalidOpportunityId_throws() {
    Account account = [SELECT Id FROM Account LIMIT 1];
    // Type = '일반' is exempt from the "Project/Package required together" validation rule,
    // letting this temp record insert with the bare minimum fields.
    Opportunity temp = new Opportunity(
      Name = '[Test] TempOpportunity',
      AccountId = account.Id,
      StageName = '수주검토',
      CloseDate = Date.today(),
      Type = '일반',
      CurrencyIsoCode = 'KRW'
    );
    insert temp;
    Id deletedId = temp.Id;
    delete temp;

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.getOppItems(deletedId);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.areEqual('기회 정보 조회에 오류가 발생했습니다.', e.getMessage());
    }
    Test.stopTest();
  }

  @isTest
  static void getOppItems_missingCompetitor_throws() {
    Opportunity o1 = queryOpportunity('[Test] Opportunity1');

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.getOppItems(o1.Id);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.areEqual('기회에 경쟁사 정보가 없습니다', e.getMessage());
    }
    Test.stopTest();
  }

  @isTest
  static void getOppItems_etcCompetitorWithoutDetail_throws() {
    Opportunity o1 = queryOpportunity('[Test] Opportunity1');
    o1.Competitor__c = 'ETC';
    update o1;

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.getOppItems(o1.Id);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.areEqual(
        '기회에 경쟁사상세 정보가 없습니다. 경쟁사가 ETC인 경우에는 경쟁사상세 정보를 입력해주세요.',
        e.getMessage()
      );
    }
    Test.stopTest();
  }

  @isTest
  static void getOppItems_noSealLineItem_throws() {
    Opportunity o2 = queryOpportunity('[Test] Opportunity2');
    o2.Competitor__c = '존크레인코리아';
    update o2;

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.getOppItems(o2.Id);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.areEqual('기회에 Seal인 품목이 없습니다.', e.getMessage());
    }
    Test.stopTest();
  }

  @isTest
  static void getOppItems_alreadyRegistered_throws() {
    Opportunity o1 = queryOpportunity('[Test] Opportunity1');
    o1.Competitor__c = '존크레인코리아';
    o1.C_Seal_Status__c = '경쟁자산 등록';
    update o1;

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.getOppItems(o1.Id);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.areEqual(
        '이미 경쟁사 Seal 등록이 처리된 기회입니다.',
        e.getMessage()
      );
    }
    Test.stopTest();
  }

  // ==================== saveCompetitorSeal ====================

  @isTest
  static void saveCompetitorSeal_valid_createsAssetsAndUpdatesSiblingOpportunities() {
    Opportunity o1 = queryOpportunity('[Test] Opportunity1');

    Test.startTest();
    Boolean result = Ctr_RegisterCompetitorSealV2.saveCompetitorSeal(o1.Id);
    Test.stopTest();

    Assert.areEqual(true, result);
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM Asset WHERE C_Seal_OpportunityId__c = :o1.Id]
    );

    Opportunity updatedO1 = [
      SELECT C_Seal_Status__c
      FROM Opportunity
      WHERE Id = :o1.Id
    ];
    Assert.areEqual('경쟁자산 등록', updatedO1.C_Seal_Status__c);

    // Sibling opportunity in the same package must also be flagged - regression test for the bug
    // where only the current opportunity was updated (update opp) instead of the whole batch (update updateOpps).
    Opportunity siblingO2 = queryOpportunity('[Test] Opportunity2');
    Assert.areEqual('다른 기회에서 경쟁자산 등록', siblingO2.C_Seal_Status__c);
  }

  @isTest
  static void saveCompetitorSeal_noSealLineItem_returnsFalse() {
    Opportunity o2 = queryOpportunity('[Test] Opportunity2');

    Test.startTest();
    Boolean result = Ctr_RegisterCompetitorSealV2.saveCompetitorSeal(o2.Id);
    Test.stopTest();

    Assert.areEqual(false, result);
  }

  @isTest
  static void saveCompetitorSeal_missingItemNo_throws() {
    Opportunity o3 = queryOpportunity('[Test] Opportunity3');

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.saveCompetitorSeal(o3.Id);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.isTrue(
        e.getMessage().contains('품목에 Equipment Item No가 없습니다.')
      );
    }
    Test.stopTest();
  }

  @isTest
  static void saveCompetitorSeal_missingCustCd_throws() {
    Opportunity o4 = queryOpportunity('[Test] Opportunity4');

    Test.startTest();
    try {
      Ctr_RegisterCompetitorSealV2.saveCompetitorSeal(o4.Id);
      Assert.fail('AuraHandledException이 발생해야 합니다.');
    } catch (AuraHandledException e) {
      Assert.isTrue(e.getMessage().contains('사용처의 거래처코드가 없습니다.'));
    }
    Test.stopTest();
  }

  @isTest
  static void saveCompetitorSeal_bulkPackageOpportunities_updatesAllSiblings() {
    Opportunity o1 = queryOpportunity('[Test] Opportunity1');
    Id projectId = [
      SELECT Project__c
      FROM Package__c
      WHERE Id = :o1.Package__c
      LIMIT 1
    ]
    .Project__c;
    Account sharedAccount = [SELECT Id FROM Account LIMIT 1];

    List<Opportunity> bulkOpps = new List<Opportunity>();
    for (Integer i = 0; i < 200; i++) {
      bulkOpps.add(
        newOpportunity(
          '[Test] BulkOpportunity' + i,
          projectId,
          o1.Package__c,
          sharedAccount.Id,
          sharedAccount.Id,
          sharedAccount.Id,
          Test.getStandardPricebookId()
        )
      );
    }
    insert bulkOpps;

    Test.startTest();
    Boolean result = Ctr_RegisterCompetitorSealV2.saveCompetitorSeal(o1.Id);
    Test.stopTest();

    Assert.areEqual(true, result);
    Integer updatedSiblingCount = [
      SELECT COUNT()
      FROM Opportunity
      WHERE
        Package__c = :o1.Package__c
        AND Id != :o1.Id
        AND C_Seal_Status__c = '다른 기회에서 경쟁자산 등록'
    ];
    // 200 bulk siblings + the pre-existing Opportunity2 sibling from @testSetup
    Assert.areEqual(201, updatedSiblingCount);
  }
}
