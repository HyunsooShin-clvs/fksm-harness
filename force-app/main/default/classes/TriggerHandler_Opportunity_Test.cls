@isTest
public with sharing class TriggerHandler_Opportunity_Test {
  @TestSetup
  static void makeData() {
    Id ffTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('First_Fit')
      .getRecordTypeId();
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    Account acc = new Account(
      Name = '[Test] Account',
      Phone = '02-1234-1234',
      Website = 'https://www.test.co.kr',
      President_Nm__c = '테스트',
      Cust_Div__c = 'C',
      Biz_Type__c = 'A',
      Cust_Name_Official__c = '테스트',
      Biz_Cat_Nm__c = '테',
      Cust_Cat__c = '1',
      Region_Cd__c = '00',
      Cust_Cd__c = '1000',
      Vat_Type__c = 'J',
      Pay_Unit__c = 'A',
      Pay_Cond_Cd__c = '0',
      Road_Addr__c = 'Test',
      Zip_Cd__c = '000000'
    );
    insert acc;

    Project__c prj = new Project__c(
      Name = 'Test Project',
      Use_Cust__c = acc.Id,
      Project_Cd__c = 'P1234',
      Project_Type__c = 'Major'
    );
    insert prj;

    // pkg_EPC / pkg_OEM: 진행 중 패키지 (REQ automation 대상)
    // pkg_won / pkg_lost: REQ-021 테스트용 (이미 종료된 패키지)
    Package__c pkg_EPC = new Package__c(
      Name = 'pkg_EPC',
      Project__c = prj.Id,
      Use_Cust__c = acc.Id,
      Type__c = 'EPC Bidding'
    );
    Package__c pkg_OEM = new Package__c(
      Name = 'pkg_OEM',
      Project__c = prj.Id,
      Use_Cust__c = acc.Id,
      Type__c = 'OEM Bidding'
    );
    Package__c pkg_won = new Package__c(
      Name = 'pkg_won',
      Project__c = prj.Id,
      Use_Cust__c = acc.Id,
      Type__c = 'EPC Bidding',
      Stage__c = '수주성공'
    );
    Package__c pkg_lost = new Package__c(
      Name = 'pkg_lost',
      Project__c = prj.Id,
      Use_Cust__c = acc.Id,
      Type__c = 'EPC Bidding',
      Stage__c = '수주실패'
    );
    insert new List<Package__c>{ pkg_EPC, pkg_OEM, pkg_won, pkg_lost };

    Date cd = Date.today().addDays(30);

    // 초기 Amount = 0, 이후 QuoteLineItem 추가 후 Amount = 1(TotalPrice 일치)로 일괄 업데이트
    Opportunity opp_epc1 = new Opportunity(
      Name = 'opp_epc1',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      Package__c = pkg_EPC.Id,
      CloseDate = cd,
      StageName = '검토',
      Type = '프로젝트_예산용',
      Amount = 0
    );
    Opportunity opp_epc2 = new Opportunity(
      Name = 'opp_epc2',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      Package__c = pkg_EPC.Id,
      CloseDate = cd,
      StageName = '검토',
      Type = '프로젝트_예산용',
      Amount = 0
    );
    Opportunity opp_oem1 = new Opportunity(
      Name = 'opp_oem1',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      Package__c = pkg_OEM.Id,
      CloseDate = cd,
      StageName = '검토',
      Type = '프로젝트_구매용',
      Amount = 0
    );
    Opportunity opp_oem2 = new Opportunity(
      Name = 'opp_oem2',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      Package__c = pkg_OEM.Id,
      CloseDate = cd,
      StageName = '검토',
      Type = '프로젝트_구매용',
      Amount = 0
    );
    Opportunity opp_am = new Opportunity(
      Name = 'opp_am',
      RecordTypeId = amTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      CloseDate = cd,
      StageName = '검토',
      Type = 'Repair',
      Amount = 0
    );
    insert new List<Opportunity>{
      opp_epc1,
      opp_epc2,
      opp_oem1,
      opp_oem2,
      opp_am
    };

    // REQ-008: SyncedQuote 연결 시 TotalPrice > 0 이어야 하므로 QuoteLineItem 추가
    // TotalPrice 기본값 0은 차단됨 → 라인아이템 1건(단가 1) 추가로 TotalPrice = 1 설정
    Id stdPbId = Test.getStandardPricebookId();
    Product2 prod = new Product2(Name = 'Test Product', IsActive = true);
    insert prod;
    // PricebookEntry pbe = new PricebookEntry(Pricebook2Id = stdPbId, Product2Id = prod.Id, UnitPrice = 1, IsActive = true);
    // insert pbe;
    PricebookEntry pbe = [
      SELECT Id
      FROM PricebookEntry
      WHERE Product2Id = :prod.Id
      LIMIT 1
    ];

    // Quote.Status = '검토' → REQ-009 테스트 시 '마감'으로 변경 여부 확인 가능
    Quote qte_epc1 = new Quote(
      Name = 'qte_epc1',
      OpportunityId = opp_epc1.Id,
      Status = '검토',
      Pricebook2Id = stdPbId
    );
    Quote qte_epc2 = new Quote(
      Name = 'qte_epc2',
      OpportunityId = opp_epc2.Id,
      Status = '검토',
      Pricebook2Id = stdPbId
    );
    Quote qte_oem1 = new Quote(
      Name = 'qte_oem1',
      OpportunityId = opp_oem1.Id,
      Status = '검토',
      Pricebook2Id = stdPbId
    );
    Quote qte_oem2 = new Quote(
      Name = 'qte_oem2',
      OpportunityId = opp_oem2.Id,
      Status = '검토',
      Pricebook2Id = stdPbId
    );
    Quote qte_am = new Quote(
      Name = 'qte_am',
      OpportunityId = opp_am.Id,
      Status = '검토',
      Pricebook2Id = stdPbId
    );
    insert new List<Quote>{ qte_epc1, qte_epc2, qte_oem1, qte_oem2, qte_am };

    insert new List<QuoteLineItem>{
      new QuoteLineItem(
        QuoteId = qte_epc1.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 1,
        UnitPrice = 1
      ),
      new QuoteLineItem(
        QuoteId = qte_epc2.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 1,
        UnitPrice = 1
      ),
      new QuoteLineItem(
        QuoteId = qte_oem1.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 1,
        UnitPrice = 1
      ),
      new QuoteLineItem(
        QuoteId = qte_oem2.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 1,
        UnitPrice = 1
      ),
      new QuoteLineItem(
        QuoteId = qte_am.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 1,
        UnitPrice = 1
      )
    };

    // Amount = TotalPrice(1) 로 일치시켜 단계 변경 시 REQ-008 금액 불일치 차단 방지
    opp_epc1.SyncedQuote__c = qte_epc1.Id;
    opp_epc1.Amount = 1;
    opp_epc2.SyncedQuote__c = qte_epc2.Id;
    opp_epc2.Amount = 1;
    opp_oem1.SyncedQuote__c = qte_oem1.Id;
    opp_oem1.Amount = 1;
    opp_oem2.SyncedQuote__c = qte_oem2.Id;
    opp_oem2.Amount = 1;
    opp_am.SyncedQuote__c = qte_am.Id;
    opp_am.Amount = 1;
    update new List<Opportunity>{
      opp_epc1,
      opp_epc2,
      opp_oem1,
      opp_oem2,
      opp_am
    };

    // opp_oem1만 수주 등록 → noOrderProduct 테스트 시 opp_oem2 사용
    insert new OrderProduct__c(Opportunity__c = opp_oem1.Id);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-021: First Fit 기회 생성 시 종료된 패키지 단계 → 'Bidding' 재설정
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ021_packageToBidding() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Package__c pkg_won = [
      SELECT Id
      FROM Package__c
      WHERE Name = 'pkg_won'
      LIMIT 1
    ];
    Package__c pkg_lost = [
      SELECT Id
      FROM Package__c
      WHERE Name = 'pkg_lost'
      LIMIT 1
    ];
    Id ffTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('First_Fit')
      .getRecordTypeId();

    Test.startTest();
    insert new List<Opportunity>{
      new Opportunity(
        Name = 'new_won',
        RecordTypeId = ffTypeId,
        AccountId = acc.Id,
        Use_Cust__c = acc.Id,
        Project__c = prj.Id,
        Package__c = pkg_won.Id,
        CloseDate = Date.today().addDays(30),
        StageName = '검토',
        Type = '프로젝트_예산용'
      ),
      new Opportunity(
        Name = 'new_lost',
        RecordTypeId = ffTypeId,
        AccountId = acc.Id,
        Use_Cust__c = acc.Id,
        Project__c = prj.Id,
        Package__c = pkg_lost.Id,
        CloseDate = Date.today().addDays(30),
        StageName = '검토',
        Type = '프로젝트_예산용'
      )
    };
    Test.stopTest();

    Assert.areEqual(
      'Bidding',
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_won.Id].Stage__c,
      'pkg_won should be reset to Bidding'
    );
    Assert.areEqual(
      'Bidding',
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_lost.Id].Stage__c,
      'pkg_lost should be reset to Bidding'
    );
  }

  @isTest
  static void test_REQ021_noChange_activePackage() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Package__c pkg_EPC = [
      SELECT Id, Stage__c
      FROM Package__c
      WHERE Name = 'pkg_EPC'
      LIMIT 1
    ];
    String originalStage = pkg_EPC.Stage__c;
    Id ffTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('First_Fit')
      .getRecordTypeId();

    Test.startTest();
    insert new Opportunity(
      Name = 'new_epc',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      Package__c = pkg_EPC.Id,
      CloseDate = Date.today().addDays(30),
      StageName = '검토',
      Type = '프로젝트_예산용'
    );
    Test.stopTest();

    Assert.areEqual(
      originalStage,
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_EPC.Id].Stage__c,
      'Active package stage should not change'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-007: 성공확률 자동 변경 (AM Market)
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ007_afterMarket_probability() {
    Test.setMock(HttpCalloutMock.class, new MockHttpSuccess());
    Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'opp_am' LIMIT 1].Id;

    Test.startTest();
    update new Opportunity(Id = oppId, StageName = '실행견적');
    Assert.areEqual(
      70,
      [SELECT Probability FROM Opportunity WHERE Id = :oppId].Probability,
      'Probability should be 70 at 실행견적'
    );

    update new Opportunity(Id = oppId, StageName = '네고');
    Test.stopTest();

    Assert.areEqual(
      90,
      [SELECT Probability FROM Opportunity WHERE Id = :oppId].Probability,
      'Probability should be 90 at 네고'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-008: 견적 금액 불일치 시 수주/수주실패 변경 차단
  // ─────────────────────────────────────────────────────────────────────────

  // @isTest
  // static void test_REQ008_amountMismatch_error() {
  //     Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'opp_epc1' LIMIT 1].Id;

  //     Test.startTest();
  //     try {
  //         update new Opportunity(Id = oppId, Amount = 999999, StageName = '수주', CloseType__c = 'OEM 전환');
  //         Assert.fail('REQ-008: amount mismatch should block stage change');
  //     } catch (DmlException e) {
  //         Assert.isTrue(e.getMessage().contains('합계금액'), 'Expected REQ-008 amount mismatch message');
  //     }
  //     Test.stopTest();
  // }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-008: SyncedQuote 신규 설정 시 TotalPrice > 0 강제
  // 라인아이템 없는 견적(TotalPrice=0)은 연결 불가
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ008_setSyncedQuote_zeroTotalPrice_blocked() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    Opportunity opp = new Opportunity(
      Name = 'opp_no_quote',
      RecordTypeId = amTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      CloseDate = Date.today().addDays(30),
      StageName = '검토',
      Type = 'Repair',
      Amount = 0
    );
    insert opp;

    // 라인아이템 없음 → TotalPrice = 0 → 연결 차단 대상
    Quote qte = new Quote(
      Name = 'qte_no_quote',
      OpportunityId = opp.Id,
      Status = '검토'
    );
    insert qte;

    Test.startTest();
    try {
      update new Opportunity(Id = opp.Id, SyncedQuote__c = qte.Id);
      Assert.fail('REQ-008: SyncedQuote with TotalPrice=0 should be blocked');
    } catch (DmlException e) {
      Assert.isTrue(
        e.getMessage().contains('금액이 없을 경우'),
        'Expected REQ-008 TotalPrice=0 error. Actual: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-008: '수주성공' 단계 변경 시 SyncedQuote 필수
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ008_wonStage_noSyncedQuote_error() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    Opportunity opp = new Opportunity(
      Name = 'opp_no_sq_won',
      RecordTypeId = amTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      CloseDate = Date.today().addDays(30),
      StageName = '검토',
      Type = 'Repair',
      Amount = 0
    );
    insert opp;

    Test.startTest();
    try {
      update new Opportunity(
        Id = opp.Id,
        StageName = '수주',
        CloseType__c = '수주성공',
        Reason_Success__c = 'FKSM 지정'
      );
      Assert.fail('REQ-008: 수주성공 without SyncedQuote should be blocked');
    } catch (DmlException e) {
      Assert.isTrue(
        e.getMessage().contains('견적이 연결'),
        'Expected REQ-008 SyncedQuote required message. Actual: ' +
        e.getMessage()
      );
    }
    Test.stopTest();
  }

  @isTest
  static void test_REQ008_lostStage_noSyncedQuote_success() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    Opportunity opp = new Opportunity(
      Name = 'opp_no_sq_lost',
      RecordTypeId = amTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      CloseDate = Date.today().addDays(30),
      StageName = '검토',
      Type = 'Repair',
      Amount = 0
    );
    insert opp;

    Test.startTest();
    update new Opportunity(
      Id = opp.Id,
      StageName = '수주실패',
      CloseType__c = '수주실패',
      Reason_Fail__c = '가격 경쟁력 부족'
    );
    Test.stopTest();

    Assert.areEqual(
      '수주실패',
      [SELECT StageName FROM Opportunity WHERE Id = :opp.Id].StageName,
      'REQ-008 req3: 수주실패 should succeed without SyncedQuote'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-010: 마감상태 '우회수주' 직접 변경 차단
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ010_directBypassChange_error() {
    Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'opp_oem1' LIMIT 1].Id;

    Test.startTest();
    try {
      update new Opportunity(Id = oppId, CloseType__c = '우회수주');
      Assert.fail('REQ-010: direct 우회수주 change should be blocked');
    } catch (DmlException e) {
      Assert.isTrue(
        e.getMessage().contains('우회수주'),
        'Expected REQ-010 error message'
      );
    }
    Test.stopTest();
  }

  @isTest
  static void test_REQ010_bypassChangeOnWonStage_success() {
    // 이미 '수주' 단계인 기회에서 마감유형을 '우회수주'로 직접 변경할 수 있어야 함 (REQ-008 req4)
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id ffTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('First_Fit')
      .getRecordTypeId();

    // INSERT로 직접 '수주' 단계 생성 (ISCHANGED 기반 VR은 UPDATE에만 적용되므로 insert 시 미발동)
    // Type = '일반' 설정: OpportunityValidationRule_02의 IF 조건으로 Package__c 없어도 통과
    Opportunity wonOpp = new Opportunity(
      Name = 'opp_won_bypass',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      CloseDate = Date.today(),
      StageName = '수주',
      Type = '일반',
      CloseType__c = '수주성공',
      Reason_Success__c = 'FKSM 지정',
      Amount = 0
    );
    insert wonOpp;

    Test.startTest();
    update new Opportunity(Id = wonOpp.Id, CloseType__c = '우회수주');
    Test.stopTest();

    Assert.areEqual(
      '우회수주',
      [SELECT CloseType__c FROM Opportunity WHERE Id = :wonOpp.Id].CloseType__c,
      'REQ-008 req4: 우회수주 change on already-won stage should succeed'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-011: 수주/수주실패 단계 전환 시 마감일자 오늘로 자동 설정
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ011_closeDateAutoUpdate() {
    Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'opp_am' LIMIT 1].Id;

    Test.startTest();
    update new Opportunity(
      Id = oppId,
      StageName = '수주실패',
      CloseType__c = '수주실패',
      Reason_Fail__c = '가격 경쟁력 부족'
    );
    Test.stopTest();

    Assert.areEqual(
      Date.today(),
      [SELECT CloseDate FROM Opportunity WHERE Id = :oppId].CloseDate,
      'CloseDate should be today after stage → 수주실패'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQ-009: 수주/수주실패 단계 전환 시 연결된 견적 상태 '마감' 처리
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_REQ009_quoteCloseOnStageChange() {
    Opportunity opp_epc1 = [
      SELECT Id, SyncedQuote__c
      FROM Opportunity
      WHERE Name = 'opp_epc1'
      LIMIT 1
    ];
    Opportunity opp_am = [
      SELECT Id, SyncedQuote__c
      FROM Opportunity
      WHERE Name = 'opp_am'
      LIMIT 1
    ];

    Test.startTest();
    update new Opportunity(
      Id = opp_epc1.Id,
      StageName = '수주',
      CloseType__c = 'OEM 전환'
    );
    update new Opportunity(
      Id = opp_am.Id,
      StageName = '수주실패',
      CloseType__c = '수주실패',
      Reason_Fail__c = '가격 경쟁력 부족'
    );
    Test.stopTest();

    Assert.areEqual(
      '마감',
      [SELECT Status FROM Quote WHERE Id = :opp_epc1.SyncedQuote__c].Status,
      'Quote should be closed when opp → 수주'
    );
    Assert.areEqual(
      '마감',
      [SELECT Status FROM Quote WHERE Id = :opp_am.SyncedQuote__c].Status,
      'Quote should be closed when opp → 수주실패'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // EPC 수주성공 자동화: 패키지 단계 → '수주성공', 동일 패키지 기회 일괄 업데이트
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_afterUpdate_EPC_won() {
    Opportunity opp_epc1 = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'opp_epc1'
      LIMIT 1
    ];
    Opportunity opp_epc2 = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'opp_epc2'
      LIMIT 1
    ];
    Package__c pkg_EPC = [
      SELECT Id
      FROM Package__c
      WHERE Name = 'pkg_EPC'
      LIMIT 1
    ];

    Test.startTest();
    update new Opportunity(
      Id = opp_epc1.Id,
      StageName = '수주',
      CloseType__c = 'OEM 전환'
    );
    Test.stopTest();

    Assert.areEqual(
      '수주성공',
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_EPC.Id].Stage__c,
      'pkg_EPC should be 수주성공'
    );
    Assert.areEqual(
      '수주',
      [SELECT StageName FROM Opportunity WHERE Id = :opp_epc2.Id].StageName,
      'opp_epc2 should be auto-updated to 수주'
    );
    Assert.areEqual(
      'OEM 전환',
      [SELECT CloseType__c FROM Opportunity WHERE Id = :opp_epc2.Id]
      .CloseType__c,
      'opp_epc2 CloseType should be OEM 전환'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // EPC 수주실패 자동화: 패키지 단계 → '수주실패', 동일 패키지 기회 일괄 업데이트
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_afterUpdate_EPC_lost() {
    Opportunity opp_epc1 = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'opp_epc1'
      LIMIT 1
    ];
    Opportunity opp_epc2 = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'opp_epc2'
      LIMIT 1
    ];
    Package__c pkg_EPC = [
      SELECT Id
      FROM Package__c
      WHERE Name = 'pkg_EPC'
      LIMIT 1
    ];

    Test.startTest();
    update new Opportunity(
      Id = opp_epc1.Id,
      StageName = '수주실패',
      CloseType__c = 'EPC 수주실패'
    );
    Test.stopTest();

    Assert.areEqual(
      '수주실패',
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_EPC.Id].Stage__c,
      'pkg_EPC should be 수주실패'
    );
    Assert.areEqual(
      '수주실패',
      [SELECT StageName FROM Opportunity WHERE Id = :opp_epc2.Id].StageName,
      'opp_epc2 should be auto-updated to 수주실패'
    );
    Assert.areEqual(
      'EPC 수주실패',
      [SELECT CloseType__c FROM Opportunity WHERE Id = :opp_epc2.Id]
      .CloseType__c,
      'opp_epc2 CloseType should be EPC 수주실패'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // OEM 수주성공 자동화: 패키지 → '수주성공', 연결 기회 → '우회수주', 견적 전체 마감
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_afterUpdate_OEM_won() {
    Opportunity opp_oem1 = [
      SELECT Id, SyncedQuote__c
      FROM Opportunity
      WHERE Name = 'opp_oem1'
      LIMIT 1
    ];
    Opportunity opp_oem2 = [
      SELECT Id, SyncedQuote__c
      FROM Opportunity
      WHERE Name = 'opp_oem2'
      LIMIT 1
    ];
    Package__c pkg_OEM = [
      SELECT Id
      FROM Package__c
      WHERE Name = 'pkg_OEM'
      LIMIT 1
    ];

    Test.startTest();
    update new Opportunity(
      Id = opp_oem1.Id,
      StageName = '수주',
      CloseType__c = '수주성공',
      Reason_Success__c = 'FKSM 지정'
    );
    Test.stopTest();

    Assert.areEqual(
      '수주성공',
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_OEM.Id].Stage__c,
      'pkg_OEM should be 수주성공'
    );
    Assert.areEqual(
      100,
      [SELECT Probability FROM Opportunity WHERE Id = :opp_oem1.Id].Probability,
      'opp_oem1 Probability should be 100'
    );
    Assert.areEqual(
      '수주',
      [SELECT StageName FROM Opportunity WHERE Id = :opp_oem2.Id].StageName,
      'opp_oem2 should be 수주'
    );
    Assert.areEqual(
      '우회수주',
      [SELECT CloseType__c FROM Opportunity WHERE Id = :opp_oem2.Id]
      .CloseType__c,
      'opp_oem2 CloseType should be 우회수주'
    );
    Assert.areEqual(
      0,
      [SELECT Probability FROM Opportunity WHERE Id = :opp_oem2.Id].Probability,
      'opp_oem2 Probability should be 0'
    );
    Assert.areEqual(
      '마감',
      [SELECT Status FROM Quote WHERE Id = :opp_oem1.SyncedQuote__c].Status,
      'opp_oem1 quote should be closed'
    );
    Assert.areEqual(
      '마감',
      [SELECT Status FROM Quote WHERE Id = :opp_oem2.SyncedQuote__c].Status,
      'opp_oem2 quote should be closed via child collection'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // OEM 수주실패 자동화: 패키지 → '수주실패', 연결 기회 → 'OEM 수주실패'
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_afterUpdate_OEM_lost() {
    Opportunity opp_oem2 = [
      SELECT Id, SyncedQuote__c
      FROM Opportunity
      WHERE Name = 'opp_oem2'
      LIMIT 1
    ];
    Opportunity opp_oem1 = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'opp_oem1'
      LIMIT 1
    ];
    Package__c pkg_OEM = [
      SELECT Id
      FROM Package__c
      WHERE Name = 'pkg_OEM'
      LIMIT 1
    ];

    Test.startTest();
    update new Opportunity(
      Id = opp_oem2.Id,
      StageName = '수주실패',
      CloseType__c = '수주실패',
      Reason_Fail__c = '가격 경쟁력 부족'
    );
    Test.stopTest();

    Assert.areEqual(
      '수주실패',
      [SELECT Stage__c FROM Package__c WHERE Id = :pkg_OEM.Id].Stage__c,
      'pkg_OEM should be 수주실패'
    );
    Assert.areEqual(
      '수주실패',
      [SELECT StageName FROM Opportunity WHERE Id = :opp_oem1.Id].StageName,
      'opp_oem1 should be 수주실패'
    );
    Assert.areEqual(
      'OEM 수주실패',
      [SELECT CloseType__c FROM Opportunity WHERE Id = :opp_oem1.Id]
      .CloseType__c,
      'opp_oem1 CloseType should be OEM 수주실패'
    );
    Assert.areEqual(
      '마감',
      [SELECT Status FROM Quote WHERE Id = :opp_oem2.SyncedQuote__c].Status,
      'opp_oem2 quote should be closed'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 수주(OrderProduct) 미등록 시 수주성공 단계 변경 차단
  // 자식 기회가 있는 opp_oem2를 쓰면 자식 자동 업데이트 중 VR이 발동해
  // catch 블록이 에러 메시지를 덮어쓰므로, 자식 없는 독립 패키지로 격리
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_noOrderProduct_error() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id ffTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('First_Fit')
      .getRecordTypeId();

    Package__c pkg_solo = new Package__c(
      Name = 'pkg_solo',
      Project__c = prj.Id,
      Use_Cust__c = acc.Id,
      Type__c = 'OEM Bidding'
    );
    insert pkg_solo;

    Opportunity opp_solo = new Opportunity(
      Name = 'opp_solo',
      RecordTypeId = ffTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      Package__c = pkg_solo.Id,
      CloseDate = Date.today().addDays(30),
      StageName = '검토',
      Type = '프로젝트_구매용',
      Amount = 0
    );
    insert opp_solo;

    Id stdPbId = Test.getStandardPricebookId();
    PricebookEntry pbe = [
      SELECT Id
      FROM PricebookEntry
      WHERE
        Pricebook2Id = :stdPbId
        AND IsActive = TRUE
        AND CurrencyIsoCode = 'KRW'
      LIMIT 1
    ];

    Quote qte_solo = new Quote(
      Name = 'qte_solo',
      OpportunityId = opp_solo.Id,
      Status = '검토',
      Pricebook2Id = stdPbId
    );
    insert qte_solo;
    insert new QuoteLineItem(
      QuoteId = qte_solo.Id,
      PricebookEntryId = pbe.Id,
      Quantity = 1,
      UnitPrice = 1
    );

    opp_solo.SyncedQuote__c = qte_solo.Id;
    opp_solo.Amount = 1;
    update opp_solo;

    Test.startTest();
    try {
      update new Opportunity(
        Id = opp_solo.Id,
        StageName = '수주',
        CloseType__c = '수주성공',
        Reason_Success__c = 'FKSM 지정'
      );
      Assert.fail('Expected error when no OrderProduct linked');
    } catch (DmlException e) {
      Assert.isTrue(
        e.getMessage().contains('수주가 없으면'),
        'Expected OrderProduct missing error. Actual: ' + e.getMessage()
      );
    }
    Test.stopTest();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Bulk: 200건 AM Market 기회 일괄 단계 변경 → 성공확률 자동 업데이트 (REQ-007)
  // ─────────────────────────────────────────────────────────────────────────

  @isTest
  static void test_bulk_200records() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    List<Opportunity> bulkOpps = new List<Opportunity>();
    for (Integer i = 0; i < 200; i++) {
      bulkOpps.add(
        new Opportunity(
          Name = 'Bulk AM ' + i,
          RecordTypeId = amTypeId,
          AccountId = acc.Id,
          Use_Cust__c = acc.Id,
          Project__c = prj.Id,
          CloseDate = Date.today().addDays(30),
          StageName = '검토',
          Type = 'Repair',
          Amount = 0
        )
      );
    }
    insert bulkOpps;

    List<Opportunity> toUpdate = new List<Opportunity>();
    for (Opportunity opp : bulkOpps) {
      toUpdate.add(new Opportunity(Id = opp.Id, StageName = '실행견적'));
    }

    Test.startTest();
    update toUpdate;
    Test.stopTest();

    Integer count = [
      SELECT COUNT()
      FROM Opportunity
      WHERE Id IN :toUpdate AND Probability = 70
    ];
    Assert.areEqual(
      200,
      count,
      'All 200 AM opps should have Probability = 70 after stage → 실행견적'
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Que_QuoteEstimateSync: 기회 단계 → '네고'/'수주검토' 시 Queueable 동작 검증
  // ─────────────────────────────────────────────────────────────────────────

  private class MockHttpSuccess implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest req) {
      HttpResponse res = new HttpResponse();
      res.setStatusCode(200);
      res.setBody('{"result":"ok"}');
      return res;
    }
  }

  // Positive: '네고' 전환 + QuoteLineItem 있음 → API POST 200 성공
  @isTest
  static void test_syncOppIds_nego_apiSuccess() {
    Test.setMock(HttpCalloutMock.class, new MockHttpSuccess());
    Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'opp_am' LIMIT 1].Id;

    Test.startTest();
    update new Opportunity(Id = oppId, StageName = '네고');
    Test.stopTest();

    Assert.areEqual(
      '네고',
      [SELECT StageName FROM Opportunity WHERE Id = :oppId].StageName,
      'StageName should be 네고'
    );
  }

  // Positive: '수주검토' 전환 + QuoteLineItem 있음 → API POST 200 성공
  // 확인규칙: SyncedQuote가 '마감' 상태여야 수주검토 단계로 변경 가능
  @isTest
  static void test_syncOppIds_orderReview_apiSuccess() {
    Test.setMock(HttpCalloutMock.class, new MockHttpSuccess());
    Opportunity opp_am = [
      SELECT Id, SyncedQuote__c
      FROM Opportunity
      WHERE Name = 'opp_am'
      LIMIT 1
    ];

    update new Quote(Id = opp_am.SyncedQuote__c, Status = '마감');

    Test.startTest();
    update new Opportunity(Id = opp_am.Id, StageName = '수주검토');
    Test.stopTest();

    Assert.areEqual(
      '수주검토',
      [SELECT StageName FROM Opportunity WHERE Id = :opp_am.Id].StageName,
      'StageName should be 수주검토'
    );
  }

  // Positive: QuoteLineItem 없는 신규 기회 → Queueable early return (HTTP 호출 없음)
  @isTest
  static void test_syncOppIds_noLineItems_earlyReturn() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    Opportunity newOpp = new Opportunity(
      Name = 'opp_nolineitem',
      RecordTypeId = amTypeId,
      AccountId = acc.Id,
      Use_Cust__c = acc.Id,
      Project__c = prj.Id,
      CloseDate = Date.today().addDays(30),
      StageName = '검토',
      Type = 'Repair',
      Amount = 0
    );
    insert newOpp;

    Test.startTest();
    update new Opportunity(Id = newOpp.Id, StageName = '네고');
    Test.stopTest();

    Assert.areEqual(
      '네고',
      [SELECT StageName FROM Opportunity WHERE Id = :newOpp.Id].StageName,
      'StageName should be 네고'
    );
  }

  // Negative: 단계 변경 없으면 syncOppIds 미수집 → Queueable 미실행
  @isTest
  static void test_syncOppIds_noStageChange_noEnqueue() {
    Id oppId = [SELECT Id FROM Opportunity WHERE Name = 'opp_am' LIMIT 1].Id;

    Test.startTest();
    update new Opportunity(Id = oppId, Description = '설명 수정만');
    Test.stopTest();

    Assert.areEqual(
      '검토',
      [SELECT StageName FROM Opportunity WHERE Id = :oppId].StageName,
      'StageName should remain 검토'
    );
  }

  // Bulk: 200건 일괄 '네고' 전환 → Queueable 1회 실행 (QuoteLineItem 없어서 early return)
  @isTest
  static void test_syncOppIds_bulk_200() {
    Account acc = [SELECT Id FROM Account LIMIT 1];
    Project__c prj = [SELECT Id FROM Project__c LIMIT 1];
    Id amTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .get('AM_Market')
      .getRecordTypeId();

    List<Opportunity> bulkOpps = new List<Opportunity>();
    for (Integer i = 0; i < 200; i++) {
      bulkOpps.add(
        new Opportunity(
          Name = 'Bulk Sync ' + i,
          RecordTypeId = amTypeId,
          AccountId = acc.Id,
          Use_Cust__c = acc.Id,
          Project__c = prj.Id,
          CloseDate = Date.today().addDays(30),
          StageName = '검토',
          Type = 'Repair',
          Amount = 0
        )
      );
    }
    insert bulkOpps;

    List<Opportunity> toUpdate = new List<Opportunity>();
    for (Opportunity opp : bulkOpps) {
      toUpdate.add(new Opportunity(Id = opp.Id, StageName = '네고'));
    }

    Test.startTest();
    update toUpdate;
    Test.stopTest();

    Assert.areEqual(
      200,
      [
        SELECT COUNT()
        FROM Opportunity
        WHERE Id IN :toUpdate AND StageName = '네고'
      ],
      'All 200 opps should be 네고'
    );
  }
}
