@isTest
private class Ctr_CreateReport_Test {

    @testSetup static void setup () { 
        // User Role
        UserRole ur = new UserRole();
        ur.DeveloperName = 'TestUserRoleDevName' + 1;
        ur.Name = 'TestUserRoleName' + 1;
        insert ur;

        // User
        Profile apf = [SELECT Id, Name FROM Profile WHERE Name = '시스템 관리자'];
        User au = new User();
        au.FirstName = 'Test';
        au.LastName = 'Admin';
        au.Email = 'test_clvs_admin@testclvs.co.kr';
        au.Username = 'test_clvs_admin@testclvs.co.kr';
        au.EmailEncodingKey = 'ks_c_5601-1987';
        au.Alias = 'Admin';
        au.TimeZoneSidKey = 'Asia/Seoul';
        au.LocaleSidKey = 'ko';
        au.LanguageLocaleKey = 'ko';
        au.ProfileId = apf.Id;
        au.UserRoleId = ur.Id;
        insert au;

        // 비설정 개체
          // 비설정 개체와 설정 개체의 DML 작업은 하나의 트랜잭션에서 불가능하기 때문에 System.runAs 사용
        System.runAs(au) {
            // Account
            TestDataFactory.createAccountsAndContacts();
            List<Account> liAccounts = [SELECT Id FROM Account];
        
            // Task 
            List<Task> liTasks = new List<Task>();
            for (Integer i = 0; i < liAccounts.size(); i++) {
                Task t = new Task();
                t.WhatId = liAccounts.get(i).Id;
                t.Subject = '[Test] Subject' + i;
                t.Status = 'Completed';
                t.Priority = 'Normal';
                t.Description = '[Test] Description' + i;
                t.ActivityDate = Date.today().addDays(1);
                t.Is_DailyReport__c = true;
                t.OwnerId = au.Id;
                liTasks.add(t);
            }
            insert liTasks;
        }
    }

    @isTest
    static void createReportTest() {
        Ctr_CreateReport.Request req = new Ctr_CreateReport.Request();
        req.baseDate = Date.today();
        List<Ctr_CreateReport.Request> reqList = new List<Ctr_CreateReport.Request>();
        reqList.add(req);

        Test.startTest();
        Ctr_CreateReport.createReport(reqList);
        Test.stopTest();
    }
}