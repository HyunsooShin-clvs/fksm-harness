@IsTest
public with sharing class Sch_MinorProjectOpportunity_Test {
    
    
    static testMethod void main() {
        test.startTest();
        
        Sch_MinorProjectOpportunityScheduler s = new Sch_MinorProjectOpportunityScheduler() ;
        String sch = '0 0 2 1 * ? *';  
        system.schedule('Sch_MinorProjectOpportunityScheduler===', sch, s);
        
        test.stopTest();
    }
}