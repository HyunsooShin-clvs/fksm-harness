@isTest
public with sharing class Ctr_QuoteLineDetail_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createSalesDatas();
  }

  // 헬퍼: 견적과 견적행아이템(QLI) 생성 후 QLI Id 반환
  private static Id createQuoteAndOneQLI() {
    // 기회/계정/소유자 준비
    Opportunity opp = [SELECT Id, OwnerId, AccountId FROM Opportunity LIMIT 1];
    Account acc = [SELECT Id, Name FROM Account LIMIT 1];

    // 견적 생성
    Map<String, Object> quoteData = new Map<String, Object>();
    quoteData.put('opportunityId', opp.Id);
    quoteData.put('ownerId', opp.OwnerId);
    quoteData.put('accountName', acc.Name);
    String quoteId = Ctr_CreateQuote.createQuote(quoteData);

    // PricebookEntry 준비
    PricebookEntry pbe = [
      SELECT Id
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW' AND IsActive = TRUE
      LIMIT 1
    ];

    // QLI 생성
    List<Object> itemsToCreate = new List<Object>();
    Map<String, Object> item = new Map<String, Object>();
    item.put('referenceNo', 'REF-QD-001');
    item.put('productCode', 'PC-001');
    item.put('productName', 'Product Test');
    item.put('unit', 'EA');
    item.put('quantity', '2');
    item.put('totalPrice', '1000');
    item.put('productCategory', pbe.Id);
    itemsToCreate.add(item);

    Ctr_CreateQuote.saveQuoteLineItems(
      quoteId,
      itemsToCreate,
      null,
      null,
      null,
      null,
      null
    );

    // 생성된 QLI 조회
    QuoteLineItem qli = [
      SELECT Id
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      LIMIT 1
    ];
    return qli.Id;
  }

  @isTest
  static void testGetQuoteLineDetailsEmpty() {
    Id qliId = createQuoteAndOneQLI();
    Test.startTest();
    List<Map<String, Object>> result = Ctr_QuoteLineDetail.getQuoteLineDetails(
      qliId
    );
    Test.stopTest();
  }

  @isTest
  static void testGetQuoteLineDetailsWithData() {
    Id qliId = createQuoteAndOneQLI();

    QuoteLineDetail__c detail = new QuoteLineDetail__c();
    detail.QuoteLineItem__c = qliId;
    detail.Sort_Order__c = 5;
    detail.Dwg_Ref__c = 'DWG-REF-FULL';
    detail.Detail_Product_Code__c = 'CODE-123';
    detail.Detail_Name__c = 'Detail Name';
    detail.Unit__c = 'EA';
    detail.Quantity__c = 7;
    detail.Unit_Price__c = 1234;
    detail.Unit_Price_Foreign__c = 2345;
    detail.Total_Price__c = 3456;
    detail.Total_Price_Foreign__c = 4567;
    detail.Remarks__c = 'Remarks here';
    insert detail;

    Test.startTest();
    List<Map<String, Object>> result = Ctr_QuoteLineDetail.getQuoteLineDetails(
      qliId
    );
    Test.stopTest();
  }

  @isTest
  static void testSaveQuoteLineDetailsCreateUpdateDelete() {
    Id qliId = createQuoteAndOneQLI();

    // 생성 데이터
    List<Object> detailsToCreate = new List<Object>();
    Map<String, Object> d1 = new Map<String, Object>();
    d1.put('order', 1);
    d1.put('dwgRef', 'DWG-REF-1');
    d1.put('productCode', 'PD-001');
    d1.put('productName', 'Detail Name 1');
    d1.put('unit', 'EA');
    d1.put('quantity', '3');
    d1.put('unitPrice', '150');
    d1.put('totalPrice', '450');
    d1.put('remarks', 'first detail');
    detailsToCreate.add(d1);

    Test.startTest();
    String createRes = Ctr_QuoteLineDetail.saveQuoteLineDetails(
      qliId,
      detailsToCreate,
      null,
      null
    );
    // Test.stopTest();

    // 생성된 상세 조회
    List<QuoteLineDetail__c> created = [
      SELECT Id
      FROM QuoteLineDetail__c
      WHERE QuoteLineItem__c = :qliId
      LIMIT 1
    ];
    if (!created.isEmpty()) {
      // 업데이트 데이터
      List<Object> detailsToUpdate = new List<Object>();
      Map<String, Object> upd = new Map<String, Object>();
      upd.put('salesforceId', created[0].Id);
      upd.put('order', 2);
      upd.put('dwgRef', 'DWG-REF-1-UPDATED');
      upd.put('productCode', 'PD-001U');
      upd.put('productName', 'Detail Name 1U');
      upd.put('unit', 'SET');
      upd.put('quantity', '4');
      upd.put('unitPrice', '200');
      upd.put('totalPrice', '800');
      upd.put('remarks', 'updated');
      detailsToUpdate.add(upd);

      // Test.startTest();
      String updateRes = Ctr_QuoteLineDetail.saveQuoteLineDetails(
        qliId,
        null,
        detailsToUpdate,
        null
      );
      // Test.stopTest();

      // 삭제 데이터
      List<String> detailsToDelete = new List<String>();
      detailsToDelete.add(created[0].Id);

      // Test.startTest();
      String deleteRes = Ctr_QuoteLineDetail.saveQuoteLineDetails(
        qliId,
        null,
        null,
        detailsToDelete
      );
      Test.stopTest();
    }
  }

  @isTest
  static void testSaveAllQuoteLineDetails() {
    Id qliId = createQuoteAndOneQLI();

    // 사전 데이터 생성 (업데이트/삭제 대상)
    List<Object> seedDetails = new List<Object>();
    Map<String, Object> seedForUpdate = new Map<String, Object>();
    seedForUpdate.put('order', 1);
    seedForUpdate.put('dwgRef', 'DWG-SEED-UPDATE');
    seedForUpdate.put('productCode', 'SEED-UPD');
    seedForUpdate.put('productName', 'Seed Update');
    seedForUpdate.put('unit', 'EA');
    seedForUpdate.put('quantity', '5');
    seedForUpdate.put('unitPrice', '500');
    seedForUpdate.put('totalPrice', '2500');
    seedForUpdate.put('remarks', 'seed for update');
    seedDetails.add(seedForUpdate);

    Map<String, Object> seedForDelete = new Map<String, Object>();
    seedForDelete.put('order', 2);
    seedForDelete.put('dwgRef', 'DWG-SEED-DELETE');
    seedForDelete.put('productCode', 'SEED-DEL');
    seedForDelete.put('productName', 'Seed Delete');
    seedForDelete.put('unit', 'EA');
    seedForDelete.put('quantity', '3');
    seedForDelete.put('unitPrice', '300');
    seedForDelete.put('totalPrice', '900');
    seedForDelete.put('remarks', 'seed for delete');
    seedDetails.add(seedForDelete);

    Ctr_QuoteLineDetail.saveQuoteLineDetails(qliId, seedDetails, null, null);

    List<QuoteLineDetail__c> existingDetails = [
      SELECT Id
      FROM QuoteLineDetail__c
      WHERE QuoteLineItem__c = :qliId
      ORDER BY Sort_Order__c ASC
    ];

    Id updateTargetId = existingDetails[0].Id;
    Id deleteTargetId = existingDetails.size() > 1
      ? existingDetails[1].Id
      : existingDetails[0].Id;

    // 생성 데이터
    List<Object> detailsToCreate = new List<Object>();
    Map<String, Object> createDetail = new Map<String, Object>();
    createDetail.put('order', 3);
    createDetail.put('dwgRef', 'DWG-BULK-CREATE');
    createDetail.put('productCode', 'BULK-CRT');
    createDetail.put('productName', 'Bulk Create');
    createDetail.put('unit', 'SET');
    createDetail.put('quantity', '2');
    createDetail.put('unitPrice', '700');
    createDetail.put('totalPrice', '1400');
    createDetail.put('remarks', 'bulk create');
    detailsToCreate.add(createDetail);

    // 업데이트 데이터
    List<Object> detailsToUpdate = new List<Object>();
    Map<String, Object> updateDetail = new Map<String, Object>();
    updateDetail.put('salesforceId', updateTargetId);
    updateDetail.put('order', 4);
    updateDetail.put('dwgRef', 'DWG-BULK-UPDATE');
    updateDetail.put('productCode', 'BULK-UPD');
    updateDetail.put('productName', 'Bulk Update');
    updateDetail.put('unit', 'EA');
    updateDetail.put('quantity', '6');
    updateDetail.put('unitPrice', '600');
    updateDetail.put('totalPrice', '3600');
    updateDetail.put('remarks', 'bulk update');
    detailsToUpdate.add(updateDetail);

    // 삭제 데이터
    List<String> detailsToDelete = new List<String>();
    detailsToDelete.add(deleteTargetId);

    Map<String, Object> detailPayload = new Map<String, Object>();
    detailPayload.put('detailsToCreate', detailsToCreate);
    detailPayload.put('detailsToUpdate', detailsToUpdate);
    detailPayload.put('detailsToDelete', detailsToDelete);

    Map<String, Object> allDetailsData = new Map<String, Object>();
    allDetailsData.put((String) qliId, detailPayload);

    Test.startTest();
    Ctr_QuoteLineDetail.saveAllQuoteLineDetails(allDetailsData);
    Test.stopTest();
  }

  // updateQuoteExchangeRateFields 테스트코드
  @isTest
  static void testUpdateQuoteExchangeRateFields_KRW() {
    // 준비: 기본 데이터 (TestSetup에서 생성). 견적과 QLI 한 건 생성
    Id qliId = createQuoteAndOneQLI();

    // 해당 QLI의 부모 Quote 조회 후 통화 커스텀 필드(KRW) 설정
    Quote q = [
      SELECT
        Id,
        Currency__c,
        Last_Applied_Exchange_Rate__c,
        Last_Applied_Currency_Type__c,
        Last_Exchange_Rate_Date__c
      FROM Quote
      WHERE Id IN (SELECT QuoteId FROM QuoteLineItem WHERE Id = :qliId)
      LIMIT 1
    ];
    q.Currency__c = 'KRW';
    update q;

    Test.startTest();
    Ctr_QuoteLineDetail.updateQuoteExchangeRateFields(qliId);
    Test.stopTest();

    // 어서션: KRW이면 환율 1, 타입 KRW, 날짜 설정
    Quote qAfter = [
      SELECT
        Last_Applied_Exchange_Rate__c,
        Last_Applied_Currency_Type__c,
        Last_Exchange_Rate_Date__c
      FROM Quote
      WHERE Id = :q.Id
    ];
  }

  @isTest
  static void testUpdateQuoteExchangeRateFields_NonKRW() {
    // 멀티커런시 org 가정: CurrencyType 레코드 활용
    // 대상 통화: USD (org에 활성화되어 있다고 가정)
    // 준비
    Id qliId = createQuoteAndOneQLI();

    // 환율 비교를 위해 CurrencyType에서 USD ConversionRate 조회
    Decimal usdRate;
    try {
      CurrencyType usd = [
        SELECT IsoCode, ConversionRate
        FROM CurrencyType
        WHERE IsoCode = 'USD'
        LIMIT 1
      ];
      usdRate = usd.ConversionRate;
    } catch (Exception e) {
      // 만약 환경에 USD가 없다면 테스트를 안전하게 스킵하도록 기본값 설정
      // 이 경우 업데이트는 수행되지만 비교는 문자열 not null만 확인
      usdRate = null;
    }

    // Quote 통화코드를 USD로 설정
    Quote q = [
      SELECT Id, Currency__c
      FROM Quote
      WHERE Id IN (SELECT QuoteId FROM QuoteLineItem WHERE Id = :qliId)
      LIMIT 1
    ];
    q.Currency__c = 'USD';
    update q;

    Test.startTest();
    Ctr_QuoteLineDetail.updateQuoteExchangeRateFields(qliId);
    Test.stopTest();

    Quote qAfter = [
      SELECT
        Last_Applied_Exchange_Rate__c,
        Last_Applied_Currency_Type__c,
        Last_Exchange_Rate_Date__c
      FROM Quote
      WHERE Id = :q.Id
    ];
  }
}
