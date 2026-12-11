@isTest
public with sharing class Ctr_CreateQuote_Test {
  // 테스트용 커스텀 Exception 클래스
  public class TestCustomException extends Exception {
    // 테스트에서만 사용하는 커스텀 Exception
  }
  @TestSetup
  static void makeData() {
    TestDataFactory.createUser();
    TestDataFactory.createSalesDatas();

    // Project 생성
    Id testAccountId = [SELECT Id FROM Account LIMIT 1].Id;
    Project__c proj = new Project__c();
    proj.Name = '[Test] Project';
    proj.Use_Cust__c = testAccountId;
    proj.Project_Type__c = 'Major';
    insert proj;

    // Package 생성
    Package__c pkg = new Package__c();
    pkg.Name = '[Test] Package';
    pkg.Equipment_Type_Package__c = '201';
    pkg.Type__c = 'OEM Bidding';
    pkg.Stage__c = '검토';
    pkg.Project__c = proj.Id;
    pkg.Use_Cust__c = testAccountId;
    insert pkg;
  }

  @isTest
  static void testGetOpportunityData() {
    Test.startTest();
    // 테스트셋업에서 생성한 기회 id 조회 후, getOpportunityData 메서드 호출
    List<Opportunity> liOpportunities = [SELECT Id FROM Opportunity LIMIT 1];
    Id opportunityId = liOpportunities[0].Id;
    System.debug('opportunityId: ' + opportunityId);
    Ctr_CreateQuote.getOpportunityData(opportunityId);
    Test.stopTest();
  }

  @isTest
  static void testCreateQuote() {
    Test.startTest();

    // 테스트 데이터 준비
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    // 견적 데이터 Map 생성
    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('endUserRegion', '100000');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');
    quoteData.put('title', 'Test Title');
    quoteData.put('appReqYn', false);

    // createQuote 메서드 호출
    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    Test.stopTest();
  }

  @isTest
  static void testGetActivePricebookEntries() {
    Test.startTest();

    // getActivePricebookEntries 메서드 호출
    List<Map<String, String>> result = Ctr_CreateQuote.getActivePricebookEntries();

    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItems() {
    Test.startTest();

    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('endUserRegion', '100000');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');
    quoteData.put('title', 'Test Title');
    quoteData.put('appReqYn', false);
    quoteData.put('endUser', endUserId);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 조회
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, Product2Id, CurrencyIsoCode
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 2
    ];
    Id pricebookEntryId1 = pricebookEntries[0].Id;
    Id pricebookEntryId2 = pricebookEntries.size() > 1
      ? pricebookEntries[1].Id
      : pricebookEntries[0].Id;

    // 생성할 견적 행아이템 데이터 준비
    List<Object> itemsToCreate = new List<Object>();
    Map<String, Object> item1 = new Map<String, Object>();
    item1.put('referenceNo', 'REF001');
    item1.put('productCode', 'PROD001');
    item1.put('productName', 'Test Product 1');
    item1.put('drawingNo', 'DWG001');
    item1.put('custItemNo', 'ITEM001');
    item1.put('unit', 'EA');
    item1.put('quantity', '2');
    item1.put('unitPrice', '1000');
    item1.put('totalPrice', '2000');
    item1.put('productCategory', pricebookEntryId1);
    item1.put('order', 1);
    item1.put('repairNo', 'REP001');
    item1.put('note', 'Test Note 1');

    // 단가정보 추가
    Map<String, Object> priceInfo1 = new Map<String, Object>();
    priceInfo1.put('Previous_Price__c', '900');
    priceInfo1.put('Base_Cost__c', '800');
    priceInfo1.put('Suggested_Price__c', '950');
    priceInfo1.put('Base_Date__c', '2024-01-01');
    priceInfo1.put('Expected_Delivery__c', '2024-02-01');
    priceInfo1.put('Lead_Time__c', '30 days');
    priceInfo1.put('Refurbish_Level__c', 'Level1');
    priceInfo1.put('Reference_Flag__c', 'Y');
    priceInfo1.put('Material_Change_Oring__c', '100');
    priceInfo1.put('Material_Change_Face__c', '200');
    priceInfo1.put('Material_Change_Metal__c', '300');
    item1.put('priceInfo', priceInfo1);

    itemsToCreate.add(item1);

    Map<String, Object> item2 = new Map<String, Object>();
    item2.put('referenceNo', 'REF002');
    item2.put('productCode', 'PROD002');
    item2.put('productName', 'Test Product 2');
    item2.put('drawingNo', 'DWG002');
    item2.put('custItemNo', 'ITEM002');
    item2.put('unit', 'EA');
    item2.put('quantity', '1');
    item2.put('unitPrice', '2000');
    item2.put('totalPrice', '2000');
    item2.put('productCategory', pricebookEntryId2);
    item2.put('order', 2);
    item2.put('repairNo', 'REP002');
    item2.put('note', 'Test Note 2');

    // 단가정보 추가 (일부 필드만)
    Map<String, Object> priceInfo2 = new Map<String, Object>();
    priceInfo2.put('Previous_Price__c', '1800');
    priceInfo2.put('Base_Cost__c', '1500');
    priceInfo2.put('Lead_Time__c', '45 days');
    priceInfo2.put('Refurbish_Level__c', 'Level2');
    item2.put('priceInfo', priceInfo2);

    itemsToCreate.add(item2);

    // saveQuoteLineItems 메서드 호출 (생성만)
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItemsUpdateOnly() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 조회
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, Product2Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 1
    ];
    Id pricebookEntryId = pricebookEntries[0].Id;

    // 먼저 견적 행아이템 생성
    List<Object> itemsToCreate = new List<Object>();
    Map<String, Object> item1 = new Map<String, Object>();
    item1.put('referenceNo', 'REF001');
    item1.put('productCode', 'PROD001');
    item1.put('productName', 'Test Product 1');
    item1.put('drawingNo', 'DWG001');
    item1.put('custItemNo', 'ITEM001');
    item1.put('unit', 'EA');
    item1.put('quantity', '2');
    item1.put('unitPrice', '1000');
    item1.put('productCategory', pricebookEntryId);
    itemsToCreate.add(item1);

    Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    // 생성된 견적 행아이템 조회
    List<QuoteLineItem> createdItems = [
      SELECT Id
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
    ];
    String itemId = createdItems[0].Id;

    // 업데이트할 견적 행아이템 데이터 준비
    List<Object> itemsToUpdate = new List<Object>();
    Map<String, Object> updateItem = new Map<String, Object>();
    updateItem.put('salesforceId', itemId);
    updateItem.put('referenceNo', 'REF001_UPDATED');
    updateItem.put('productCode', 'PROD001_UPDATED');
    updateItem.put('productName', 'Test Product 1 Updated');
    updateItem.put('drawingNo', 'DWG001_UPDATED');
    updateItem.put('custItemNo', 'ITEM001_UPDATED');
    updateItem.put('unit', 'EA');
    updateItem.put('quantity', '3');
    updateItem.put('unitPrice', '1500');
    updateItem.put('totalPrice', '4500');
    updateItem.put('repairNo', 'REP001_UPDATED');
    updateItem.put('note', 'Updated Note');

    // 단가정보 업데이트
    Map<String, Object> updatePriceInfo = new Map<String, Object>();
    updatePriceInfo.put('Previous_Price__c', '1200');
    updatePriceInfo.put('Base_Cost__c', '1000');
    updatePriceInfo.put('Suggested_Price__c', '1300');
    updatePriceInfo.put('Base_Date__c', '2024-03-01');
    updatePriceInfo.put('Expected_Delivery__c', '2024-04-01');
    updatePriceInfo.put('Lead_Time__c', '60 days');
    updatePriceInfo.put('Refurbish_Level__c', 'Level2');
    updatePriceInfo.put('Reference_Flag__c', 'N');
    updatePriceInfo.put('Material_Change_Oring__c', '150');
    updatePriceInfo.put('Material_Change_Face__c', '250');
    updatePriceInfo.put('Material_Change_Metal__c', '350');
    updateItem.put('priceInfo', updatePriceInfo);

    itemsToUpdate.add(updateItem);

    // saveQuoteLineItems 메서드 호출 (업데이트만)
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      null,
      itemsToUpdate,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItemsDeleteOnly() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 조회
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, Product2Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 1
    ];
    Id pricebookEntryId = pricebookEntries[0].Id;

    // 먼저 견적 행아이템 생성
    List<Object> itemsToCreate = new List<Object>();
    Map<String, Object> item1 = new Map<String, Object>();
    item1.put('referenceNo', 'REF001');
    item1.put('productCode', 'PROD001');
    item1.put('productName', 'Test Product 1');
    item1.put('drawingNo', 'DWG001');
    item1.put('custItemNo', 'ITEM001');
    item1.put('unit', 'EA');
    item1.put('quantity', '2');
    item1.put('unitPrice', '1000');
    item1.put('productCategory', pricebookEntryId);
    itemsToCreate.add(item1);

    Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    // 생성된 견적 행아이템 조회
    List<QuoteLineItem> createdItems = [
      SELECT Id
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
    ];
    List<String> itemsToDelete = new List<String>();
    for (QuoteLineItem item : createdItems) {
      itemsToDelete.add(item.Id);
    }

    // saveQuoteLineItems 메서드 호출 (삭제만)
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      null,
      null,
      itemsToDelete,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItemsAllOperations() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('endUser', endUserId);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 조회
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, Product2Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 3
    ];
    Id pricebookEntryId1 = pricebookEntries[0].Id;
    Id pricebookEntryId2 = pricebookEntries.size() > 1
      ? pricebookEntries[1].Id
      : pricebookEntries[0].Id;
    Id pricebookEntryId3 = pricebookEntries.size() > 2
      ? pricebookEntries[2].Id
      : pricebookEntries[0].Id;

    // 먼저 견적 행아이템 생성
    List<Object> initialItems = new List<Object>();
    Map<String, Object> item1 = new Map<String, Object>();
    item1.put('referenceNo', 'REF001');
    item1.put('productCode', 'PROD001');
    item1.put('productName', 'Test Product 1');
    item1.put('drawingNo', 'DWG001');
    item1.put('custItemNo', 'ITEM001');
    item1.put('unit', 'EA');
    item1.put('quantity', '2');
    item1.put('unitPrice', '1000');
    item1.put('productCategory', pricebookEntryId1);
    initialItems.add(item1);

    Map<String, Object> item2 = new Map<String, Object>();
    item2.put('referenceNo', 'REF002');
    item2.put('productCode', 'PROD002');
    item2.put('productName', 'Test Product 2');
    item2.put('drawingNo', 'DWG002');
    item2.put('custItemNo', 'ITEM002');
    item2.put('unit', 'EA');
    item2.put('quantity', '1');
    item2.put('unitPrice', '2000');
    item2.put('productCategory', pricebookEntryId2);
    initialItems.add(item2);

    Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      initialItems,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    // 생성된 견적 행아이템 조회
    List<QuoteLineItem> createdItems = [
      SELECT Id
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
    ];
    String itemToUpdateId = createdItems[0].Id;
    String itemToDeleteId = createdItems[1].Id;

    // 새로운 생성, 업데이트, 삭제 데이터 준비
    List<Object> itemsToCreate = new List<Object>();
    Map<String, Object> newItem = new Map<String, Object>();
    newItem.put('referenceNo', 'REF003');
    newItem.put('productCode', 'PROD003');
    newItem.put('productName', 'Test Product 3');
    newItem.put('drawingNo', 'DWG003');
    newItem.put('custItemNo', 'ITEM003');
    newItem.put('unit', 'EA');
    newItem.put('quantity', '1');
    newItem.put('unitPrice', '3000');
    newItem.put('productCategory', pricebookEntryId3);
    itemsToCreate.add(newItem);

    List<Object> itemsToUpdate = new List<Object>();
    Map<String, Object> updateItem = new Map<String, Object>();
    updateItem.put('salesforceId', itemToUpdateId);
    updateItem.put('referenceNo', 'REF001_UPDATED');
    updateItem.put('productCode', 'PROD001_UPDATED');
    updateItem.put('productName', 'Test Product 1 Updated');
    updateItem.put('drawingNo', 'DWG001_UPDATED');
    updateItem.put('custItemNo', 'ITEM001_UPDATED');
    updateItem.put('unit', 'EA');
    updateItem.put('quantity', '3');
    updateItem.put('unitPrice', '1500');
    itemsToUpdate.add(updateItem);

    List<String> itemsToDelete = new List<String>();
    itemsToDelete.add(itemToDeleteId);

    // saveQuoteLineItems 메서드 호출 (모든 작업)
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      itemsToUpdate,
      itemsToDelete,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItemsEmptyLists() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // saveQuoteLineItems 메서드 호출 (빈 리스트들)
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      new List<Object>(),
      new List<Object>(),
      new List<String>(),
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItemsNullLists() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // saveQuoteLineItems 메서드 호출 (null 리스트들)
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      null,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testGetExistingQuoteLineItems() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 조회
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, Product2Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 3
    ];
    Id pricebookEntryId1 = pricebookEntries[0].Id;
    Id pricebookEntryId2 = pricebookEntries.size() > 1
      ? pricebookEntries[1].Id
      : pricebookEntries[0].Id;
    Id pricebookEntryId3 = pricebookEntries.size() > 2
      ? pricebookEntries[2].Id
      : pricebookEntries[0].Id;

    // 견적 행아이템 생성
    List<Object> itemsToCreate = new List<Object>();

    Map<String, Object> item1 = new Map<String, Object>();
    item1.put('referenceNo', 'REF001');
    item1.put('productCode', 'PROD001');
    item1.put('productName', 'Test Product 1');
    item1.put('drawingNo', 'DWG001');
    item1.put('custItemNo', 'ITEM001');
    item1.put('unit', 'EA');
    item1.put('quantity', '2');
    item1.put('unitPrice', '1000');
    item1.put('totalPrice', '2000');
    item1.put('productCategory', pricebookEntryId1);
    item1.put('order', 1);
    item1.put('repairNo', 'REP001');
    item1.put('note', 'Test Note 1');

    // 단가정보 추가
    Map<String, Object> priceInfo1 = new Map<String, Object>();
    priceInfo1.put('Previous_Price__c', '900');
    priceInfo1.put('Base_Cost__c', '800');
    priceInfo1.put('Suggested_Price__c', '950');
    priceInfo1.put('Base_Date__c', '2024-01-01');
    priceInfo1.put('Expected_Delivery__c', '2024-02-01');
    priceInfo1.put('Lead_Time__c', '30 days');
    priceInfo1.put('Refurbish_Level__c', 'Level2');
    priceInfo1.put('Reference_Flag__c', 'Y');
    priceInfo1.put('Material_Change_Oring__c', '100');
    priceInfo1.put('Material_Change_Face__c', '200');
    priceInfo1.put('Material_Change_Metal__c', '300');
    item1.put('priceInfo', priceInfo1);

    itemsToCreate.add(item1);

    Map<String, Object> item2 = new Map<String, Object>();
    item2.put('referenceNo', 'REF002');
    item2.put('productCode', 'PROD002');
    item2.put('productName', 'Test Product 2');
    item2.put('drawingNo', 'DWG002');
    item2.put('custItemNo', 'ITEM002');
    item2.put('unit', 'EA');
    item2.put('quantity', '1');
    item2.put('unitPrice', '2000');
    item2.put('totalPrice', '2000');
    item2.put('productCategory', pricebookEntryId2);
    item2.put('order', 2);
    item2.put('repairNo', 'REP002');
    item2.put('note', 'Test Note 2');

    // 단가정보 추가 (일부 필드만)
    Map<String, Object> priceInfo2 = new Map<String, Object>();
    priceInfo2.put('Previous_Price__c', '1800');
    priceInfo2.put('Base_Cost__c', '1500');
    priceInfo2.put('Lead_Time__c', '45 days');
    priceInfo2.put('Refurbish_Level__c', 'Level2');
    item2.put('priceInfo', priceInfo2);

    itemsToCreate.add(item2);

    Map<String, Object> item3 = new Map<String, Object>();
    item3.put('referenceNo', 'REF003');
    item3.put('productCode', 'PROD003');
    item3.put('productName', 'Test Product 3');
    item3.put('drawingNo', 'DWG003');
    item3.put('custItemNo', 'ITEM003');
    item3.put('unit', 'EA');
    item3.put('quantity', '3');
    item3.put('unitPrice', '1500');
    item3.put('totalPrice', '4500');
    item3.put('productCategory', pricebookEntryId3);
    item3.put('order', 3);
    item3.put('repairNo', 'REP003');
    item3.put('note', 'Test Note 3');

    // 단가정보 추가 (빈 값들 포함)
    Map<String, Object> priceInfo3 = new Map<String, Object>();
    priceInfo3.put('Previous_Price__c', '');
    priceInfo3.put('Base_Cost__c', '');
    priceInfo3.put('Suggested_Price__c', '');
    priceInfo3.put('Base_Date__c', '');
    priceInfo3.put('Expected_Delivery__c', '');
    priceInfo3.put('Lead_Time__c', '');
    priceInfo3.put('Refurbish_Level__c', '');
    priceInfo3.put('Reference_Flag__c', '');
    priceInfo3.put('Material_Change_Oring__c', '');
    priceInfo3.put('Material_Change_Face__c', '');
    priceInfo3.put('Material_Change_Metal__c', '');
    item3.put('priceInfo', priceInfo3);

    itemsToCreate.add(item3);

    // 견적 행아이템 저장
    Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    // getExistingQuoteLineItems 메서드 호출
    List<Map<String, Object>> result = Ctr_CreateQuote.getExistingQuoteLineItems(
      quoteId
    );

    Test.stopTest();
  }

  @isTest
  static void testGetExistingQuoteLineItemsEmpty() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('endUser', endUserId);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // getExistingQuoteLineItems 메서드 호출 (빈 견적)
    List<Map<String, Object>> result = Ctr_CreateQuote.getExistingQuoteLineItems(
      quoteId
    );

    Test.stopTest();
  }

  @isTest
  static void testGetQuoteAccountOpportunityInfo() {
    Test.startTest();

    // 기회 및 기타 데이터 준비
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 1];
    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;

    // 간단한 견적 생성
    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('endUser', accounts[0].Id);
    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // 메서드 호출
    Map<String, String> info = Ctr_CreateQuote.getQuoteAccountOpportunityInfo(
      quoteId
    );

    Test.stopTest();
  }

  @isTest
  static void testGetApplicationTeamUsers() {
    Test.startTest();
    List<User> users = Ctr_CreateQuote.getApplicationTeamUsers();
    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineItemsWithPriceInfo() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 4];
    List<Package__c> packages = [SELECT Id FROM Package__c LIMIT 1];
    List<Project__c> projects = [SELECT Id FROM Project__c LIMIT 1];
    List<Contact> contacts = [SELECT Id FROM Contact LIMIT 1];

    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;
    Id accountId = opportunities[0].AccountId;
    Id endUserId = accounts[0].Id;
    Id epcId = accounts[1].Id;
    Id packageId = packages[0].Id;
    Id projectId = projects[0].Id;
    Id contactId = contacts[0].Id;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountId', accountId);
    quoteData.put('endUser', endUserId);
    quoteData.put('accountName', accounts[0].Name);
    quoteData.put('epc', epcId);
    quoteData.put('project', projectId);
    quoteData.put('package', packageId);
    quoteData.put('accountContactOwner', contactId);
    quoteData.put(
      'quoteReceivedDate',
      DateTime.now().format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'requestedDueDate',
      DateTime.now().addDays(1).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'adjustedDueDate',
      DateTime.now().addDays(2).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put(
      'specificationSubmissionDate',
      DateTime.now().addDays(3).format('yyyy-MM-dd HH:mm:ss')
    );
    quoteData.put('equipmentType', '201');
    quoteData.put('requestType', '1');
    quoteData.put('quoteProgressStatus', '진행중');
    quoteData.put('baseCurrencyUnit', 'KRW');
    quoteData.put('language', 'KOR');
    quoteData.put('expireTerm', '3');
    quoteData.put('expireTermUnit', 'MM');
    quoteData.put('delivTerm', '3');
    quoteData.put('delivStatus', '1');
    quoteData.put('delivTermUnit', 'MM');
    quoteData.put('deliveryAddress', 'Test Delivery Address');
    quoteData.put('internalRemarks', 'Internal Test Remarks');
    quoteData.put('externalRemarks', 'External Test Remarks');

    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 조회
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, Product2Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 1
    ];
    Id pricebookEntryId = pricebookEntries[0].Id;

    // 단가정보가 없는 견적 행아이템 생성
    List<Object> itemsToCreate = new List<Object>();
    Map<String, Object> item1 = new Map<String, Object>();
    item1.put('referenceNo', 'REF001');
    item1.put('productCode', 'PROD001');
    item1.put('productName', 'Test Product 1');
    item1.put('drawingNo', 'DWG001');
    item1.put('custItemNo', 'ITEM001');
    item1.put('unit', 'EA');
    item1.put('quantity', '2');
    item1.put('unitPrice', '1000');
    item1.put('totalPrice', '2000');
    item1.put('productCategory', pricebookEntryId);
    item1.put('order', 1);
    item1.put('repairNo', 'REP001');
    item1.put('note', 'Test Note 1');
    // priceInfo 없음
    itemsToCreate.add(item1);

    // 단가정보가 null인 견적 행아이템 생성
    Map<String, Object> item2 = new Map<String, Object>();
    item2.put('referenceNo', 'REF002');
    item2.put('productCode', 'PROD002');
    item2.put('productName', 'Test Product 2');
    item2.put('drawingNo', 'DWG002');
    item2.put('custItemNo', 'ITEM002');
    item2.put('unit', 'EA');
    item2.put('quantity', '1');
    item2.put('unitPrice', '2000');
    item2.put('totalPrice', '2000');
    item2.put('productCategory', pricebookEntryId);
    item2.put('order', 2);
    item2.put('repairNo', 'REP002');
    item2.put('note', 'Test Note 2');
    item2.put('priceInfo', null); // null priceInfo
    itemsToCreate.add(item2);

    // saveQuoteLineItems 메서드 호출
    Map<String, Object> result = Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testCreateQuoteLineItemOptionalFieldsCoverage() {
    Test.startTest();

    // 견적 생성
    List<Opportunity> opportunities = [
      SELECT Id, OwnerId, AccountId
      FROM Opportunity
      LIMIT 1
    ];
    List<Account> accounts = [SELECT Id, Name FROM Account LIMIT 1];
    Id opportunityId = opportunities[0].Id;
    Id ownerId = opportunities[0].OwnerId;

    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opportunityId);
    quoteData.put('ownerId', ownerId);
    quoteData.put('accountName', accounts[0].Name);
    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 준비
    List<PricebookEntry> pricebookEntries = [
      SELECT Id, CurrencyIsoCode
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 1
    ];
    Id pricebookEntryId = pricebookEntries[0].Id;

    // 선택 필드 전체 커버리지용 아이템 (값 채워진 케이스)
    Map<String, Object> richItem = new Map<String, Object>();
    richItem.put('referenceNo', 'REFCOV');
    richItem.put('productCode', 'PCOV');
    richItem.put('productName', 'Name COV');
    richItem.put('drawingNo', 'DWG-COV');
    richItem.put('dwgRev', 'A');
    richItem.put('dwgSheetNo', '1');
    richItem.put('itemNo', 'ITEMNO');
    richItem.put('custItemNo', 'CUSTNO');
    richItem.put('unit', 'EA');
    richItem.put('quantity', '5');
    richItem.put('totalPrice', '12345');
    richItem.put('unitPrice', '1234');
    richItem.put('repairNo', 'RN');
    richItem.put('note', 'note');
    richItem.put('deNde', 'DE');
    richItem.put('equipmentType', '201');
    richItem.put('equipmentQuantity', '2');
    richItem.put('service', 'SVC');
    richItem.put('product', 'PRD');
    richItem.put('apiPlan', 'PLAN');
    richItem.put('orderUnitPrice', '111');
    richItem.put('orderTotalPrice', '222');
    richItem.put('listPrice', '333');
    richItem.put('listPriceTotal', '444');
    richItem.put('directPrice', '555');
    richItem.put('directTotalPrice', '666');
    richItem.put('cost2', '777');
    richItem.put('costTotalPrice', '888');
    richItem.put('priceType', 'NEW');
    richItem.put('refurbishLevel', 'Level3');
    richItem.put('referenceFlag', 'Y');
    richItem.put('surchargeOring', '10');
    richItem.put('surchargeFace', '20');
    richItem.put('surchargeMatl', '30');
    richItem.put('productCategory', pricebookEntryId);

    Map<String, Object> priceInfoRich = new Map<String, Object>();
    priceInfoRich.put('Previous_Price__c', '900');
    priceInfoRich.put('Base_Cost__c', '800');
    priceInfoRich.put('Sales_Price__c', '950');
    priceInfoRich.put('List_Price_API__c', '1000');
    priceInfoRich.put('Price_Ku__c', 'KU');
    priceInfoRich.put('Base_Date__c', '2024-01-01');
    priceInfoRich.put('EXP_Delivery__c', '2024-02-01');
    priceInfoRich.put('Lead_Time__c', '30 days');
    priceInfoRich.put('Ref_Level__c', 'Level1');
    priceInfoRich.put('Reference_Flag__c', 'Y');
    priceInfoRich.put('Material_Change_Oring__c', '100');
    priceInfoRich.put('Material_Change_Face__c', '200');
    priceInfoRich.put('Material_Change_Metal__c', '300');
    richItem.put('priceInfo', priceInfoRich);

    // 선택 필드 빈값 커버리지용 아이템 (빈/누락 케이스)
    Map<String, Object> blankItem = new Map<String, Object>();
    blankItem.put('referenceNo', 'REFBLK');
    blankItem.put('productCode', 'PBLK');
    blankItem.put('productName', 'Name BLK');
    blankItem.put('drawingNo', '');
    blankItem.put('dwgRev', '');
    blankItem.put('dwgSheetNo', '');
    blankItem.put('itemNo', '');
    blankItem.put('custItemNo', '');
    blankItem.put('unit', '');
    blankItem.put('quantity', '');
    blankItem.put('totalPrice', '');
    blankItem.put('unitPrice', '');
    blankItem.put('repairNo', '');
    blankItem.put('note', '');
    blankItem.put('deNde', null);
    blankItem.put('equipmentType', null);
    blankItem.put('equipmentQuantity', '');
    blankItem.put('service', null);
    blankItem.put('product', null);
    blankItem.put('apiPlan', null);
    blankItem.put('orderUnitPrice', '');
    blankItem.put('orderTotalPrice', '');
    blankItem.put('listPrice', '');
    blankItem.put('listPriceTotal', '');
    blankItem.put('directPrice', '');
    blankItem.put('directTotalPrice', '');
    blankItem.put('cost2', '');
    blankItem.put('costTotalPrice', '');
    blankItem.put('priceType', 'New');
    blankItem.put('refurbishLevel', 'Level1');
    blankItem.put('referenceFlag', 'N');
    blankItem.put('surchargeOring', '');
    blankItem.put('surchargeFace', '');
    blankItem.put('surchargeMatl', '');
    blankItem.put('productCategory', pricebookEntryId);

    Map<String, Object> priceInfoBlank = new Map<String, Object>();
    priceInfoBlank.put('Previous_Price__c', '');
    priceInfoBlank.put('Base_Cost__c', '');
    priceInfoBlank.put('Sales_Price__c', '');
    priceInfoBlank.put('List_Price_API__c', '');
    priceInfoBlank.put('Price_Ku__c', '');
    priceInfoBlank.put('Base_Date__c', '');
    priceInfoBlank.put('EXP_Delivery__c', '');
    priceInfoBlank.put('Lead_Time__c', '');
    priceInfoBlank.put('Ref_Level__c', '');
    priceInfoBlank.put('Reference_Flag__c', '');
    priceInfoBlank.put('Material_Change_Oring__c', '');
    priceInfoBlank.put('Material_Change_Face__c', '');
    priceInfoBlank.put('Material_Change_Metal__c', '');
    blankItem.put('priceInfo', priceInfoBlank);

    List<Object> itemsToCreate = new List<Object>();
    itemsToCreate.add(richItem);
    itemsToCreate.add(blankItem);

    // 저장 호출로 매핑 로직 커버
    Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      '0.06',
      'KRW',
      '2025-01-01'
    );

    Test.stopTest();
  }

  @isTest
  static void testSearchAssetByItemNo() {
    Test.startTest();

    // 테스트 데이터 준비
    List<Account> accounts = [SELECT Id FROM Account LIMIT 2];
    Id accountId1 = accounts[0].Id;
    Id accountId2 = accounts.size() > 1 ? accounts[1].Id : accounts[0].Id;

    // Account에 Cust_Cd__c와 Rep_Cust_Cd__c 설정
    Account acc1 = new Account(Id = accountId1);
    acc1.Cust_Cd__c = 'TEST_CUST_001';
    acc1.Rep_Cust_Cd__c = 'TEST_REP_001';
    update acc1;

    Account acc2 = new Account(Id = accountId2);
    acc2.Cust_Cd__c = 'TEST_CUST_002';
    acc2.Rep_Cust_Cd__c = null;
    update acc2;

    // Product 조회
    List<Product2> products = [SELECT Id FROM Product2 LIMIT 2];
    Id productId1 = products[0].Id;
    Id productId2 = products.size() > 1 ? products[1].Id : products[0].Id;

    // Asset 생성 - Rep_Cust_Cd__c로 검색되는 경우
    // F_Account_Rep_Cust_Cd__c와 F_Account_Cust_Cd__c는 Account의 수식 필드이므로
    // Account의 Rep_Cust_Cd__c와 Cust_Cd__c를 설정하면 자동으로 계산됨
    Asset asset1 = new Asset();
    asset1.Name = '[Test] Asset Rep Cust';
    asset1.AccountId = accountId1;
    asset1.Product2Id = productId1;
    asset1.Item_No__c = 'ITEM_REP_001';
    asset1.Company__c = 'FKSM';
    asset1.BoM__c = 'BOM_REP_001';
    asset1.Dwg_No__c = 'DWG_REP_001';
    insert asset1;

    // Asset 생성 - Cust_Cd__c로 검색되는 경우
    Asset asset2 = new Asset();
    asset2.Name = '[Test] Asset Cust';
    asset2.AccountId = accountId2;
    asset2.Product2Id = productId2;
    asset2.Item_No__c = 'ITEM_CUST_001';
    asset2.Company__c = 'FKSM';
    asset2.BoM__c = 'BOM_CUST_001';
    asset2.Dwg_No__c = 'DWG_CUST_001';
    insert asset2;

    // 케이스 1: itemNo가 비어있는 경우
    Id result1 = Ctr_CreateQuote.searchAssetByItemNo(
      '',
      accountId1,
      'TEST_REP_001',
      'TEST_CUST_001'
    );

    // 케이스 2: itemNo가 null인 경우
    Id result2 = Ctr_CreateQuote.searchAssetByItemNo(
      null,
      accountId1,
      'TEST_REP_001',
      'TEST_CUST_001'
    );

    // 케이스 3: useCustRepCustCd가 있고 Asset이 있는 경우
    Id result3 = Ctr_CreateQuote.searchAssetByItemNo(
      'ITEM_REP_001',
      accountId1,
      'TEST_REP_001',
      'TEST_CUST_001'
    );

    // 케이스 4: useCustRepCustCd가 있고 Asset이 없는 경우
    Id result4 = Ctr_CreateQuote.searchAssetByItemNo(
      'ITEM_NOT_FOUND',
      accountId1,
      'TEST_REP_001',
      'TEST_CUST_001'
    );

    // 케이스 5: useCustRepCustCd가 없고 useCustCustCd가 있고 Asset이 있는 경우
    Id result5 = Ctr_CreateQuote.searchAssetByItemNo(
      'ITEM_CUST_001',
      accountId2,
      null,
      'TEST_CUST_002'
    );

    // 케이스 6: useCustRepCustCd가 없고 useCustCustCd가 있고 Asset이 없는 경우
    Id result6 = Ctr_CreateQuote.searchAssetByItemNo(
      'ITEM_NOT_FOUND',
      accountId2,
      null,
      'TEST_CUST_002'
    );

    // 케이스 7: useCustRepCustCd가 없고 useCustCustCd도 없는 경우
    Id result7 = Ctr_CreateQuote.searchAssetByItemNo(
      'ITEM_ANY',
      accountId1,
      null,
      null
    );

    // 케이스 8: useCustRepCustCd가 빈 문자열인 경우 (Cust_Cd__c로 검색)
    Id result8 = Ctr_CreateQuote.searchAssetByItemNo(
      'ITEM_CUST_001',
      accountId2,
      '',
      'TEST_CUST_002'
    );

    Test.stopTest();
  }
}
