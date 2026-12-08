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

/**********************************************************************
*파일명: Batch_PackageStatusUpdate_Test
*작성자: hnryu
*생성일자: 2026-05-27
*파일설명: Batch_PackageStatusUpdate 테스트 클래스
***********************************************************************/
@isTest
public with sharing class Batch_PackageStatusUpdate_Test {

    @TestSetup
    static void makeData() {
        Account acc = new Account(
            Name                 = '[Test] Account',
            Phone                = '02-1234-1234',
            Website              = 'https://www.test.co.kr',
            President_Nm__c      = '테스트',
            Cust_Div__c          = 'C',
            Biz_Type__c          = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c        = '테',
            Cust_Cat__c          = '1',
            Region_Cd__c         = '00',
            Cust_Cd__c           = '1000',
            Vat_Type__c          = 'J',
            Pay_Unit__c          = 'A',
            Pay_Cond_Cd__c       = '0',
            Road_Addr__c  = 'test ',
            Zip_Cd__c = '12345'
        
        );
        insert acc;

        Project__c prj = new Project__c(
            Name             = '[Test] Project',
            Use_Cust__c      = acc.Id,
            Project_Cd__c    = 'P9999',
            Project_Type__c  = 'Major'
        );
        insert prj;
    }

    private static Map<String, Id> getBaseIds() {
        Account acc = [SELECT Id FROM Account WHERE Name = '[Test] Account' LIMIT 1];
        Project__c prj = [SELECT Id FROM Project__c WHERE Name = '[Test] Project' LIMIT 1];
        return new Map<String, Id>{ 'accId' => acc.Id, 'prjId' => prj.Id };
    }

    private static Package__c createPackage(Id prjId, Id accId) {
        return createPackageWithType(prjId, accId, 'OEM Bidding');
    }

    private static Package__c createPackageWithType(Id prjId, Id accId, String type) {
        Package__c pkg = new Package__c(
            Name        = '[Test] Package',
            Project__c  = prjId,
            Use_Cust__c = accId,
            Type__c     = type,
            Stage__c    = '검토'
        );
        insert pkg;
        return pkg;
    }

    private static Opportunity createOpportunity(Id prjId, Id accId, Id pkgId, String stageName, String closeType) {
        return createOpportunity(prjId, accId, pkgId, stageName, closeType, '프로젝트_구매용');
    }

    private static Opportunity createOpportunity(Id prjId, Id accId, Id pkgId, String stageName, String closeType, String oppType) {
        Id recordTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByName().get('First Fit').getRecordTypeId();
        Opportunity opp = new Opportunity(
            Name         = '[Test] Oppty',
            Project__c   = prjId,
            AccountId    = accId,
            Use_Cust__c  = accId,
            Package__c   = pkgId,
            CloseDate    = Date.today().addDays(30),
            StageName    = stageName,
            RecordTypeId = recordTypeId,
            Type         = oppType,
            CloseType__c = closeType
        );
        insert opp;
        return opp;
    }

    // 전체 마감 + 수주성공 CloseType → 수주성공
    @isTest
    static void test_statusWon() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '수주', '수주성공');
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '수주', '수주성공');

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Package__c result = [SELECT F_Status__c FROM Package__c WHERE Id = :pkg.Id];
        Assert.areEqual('수주성공', result.F_Status__c, '전체 마감 + 수주성공 기회 → 수주성공');
    }

    // 전체 마감 + 수주성공 없이 수주실패 CloseType → 수주실패
    @isTest
    static void test_statusLost() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '수주실패', '수주실패');
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '수주실패', '수주실패');

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Package__c result = [SELECT F_Status__c FROM Package__c WHERE Id = :pkg.Id];
        Assert.areEqual('수주실패', result.F_Status__c, '전체 마감 + 수주실패 기회 → 수주실패');
    }

    // 전체 마감 + 수주성공/수주실패 없음 → 정보 미확인 마감
    @isTest
    static void test_statusUnknown() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '견적 요청 후 종료', null);
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '견적 요청 후 종료', null);

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();


    }

    // 수주성공 기회 있는데 진행중인 기회 존재 → 오류
    @isTest
    static void test_statusError() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '수주', '수주성공');
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '검토', null);

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Package__c result = [SELECT F_Status__c FROM Package__c WHERE Id = :pkg.Id];
        Assert.areEqual('오류', result.F_Status__c, '수주성공 + 진행중 기회 혼재 → 오류');
    }

    // 수주성공/수주실패 없이 진행중인 기회만 → 진행중
    @isTest
    static void test_statusInProgress() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '검토', null);
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '협상', null);

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Package__c result = [SELECT F_Status__c FROM Package__c WHERE Id = :pkg.Id];
        Assert.areEqual('진행중', result.F_Status__c, '수주성공/수주실패 없이 진행중 기회만 → 진행중');
    }

    // 하위 기회 없음 → F_Status__c null 유지
    @isTest
    static void test_noOpportunities() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Package__c result = [SELECT F_Status__c FROM Package__c WHERE Id = :pkg.Id];
        Assert.isNull(result.F_Status__c, '기회 없는 패키지 → F_Status__c null 유지');
    }

    // 수주실패 기회 있는데 진행중인 기회 존재 → 오류 (수주실패 케이스 검증)
    @isTest
    static void test_statusError_withLost() {
        Map<String, Id> ids = getBaseIds();
        Package__c pkg = createPackage(ids.get('prjId'), ids.get('accId'));
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '수주실패', '수주실패');
        createOpportunity(ids.get('prjId'), ids.get('accId'), pkg.Id, '검토', null);

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Package__c result = [SELECT F_Status__c FROM Package__c WHERE Id = :pkg.Id];
        Assert.areEqual('오류', result.F_Status__c, '수주실패 + 진행중 기회 혼재 → 오류');
    }

    // 벌크 테스트: 패키지 200건 처리
    @isTest
    static void test_bulk() {
        Map<String, Id> ids = getBaseIds();
        Id recordTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByName().get('First Fit').getRecordTypeId();

        List<Package__c> pkgList = new List<Package__c>();
        for (Integer i = 0; i < 200; i++) {
            pkgList.add(new Package__c(
                Name        = '[Test] Bulk Package ' + i,
                Project__c  = ids.get('prjId'),
                Use_Cust__c = ids.get('accId'),
                Type__c     = 'OEM Bidding',
                Stage__c    = '검토'
            ));
        }
        insert pkgList;

        List<Opportunity> oppList = new List<Opportunity>();
        for (Package__c pkg : pkgList) {
            oppList.add(new Opportunity(
                Name         = '[Test] Bulk Oppty',
                Project__c   = ids.get('prjId'),
                AccountId    = ids.get('accId'),
                Use_Cust__c  = ids.get('accId'),
                Package__c   = pkg.Id,
                CloseDate    = Date.today().addDays(30),
                StageName    = '검토',
                RecordTypeId = recordTypeId,
                Type         = '프로젝트_구매용'
            ));
        }
        insert oppList;

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        List<Package__c> results = [SELECT F_Status__c FROM Package__c WHERE Name LIKE '[Test] Bulk Package%' WITH USER_MODE];
        Assert.areEqual(200, results.size(), '200건 패키지 모두 처리');
        for (Package__c pkg : results) {
            Assert.areEqual('진행중', pkg.F_Status__c, '진행중 기회만 있는 패키지 → 진행중');
        }
    }

    // 스케줄러 실행 테스트
    @isTest
    static void test_scheduler() {
        Test.startTest();
        String cronExp = '0 0 3 * * ?';
        System.schedule('Test_Sch_PackageStatusUpdate', cronExp, new Sch_PackageStatusUpdate());
        Test.stopTest();

        List<CronTrigger> jobs = [
            SELECT Id, CronExpression FROM CronTrigger
            WHERE CronJobDetail.Name = 'Test_Sch_PackageStatusUpdate'
            WITH USER_MODE
        ];
        Assert.areEqual(1, jobs.size(), '스케줄러 등록 확인');
        Assert.areEqual(cronExp, jobs[0].CronExpression, '크론식 확인');
    }

    // ── 프로젝트 F_WonRatio__c 갱신 테스트 ──────────────────────────────────

    // 패키지 4개 중 3개 수주성공 → F_WonRatio__c = 75.0%
    @isTest
    static void test_projectWonRatio75() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        for (Integer i = 0; i < 3; i++) {
            Package__c pkg = createPackage(prjId, accId);
            createOpportunity(prjId, accId, pkg.Id, '수주', '수주성공');
        }
        Package__c pkgOpen = createPackage(prjId, accId);
        createOpportunity(prjId, accId, pkgOpen.Id, '검토', null);

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.areEqual(75.0, result.F_WonRatio__c, '3/4 패키지 수주성공 → 75%');
    }

    // 패키지 4개 중 1개 수주성공 → F_WonRatio__c = 25.0%
    @isTest
    static void test_projectWonRatio25() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        Package__c pkgWon = createPackage(prjId, accId);
        createOpportunity(prjId, accId, pkgWon.Id, '수주', '수주성공');

        for (Integer i = 0; i < 3; i++) {
            Package__c pkg = createPackage(prjId, accId);
            createOpportunity(prjId, accId, pkg.Id, '검토', null);
        }

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.areEqual(25.0, result.F_WonRatio__c, '1/4 패키지 수주성공 → 25%');
    }

    // 패키지 10개 중 7개 수주성공 → F_WonRatio__c = 70.0%
    @isTest
    static void test_projectWonRatio70() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        for (Integer i = 0; i < 7; i++) {
            Package__c pkg = createPackage(prjId, accId);
            createOpportunity(prjId, accId, pkg.Id, '수주', '수주성공');
        }
        for (Integer i = 0; i < 3; i++) {
            Package__c pkg = createPackage(prjId, accId);
            createOpportunity(prjId, accId, pkg.Id, '검토', null);
        }

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.areEqual(70.0, result.F_WonRatio__c, '7/10 패키지 수주성공 → 70%');
    }

    // 기회 없는 OEM Bidding 패키지는 분모에서 제외: 7개 수주성공 + 3개 기회없음 → F_WonRatio__c = 100.0%
    @isTest
    static void test_wonRatio_noOppPackagesExcludedFromDenominator() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        for (Integer i = 0; i < 7; i++) {
            Package__c pkg = createPackage(prjId, accId);
            createOpportunity(prjId, accId, pkg.Id, '수주', '수주성공');
        }
        for (Integer i = 0; i < 3; i++) {
            createPackage(prjId, accId); // 기회 없는 OEM Bidding → 분모 제외
        }

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.areEqual(100.0, result.F_WonRatio__c, '기회없는 OEM 패키지 분모 제외 → 7/7 = 100%');
    }

    // EPC Bidding 패키지는 비율 산정 제외: EPC 수주실패 + OEM 수주성공 → F_WonRatio__c = 100.0%
    @isTest
    static void test_wonRatio_oemOnly_epcExcluded() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        Package__c epcPkg = createPackageWithType(prjId, accId, 'EPC Bidding');
        createOpportunity(prjId, accId, epcPkg.Id, '수주실패', 'EPC 수주실패', '프로젝트_예산용');

        Package__c oemPkg = createPackage(prjId, accId);
        createOpportunity(prjId, accId, oemPkg.Id, '수주', '수주성공');

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.areEqual(100.0, result.F_WonRatio__c, 'EPC 수주실패 제외, OEM 수주성공만 산정 → 1/1 = 100%');
    }

    // OEM Bidding 패키지가 없는 프로젝트 → F_WonRatio__c = null
    @isTest
    static void test_wonRatio_noOemPackages_null() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        Package__c epcPkg = createPackageWithType(prjId, accId, 'EPC Bidding');
        createOpportunity(prjId, accId, epcPkg.Id, '검토', null, '프로젝트_예산용');

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.isNull(result.F_WonRatio__c, 'OEM Bidding 패키지 없는 프로젝트 → F_WonRatio__c null');
    }

    // OEM Bidding 패키지만 있고 기회가 없는 경우 → F_WonRatio__c = null
    @isTest
    static void test_wonRatio_oemNoOpp_null() {
        Map<String, Id> ids = getBaseIds();
        Id prjId = ids.get('prjId');
        Id accId = ids.get('accId');

        createPackage(prjId, accId); // 기회 없는 OEM Bidding만 존재
        createPackage(prjId, accId);

        Test.startTest();
        Database.executeBatch(new Batch_PackageStatusUpdate(), 200);
        Test.stopTest();

        Project__c result = [SELECT F_WonRatio__c FROM Project__c WHERE Id = :prjId];
        Assert.isNull(result.F_WonRatio__c, 'OEM 패키지 있지만 기회 없으면 분모 대상 없음 → F_WonRatio__c null');
    }
}