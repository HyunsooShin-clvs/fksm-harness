@isTest
private class Ctr_ReportPdfInfo_Test {

    @testSetup static void setup () { 
        // Report__c
        List<Report__c> liReports = new List<Report__c>();
        for (Integer i = 0; i < 3; i++){
            Report__c rpt = new Report__c();
            if (i == 0) rpt.Report_Type__c = '일일보고';
            else if (i == 1) rpt.Report_Type__c = '주간보고';
            else if (i == 2) rpt.Report_Type__c = '월간보고';
            rpt.Date__c = Date.today();
            rpt.Activity_Detail__c = 'Test 진행사항';
            rpt.Scheduled_Activity_Detail__c = 'Test 진행 예정 사항';
            rpt.Escalation_Report__c = 'Test Escalation Report';
            rpt.Other__c = 'Test 기타사항';
            liReports.add(rpt);
        }
        insert liReports;
    }

    @isTest
    static void printReportPdfTest() {
        Report__c rpt = [SELECT Id FROM Report__c LIMIT 1];

		Test.StartTest(); 
        // PageReference pageRef = Page.PrintReportPdf; 
        // Test.setCurrentPage(pageRef);
        ApexPages.currentPage().getParameters().put('id', String.valueOf(rpt.Id));
        Ctr_ReportPdfInfo rpiCtr = new Ctr_ReportPdfInfo();
		Test.StopTest();
    }
}