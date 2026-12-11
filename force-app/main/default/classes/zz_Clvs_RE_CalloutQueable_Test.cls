@isTest
public class zz_Clvs_RE_CalloutQueable_Test {
  @isTest
  static void calloutQueableTest() {
    RememberAccessInfo__c customSetting = new RememberAccessInfo__c(
      ClientKey__c = 'TestClientKey',
      SecretKey__c = 'TestSecretKey',
      EndPointUrl__c = 'https://open-api-teambook.rememberapp.co.kr/stacks.json',
      ConvertTargetObject__c = 'Lead'
    );
    insert customSetting;

    Test.setMock(
      HttpCalloutMock.class,
      new zz_Clvs_RE_Test_Response_Card_Controller()
    );
    Test.startTest();
    zz_Clvs_RE_CalloutQueable q1 = new zz_Clvs_RE_CalloutQueable(
      Date.today(),
      Date.today().addDays(1)
    );
    System.enqueueJob(q1);
    zz_Clvs_RE_CalloutQueable q2 = new zz_Clvs_RE_CalloutQueable(
      Date.today(),
      Date.today().addDays(1),
      1
    );
    System.enqueueJob(q2);
    Test.stopTest();
  }
}
