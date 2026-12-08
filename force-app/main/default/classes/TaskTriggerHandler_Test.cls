/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/
/*****************************************
 *파일명: TaskTriggerHandler_Test.cls
 *작성자: HS
 *생성일자: 2025-10-02
 *파일설명: TaskTriggerHandler 테스트 클래스
 *주요기능:
 - beforeInsert: Account / Opportunity / Quote / Project__c / Package__c / Asset / Case WhatId 매핑 검증
 - beforeUpdate: WhatId 변경 시 재매핑 / 미변경 시 재매핑 없음 검증
 - 이미 설정된 필드 불변 검증
 - 벌크(200건) 검증
 *****************************************/
@isTest
public with sharing class TaskTriggerHandler_Test {

    @TestSetup
    static void makeData() {
        TestDataFactory.createSalesDatas();
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Project__c project = new Project__c(
            Name = 'test project',
            EPC__c = acct.Id,
            Use_Cust__c = acct.Id,
            Project_Type__c = 'Minor',
            Stage__c = 'New'
        );
        insert project;

        Package__c pkg = new Package__c(
            Name = 'test package',
            Project__c = project.Id,
            EPC__c = acct.Id,
            Stage__c = '검토',
            Type__c = 'EPC Bidding'
        );
        insert pkg;

        Opportunity oppty = new Opportunity(
            Name = 'test oppty',
            AccountId = acct.Id,
            Use_Cust__c = acct.Id,
            StageName = '검토',
            CloseDate = Date.today(),
            Project__c = project.Id,
            Package__c = pkg.Id,
            Type = '프로젝트_예산용'
        );
        insert oppty;

        Quote qt = new Quote(
            Name = 'test quote',
            OpportunityId = oppty.Id,
            Project__c = project.Id,
            Pricebook2Id = Test.getStandardPricebookId(),
            CurrencyIsoCode = 'KRW'
        );
        insert qt;
    }

    // ─────────────────────────────────────────────────────────────
    // beforeInsert 케이스
    // ─────────────────────────────────────────────────────────────

    @isTest
    static void insertTest() {
        Opportunity oppty = [SELECT Id, AccountId, Project__c FROM Opportunity WHERE Name = 'test oppty' LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Opportunity Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = oppty.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c, Project__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(oppty.AccountId, result.Related_Account__c);
        Assert.areEqual(oppty.Project__c, result.Project__c);
    }

    @isTest
    static void beforeInsert_WithAccount() {
        Account acct = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Account Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = acct.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(acct.Id, result.Related_Account__c);
    }

    @isTest
    static void beforeInsert_WithQuote() {
        Quote qt = [SELECT Id, Project__c FROM Quote LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Quote Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = qt.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Project__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(qt.Project__c, result.Project__c);
    }

    @isTest
    static void beforeInsert_WithProject() {
        Project__c proj = [SELECT Id, Use_Cust__c FROM Project__c WHERE Name = 'test project' LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Project Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = proj.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Project__c, Related_Account__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(proj.Id, result.Project__c);
        Assert.areEqual(proj.Use_Cust__c, result.Related_Account__c);
    }

    @isTest
    static void beforeInsert_WithPackage() {
        Package__c pkg = [SELECT Id, Project__c, EPC__c FROM Package__c WHERE Name = 'test package' LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Package Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = pkg.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Project__c, Related_Account__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(pkg.Project__c, result.Project__c);
        Assert.areEqual(pkg.EPC__c, result.Related_Account__c);
    }

    @isTest
    static void beforeInsert_WithAsset() {
        Asset asset = [SELECT Id, AccountId FROM Asset LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Asset Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = asset.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(asset.AccountId, result.Related_Account__c);
    }

    @isTest
    static void beforeInsert_WithCase() {
        Case cs = [SELECT Id, AccountId FROM Case LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Case Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = cs.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(cs.AccountId, result.Related_Account__c);
    }

    // 이미 설정된 Related_Account__c는 덮어쓰지 않음
    @isTest
    static void beforeInsert_AlreadyMapped() {
        Opportunity oppty = [SELECT Id, AccountId FROM Opportunity WHERE Name = 'test oppty' LIMIT 1];
        Account otherAcct = [SELECT Id FROM Account WHERE Id != :oppty.AccountId LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Already Mapped Task',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = oppty.Id,
            Related_Account__c = otherAcct.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(otherAcct.Id, result.Related_Account__c);
    }

    // ─────────────────────────────────────────────────────────────
    // beforeUpdate 케이스
    // ─────────────────────────────────────────────────────────────

    @isTest
    static void updateTest() {
        Opportunity oppty = [SELECT Id, AccountId, Project__c FROM Opportunity WHERE Name = 'test oppty' LIMIT 1];

        Test.startTest();
        Task t = new Task(
            Subject = 'Update Test',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = oppty.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;

        // WhatId → null: newTask.WhatId != null 조건 불충족 → changedTasks 미포함
        t.WhatId = null;
        update t;

        // null → oppty.Id: WhatId 변경으로 changedTasks 포함 → 재매핑 실행
        t.WhatId = oppty.Id;
        t.Related_Account__c = null;
        t.Project__c = null;
        update t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c, Project__c FROM Task WHERE Id = :t.Id];
        Assert.areEqual(oppty.AccountId, result.Related_Account__c);
        Assert.areEqual(oppty.Project__c, result.Project__c);
    }

    // WhatId 미변경: changedTasks 비어있어 applyWhatIdMappings 미실행, 기존 값 유지
    @isTest
    static void beforeUpdate_SameWhatId() {
        Opportunity oppty = [SELECT Id FROM Opportunity WHERE Name = 'test oppty' LIMIT 1];

        Task t = new Task(
            Subject = 'Same WhatId',
            Status = 'Open',
            ActivityDate = Date.today(),
            WhatId = oppty.Id,
            Activity_Purpose__c = '영업 활동',
            Purpose_Detail__c = '견적'
        );
        insert t;
        Task inserted = [SELECT Id, Related_Account__c, Project__c FROM Task WHERE Id = :t.Id];

        Test.startTest();
        t.Subject = 'Same WhatId Updated';
        update t;
        Test.stopTest();

        Task result = [SELECT Id, Related_Account__c, Project__c, Subject FROM Task WHERE Id = :t.Id];
        Assert.areEqual('Same WhatId Updated', result.Subject);
        Assert.areEqual(inserted.Related_Account__c, result.Related_Account__c);
        Assert.areEqual(inserted.Project__c, result.Project__c);
    }

    // ─────────────────────────────────────────────────────────────
    // 벌크 케이스 (200건)
    // ─────────────────────────────────────────────────────────────

    @isTest
    static void bulkInsertTest() {
        Opportunity oppty = [SELECT Id, AccountId FROM Opportunity WHERE Name = 'test oppty' LIMIT 1];
        Account acct    = [SELECT Id FROM Account LIMIT 1];

        List<Task> tasks = new List<Task>();
        for (Integer i = 0; i < 200; i++) {
            Id whatId = Math.mod(i, 2) == 0 ? oppty.Id : acct.Id;
            tasks.add(new Task(
                Subject = 'Bulk ' + i,
                Status = 'Open',
                ActivityDate = Date.today(),
                WhatId = whatId,
                Activity_Purpose__c = '영업 활동',
                Purpose_Detail__c = '견적'
            ));
        }

        Test.startTest();
        insert tasks;
        Test.stopTest();

        List<Task> results = [SELECT Id, Related_Account__c FROM Task WHERE Subject LIKE 'Bulk%'];
        Assert.areEqual(200, results.size());
        for (Task r : results) {
            Assert.isNotNull(r.Related_Account__c);
        }
    }
}