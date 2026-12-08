@isTest
public with sharing class TriggerHandler_ActionItem_Test {
    
    @TestSetup
    static void makeData(){
        TestDataFactory.createUser();
    }

    @isTest
    static void simpleTest() {

        String userId = [SELECT Id FROM User WHERE IsActive = true LIMIT 1].Id;

        Test.startTest();

        Action_Item__c ai = new Action_Item__c();
        ai.Date_Due__c = Date.today();
        ai.Request__c = 'Test Request';
        ai.User__c = userId;
        insert ai;

        Profile p = [SELECT Id FROM Profile WHERE Name='FKSM 사용자']; 
        User u = new User(Alias = 'standt', Email='testuser@fksm.test.co.kr', Department='Application팀',
        EmailEncodingKey='UTF-8', LastName='Testing', LanguageLocaleKey='en_US', 
        LocaleSidKey='en_US', ProfileId = p.Id, 
        TimeZoneSidKey='America/Los_Angeles', UserName='testuser@fksm.test.co.kr');
        insert u;

        ai.User__c = u.Id;
        update ai;

        Test.stopTest();
    }
}