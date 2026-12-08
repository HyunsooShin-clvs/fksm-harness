@isTest
public with sharing class TriggerHandler_Project_Test {
    
    @TestSetup
    static void makeData(){
        TestDataFactory.createAccountsAndContacts();
    }

    @isTest
    static void test_insertProject() {
       
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Project__c prj = new Project__c(
            Name = 'Test Project',
            Co_Cd__c = '1000',
            Use_Cust__c = acc.Id,
            Exp_So_Amt__c = 50000,
            Flowserve_Compensation_Amount__c = 3000,
            Contribution_Profit__c = 2000,
            Total_Sales_Profit__c = 10000,
            Construction_Period__c = 'Test Construction Period',
            AM_Estimated_Period__c = 'Test AM Estimated Period',
            Sales_Oem__c = 'Test Sales OEM',
            Operating_Dt__c = Date.today(),
            Assign_Yn__c = 'Y',
            Use_Yn__c = 'Y',
            Profitability_Yn__c = 'DCD',
            Special_Margin_Yn__c = 'Y',
            Purpose__c = 'S',
            Remark__c = 'Test Remark',
            Project_Type__c = 'Major',
            IsErpCode_Yn__c = 'Y',
            Project_St_Nm__c = 'test',
            Spare_Year__c = Date.today(),
            Spare_Exp_Cost__c = 10000
        );
        insert prj;
    }

    @isTest
    static void test_updateProject() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Project__c prj = new Project__c(
            Name = 'Test Project',
            Co_Cd__c = '1000',
            Use_Cust__c = acc.Id,
            Exp_So_Amt__c = 50000,
            Flowserve_Compensation_Amount__c = 3000,
            Contribution_Profit__c = 2000,
            Total_Sales_Profit__c = 10000,
            Construction_Period__c = 'Test Construction Period',
            AM_Estimated_Period__c = 'Test AM Estimated Period',
            Sales_Oem__c = 'Test Sales OEM',
            Operating_Dt__c = Date.today(),
            Assign_Yn__c = 'Y',
            Use_Yn__c = 'Y',
            Profitability_Yn__c = 'DCD',
            Special_Margin_Yn__c = 'Y',
            Purpose__c = 'S',
            Remark__c = 'Test Remark',
            Project_Type__c = 'Major',
            IsErpCode_Yn__c = 'Y',
            Project_St_Nm__c = 'test',
            Spare_Year__c = Date.today(),
            Spare_Exp_Cost__c = 10000
        );
        insert prj;

        prj.Name = 'update Project name';
        update prj;
    }
}