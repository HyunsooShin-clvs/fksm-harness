/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.

*파일명: TestDataFactory.cls
*작성자: HS
*생성일자: 2025-06-25
*파일설명: Salesforce Standard Object 테스트 데이터 생성
*주요기능: 
        1. 모든 개체의 테스트 데이터 일괄 생성
        2. 각 개체별로 테스트 데이터 생성
        3. 테스트 사용자 데이터 생성

*수정일자 : 
*수정자 : 
*수정사항: 
*목록
    
        01. createUser()                 - 사용자 생성 / Admin & Portal User (Portal User 생성 시, 조직에 Portal 활성화 되어야 함)
        02. createSalesDatas()           - 모든 Standard Object 데이터 생성
        03. createLeads()                - Lead 데이터 생성
        04. createAccountsAndContacts()  - Account & Contact 데이터 생성
        05. createOpportunities()        - Product & PricebookEntry & Opportunity & Opportunity Line Item 데이터 생성
        06. createContracts()            - Product & PricebookEntry & Contract 데이터 생성
        07. createOrders()               - Product & PricebookEntry & Order & Order Line Item 데이터 생성
        08. createAssets()               - Product & PricebookEntry & Asset 데이터 생성
        09. createCases()                - Case 데이터 생성⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀ 
        10. createTasks()                - Task 데이터 생성⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀ 
        11. createEvents()               - Event 데이터 생성⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀ 
        12. createCampaigns()            - Campaign & Campaign Member 데이터 생성⠀⠀
    ⠀⠀⠀
========================================================================
*/

