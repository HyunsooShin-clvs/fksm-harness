@isTest
public with sharing class Batch_PerformanceDelete_Test {
    
    @TestSetup
    static void makeData(){

        // 사용자 생성
        TestDataFactory.createUser();
        Id userId = [SELECT Id FROM User LIMIt 1].id;

        // 목표 데이터 생성
        List<Target__c> liTargets = new List<Target__c>();
        for (Integer i = 0; i < 10; i++) {
            liTargets.add(new Target__c(
                User__c = userId,
                Year__c = String.valueOf(Date.Today().year()),
                Month__c = String.valueOf(Date.Today().month()),
                Execution_Target_Amount__c = 1000000,
                Purpose_Amount__c = 1000000
            ));
        }
        insert liTargets;

        // 실적 데이터 생성
        List<Performance__c> liPerformances = new List<Performance__c>();
        for (Integer i = 0; i < 10; i++) {
            liPerformances.add(new Performance__c(
                Owner__c = userId,
                Date__c = Date.Today(),
                Target__c = liTargets[i].Id,
                Performance_Amount__c = 1000000
            ));
        }
        insert liPerformances;
    }

    @isTest
    static void test_execute_success() {
        Test.startTest();
        Database.executeBatch(new Batch_PerformanceDelete());
        Test.stopTest();
    }
}