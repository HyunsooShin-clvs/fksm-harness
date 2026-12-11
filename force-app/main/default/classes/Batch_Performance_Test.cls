@isTest
public with sharing class Batch_Performance_Test {
  private static final String DEPT_CD = '150110';
  private static final String USER_EMAIL = 'test_clvs_admin@testclvs.co.kr';
  private static final String ACCOUNT_CUST_CD = '10000';

  @TestSetup
  static void makeData() {
    TestDataFactory.createUser();
    TestDataFactory.createAccountsAndContacts();
  }

  // 현재 년월 기준 목표 생성 (F_System_PK__c는 수식으로 자동 설정됨)
  private static Target__c insertTarget(Id accId, Id userId) {
    Target__c tg = new Target__c(
      Account__c = accId,
      OwnerId = userId,
      Department__c = DEPT_CD,
      Year__c = String.valueOf(Date.today().year()),
      Month__c = String.valueOf(Date.today().month()),
      Execution_Target_Amount__c = 1000000,
      Purpose_Amount__c = 1000000
    );
    insert tg;
    return tg;
  }

  // 특정 연도 목표 생성 (업데이트 에러 테스트용 - 배치 키와 불일치 유도)
  private static Target__c insertTargetWrongYear(Id accId, Id userId) {
    Target__c tg = new Target__c(
      Account__c = accId,
      OwnerId = userId,
      Department__c = DEPT_CD,
      Year__c = '2000',
      Month__c = '1',
      Execution_Target_Amount__c = 1000000,
      Purpose_Amount__c = 1000000
    );
    insert tg;
    return tg;
  }

  // Performance__c는 Target__c Master-Detail 자식 → targetId 필수
  private static Performance__c insertPerformance(
    Id userId,
    Id accId,
    Id targetId
  ) {
    Performance__c perf = new Performance__c(
      Owner__c = userId,
      Date__c = Date.today(),
      Department__c = DEPT_CD,
      Account__c = accId,
      Target__c = targetId
    );
    insert perf;
    return perf;
  }

  // =====================================================
  // 1. Positive: Rev=0, 목표 있음 → 실적 신규 생성 + 수주 맵핑
  // =====================================================
  @isTest
  static void test_create_success_rev0() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    insertTarget(acc.Id, u.Id);

    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 0,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Performance__c WHERE OrderProduct__c = :op.Id],
      '실적 1건이 생성되어야 합니다.'
    );
    Assert.isNotNull(
      [SELECT Performance__c FROM OrderProduct__c WHERE Id = :op.Id]
      .Performance__c,
      '수주에 실적이 맵핑되어야 합니다.'
    );
  }

  // =====================================================
  // 2. Positive: Rev>0, DRev_Dt__c 있음 → 실적 신규 생성
  // =====================================================
  @isTest
  static void test_create_success_rev_with_drev() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    insertTarget(acc.Id, u.Id);

    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 1,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Performance__c WHERE OrderProduct__c = :op.Id],
      'Rev>0 수주의 실적이 생성되어야 합니다.'
    );
  }

  // =====================================================
  // 3. Positive: Dummy Key로 목표 맵핑 → 실적 신규 생성
  //    Account 없는 목표(Account__c = null) → F_System_PK__c = userId+deptCd+yr+mo (dummyKey)
  // =====================================================
  @isTest
  static void test_create_success_dummy_key() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    insertTarget(null, u.Id); // Account 없는 목표 → dummyKey

    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 0,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Performance__c WHERE OrderProduct__c = :op.Id],
      'Dummy Key 목표로 실적이 생성되어야 합니다.'
    );
  }

  // =====================================================
  // 4. Negative: Rev>0, DRev_Dt__c 없음 → 실적 미생성
  // =====================================================
  @isTest
  static void test_create_error_rev_no_drev_dt() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];

    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = null,
      SOAmt__c = 10000,
      Rev__c = 1,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Performance__c WHERE OrderProduct__c = :op.Id],
      'DRev_Dt__c 없을 때 실적이 생성되면 안됩니다.'
    );
  }

  // =====================================================
  // 5. Negative: 목표 없음 → 실적 미생성
  // =====================================================
  @isTest
  static void test_create_error_no_target() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];

    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 0,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Performance__c WHERE OrderProduct__c = :op.Id],
      '목표 없을 때 실적이 생성되면 안됩니다.'
    );
  }

  // =====================================================
  // 6. Positive REQ-018: Rev=0, 기존 실적 수정 + 목표 재맵핑
  //    tg_old(Year=2000) → 배치 후 tg_new(현재연도)로 변경 확인
  // =====================================================
  @isTest
  static void test_update_success_rev0() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    Target__c tg_old = insertTargetWrongYear(acc.Id, u.Id);
    Target__c tg_new = insertTarget(acc.Id, u.Id);

    Performance__c perf = insertPerformance(u.Id, acc.Id, tg_old.Id);
    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 0,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id,
      Performance__c = perf.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      tg_new.Id,
      [SELECT Target__c FROM Performance__c WHERE Id = :perf.Id].Target__c,
      'Rev=0 업데이트 시 목표가 현재연도 목표로 재맵핑되어야 합니다.'
    );
  }

  // =====================================================
  // 7. Positive REQ-018: Rev>0, DRev_Dt__c 있음 → 기존 실적 수정 + 목표 재맵핑
  //    tg_old(Year=2000) → 배치 후 tg_new(현재연도)로 변경 확인
  // =====================================================
  @isTest
  static void test_update_rev018_success() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    Target__c tg_old = insertTargetWrongYear(acc.Id, u.Id);
    Target__c tg_new = insertTarget(acc.Id, u.Id);

    Performance__c perf = insertPerformance(u.Id, acc.Id, tg_old.Id);
    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 1,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id,
      Performance__c = perf.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      tg_new.Id,
      [SELECT Target__c FROM Performance__c WHERE Id = :perf.Id].Target__c,
      'REQ-018: 실적의 목표가 현재연도 목표로 재맵핑되어야 합니다.'
    );
  }

  // =====================================================
  // 8. Negative REQ-018: Rev>0, DRev_Dt__c 없음 → 에러 (실적 미수정)
  // =====================================================
  @isTest
  static void test_update_error_rev_no_drev_dt() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    Target__c tg = insertTarget(acc.Id, u.Id);

    Performance__c perf = insertPerformance(u.Id, acc.Id, tg.Id);
    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = null,
      SOAmt__c = 10000,
      Rev__c = 1,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id,
      Performance__c = perf.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      tg.Id,
      [SELECT Target__c FROM Performance__c WHERE Id = :perf.Id].Target__c,
      'DRev_Dt__c 없을 때 실적의 목표가 변경되면 안됩니다.'
    );
  }

  // =====================================================
  // 9. Negative REQ-018: 목표 없음 → 에러 (실적 미수정)
  //    tg_wrong(Year=2000)은 배치 키 불일치로 mTargets에 현재연도 키 없음
  // =====================================================
  @isTest
  static void test_update_error_no_target() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    Target__c tg_wrong = insertTargetWrongYear(acc.Id, u.Id);

    Performance__c perf = insertPerformance(u.Id, acc.Id, tg_wrong.Id);
    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 1,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id,
      Performance__c = perf.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      tg_wrong.Id,
      [SELECT Target__c FROM Performance__c WHERE Id = :perf.Id].Target__c,
      '목표 없을 때 실적의 목표가 변경되면 안됩니다.'
    );
  }

  // =====================================================
  // 10. REQ-019: 사용처 기준 실적 맵핑 (Performance_Target__c = true)
  // =====================================================
  @isTest
  static void test_req019_use_cust() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];

    Account acc = new Account(
      Name = '[Test] PT Acc',
      President_Nm__c = '테스트',
      Cust_Div__c = 'C',
      Biz_Type__c = 'A',
      Cust_Name_Official__c = '테스트',
      Biz_Cat_Nm__c = '테',
      Cust_Cat__c = '1',
      Region_Cd__c = '00',
      Cust_Cd__c = 'PT001',
      Vat_Type__c = 'J',
      Pay_Unit__c = 'A',
      Pay_Cond_Cd__c = '0',
      Assign_Yn__c = 'Y',
      Use_Cust_Qrc_Div__c = '100000',
      Road_Addr__c = '서울시 강남구',
      Zip_Cd__c = '12345',
      Performance_Target__c = true
    );
    Account useCust = new Account(
      Name = '[Test] UC Acc',
      President_Nm__c = '테스트',
      Cust_Div__c = 'C',
      Biz_Type__c = 'A',
      Cust_Name_Official__c = '테스트',
      Biz_Cat_Nm__c = '테',
      Cust_Cat__c = '1',
      Region_Cd__c = '00',
      Cust_Cd__c = 'UC001',
      Vat_Type__c = 'J',
      Pay_Unit__c = 'A',
      Pay_Cond_Cd__c = '0',
      Assign_Yn__c = 'Y',
      Use_Cust_Qrc_Div__c = '100000',
      Road_Addr__c = '서울시 강남구',
      Zip_Cd__c = '12345'
    );
    insert new List<Account>{ acc, useCust };

    // REQ-019: 사용처(useCust) 기준 목표 생성
    insertTarget(useCust.Id, u.Id);

    OrderProduct__c op = new OrderProduct__c(
      Sale_Duty__c = u.Id,
      ConFirm_Dt__c = Date.today(),
      DRev_Dt__c = Date.today(),
      SOAmt__c = 10000,
      Rev__c = 0,
      Sale_Dept_Cd__c = DEPT_CD,
      Account__c = acc.Id,
      Use_Cust__c = useCust.Id
    );
    insert op;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    List<Performance__c> perfs = [
      SELECT Id, Account__c
      FROM Performance__c
      WHERE OrderProduct__c = :op.Id
    ];
    Assert.areEqual(1, perfs.size(), 'REQ-019: 실적이 생성되어야 합니다.');
    Assert.areEqual(
      useCust.Id,
      perfs[0].Account__c,
      'REQ-019: 실적의 거래처는 사용처여야 합니다.'
    );
  }

  // =====================================================
  // 11. Bulk: 200건 신규 생성
  // =====================================================
  @isTest
  static void test_bulk_create_200() {
    User u = [SELECT Id FROM User WHERE Username = :USER_EMAIL LIMIT 1];
    Account acc = [
      SELECT Id, Cust_Cd__c
      FROM Account
      WHERE Cust_Cd__c = :ACCOUNT_CUST_CD
      LIMIT 1
    ];
    insertTarget(acc.Id, u.Id);

    List<OrderProduct__c> ops = new List<OrderProduct__c>();
    for (Integer i = 0; i < 200; i++) {
      ops.add(
        new OrderProduct__c(
          Sale_Duty__c = u.Id,
          ConFirm_Dt__c = Date.today(),
          DRev_Dt__c = Date.today(),
          SOAmt__c = 10000,
          Rev__c = 0,
          Sale_Dept_Cd__c = DEPT_CD,
          Account__c = acc.Id
        )
      );
    }
    insert ops;

    Test.startTest();
    Database.executeBatch(new Batch_Performance());
    Test.stopTest();

    Assert.areEqual(
      200,
      [SELECT COUNT() FROM Performance__c],
      '200건의 실적이 생성되어야 합니다.'
    );
  }
}
