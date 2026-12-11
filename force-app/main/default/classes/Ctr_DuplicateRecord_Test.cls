@isTest
public with sharing class Ctr_DuplicateRecord_Test {
  private static final Decimal STD_DIR_COST = 1234.56;
  private static final Decimal STD_PRODUCT_COST = 2000.5;
  private static final Date STD_COST_DATE = Date.newInstance(2026, 1, 15);

  @TestSetup
  static void makeData() {
    TestDataFactory.createUser();
    TestDataFactory.createAccountsAndContacts();
    TestDataFactory.createOpportunities();
  }

  /**
   * 복제 원본 견적 — 표준원가 3개 값이 있는 견적제품 lineCount 건.
   * 상태 '고객 제출완료': duplicateQuote 가 원본을 '마감' 으로 바꾸는데,
   * QuoteValidationRule_08 이 '초안'·'Application 검토'·'검토완료' 에서 '마감' 으로 바꾸는 것을 막는다 (실제 업무 흐름과 같은 상태)
   */
  private static Id createSourceQuote(Integer lineCount) {
    QuoteLineItem template = [
      SELECT
        Quote.OpportunityId,
        Quote.Pricebook2Id,
        PricebookEntryId,
        Product2Id
      FROM QuoteLineItem
      LIMIT 1
    ];
    Quote source = new Quote(
      Name = '[Test] 복제 원본',
      OpportunityId = template.Quote.OpportunityId,
      Pricebook2Id = template.Quote.Pricebook2Id,
      Status = '고객 제출완료'
    );
    insert source;

    List<QuoteLineItem> lines = new List<QuoteLineItem>();
    for (Integer i = 0; i < lineCount; i++) {
      lines.add(
        new QuoteLineItem(
          QuoteId = source.Id,
          PricebookEntryId = template.PricebookEntryId,
          Product2Id = template.Product2Id,
          UnitPrice = 1000,
          Quantity = 1,
          Std_Dir_Cost__c = STD_DIR_COST + i,
          Std_Product_Cost__c = STD_PRODUCT_COST,
          Std_Cost_Date__c = STD_COST_DATE
        )
      );
    }
    insert lines;
    return source.Id;
  }

  /**
   * 대량 복제 확인용: 견적제품 detailEvery 건마다 견적제품상세 1건. Sort_Order__c 에 견적제품 순번(i)을 넣어
   * 복제 뒤 상세가 같은 순번(Std_Dir_Cost__c - STD_DIR_COST)의 견적제품에 붙었는지 확인한다
   */
  private static Integer addDetails(Id quoteId, Integer detailEvery) {
    List<QuoteLineDetail__c> details = new List<QuoteLineDetail__c>();
    for (QuoteLineItem qli : [
      SELECT Id, Std_Dir_Cost__c
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
    ]) {
      Integer index = (qli.Std_Dir_Cost__c - STD_DIR_COST).intValue();
      if (Math.mod(index, detailEvery) == 0) {
        details.add(
          new QuoteLineDetail__c(
            QuoteLineItem__c = qli.Id,
            Sort_Order__c = index,
            Quantity__c = 1
          )
        );
      }
    }
    insert details;
    return details.size();
  }

  /** 복제된 견적의 견적제품상세가 같은 순번의 견적제품에 붙었는지 확인하고 건수를 돌려준다 */
  private static Integer assertDetailsMapped(Id quoteId) {
    List<QuoteLineDetail__c> details = [
      SELECT Sort_Order__c, QuoteLineItem__r.Std_Dir_Cost__c
      FROM QuoteLineDetail__c
      WHERE QuoteLineItem__r.QuoteId = :quoteId
    ];
    for (QuoteLineDetail__c detail : details) {
      Assert.areEqual(
        detail.Sort_Order__c,
        detail.QuoteLineItem__r.Std_Dir_Cost__c - STD_DIR_COST,
        '견적제품상세가 대응하는 견적제품에 복제'
      );
    }
    return details.size();
  }

  private static List<QuoteLineItem> stdCostLines(Id quoteId) {
    return [
      SELECT Std_Dir_Cost__c, Std_Product_Cost__c, Std_Cost_Date__c
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      ORDER BY Std_Dir_Cost__c
    ];
  }

  @isTest
  public static void test_getOpportunity() {
    Quote qte = [SELECT Id FROM Quote LIMIT 1];
    Test.startTest();
    Map<String, Object> result = Ctr_DuplicateRecord.getOpportunity(qte.Id);
    Test.stopTest();
    Assert.isNotNull(result, '견적의 기회 정보');
    Assert.isFalse(result.isEmpty(), '기회 정보 키가 있어야 한다');
  }

  @isTest
  public static void test_duplicateOpportunityAndQuote() {
    Id sourceId = createSourceQuote(1);
    Opportunity opp = [
      SELECT Id, AccountId, StageName, CloseDate
      FROM Opportunity
      WHERE Id IN (SELECT OpportunityId FROM Quote WHERE Id = :sourceId)
    ];
    Map<Object, Object> data = new Map<Object, Object>{
      'Id' => sourceId,
      'Name' => '[Test] 기회 복제',
      'AccountId' => opp.AccountId,
      'StageName' => opp.StageName,
      'CloseDate' => opp.CloseDate,
      'QuoteName' => '[Test] 견적 복제'
    };

    Test.startTest();
    Map<String, String> result = Ctr_DuplicateRecord.duplicateOpportunityAndQuote(
      data
    );
    Test.stopTest();

    Id newQuoteId = result.get('QuoteId');
    Assert.isNotNull(newQuoteId, '복제된 견적');
    Assert.areNotEqual(sourceId, newQuoteId, '새 견적');
    List<QuoteLineItem> copied = stdCostLines(newQuoteId);
    Assert.areEqual(1, copied.size(), '견적제품 복제');
    Assert.areEqual(
      STD_DIR_COST,
      copied[0].Std_Dir_Cost__c,
      '표준직접비 복제 (REQ-SAL-002)'
    );
    Assert.areEqual(
      STD_PRODUCT_COST,
      copied[0].Std_Product_Cost__c,
      '표준제조원가 복제'
    );
    Assert.areEqual(
      STD_COST_DATE,
      copied[0].Std_Cost_Date__c,
      '표준원가 기준일 복제'
    );
  }

  @isTest
  public static void test_duplicateQuote() {
    Id sourceId = createSourceQuote(1);
    Map<Object, Object> data = new Map<Object, Object>{
      'Id' => sourceId,
      'Name' => '[Test] 견적 복제'
    };

    Test.startTest();
    Map<String, String> result = Ctr_DuplicateRecord.duplicateQuote(data);
    Test.stopTest();

    Id newQuoteId = result.get('Id');
    Assert.areNotEqual(sourceId, newQuoteId, '새 견적');
    Assert.areEqual(
      '마감',
      [SELECT Status FROM Quote WHERE Id = :sourceId].Status,
      '원본 견적은 마감'
    );
    List<QuoteLineItem> copied = stdCostLines(newQuoteId);
    Assert.areEqual(1, copied.size(), '견적제품 복제');
    Assert.areEqual(
      STD_DIR_COST,
      copied[0].Std_Dir_Cost__c,
      '표준직접비 복제 (REQ-SAL-002)'
    );
    Assert.areEqual(
      STD_PRODUCT_COST,
      copied[0].Std_Product_Cost__c,
      '표준제조원가 복제'
    );
    Assert.areEqual(
      STD_COST_DATE,
      copied[0].Std_Cost_Date__c,
      '표준원가 기준일 복제'
    );
  }

  @isTest
  public static void test_duplicateQuoteBulk200() {
    Id sourceId = createSourceQuote(200);
    Integer detailCount = addDetails(sourceId, 10);

    Test.startTest();
    Map<String, String> result = Ctr_DuplicateRecord.duplicateQuote(
      new Map<Object, Object>{ 'Id' => sourceId, 'Name' => '[Test] 대량 복제' }
    );
    Test.stopTest();

    List<QuoteLineItem> source = stdCostLines(sourceId);
    List<QuoteLineItem> copied = stdCostLines(result.get('Id'));
    Assert.areEqual(200, copied.size(), '200건 복제');
    for (Integer i = 0; i < copied.size(); i++) {
      Assert.areEqual(
        source[i].Std_Dir_Cost__c,
        copied[i].Std_Dir_Cost__c,
        '표준직접비 일치'
      );
      Assert.areEqual(STD_COST_DATE, copied[i].Std_Cost_Date__c, '기준일 일치');
    }
    Assert.areEqual(
      detailCount,
      assertDetailsMapped(result.get('Id')),
      '견적제품상세 복제 건수'
    );
  }

  @isTest
  public static void test_duplicateOpportunityAndQuoteBulk200() {
    Id sourceId = createSourceQuote(200);
    Integer detailCount = addDetails(sourceId, 10);
    Opportunity opp = [
      SELECT Id, AccountId, StageName, CloseDate
      FROM Opportunity
      WHERE Id IN (SELECT OpportunityId FROM Quote WHERE Id = :sourceId)
    ];

    Test.startTest();
    Map<String, String> result = Ctr_DuplicateRecord.duplicateOpportunityAndQuote(
      new Map<Object, Object>{
        'Id' => sourceId,
        'Name' => '[Test] 기회 대량 복제',
        'AccountId' => opp.AccountId,
        'StageName' => opp.StageName,
        'CloseDate' => opp.CloseDate,
        'QuoteName' => '[Test] 견적 대량 복제'
      }
    );
    Test.stopTest();

    Id newQuoteId = result.get('QuoteId');
    Assert.areNotEqual(opp.Id, (Id) result.get('OpportunityId'), '새 기회');
    List<QuoteLineItem> source = stdCostLines(sourceId);
    List<QuoteLineItem> copied = stdCostLines(newQuoteId);
    Assert.areEqual(200, copied.size(), '200건 복제');
    for (Integer i = 0; i < copied.size(); i++) {
      Assert.areEqual(
        source[i].Std_Dir_Cost__c,
        copied[i].Std_Dir_Cost__c,
        '표준직접비 일치'
      );
    }
    Assert.areEqual(
      detailCount,
      assertDetailsMapped(newQuoteId),
      '견적제품상세 복제 건수'
    );
  }

  @isTest
  public static void test_duplicateQuoteAsSalesUser() {
    Id sourceId = createSourceQuote(1);
    User salesUser = TestDataFactory.createUserByProfile(
      'FKSM 사용자',
      'tsal002d'
    );

    Test.startTest();
    Map<String, String> result;
    System.runAs(salesUser) {
      result = Ctr_DuplicateRecord.duplicateQuote(
        new Map<Object, Object>{
          'Id' => sourceId,
          'Name' => '[Test] 영업 복제'
        }
      );
    }
    Test.stopTest();

    List<QuoteLineItem> copied = stdCostLines(result.get('Id'));
    Assert.areEqual(1, copied.size(), '영업 사용자 복제');
    Assert.areEqual(
      STD_DIR_COST,
      copied[0].Std_Dir_Cost__c,
      '영업 사용자도 표준원가 복제'
    );
  }
}