@isTest
public with sharing class TestDataFactory {
  //^ 생성할 테스트 데이터 수 지정
  // Lead, Account, Product, Campagin
  public static final Integer LEAD_QUANTITY = 10;
  public static final Integer ACCOUNT_QUANTITY = 10;
  public static final Integer PRODUCT_QUANTITY = 10;
  public static final Integer CAMPAIGN_QUANTITY = 10;
  public static final Id PRICEBOOKID = Test.getStandardPricebookId();

  //^ 01. Create Test User
  public static void createUser() {
    List<User> liUsers = new List<User>();

    // Admin User
    Profile apf = [SELECT Id, Name FROM Profile WHERE Name = '시스템 관리자'];
    User au = new User();
    au.FirstName = 'Test';
    au.LastName = 'Admin';
    au.Email = 'test_clvs_admin@testclvs.co.kr';
    au.Username = 'test_clvs_admin@testclvs.co.kr';
    au.EmailEncodingKey = 'ks_c_5601-1987';
    au.Alias = 'Admin';
    au.TimeZoneSidKey = 'Asia/Seoul';
    au.LocaleSidKey = 'ko';
    au.LanguageLocaleKey = 'ko';
    au.ProfileId = apf.Id;
    au.Emp_No__c = '20101';
    au.Department__c = '150110';
    au.IsActive = true;
    liUsers.add(au);

    // Portal User
    // Profile ppf = [SELECT Id FROM Profile WHERE Name = 'Customer Community Plus User'];
    // Account a = new Account(Name = 'Customer Account'); insert a;
    // Contact c = new Contact(AccountId = a.Id, LastName = 'Customer'); insert c;
    // User pu = new User();
    // pu.FirstName = 'Test';
    // pu.LastName = 'Portal';
    // pu.Email = 'test_clvs_portal@testclvs.co.kr';
    // pu.Username = 'test_clvs_portal@testclvs.co.kr';
    // pu.EmailEncodingKey = 'ks_c_5601-1987';
    // pu.Alias = 'Portal';
    // pu.TimeZoneSidKey = 'Asia/Seoul';
    // pu.LocaleSidKey = 'ko';
    // pu.LanguageLocaleKey = 'ko';
    // pu.ProfileId = ppf.Id;
    // pu.ContactId = c.Id;
    // liUsers.add(pu);

    insert liUsers;
  }

  //^ 02. Create Sales Test Data
  public static void createSalesDatas() {
    // ***** Create Lead */
    List<Lead> liLeads = new List<Lead>();
    for (Integer i = 0; i < LEAD_QUANTITY; i++) {
      Lead l = new Lead();
      l.LastName = '[Test] Lead' + i;
      l.Company = '[Test] Company' + i;
      l.Status = 'Open - Not Contacted';
      l.Phone = '02-1234-1234';
      l.MobilePhone = '010-1234-1234';
      l.Email = 'test@test.org';
      liLeads.add(l);
    }
    insert liLeads;

    // ***** Create Account */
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
      a.Cust_Cd__c = '1000' + i;
      a.Vat_Type__c = 'J';
      a.Pay_Unit__c = 'A';
      a.Pay_Cond_Cd__c = '0';
      a.Road_Addr__c = '서울시 강남구 테스트로 123';
      a.Zip_Cd__c = '12345';

      liAccounts.add(a);
    }
    insert liAccounts;

    // ***** Create Contact */
    List<Contact> liContacts = new List<Contact>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Contact c = new Contact();
      c.AccountId = liAccounts.get(i).Id;
      c.LastName = '[Test] Contact' + i;
      c.Phone = '02-1234-1234';
      c.MobilePhone = '010-1234-1234';
      c.Title = '[Test] Title';
      c.Department = '[Test] Department';
      c.BirthDate = Date.valueOf('1999-01-01');
      c.Email = 'test@test.org';
      liContacts.add(c);
    }
    insert liContacts;

    // ***** Create Product */
    List<Product2> liProducts = new List<Product2>();
    for (Integer i = 0; i < PRODUCT_QUANTITY; i++) {
      Product2 p = new Product2();
      p.Name = '[Test] Product' + i;
      p.ProductCode = '[Test] ProductCode' + i;
      p.Product_Code__c = 'P1234' + i;
      p.Is_Basic__c = true;
      liProducts.add(p);
    }
    insert liProducts;

    // ***** Create PricebookEntry */
    // 트리거/자동화로 이미 생성된 Entry가 있을 수 있으므로 먼저 조회 후, 없는 것만 insert
    Set<Id> productIdSet = new Set<Id>();
    for (Product2 p : liProducts) {
      productIdSet.add(p.Id);
    }
    Map<Id, PricebookEntry> pbeByProductId = new Map<Id, PricebookEntry>();
    for (PricebookEntry pbe : [
      SELECT Id, UnitPrice, Product2Id
      FROM PricebookEntry
      WHERE
        Pricebook2Id = :PRICEBOOKID
        AND Product2Id IN :productIdSet
        AND CurrencyIsoCode = 'KRW'
        AND IsActive = TRUE
    ]) {
      pbeByProductId.put(pbe.Product2Id, pbe);
    }
    List<PricebookEntry> newPbes = new List<PricebookEntry>();
    for (Integer i = 0; i < liProducts.size(); i++) {
      if (!pbeByProductId.containsKey(liProducts.get(i).Id)) {
        PricebookEntry pe = new PricebookEntry();
        pe.Pricebook2Id = PRICEBOOKID;
        pe.Product2Id = liProducts.get(i).Id;
        pe.CurrencyIsoCode = 'KRW';
        pe.UnitPrice = (i + 1) * 10000;
        pe.IsActive = true;
        newPbes.add(pe);
      }
    }
    if (!newPbes.isEmpty()) {
      insert newPbes;
      for (PricebookEntry pe : newPbes) {
        pbeByProductId.put(pe.Product2Id, pe);
      }
    }
    List<PricebookEntry> liPricebookEntries = new List<PricebookEntry>();
    for (Product2 p : liProducts) {
      liPricebookEntries.add(pbeByProductId.get(p.Id));
    }

    // ***** Create Opportunity */
    // Opportunity
    List<Opportunity> liOpportunities = new List<Opportunity>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Opportunity o = new Opportunity();
      o.AccountId = liAccounts.get(i).Id;
      o.CurrencyIsoCode = 'KRW';
      o.Pricebook2Id = PRICEBOOKID;
      o.Name = '[Test] Opportunity' + i;
      o.StageName = Math.mod(i, 2) == 0 ? 'Prospecting' : 'Closed Won';
      o.CloseDate = Math.mod(i, 2) == 0
        ? Date.valueOf('2000-01-01')
        : Date.today();
      o.Type = '일반';
      liOpportunities.add(o);
    }
    insert liOpportunities;

    // Opportunity Line Item
    List<OpportunityLineItem> liOpportunityLineItems = new List<OpportunityLineItem>();
    for (Integer i = 0; i < liOpportunities.size(); i++) {
      OpportunityLineItem oi = new OpportunityLineItem();
      oi.OpportunityId = liOpportunities.get(i).Id;
      oi.PricebookEntryId = liPricebookEntries.get(i).Id;
      oi.Product2Id = liProducts.get(i).Id;
      oi.UnitPrice = liPricebookEntries.get(i).UnitPrice;
      oi.Quantity = i + 1;
      oi.Discount = i;
      liOpportunityLineItems.add(oi);
    }
    insert liOpportunityLineItems;

    // Opportunity Item Detail
    List<OpportunityLineDetail__c> liOpportunityLineDetails = new List<OpportunityLineDetail__c>();
    for (Integer i = 0; i < liOpportunityLineItems.size(); i++) {
      for (Integer j = 0; j < 2; j++) {
        OpportunityLineDetail__c old = new OpportunityLineDetail__c();
        old.OpportunityLineItem__c = liOpportunityLineItems.get(i).Id;
        old.Quantity__c = 1;
        old.Unit_Price__c = 10000;
        old.Detail_Product_Code__c = '[Test] ProductCode' + j;
        old.Detail_Name__c = '[Test] ProductName' + j;
        liOpportunityLineDetails.add(old);
      }
    }
    insert liOpportunityLineDetails;

    // ***** Create Quote */
    // Quote
    List<Quote> liQuotes = new List<Quote>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Quote q = new Quote();
      q.Name = '[Test] Quote' + i;
      q.OpportunityId = liOpportunities.get(i).Id;
      q.Pricebook2Id = PRICEBOOKID;
      q.CurrencyIsoCode = 'KRW';
      liQuotes.add(q);
    }
    insert liQuotes;

    // QuoteLineItem
    List<QuoteLineItem> liQuoteItems = new List<QuoteLineItem>();
    for (Integer i = 0; i < liQuotes.size(); i++) {
      QuoteLineItem qli = new QuoteLineItem();
      qli.QuoteId = liQuotes.get(i).Id;
      qli.Product2Id = liProducts.get(i).Id;
      qli.PricebookEntryId = liPricebookEntries.get(i).Id;
      qli.UnitPrice = liPricebookEntries.get(i).UnitPrice;
      qli.Quantity = i + 1;
      liQuoteItems.add(qli);
    }
    insert liQuoteItems;

    // Quote Line Detail
    List<QuoteLineDetail__c> liQuoteLineDetails = new List<QuoteLineDetail__c>();
    for (Integer i = 0; i < liQuoteItems.size(); i++) {
      for (Integer j = 0; j < 2; j++) {
        QuoteLineDetail__c qld = new QuoteLineDetail__c();
        qld.QuoteLineItem__c = liQuoteItems.get(i).Id;
        qld.Quantity__c = 1;
        qld.Unit_Price__c = 10000;
        qld.Detail_Product_Code__c = '[Test] ProductCode' + j;
        qld.Detail_Name__c = '[Test] ProductName' + j;
        liQuoteLineDetails.add(qld);
      }
    }
    insert liQuoteLineDetails;

    // ***** Create Contract */
    // Contract
    List<Contract> liContracts = new List<Contract>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Contract c = new Contract();
      c.AccountId = liAccounts.get(i).Id;
      c.StartDate = Date.today();
      c.Status = 'Draft';
      c.ContractTerm = 12;
      c.SpecialTerms = '[Test] SpecialTerms' + i;
      liContracts.add(c);
    }
    insert liContracts;

    // ***** Create Order */
    // Order
    List<Order> liOrders = new List<Order>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Order o = new Order();
      o.AccountId = liAccounts.get(i).Id;
      o.OpportunityId = liOpportunities.get(i).Id;
      o.ContractId = liContracts.get(i).Id;
      o.Pricebook2Id = PRICEBOOKID;
      o.Status = 'Draft';
      o.EffectiveDate = Date.today();
      liOrders.add(o);
    }
    insert liOrders;

    // Order Line Item
    List<OrderItem> liOrderItems = new List<OrderItem>();
    for (Integer i = 0; i < liOrders.size(); i++) {
      OrderItem oi = new OrderItem();
      oi.OrderId = liOrders.get(i).Id;
      oi.Product2Id = liProducts.get(i).Id;
      oi.PricebookEntryId = liPricebookEntries.get(i).Id;
      oi.UnitPrice = liPricebookEntries.get(i).UnitPrice;
      oi.Quantity = i + 1;
      liOrderItems.add(oi);
    }
    insert liOrderItems;

    // ***** Create Asset */
    List<Asset> liAssets = new List<Asset>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Asset a = new Asset();
      a.Name = '[Test] Asset' + i;
      a.Item_No__c = '[Test] Asset' + i;
      a.AccountId = liAccounts.get(i).Id;
      a.Product2Id = liProducts.get(i).Id;
      a.Quantity = i + 1;
      a.SerialNumber = '[Test] SerialNumber' + i;
      a.InstallDate = Date.today();
      a.UsageEndDate = Date.today();
      a.PurchaseDate = Date.today();
      a.ManufactureDate = Date.today();
      a.Description = '[Test] Description' + i;
      a.Company__c = 'FKSM';
      a.BoM__c = '[Test] BoM' + i;
      a.Dwg_No__c = '[Test] DwgNo' + i;
      liAssets.add(a);
    }
    insert liAssets;

    // ***** Create Case */
    List<Case> liCases = new List<Case>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Case c = new Case();
      c.AccountId = liAccounts.get(i).Id;
      c.ContactId = liContacts.get(i).Id;
      c.Subject = '[Test] Subject' + i;
      c.Description = '[Test] Description' + i;
      c.Status = 'New';
      c.Origin = 'Email';
      liCases.add(c);
    }
    insert liCases;

    // ***** Create Task */
    List<Task> liTasks = new List<Task>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Task t = new Task();
      t.WhatId = liAccounts.get(i).Id;
      t.Subject = '[Test] Subject' + i;
      t.Status = 'Not Started';
      t.Priority = 'Normal';
      t.Description = '[Test] Description' + i;
      t.ActivityDate = Date.today().addDays(1);
      t.Activity_Purpose__c = '영업 활동';
      t.Purpose_Detail__c = '견적';
      liTasks.add(t);
    }
    insert liTasks;

    // ***** Create Event */
    List<Event> liEvents = new List<Event>();
    for (Integer I = 0; i < liAccounts.size(); i++) {
      Event e = new Event();
      e.WhatId = liAccounts.get(i).Id;
      e.Subject = '[Test] Event' + i;
      e.StartDateTime = Datetime.now().addHours(1).addDays(1);
      e.EndDateTime = Datetime.now().addHours(2).addDays(1);
      liEvents.add(e);
    }
    insert liEvents;

    // ***** Create Campaign */
    // Campaign
    List<Campaign> liCampaigns = new List<Campaign>();
    for (Integer i = 0; i < CAMPAIGN_QUANTITY; i++) {
      Campaign c = new Campaign();
      c.Name = '[Test] Campaign' + i;
      c.StartDate = Date.today().addDays(i);
      c.EndDate = Date.today().addDays(i + 1);
      c.IsActive = true;
      liCampaigns.add(c);
    }
    insert liCampaigns;

    // Campaign Member
    List<CampaignMember> liCampaignMember = new List<CampaignMember>();
    for (Integer i = 0; i < liCampaigns.size(); i++) {
      for (Integer j = 0; j < liContacts.size(); j++) {
        CampaignMember cm = new CampaignMember();
        cm.CampaignId = liCampaigns.get(i).Id;
        cm.ContactId = liContacts.get(j).Id;
        cm.Status = 'Sent';
        liCampaignMember.add(cm);
      }
    }
    insert liCampaignMember;
  }

  //^ 03. Create Lead
  public static void createLeads() {
    List<Lead> liLeads = new List<Lead>();
    for (Integer i = 0; i < LEAD_QUANTITY; i++) {
      Lead l = new Lead();
      l.LastName = '[Test] Lead' + i;
      l.Company = '[Test] Company' + i;
      l.Status = 'Open - Not Contacted';
      l.Phone = '02-1234-1234';
      l.MobilePhone = '010-1234-1234';
      l.Email = 'test@test.org';
      liLeads.add(l);
    }
    insert liLeads;
  }

  //^ 04. Create Account & Contact
  public static void createAccountsAndContacts() {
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
      a.Cust_Cd__c = '1000' + i;
      a.Vat_Type__c = 'J';
      a.Pay_Unit__c = 'A';
      a.Pay_Cond_Cd__c = '0';
      a.Assign_Yn__c = 'Y';
      a.Use_Cust_Use_Yn__c = 'Y';
      a.Use_Cust_Qrc_Div__c = '	100000';
      a.Road_Addr__c = '서울시 강남구 테스트로 123';
      a.Zip_Cd__c = '12345';

      liAccounts.add(a);
    }
    insert liAccounts;

    // Contact
    List<Contact> liContacts = new List<Contact>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Contact c = new Contact();
      c.AccountId = liAccounts.get(i).Id;
      c.LastName = '[Test] Contact' + i;
      c.Phone = '02-1234-1234';
      c.MobilePhone = '010-1234-1234';
      c.Title = '[Test] Title';
      c.Department = '[Test] Department';
      c.BirthDate = Date.valueOf('1999-01-01');
      c.Email = 'test@test.org';
      liContacts.add(c);
    }
    insert liContacts;
  }

  //^ 05. Create Opportunity & Quote
  public static void createOpportunities() {
    // Product
    List<Product2> liProducts = new List<Product2>();
    for (Integer i = 0; i < PRODUCT_QUANTITY; i++) {
      Product2 p = new Product2();
      p.Name = '[Test] Product' + i;
      p.ProductCode = '[Test] ProductCode' + i;
      p.Product_Code__c = 'P12345' + i;
      p.Is_Basic__c = true;
      p.Is_Basic_AM__c = true;
      liProducts.add(p);
    }
    insert liProducts;

    // Pricebook
    Set<Id> productIdSet = new Set<Id>();
    for (Product2 p : liProducts) {
      productIdSet.add(p.Id);
    }
    Map<Id, PricebookEntry> pbeByProductId = new Map<Id, PricebookEntry>();
    for (PricebookEntry pbe : [
      SELECT Id, UnitPrice, Product2Id
      FROM PricebookEntry
      WHERE
        Pricebook2Id = :PRICEBOOKID
        AND Product2Id IN :productIdSet
        AND CurrencyIsoCode = 'KRW'
        AND IsActive = TRUE
    ]) {
      pbeByProductId.put(pbe.Product2Id, pbe);
    }
    List<PricebookEntry> newPbes = new List<PricebookEntry>();
    for (Integer i = 0; i < liProducts.size(); i++) {
      if (!pbeByProductId.containsKey(liProducts.get(i).Id)) {
        PricebookEntry pe = new PricebookEntry();
        pe.Pricebook2Id = PRICEBOOKID;
        pe.Product2Id = liProducts.get(i).Id;
        pe.CurrencyIsoCode = 'KRW';
        pe.UnitPrice = (i + 1) * 10000;
        pe.IsActive = true;
        newPbes.add(pe);
      }
    }
    if (!newPbes.isEmpty()) {
      insert newPbes;
      for (PricebookEntry pe : newPbes) {
        pbeByProductId.put(pe.Product2Id, pe);
      }
    }
    List<PricebookEntry> liPricebookEntries = new List<PricebookEntry>();
    for (Product2 p : liProducts) {
      liPricebookEntries.add(pbeByProductId.get(p.Id));
    }

    // Opportunity
    List<Account> liAccounts = [SELECT Id FROM Account];
    List<Opportunity> liOpportunities = new List<Opportunity>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Opportunity o = new Opportunity();
      o.AccountId = liAccounts.get(i).Id;
      // o.Use_Cust__c = liAccounts.get(i).Id;
      o.CurrencyIsoCode = 'KRW';
      o.Pricebook2Id = PRICEBOOKID;
      o.Name = '[Test] Opportunity' + i;
      o.StageName = Math.mod(i, 2) == 0 ? '검토' : '예산견적';
      o.CloseDate = Math.mod(i, 2) == 0
        ? Date.valueOf('2000-01-01')
        : Date.today();
      o.Type = '일반';
      liOpportunities.add(o);
    }
    insert liOpportunities;

    // Opportunity Line Item
    List<OpportunityLineItem> liOpportunityLineItems = new List<OpportunityLineItem>();
    for (Integer i = 0; i < liOpportunities.size(); i++) {
      OpportunityLineItem oi = new OpportunityLineItem();
      oi.OpportunityId = liOpportunities.get(i).Id;
      oi.Product2Id = liProducts.get(i).Id;
      oi.PricebookEntryId = liPricebookEntries.get(i).Id;
      oi.UnitPrice = liPricebookEntries.get(i).UnitPrice;
      oi.Quantity = i + 1;
      oi.Discount = i;
      liOpportunityLineItems.add(oi);
    }
    insert liOpportunityLineItems;

    // Opportunity Item Detail
    List<OpportunityLineDetail__c> liOpportunityLineDetails = new List<OpportunityLineDetail__c>();
    for (Integer i = 0; i < liOpportunityLineItems.size(); i++) {
      for (Integer j = 0; j < 2; j++) {
        OpportunityLineDetail__c old = new OpportunityLineDetail__c();
        old.OpportunityLineItem__c = liOpportunityLineItems.get(i).Id;
        old.Quantity__c = 1;
        old.Unit_Price__c = 10000;
        old.Detail_Product_Code__c = '[Test] ProductCode' + j;
        old.Detail_Name__c = '[Test] ProductName' + j;
        liOpportunityLineDetails.add(old);
      }
    }
    insert liOpportunityLineDetails;

    // Quote
    List<Quote> liQuotes = new List<Quote>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Quote q = new Quote();
      q.Name = '[Test] Quote' + i;
      q.OpportunityId = liOpportunities.get(i).Id;
      q.Pricebook2Id = PRICEBOOKID;
      liQuotes.add(q);
    }
    insert liQuotes;

    // QuoteLineItem
    List<QuoteLineItem> liQuoteItems = new List<QuoteLineItem>();
    for (Integer i = 0; i < liQuotes.size(); i++) {
      QuoteLineItem qli = new QuoteLineItem();
      qli.QuoteId = liQuotes.get(i).Id;
      qli.Product2Id = liProducts.get(i).Id;
      qli.PricebookEntryId = liPricebookEntries.get(i).Id;
      qli.UnitPrice = 10000;
      qli.Quantity = i + 1;
      liQuoteItems.add(qli);
    }
    insert liQuoteItems;

    // Quote Line Detail
    List<QuoteLineDetail__c> liQuoteLineDetails = new List<QuoteLineDetail__c>();
    for (Integer i = 0; i < liQuoteItems.size(); i++) {
      for (Integer j = 0; j < 2; j++) {
        QuoteLineDetail__c qld = new QuoteLineDetail__c();
        qld.QuoteLineItem__c = liQuoteItems.get(i).Id;
        qld.Quantity__c = 1;
        qld.Unit_Price__c = 10000;
        qld.Detail_Product_Code__c = '[Test] ProductCode' + j;
        qld.Detail_Name__c = '[Test] ProductName' + j;
        liQuoteLineDetails.add(qld);
      }
    }
    insert liQuoteLineDetails;
  }

  //^ 06. Create Contract
  public static void createContracts() {
    List<Account> liAccounts = [SELECT Id FROM Account];

    // Contract
    List<Contract> liContracts = new List<Contract>();
    for (Account a : liAccounts) {
      Contract c = new Contract();
      c.AccountId = a.Id;
      c.StartDate = Date.today();
      c.Status = 'Draft';
      c.ContractTerm = 12;
      c.SpecialTerms = '[Test] SpecialTerms';
      liContracts.add(c);
    }
    insert liContracts;
  }

  //^ 07. Create Order
  public static void createOrders() {
    // Product
    List<Product2> liProducts = new List<Product2>();
    for (Integer i = 0; i < PRODUCT_QUANTITY; i++) {
      Product2 p = new Product2();
      p.Name = '[Test] Product' + i;
      p.ProductCode = '[Test] ProductCode' + i;
      p.Product_Code__c = 'P123456' + i;
      liProducts.add(p);
    }
    insert liProducts;

    // PricebookEntry
    List<PricebookEntry> liPricebookEntries = new List<PricebookEntry>();
    /* for (Integer i = 0; i < liProducts.size(); i++) {
      PricebookEntry pe = new PricebookEntry();
      pe.Pricebook2Id = PRICEBOOKID;
      pe.Product2Id = liProducts.get(i).Id;
      pe.UnitPrice = i * 10000;
      pe.IsActive = true;
      liPricebookEntries.add(pe);
    }
    insert liPricebookEntries; */
    liPricebookEntries = [
      SELECT Id, UnitPrice, Product2Id, IsActive
      FROM PricebookEntry
      WHERE CurrencyIsoCode = 'KRW'
      LIMIT 1
    ];

    List<Account> liAccounts = [
      SELECT Id, (SELECT Id FROM Opportunities), (SELECT Id FROM Contracts)
      FROM Account
    ];

    // Order
    List<Order> liOrders = new List<Order>();
    for (Account a : liAccounts) {
      Order o = new Order();
      o.AccountId = a.Id;
      o.OpportunityId = a.Opportunities.get(0).Id;
      o.Pricebook2Id = PRICEBOOKID;
      o.Status = 'Draft';
      o.EffectiveDate = Date.today();
      o.CurrencyIsoCode = 'KRW';
      liOrders.add(o);
    }
    insert liOrders;

    // Order Line Item
    List<OrderItem> liOrderItems = new List<OrderItem>();
    for (Integer i = 0; i < liOrders.size(); i++) {
      OrderItem oi = new OrderItem();
      oi.OrderId = liOrders.get(i).Id;
      oi.Product2Id = liProducts.get(0).Id;
      oi.PricebookEntryId = liPricebookEntries.get(0).Id;
      oi.UnitPrice = liPricebookEntries.get(0).UnitPrice;
      oi.Quantity = i + 1;
      liOrderItems.add(oi);
    }
    insert liOrderItems;
  }

  //^ 08. Create Asset
  public static void createAssets() {
    List<Account> liAccounts = [
      SELECT Id, (SELECT Id FROM Contacts)
      FROM Account
    ];
    List<Product2> liProducts = [SELECT Id FROM Product2];
    List<Asset> liAssets = new List<Asset>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Asset a = new Asset();
      a.Name = '[Test] Asset' + i;
      a.Item_No__c = '[Test] Asset' + i;
      a.AccountId = liAccounts.get(i).Id;
      a.Product2Id = liProducts.get(i).Id;
      a.Quantity = i + 1;
      a.SerialNumber = '[Test] SerialNumber' + i;
      a.InstallDate = Date.today();
      a.UsageEndDate = Date.today();
      a.PurchaseDate = Date.today();
      a.ManufactureDate = Date.today();
      a.Description = '[Test] Description' + i;
      liAssets.add(a);
    }
    insert liAssets;
  }

  //^ 09. Create Case
  public static void createCases() {
    List<Account> liAccounts = [
      SELECT Id, (SELECT Id FROM Contacts)
      FROM Account
    ];
    List<Case> liCases = new List<Case>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Case c = new Case();
      c.AccountId = liAccounts.get(i).Id;
      c.ContactId = lIAccounts.get(i).Contacts.get(0).Id;
      c.Subject = '[Test] Subject' + i;
      c.Description = '[Test] Description' + i;
      c.Status = 'New';
      c.Origin = 'Email';
      liCases.add(c);
    }
    insert liCases;
  }

  //^ 10. Create Task
  public static void createTasks() {
    List<Account> liAccounts = [SELECT Id FROM Account];
    List<Task> liTasks = new List<Task>();
    for (Integer i = 0; i < liAccounts.size(); i++) {
      Task t = new Task();
      t.WhatId = liAccounts.get(i).Id;
      t.Subject = '[Test] Subject' + i;
      t.Status = 'Not Started';
      t.Priority = 'Normal';
      t.Description = '[Test] Description' + i;
      t.ActivityDate = Date.today().addDays(1);
      liTasks.add(t);
    }
    insert liTasks;
  }

  //^ 11. Create Event
  public static void createEvents() {
    List<Account> liAccounts = [SELECT Id FROM Account];
    List<Event> liEvents = new List<Event>();
    for (Integer I = 0; i < liAccounts.size(); i++) {
      Event e = new Event();
      e.WhatId = liAccounts.get(i).Id;
      e.Subject = '[Test] Event' + i;
      e.StartDateTime = Datetime.now().addHours(1).addDays(1);
      e.EndDateTime = Datetime.now().addHours(2).addDays(1);
      liEvents.add(e);
    }
    insert liEvents;
  }

  //^ 11. Create Campaign
  public static void createCampaigns() {
    // Campaign
    List<Campaign> liCampaigns = new List<Campaign>();
    for (Integer i = 0; i < CAMPAIGN_QUANTITY; i++) {
      Campaign c = new Campaign();
      c.Name = '[Test] Campaign' + i;
      c.StartDate = Date.today().addDays(1);
      c.EndDate = Date.today().addDays(2);
      c.IsActive = true;
      liCampaigns.add(c);
    }
    insert liCampaigns;

    // Campaign Member
    List<Contact> liContacts = [SELECT Id FROM Contact];
    List<CampaignMember> liCampaignMember = new List<CampaignMember>();
    for (Integer i = 0; i < liCampaigns.size(); i++) {
      for (Integer j = 0; j < liContacts.size(); j++) {
        CampaignMember cm = new CampaignMember();
        cm.CampaignId = liCampaigns.get(i).Id;
        cm.ContactId = liContacts.get(j).Id;
        cm.Status = 'Sent';
        liCampaignMember.add(cm);
      }
    }
    insert liCampaignMember;
  }

  //^ 13. Create Test User By Profile (REQ-INT-001)
  // 지정한 Profile 의 테스트 사용자 1명을 만들어 반환한다. 권한 시나리오(System.runAs)용
  public static User createUserByProfile(
    String profileName,
    String usernamePrefix
  ) {
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE Name = :profileName
      LIMIT 1
    ];
    if (profiles.isEmpty()) {
      throw new IllegalArgumentException(
        '테스트 사용자 생성 실패 — Profile 없음: ' + profileName
      );
    }
    User u = new User();
    u.FirstName = 'Test';
    u.LastName = usernamePrefix;
    u.Email = usernamePrefix + '@testclvs.co.kr';
    // Username 은 전체 Salesforce 에서 고유해야 하므로 Org Id 를 붙인다
    u.Username =
      usernamePrefix +
      '.' +
      UserInfo.getOrganizationId() +
      '@testclvs.co.kr';
    u.EmailEncodingKey = 'ks_c_5601-1987';
    u.Alias = usernamePrefix.left(8);
    u.TimeZoneSidKey = 'Asia/Seoul';
    u.LocaleSidKey = 'ko';
    u.LanguageLocaleKey = 'ko';
    u.ProfileId = profiles[0].Id;
    u.IsActive = true;
    insert u;
    return u;
  }
}
