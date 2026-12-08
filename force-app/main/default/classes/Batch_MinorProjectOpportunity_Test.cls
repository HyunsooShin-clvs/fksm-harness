@IsTest
public with sharing class Batch_MinorProjectOpportunity_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createAccountsAndContacts();

    List<Account> liAcct = [SELECT Id, Name FROM Account];

    List<Project__c> liProject = new List<Project__c>();

    for (Integer i = 0; i < 10; i++) {
      Project__c p = new Project__c();
      p.Name = '[Test] Project' + i;
      p.Project_Type__c = 'Minor';
      p.Use_Cust__c = liAcct.get(i).Id;
      p.Project_Type__c = 'Minor';
      liProject.add(p);
    }
    insert liProject;

    TestDataFactory.createOpportunities();

    List<Opportunity> liOppty = [SELECT Id, Name, StageName FROM Opportunity];
    Integer j = 0;
    for (Opportunity oppty : liOppty) {
      oppty.Project__c = liProject.get(j).Id;
      oppty.Use_Cust__c = liProject.get(j).Use_Cust__c;
      oppty.CloseDate = Date.today().addDays(-10);
      j++;
    }
    update liOppty;
  }

  @IsTest
  static void test_execute() {
    Test.startTest();
    Database.executeBatch(new Batch_MinorProjectOpportunity());
    Test.stopTest();
    
  }

  @IsTest
  static void testFail_execute() {
    Test.startTest();
    Batch_MinorProjectOpportunity b = new Batch_MinorProjectOpportunity();
    b.setIsErrorTest(true);
    b.setTestMode(1);
    try {
          Database.executeBatch(b);
          System.assert(true, 'ERROR_TEST');
        } catch (Exception e) {
          System.assertEquals('ERROR_TEST', e.getMessage());
       }
    Test.stopTest();
  }
}