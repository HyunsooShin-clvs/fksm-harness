@isTest
public with sharing class Ctr_CreateRecord_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createAccountsAndContacts();
    Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
    Project__c newProject = new Project__c(
      Name = 'test project',
      Use_Cust__c = accountId,
      Project_Type__c = 'Major'
    );
    insert newProject;

    Package__c newPackage = new Package__c(
      Project__c = newProject.Id,
      Type__c = 'OEM Bidding',
      Equipment_Type_Package__c = '201',
      Seq__c = 1
    );
    insert newPackage;
  }

  @isTest
  static void test_getPackageNo() {
    Id projectId = [SELECT Id FROM Project__c LIMIT 1].Id;
    test.startTest();
    Map<String, Object> result1 = Ctr_CreateRecord.getPackageNo(
      projectId,
      'OEM Bidding',
      '201'
    );
    Map<String, Object> result2 = Ctr_CreateRecord.getPackageNo(
      projectId,
      'OEM Bidding',
      '202'
    );
    Map<String, Object> result3 = Ctr_CreateRecord.getPackageNo(
      projectId,
      'OEM Bidding',
      '203'
    );
    Map<String, Object> result4 = Ctr_CreateRecord.getPackageNo(
      projectId,
      'OEM Bidding',
      '204'
    );
    Map<String, Object> result5 = Ctr_CreateRecord.getPackageNo(
      projectId,
      'OEM Bidding',
      '210'
    );
    Map<String, Object> result6 = Ctr_CreateRecord.getPackageNo(
      projectId,
      'EPC Bidding',
      '209'
    );
    test.stopTest();
  }
}
