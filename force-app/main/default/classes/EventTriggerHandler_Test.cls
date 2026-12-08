@isTest
public with sharing class EventTriggerHandler_Test {
    @TestSetup
    static void makeData(){
        TestDataFactory.createSalesDatas();
        Account acct = [SELECT Id FROM Account LIMIT 1];
        
        Project__c project = new Project__c(
            Name = 'test',
            EPC__c = acct.Id,
            Use_Cust__c = acct.Id,
            Project_Type__c = 'Minor',
            Stage__c = 'New');
        insert project; 

        	Package__c p = new Package__c(
                Name = 'test',
                Project__c = project.Id,
                Stage__c = '검토'
                
            );
        insert p;

        Opportunity oppty = new Opportunity(
            Name = 'test',
            AccountId = acct.Id,
            Use_Cust__c= acct.Id,
            StageName = '검토',
            CloseDate = Date.today(),
            Project__c = project.Id,
            Package__c = p.Id);

        insert oppty;
        
        // TestDataFactory.createSalesDatas();

    }

    @isTest
    static void insertTest(){
        Test.startTest();
        Event e = new Event(
            Subject = 'test',
            StartDateTime = Datetime.now(),
            EndDateTime = Datetime.now().addHours(1),
            
            WhatId = [SELECT Id FROM Opportunity LIMIT 1].Id
        );
        insert e;
        Test.stopTest();
    }


    @isTest
    static void updateTest(){
        Opportunity oppty = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        Event e = new Event(
            Subject = 'test',
            StartDateTime = Datetime.now(),
            EndDateTime = Datetime.now().addHours(1),
            
            WhatId = oppty.Id
        );
        insert e;   

        e.WhatId = null;
        update e;

        e.WhatId = oppty.Id;
        update e;

        Test.stopTest();
    }
}