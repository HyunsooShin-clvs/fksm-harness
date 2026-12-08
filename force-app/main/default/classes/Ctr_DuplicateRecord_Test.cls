@isTest
public with sharing class Ctr_DuplicateRecord_Test {
    
    @TestSetup
    static void makeData(){
        TestDataFactory.createUser();
        TestDataFactory.createAccountsAndContacts();
        TestDataFactory.createOpportunities();
    }

    @isTest
    public static void test_getOpportunity() {
        Quote qte = [SELECT Id, Name, Opportunity.Name, Opportunity.StageName, Opportunity.CloseDate, Opportunity.AccountId FROM Quote LIMIT 1];
        Test.startTest();
        Map<String, Object> result = Ctr_DuplicateRecord.getOpportunity(qte.Id);
        Test.stopTest();
    }

    @isTest
    public static void test_duplicateOpportunityAndQuote() {

        Opportunity opp = [SELECT Id, AccountId, StageName, CloseDate FROM Opportunity LIMIT 1];

        Map<Object, Object> data = new Map<Object, Object>{
            'Id' => [SELECT Id FROM Quote LIMIT 1].Id,
            'Name' => '[Test] 기회 복제',
            'AccountId' => opp.AccountId,
            'StageName' => opp.StageName,
            'CloseDate' => opp.CloseDate,
            'QuoteName' => '[Test] 견적 복제'
        };

        Test.startTest();
        Map<String, String> result = Ctr_DuplicateRecord.duplicateOpportunityAndQuote(data);
        Test.stopTest();
    }

    @isTest
    public static void test_duplicateQuote() {

        Map<Object, Object> data = new Map<Object, Object>{
            'Id' => [SELECT Id FROM Quote LIMIT 1].Id,
            'Name' => '[Test] 견적 복제'
        };

        Test.startTest();
        Map<String, String> result = Ctr_DuplicateRecord.duplicateQuote(data);
        Test.stopTest();
    }
}