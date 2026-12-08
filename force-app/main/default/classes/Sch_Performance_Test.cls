@isTest
public with sharing class Sch_Performance_Test {
    static testMethod void main() {
        test.startTest();
        Sch_Performance s = new Sch_Performance();
        String cron = '0 0 1 1 * ? *';
        system.schedule('Sch_Performance', cron, s);
        test.stopTest();
    }
}