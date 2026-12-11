@IsTest
public with sharing class TriggerHandler_Quote_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createSalesDatas();
  }

  @isTest
  static void simpleTest() {
    List<Opportunity> liOppty = [SELECT Id FROM Opportunity];

    Test.startTest();
    Quote q = new Quote();
    q.OpportunityId = liOppty[0].Id;
    q.Name = 'Test Quote';
    q.Status = '초안';
    q.App_Man_Id__c = UserInfo.getUserId();
    insert q;
    PricebookEntry pbe = [
      SELECT Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 1
    ];

    QuoteLineItem ql = new QuoteLineItem();
    ql.QuoteId = q.Id;
    ql.PricebookEntryId = pbe.Id;
    ql.quantity = 1;
    ql.unitPrice = 1000;
    insert ql;

    Profile p = [SELECT Id FROM Profile WHERE Name = 'FKSM 사용자'];
    User u = new User(
      Alias = 'standt',
      Email = 'testuser@fksm.test.co.kr',
      Department = 'Application팀',
      EmailEncodingKey = 'UTF-8',
      LastName = 'Testing',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'America/Los_Angeles',
      UserName = 'testuser@fksm.test.co.kr'
    );

    System.runAs(u) {
      // The following code runs as user 'u'
      System.debug('Current User: ' + UserInfo.getUserName());
      System.debug('Current Profile: ' + UserInfo.getProfileId());

      q.Status = 'Application 검토';
      update q;

      q.Status = '검토완료';
      update q;
    }

    q.Status = '고객 제출완료';
    update q;

    Test.stopTest();
  }
}
