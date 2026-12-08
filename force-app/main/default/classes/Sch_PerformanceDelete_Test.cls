@isTest
public with sharing class Sch_PerformanceDelete_Test {
    
    static testMethod void main() {
        test.startTest();
        Sch_PerformanceDelete s = new Sch_PerformanceDelete();
        String cron = '0 0 1 1 * ? *';
        system.schedule('Sch_PerformanceDelete', cron, s);
        test.stopTest();
    }
}