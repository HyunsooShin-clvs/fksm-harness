@IsTest
public with sharing class Sch_PackageStatusUpdate_Test {

    static testMethod void main() {
        Test.startTest();

        Sch_PackageStatusUpdate s = new Sch_PackageStatusUpdate();
        String sch = '0 0 3 * * ?';
        System.schedule('Sch_PackageStatusUpdate_Test', sch, s);

        Test.stopTest();
    }
}