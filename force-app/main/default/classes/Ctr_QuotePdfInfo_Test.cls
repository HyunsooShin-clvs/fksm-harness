@isTest
private class Ctr_QuotePdfInfo_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createSalesDatas();

    // Quote에 필요한 커스텀 필드 업데이트
    List<Quote> quotes = [SELECT Id, AccountId FROM Quote];
    Integer contactLimit = quotes.size();
    List<Contact> contacts = [
      SELECT Id, AccountId
      FROM Contact
      LIMIT :contactLimit
    ];

    for (Integer i = 0; i < quotes.size(); i++) {
      Quote q = quotes[i];
      q.Specification_Submission_Date__c = Date.today();
      q.Est_Reg_No__c = 'EST-' + i;
      q.Delivery_Address__c = 'Test Delivery Address ' + i;
      q.Deliv_Status__c = Math.mod(i, 2) == 0 ? '1' : '2';
      q.Deliv_Term__c = 3;
      q.Deliv_Term_Unit__c = 'MM';
      q.Expire_Term__c = 6;
      q.Expire_Term_Unit__c = 'MM';
      q.Pay_Con__c = Math.mod(i, 2) == 0 ? 'CJ' : 'PP';
      q.Currency__c = 'KRW';
      // q.Total_Price__c = (i + 1) * 100000;
      q.External_Remarks__c = 'Test External Remarks ' + i;
      q.Lang__c = Math.mod(i, 2) == 0 ? 'KOR' : 'ENG';
      q.Title__c = 'Test Title ' + i;

      // Account_Contact_Owner__c 설정
      if (contacts.size() > i) {
        q.Account_Contact_Owner__c = contacts[i].Id;
      }
    }
    update quotes;

    // QuoteLineItem에 필요한 커스텀 필드 업데이트
    List<QuoteLineItem> quoteLineItems = [
      SELECT Id, Quantity__c, Unit_Price__c, Total_Price__c
      FROM QuoteLineItem
    ];
    for (Integer i = 0; i < quoteLineItems.size(); i++) {
      QuoteLineItem qli = quoteLineItems[i];
      qli.Product_Name__c = 'Test Product Name ' + i;
      qli.Product_Code__c = 'PROD-' + i;
      qli.Quantity__c = i + 1;
      qli.Unit_Price__c = 10000 * (i + 1);
      qli.Total_Price__c = qli.Quantity__c * qli.Unit_Price__c;
      // qli.Item_no__c = String.valueOf(i + 1);
      qli.Cust_Item_No__c = 'CUST-' + i;
      qli.Remark__c = 'Test Remark ' + i;
      qli.DWG_No__c = 'DWG-' + i;
      qli.Repair_No__c = 'REP-' + i;
      qli.Est_Unit__c = 'EA';
    }
    update quoteLineItems;

    // QuoteLineDetail__c에 필요한 필드 업데이트
    List<QuoteLineDetail__c> quoteLineDetails = [
      SELECT Id
      FROM QuoteLineDetail__c
    ];
    for (Integer i = 0; i < quoteLineDetails.size(); i++) {
      QuoteLineDetail__c qld = quoteLineDetails[i];
      qld.Sort_Order__c = i;
      qld.Dwg_Ref__c = 'DWG-REF-' + i;
      qld.Detail_Product_Code__c = 'DETAIL-CODE-' + i;
      qld.Detail_Name__c = 'Detail Name ' + i;
      qld.Unit__c = 'EA';
      qld.Quantity__c = 1;
      qld.Unit_Price__c = 5000 * (i + 1);
      qld.Total_Price__c = qld.Quantity__c * qld.Unit_Price__c;
      qld.Remarks__c = 'Detail Remarks ' + i;
    }
    update quoteLineDetails;
  }

  @isTest
  static void testConstructorWithRecordId() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithOption1() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage().getParameters().put('option', 'option1');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Boolean showDetailItems = ctr.getShowDetailItems();
    Boolean showDetailPrices = ctr.getShowDetailPrices();
    Boolean showMainItemsOnly = ctr.getShowMainItemsOnly();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithOption2() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage().getParameters().put('option', 'option2');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Boolean showDetailItems = ctr.getShowDetailItems();
    Boolean showDetailPrices = ctr.getShowDetailPrices();
    Boolean showMainItemsOnly = ctr.getShowMainItemsOnly();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithOption3() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage().getParameters().put('option', 'option3');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Boolean showDetailItems = ctr.getShowDetailItems();
    Boolean showDetailPrices = ctr.getShowDetailPrices();
    Boolean showMainItemsOnly = ctr.getShowMainItemsOnly();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithProductNameWithDetails() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage()
      .getParameters()
      .put('productNameOption', 'productNameWithDetails');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Boolean showProductNameDetails = ctr.getShowProductNameDetails();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithProductNameOnly() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage()
      .getParameters()
      .put('productNameOption', 'productNameOnly');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Boolean showProductNameDetails = ctr.getShowProductNameDetails();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithKoreanLanguage() {
    Quote qte = [SELECT Id FROM Quote WHERE Lang__c = 'KOR' LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithEnglishLanguage() {
    Quote qte = [SELECT Id FROM Quote WHERE Lang__c = 'ENG' LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithoutRecordId() {
    Test.startTest();
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Test.stopTest();
  }

  @isTest
  static void testFormatCurrencyStaticWithValue() {
    Test.startTest();
    String result1 = Ctr_QuotePdfInfo.formatCurrencyStatic(1000);
    String result2 = Ctr_QuotePdfInfo.formatCurrencyStatic(1000000);
    String result3 = Ctr_QuotePdfInfo.formatCurrencyStatic(123456789);
    Test.stopTest();
  }

  @isTest
  static void testFormatCurrencyStaticWithNull() {
    Test.startTest();
    String result = Ctr_QuotePdfInfo.formatCurrencyStatic(null);
    Test.stopTest();
  }

  @isTest
  static void testFormatCurrencyStaticWithZero() {
    Test.startTest();
    String result = Ctr_QuotePdfInfo.formatCurrencyStatic(0);
    Test.stopTest();
  }

  @isTest
  static void testFormatQuantityWithInteger() {
    Test.startTest();
    String result1 = Ctr_QuotePdfInfo.formatQuantity(10);
    String result2 = Ctr_QuotePdfInfo.formatQuantity(0);
    Test.stopTest();
  }

  @isTest
  static void testFormatQuantityWithDecimal() {
    Test.startTest();
    String result1 = Ctr_QuotePdfInfo.formatQuantity(10.5);
    String result2 = Ctr_QuotePdfInfo.formatQuantity(10.123);
    Test.stopTest();
  }

  @isTest
  static void testFormatQuantityWithNull() {
    Test.startTest();
    String result = Ctr_QuotePdfInfo.formatQuantity(null);
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithAllOptions() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage().getParameters().put('option', 'option1');
    ApexPages.currentPage()
      .getParameters()
      .put('productNameOption', 'productNameWithDetails');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithVariousPicklistValues() {
    List<Quote> quotes = [
      SELECT
        Id,
        Deliv_Status__c,
        Deliv_Term_Unit__c,
        Expire_Term_Unit__c,
        Pay_Con__c
      FROM Quote
      LIMIT 5
    ];

    Test.startTest();
    for (Quote q : quotes) {
      ApexPages.currentPage().getParameters().clear();
      ApexPages.currentPage().getParameters().put('id', String.valueOf(q.Id));
      Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    }
    Test.stopTest();
  }

  @isTest
  static void testConstructorWithBlankOptions() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    ApexPages.currentPage().getParameters().put('option', '');
    ApexPages.currentPage().getParameters().put('productNameOption', '');
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    Test.stopTest();
  }

  @isTest
  static void testWrapperClasses() {
    Quote qte = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();
    List<Ctr_QuotePdfInfo.QuoteLineItemWrapper> wrappers = ctr.quoteLineItemWrappers;
    if (wrappers != null && !wrappers.isEmpty()) {
      Ctr_QuotePdfInfo.QuoteLineItemWrapper wrapper = wrappers[0];
      List<Ctr_QuotePdfInfo.QuoteLineDetailWrapper> detailWrappers = wrapper.detailItems;
    }
    Test.stopTest();
  }

  @isTest
  static void testPresidentTitleMethods() {
    Quote qte = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();

    // presidentName이 설정된 경우
    String presidentTitle = ctr.getPresidentTitle();
    String presidentNameOnly = ctr.getPresidentNameOnly();

    // presidentName이 빈 값인 경우
    ctr.presidentName = '';
    String emptyPresidentTitle = ctr.getPresidentTitle();
    String emptyPresidentNameOnly = ctr.getPresidentNameOnly();

    // presidentName이 null인 경우
    ctr.presidentName = null;
    String nullPresidentTitle = ctr.getPresidentTitle();
    String nullPresidentNameOnly = ctr.getPresidentNameOnly();

    // presidentName에 제목만 있는 경우
    ctr.presidentName = '대표이사';
    String titleOnly = ctr.getPresidentTitle();
    String nameOnlyFromTitle = ctr.getPresidentNameOnly();

    // presidentName에 제목과 이름이 있는 경우
    ctr.presidentName = '대표이사 김윤호';
    String titleWithName = ctr.getPresidentTitle();
    String nameOnlyWithSpaces = ctr.getPresidentNameOnly();

    // presidentName에 이름에 공백이 포함된 경우
    ctr.presidentName = '대표이사 김 윤 호';
    String nameWithSpaces = ctr.getPresidentNameOnly();

    Test.stopTest();
  }

  @isTest
  static void testEngPresidentTitleMethods() {
    Quote qte = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    ApexPages.currentPage().getParameters().put('id', String.valueOf(qte.Id));
    Ctr_QuotePdfInfo ctr = new Ctr_QuotePdfInfo();

    // engPresidentName이 설정된 경우
    String engPresidentTitle = ctr.getEngPresidentTitle();
    String engPresidentNameOnly = ctr.getEngPresidentNameOnly();

    // engPresidentName이 빈 값인 경우
    ctr.engPresidentName = '';
    String emptyEngPresidentTitle = ctr.getEngPresidentTitle();
    String emptyEngPresidentNameOnly = ctr.getEngPresidentNameOnly();

    // engPresidentName이 null인 경우
    ctr.engPresidentName = null;
    String nullEngPresidentTitle = ctr.getEngPresidentTitle();
    String nullEngPresidentNameOnly = ctr.getEngPresidentNameOnly();

    // engPresidentName에 제목만 있는 경우
    ctr.engPresidentName = 'CEO';
    String engTitleOnly = ctr.getEngPresidentTitle();
    String engNameOnlyFromTitle = ctr.getEngPresidentNameOnly();

    // engPresidentName에 제목과 이름이 있는 경우
    ctr.engPresidentName = 'CEO John Doe';
    String engTitleWithName = ctr.getEngPresidentTitle();
    String engNameOnly = ctr.getEngPresidentNameOnly();

    Test.stopTest();
  }
}
