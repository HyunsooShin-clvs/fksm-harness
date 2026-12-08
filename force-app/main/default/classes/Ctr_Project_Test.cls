@isTest
public with sharing class Ctr_Project_Test {
    
    @TestSetup
    static void makeData(){
        TestDataFactory.createAccountsAndContacts();
        Id accountId = [SELECT Id FROM Account LIMIT 1].Id;
        Project__c prj = new Project__c(
            Name = 'Test Project',
            Project_Type__c = 'Major',
            Use_Cust__c = accountId
        );
        insert prj;

        Package__c pkg = new Package__c(
            Name = 'Test Package',
            Project__c = prj.Id
        );
        insert pkg;

        Opportunity opp = new Opportunity(
            Name = 'Test Oppty',
            Project__c = prj.Id,
            Package__c = pkg.Id,
            AccountId = accountId,
            Use_Cust__c = accountId,
            CloseDate = Date.today(),
            StageName = '검토'
        );
        insert opp;
    }

    @isTest
    static void test_changeProjectStage() {

        Id recordId = [SELECT Id FROM Project__c LIMIT 1].Id;

        test.startTest();
        Ctr_Project.changeProjectStage(recordId);
        test.stopTest();
    }
}