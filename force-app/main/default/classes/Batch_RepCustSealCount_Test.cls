@IsTest
public with sharing class Batch_RepCustSealCount_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createAccountsAndContacts();
  }

  /*
   * [positive] 대표거래처 Seal 카운트 일괄 갱신 확인
   * FKSM 2건 + 경쟁사 1건 혼합
   *
   * Seal을 Rep_Cust_Cd__c 설정 전에 insert → F_Account_Rep_Cust_Cd__c = null
   * → Asset 트리거의 updateRepCustSealCounts가 Account를 update하지 않음
   * → Account update는 Rep_Cust_Cd__c 설정 1회만 발생 → Queueable 1개 이내
   */
  @isTest
  static void batchCountTest() {
    Account repAcct = [SELECT Id, Cust_Cd__c FROM Account LIMIT 1];

    // Rep_Cust_Cd__c 설정 전에 Seal insert (Account 카운트 업데이트 미발생)
    insert new List<Asset>{
      new Asset(
        Name = 'BS001',
        AccountId = repAcct.Id,
        Dwg_No__c = 'DB01',
        BoM__c = 'BB01',
        Company__c = 'FKSM',
        Status = '신규'
      ),
      new Asset(
        Name = 'BS002',
        AccountId = repAcct.Id,
        Dwg_No__c = 'DB02',
        BoM__c = 'BB02',
        Company__c = 'FKSM',
        Status = '활성'
      ),
      new Asset(
        Name = 'BS003',
        AccountId = repAcct.Id,
        Dwg_No__c = 'DB03',
        BoM__c = 'BB03',
        Company__c = '경쟁사',
        Status = '비활성'
      )
    };

    // 대표거래처 지정 (Account update 1회 → Queueable 1개)
    repAcct.Rep_Cust_Cd__c = repAcct.Cust_Cd__c;
    update repAcct;

    Test.startTest();
    Database.executeBatch(new Batch_RepCustSealCount(), 200);
    Test.stopTest();

    Account result = [
      SELECT
        Cnt_Seal__c,
        Cnt_New_Seal__c,
        Cnt_Active_Seal__c,
        Cnt_FKSM_Seal__c,
        Cnt_Competitor_Seal__c
      FROM Account
      WHERE Id = :repAcct.Id
    ];
    Assert.areEqual(3, result.Cnt_Seal__c.intValue(), 'Cnt_Seal__c');
    Assert.areEqual(1, result.Cnt_New_Seal__c.intValue(), 'Cnt_New_Seal__c');
    Assert.areEqual(
      1,
      result.Cnt_Active_Seal__c.intValue(),
      'Cnt_Active_Seal__c'
    );
    Assert.areEqual(2, result.Cnt_FKSM_Seal__c.intValue(), 'Cnt_FKSM_Seal__c');
    Assert.areEqual(
      1,
      result.Cnt_Competitor_Seal__c.intValue(),
      'Cnt_Competitor_Seal__c'
    );
  }

  // [bulk] 10개 대표거래처 × 20건 Seal(FKSM10/경쟁사10, 신규10/활성10) = 200건 일괄 집계 확인
  @isTest
  static void batchBulkTest() {
    List<Account> repAccounts = [SELECT Id, Cust_Cd__c FROM Account];

    // Rep_Cust_Cd__c 설정 전에 Seal insert (Account 카운트 업데이트 미발생)
    List<Asset> seals = new List<Asset>();
    for (Account acc : repAccounts) {
      for (Integer i = 0; i < 20; i++) {
        seals.add(
          new Asset(
            Name = 'Bulk' + acc.Id + '_' + i,
            AccountId = acc.Id,
            Dwg_No__c = 'DB' + acc.Id + '_' + i,
            BoM__c = 'BB' + acc.Id + '_' + i,
            Company__c = Math.mod(i, 2) == 0 ? 'FKSM' : '경쟁사',
            Status = Math.mod(i, 2) == 0 ? '신규' : '활성'
          )
        );
      }
    }
    insert seals;

    // 대표거래처 일괄 지정 (Account update 1회 → Queueable 1개)
    for (Account acc : repAccounts) {
      acc.Rep_Cust_Cd__c = acc.Cust_Cd__c;
    }
    update repAccounts;

    Test.startTest();
    Database.executeBatch(new Batch_RepCustSealCount(), 200);
    Test.stopTest();

    for (Account result : [
      SELECT
        Cnt_Seal__c,
        Cnt_New_Seal__c,
        Cnt_Active_Seal__c,
        Cnt_FKSM_Seal__c,
        Cnt_Competitor_Seal__c
      FROM Account
      WHERE Id IN :repAccounts
    ]) {
      Assert.areEqual(
        20,
        result.Cnt_Seal__c.intValue(),
        'Cnt_Seal__c per account'
      );
      Assert.areEqual(
        10,
        result.Cnt_New_Seal__c.intValue(),
        'Cnt_New_Seal__c per account'
      );
      Assert.areEqual(
        10,
        result.Cnt_Active_Seal__c.intValue(),
        'Cnt_Active_Seal__c per account'
      );
      Assert.areEqual(
        10,
        result.Cnt_FKSM_Seal__c.intValue(),
        'Cnt_FKSM_Seal__c per account'
      );
      Assert.areEqual(
        10,
        result.Cnt_Competitor_Seal__c.intValue(),
        'Cnt_Competitor_Seal__c per account'
      );
    }
  }
}
