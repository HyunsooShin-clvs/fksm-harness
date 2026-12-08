@isTest
public with sharing class TriggerHandler_Package_Test {
    
    @TestSetup
    static void makeData(){
        
        // 거래처 생성
        Account acc = new Account(
            Name = '[Test] Account',
            Phone = '02-1234-1234',
            Website = 'https://www.test.co.kr',
            President_Nm__c = '테스트',
            Cust_Div__c = 'C',
            Biz_Type__c = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c = '테',
            Cust_Cat__c = '1',
            Region_Cd__c = '00',
            Cust_Cd__c = '1000',
            Vat_Type__c = 'J',
            Pay_Unit__c = 'A',
            Pay_Cond_Cd__c = '0'
        );
        insert acc;

        // 프로젝트 생성
        Project__c prj = new Project__c(
            Name = 'Test Project',
            Use_Cust__c = acc.Id,
            Project_Cd__c = 'P1234',
            Project_Type__c = 'Major'
        );
        insert prj;

        // 패키지 생성
        Package__c pkg1 = new Package__c(
            Name = 'Test Package',
            Project__c = prj.Id,
            Use_Cust__c = acc.Id,
            Type__c = 'EPC Bidding',
            Stage__c = '검토'
        );
        Package__c pkg2 = new Package__c(
            Name = 'Test Package',
            Project__c = prj.Id,
            Use_Cust__c = acc.Id,
            Type__c = 'OEM Bidding',
            Stage__c = '검토'
        );
        insert new List<Package__c>{ pkg1, pkg2 };

        // 기회 생성
        Id recordTypeId = Schema.SObjectType.Opportunity.getRecordTypeInfosByName().get('First Fit').getRecordTypeId();
        Opportunity opp1 = new Opportunity(
            Name = 'Test Oppty',
            Project__c = prj.Id,
            AccountId = acc.Id,
            Use_Cust__c = acc.Id,
            Package__c = pkg1.Id,
            CloseDate = Date.valueOf('2025-10-30'),
            StageName = '검토',
            RecordTypeId = recordTypeId,
            Type = '프로젝트_예산용'
        );
        Opportunity opp2 = new Opportunity(
            Name = 'Test Oppty',
            Project__c = prj.Id,
            AccountId = acc.Id,
            Use_Cust__c = acc.Id,
            Package__c = pkg2.Id,
            CloseDate = Date.valueOf('2025-10-30'),
            StageName = '검토',
            RecordTypeId = recordTypeId,
            Type = '프로젝트_구매용'
        );
        Opportunity opp3 = new Opportunity(
            Name = 'Test Oppty',
            Project__c = prj.Id,
            AccountId = acc.Id,
            Use_Cust__c = acc.Id,
            Package__c = pkg1.Id,
            CloseDate = Date.valueOf('2025-10-30'),
            StageName = '검토',
            RecordTypeId = recordTypeId,
            Type = '프로젝트_예산용'
        );
        Opportunity opp4 = new Opportunity(
            Name = 'Test Oppty',
            Project__c = prj.Id,
            AccountId = acc.Id,
            Use_Cust__c = acc.Id,
            Package__c = pkg2.Id,
            CloseDate = Date.valueOf('2025-10-30'),
            StageName = '검토',
            RecordTypeId = recordTypeId,
            Type = '프로젝트_구매용'
        );
        insert new List<Opportunity> { opp1, opp2, opp3, opp4 };

        // 견적 생성
        Quote qte1 = new Quote(
            Name = 'test1',
            OpportunityId = opp1.Id,
            Status = '마감'
        );
        Quote qte2 = new Quote(
            Name = 'test2',
            OpportunityId = opp2.Id,
            Status = '마감'
        );
        Quote qte3 = new Quote(
            Name = 'test3',
            OpportunityId = opp3.Id,
            Status = '마감'
        );
        Quote qte4 = new Quote(
            Name = 'test4',
            OpportunityId = opp4.Id,
            Status = '마감'
        );
        insert new List<Quote> { qte1, qte2, qte3, qte4 };

        // 기회에 견적 연결
        opp1.SyncedQuote__c = qte1.Id;
        opp2.SyncedQuote__c = qte2.Id;
        opp3.SyncedQuote__c = qte3.Id;
        opp4.SyncedQuote__c = qte4.Id;
        update new List<Opportunity> { opp1, opp2, opp3, opp4 };

        // 수주 생성
        OrderProduct__c ord1 = new OrderProduct__c(
            Opportunity__c = opp1.Id
        );
        OrderProduct__c ord2 = new OrderProduct__c(
            Opportunity__c = opp2.Id
        );
        OrderProduct__c ord3 = new OrderProduct__c(
            Opportunity__c = opp3.Id
        );
        OrderProduct__c ord4 = new OrderProduct__c(
            Opportunity__c = opp4.Id
        );
        insert new List<OrderProduct__c> { ord1, ord2, ord3, ord4 };
    }

    @isTest
    static void test_changeStatus_won() {

        List<Package__c> liUpdatePackages = new List<Package__c>();
        Id pkgId1 = [SELECT Id FROM Package__c WHERE Type__c = 'EPC Bidding' LIMIT 1].Id;
        Id pkgId2 = [SELECT Id FROM Package__c WHERE Type__c = 'OEM Bidding' LIMIT 1].Id;
        liUpdatePackages.add(new Package__c(
            Id = pkgId1,
            Stage__c = '수주성공'
        ));
        liUpdatePackages.add(new Package__c(
            Id = pkgId2,
            Stage__c = '수주성공'
        ));
        update liUpdatePackages;
    }

    @isTest
    static void test_changeStatus_lost() {

        List<Package__c> liUpdatePackages = new List<Package__c>();
        Id pkgId1 = [SELECT Id FROM Package__c WHERE Type__c = 'EPC Bidding' LIMIT 1].Id;
        Id pkgId2 = [SELECT Id FROM Package__c WHERE Type__c = 'OEM Bidding' LIMIT 1].Id;
        liUpdatePackages.add(new Package__c(
            Id = pkgId1,
            Stage__c = '수주실패'
        ));
        liUpdatePackages.add(new Package__c(
            Id = pkgId2,
            Stage__c = '수주실패'
        ));
        System.debug('liUpdatePackages === ' + liUpdatePackages);
        update liUpdatePackages;
    }
}