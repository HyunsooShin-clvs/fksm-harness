/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀    
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

 Copyright 2024. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

@isTest
private class zz_Clvs_RE_Test_Card_Controller {
    
    @isTest
    static void testRememberCalloutConvert_Lead() {

        Lead testLead = new Lead(
            LastName        = 'Test Lead',
            Company         = 'Test Company',
            RE_CardFront__c = null,
            RE_CardBack__c  = null
            /* RE_StackID__c   = '123' */
        );
        insert testLead;

        // 설정된 HTTP Mock 사용
        Test.setMock(HttpCalloutMock.class, new zz_Clvs_RE_Test_Response_Card_Controller());

        //테스트 데이터를 준비
        RememberAccessInfo__c customSetting = new RememberAccessInfo__c(
            ClientKey__c = 'TestClientKey',
            SecretKey__c = 'TestSecretKey',
            EndPointUrl__c = 'https://open-api-teambook.rememberapp.co.kr/stacks.json',
            ConvertTargetObject__c = 'Lead'
        );
        insert customSetting;

        // 테스트 시작
        Test.startTest();

            zz_Clvs_RE_Card_Controller.rememberCalloutConvert(
                '2024-11-01T00:00:00.110+09:00',
                '2024-11-30T00:00:00.110+09:00',
                'Lead',
                1
            );

        Test.stopTest();

    }

    @isTest
    static void testRememberCalloutConvert_Contact() {
        
        Contact testContact = new Contact(
            LastName = 'Test Lead',
            RE_CardFront__c = null,
            RE_CardBack__c = null
            /* RE_StackID__c = '123' */
        );
        insert testContact;

        Test.setMock(HttpCalloutMock.class, new zz_Clvs_RE_Test_Response_Card_Controller());

        RememberAccessInfo__c customSetting = new RememberAccessInfo__c(
            ClientKey__c    = 'TestClientKey',
            SecretKey__c    = 'TestSecretKey',
            EndPointUrl__c  = 'https://open-api-teambook.rememberapp.co.kr/stacks.json',
            ConvertTargetObject__c = 'Contact'
        );
        insert customSetting;

        // 테스트 시작
        Test.startTest();

            zz_Clvs_RE_Card_Controller.rememberCalloutConvert(
                '2024-11-12T00:00:00.110+09:00',
                '2024-11-13T00:00:00.110+09:00',
                'Contact',
                1
            );

        Test.stopTest();

    }


}