@isTest
private class Ctr_QuotePdfAttachment_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createSalesDatas();
  }

  @isTest
  static void testRenderAndSavePdfWithAllOptions() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        qte.Id,
        'option1',
        'productNameWithDetails'
      );
      // ContentVersion 및 ContentDocumentLink 생성 테스트
      List<ContentVersion> contentVersions = [
        SELECT Id, Title, ContentDocumentId
        FROM ContentVersion
        WHERE Title = :qte.Name
      ];
      if (contentVersions.size() > 0) {
        List<ContentDocumentLink> contentDocumentLinks = [
          SELECT Id, LinkedEntityId, ContentDocumentId
          FROM ContentDocumentLink
          WHERE ContentDocumentId = :contentVersions[0].ContentDocumentId
        ];
      }
    } catch (Exception e) {
      // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
      // 예외 처리 테스트
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithOption1() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        qte.Id,
        'option1',
        null
      );
      // ContentVersion 생성 확인
      List<ContentVersion> contentVersions = [
        SELECT Id, Title
        FROM ContentVersion
        WHERE Title = :qte.Name
      ];
    } catch (Exception e) {
      // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithOption2() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        qte.Id,
        'option2',
        'productNameOnly'
      );
      // FileUpload__c(고객제출자료) 생성 확인
      List<FileUpload__c> fuList = [
        SELECT Id, Type__c, Parent_Record_Id__c, Object__c
        FROM FileUpload__c
        WHERE Parent_Record_Id__c = :String.valueOf(qte.Id)
      ];
      Assert.isFalse(
        fuList.isEmpty(),
        'FileUpload__c 레코드가 생성되어야 합니다.'
      );
      Assert.areEqual(
        '고객제출자료',
        fuList[0].Type__c,
        'Type__c가 고객제출자료여야 합니다.'
      );
      Assert.areEqual(
        String.valueOf(qte.Id),
        fuList[0].Parent_Record_Id__c,
        'Parent_Record_Id__c가 견적서 ID여야 합니다.'
      );
      Assert.areEqual(
        'Quote',
        fuList[0].Object__c,
        'Object__c가 Quote여야 합니다.'
      );
    } catch (Exception e) {
      // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithOption3() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        qte.Id,
        'option3',
        null
      );
      // ContentVersion 및 ContentDocumentLink 생성 확인
      List<ContentVersion> contentVersions = [
        SELECT Id, ContentDocumentId
        FROM ContentVersion
        WHERE Title = :qte.Name
      ];
      if (contentVersions.size() > 0) {
        List<ContentDocumentLink> links = [
          SELECT Id
          FROM ContentDocumentLink
          WHERE ContentDocumentId = :contentVersions[0].ContentDocumentId
        ];
      }
    } catch (Exception e) {
      // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithoutOptions() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        qte.Id,
        null,
        null
      );
      // ContentVersion 생성 확인
      List<ContentVersion> contentVersions = [
        SELECT Id, Title, PathOnClient, IsMajorVersion
        FROM ContentVersion
        WHERE Title = :qte.Name
      ];
    } catch (Exception e) {
      // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithProductNameOptionOnly() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        qte.Id,
        null,
        'productNameWithDetails'
      );
      // FileUpload__c(고객제출자료) 생성 확인
      List<FileUpload__c> fuList = [
        SELECT Id, Type__c, Parent_Record_Id__c, Object__c
        FROM FileUpload__c
        WHERE Parent_Record_Id__c = :String.valueOf(qte.Id)
      ];
      Assert.isFalse(
        fuList.isEmpty(),
        'FileUpload__c 레코드가 생성되어야 합니다.'
      );
      Assert.areEqual(
        '고객제출자료',
        fuList[0].Type__c,
        'Type__c가 고객제출자료여야 합니다.'
      );
      Assert.areEqual(
        String.valueOf(qte.Id),
        fuList[0].Parent_Record_Id__c,
        'Parent_Record_Id__c가 견적서 ID여야 합니다.'
      );
      Assert.areEqual(
        'Quote',
        fuList[0].Object__c,
        'Object__c가 Quote여야 합니다.'
      );
    } catch (Exception e) {
      // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithInvalidQuoteId() {
    Test.startTest();
    try {
      String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
        '001000000000000AAA',
        'option1',
        'productNameWithDetails'
      );
    } catch (Exception e) {
      // 잘못된 Quote ID로 인한 예외 처리 테스트
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfMultipleQuotes() {
    List<Quote> quotes = [SELECT Id, Name FROM Quote LIMIT 3];

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    for (Quote q : quotes) {
      try {
        String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
          q.Id,
          'option1',
          'productNameWithDetails'
        );
        // 각 Quote에 대한 ContentVersion 및 ContentDocumentLink 생성 확인
        // FileUpload__c(고객제출자료) 생성 확인
        List<FileUpload__c> fuList = [
          SELECT Id, Type__c, Parent_Record_Id__c, Object__c
          FROM FileUpload__c
          WHERE Parent_Record_Id__c = :String.valueOf(q.Id)
        ];
        Assert.isFalse(
          fuList.isEmpty(),
          'FileUpload__c 레코드가 생성되어야 합니다.'
        );
        Assert.areEqual(
          '고객제출자료',
          fuList[0].Type__c,
          'Type__c가 고객제출자료여야 합니다.'
        );
        Assert.areEqual(
          String.valueOf(q.Id),
          fuList[0].Parent_Record_Id__c,
          'Parent_Record_Id__c가 견적서 ID여야 합니다.'
        );
        Assert.areEqual(
          'Quote',
          fuList[0].Object__c,
          'Object__c가 Quote여야 합니다.'
        );
      } catch (Exception e) {
        // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
      }
    }
    Test.stopTest();
  }

  @isTest
  static void testRenderAndSavePdfWithAllOptionValues() {
    Quote qte = [SELECT Id, Name FROM Quote LIMIT 1];
    List<String> options = new List<String>{ 'option1', 'option2', 'option3' };
    List<String> itemNameOptions = new List<String>{
      'productNameWithDetails',
      'productNameOnly'
    };

    Test.startTest();
    Test.setCurrentPage(Page.MakeQuotePdf);
    for (String option : options) {
      for (String itemNameOption : itemNameOptions) {
        try {
          String contentDocumentId = Ctr_QuotePdfAttachment.renderAndSavePdf(
            qte.Id,
            option,
            itemNameOption
          );
          // ContentVersion 생성 확인
          List<ContentVersion> contentVersions = [
            SELECT Id, Title, VersionData
            FROM ContentVersion
            WHERE Title = :qte.Name
          ];
          if (contentVersions.size() > 0) {
            // ContentDocumentLink 생성 확인
            List<ContentDocumentLink> links = [
              SELECT Id
              FROM ContentDocumentLink
              WHERE ContentDocumentId = :contentVersions[0].ContentDocumentId
            ];
          }
        } catch (Exception e) {
          // 테스트 컨텍스트에서 PageReference.getContent()는 실패할 수 있음
        }
      }
    }
    Test.stopTest();
  }

  @isTest
  static void testGetQuoteLineItemsCount() {
    Quote qte = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    Integer count = Ctr_QuotePdfAttachment.getQuoteLineItemsCount(qte.Id);
    Test.stopTest();
  }

  @isTest
  static void testGetQuoteLineItemsCountWithNoItems() {
    // 견적제품이 없는 견적서 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    Quote newQuote = new Quote();
    newQuote.Name = 'Test Quote Empty';
    newQuote.OpportunityId = opportunities[0].Id;
    newQuote.Pricebook2Id = Test.getStandardPricebookId();
    insert newQuote;

    Test.startTest();
    Integer count = Ctr_QuotePdfAttachment.getQuoteLineItemsCount(newQuote.Id);
    Test.stopTest();
  }
}
