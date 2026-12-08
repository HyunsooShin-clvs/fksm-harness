@isTest
public with sharing class Scheduler_AccessToken_Test {
    static testMethod void main() {
        test.startTest();
        Scheduler_AccessToken s = new Scheduler_AccessToken();
        String cron = '0 0 1 1 * ? *';
        system.schedule('Sch_Performance', cron, s);
        test.stopTest();
    }
}