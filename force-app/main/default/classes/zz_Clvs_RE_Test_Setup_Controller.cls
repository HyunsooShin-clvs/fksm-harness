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
public class zz_Clvs_RE_Test_Setup_Controller {

    @isTest
    static void testGetCustomSetup() {

        RememberAccessInfo__c testSetting = new RememberAccessInfo__c(
            ConvertTargetObject__c = 'TestObject',
            CalloutActive__c = true,
            CalloutTime__c = '12:00',
            CalloutStandard__c = 'StandardTest',
            ClientKey__c = 'TestKey',
            SecretKey__c = 'TestSecret',
            EndPointUrl__c = 'http://test.url'
        );
        insert testSetting;

        Test.startTest();
            RememberAccessInfo__c result = zz_Clvs_RE_Setup_Controller.getCustomSetup();
        Test.stopTest();
    }

    @isTest
    static void testUpdateUserSetting() {

        RememberAccessInfo__c testSetting = new RememberAccessInfo__c(
            ConvertTargetObject__c = 'InitialObject',
            CalloutActive__c = false,
            CalloutTime__c = '9',
            CalloutStandard__c = '3',
            ClientKey__c = 'InitialKey',
            SecretKey__c = 'InitialSecret',
            EndPointUrl__c = 'http://initial.url'
        );
        insert testSetting;

        // 업데이트 요청 데이터
        Map<String, Object> changeValueMap = new Map<String, Object>();
        changeValueMap.put('ConvertObject', 'Contact');
        changeValueMap.put('isScheduleEnabled', true);
        changeValueMap.put('CalloutTime', '6');
        changeValueMap.put('CalloutStandard', '0');
        changeValueMap.put('ClientKey', 'ClientKey');
        changeValueMap.put('ClientSecret', 'ClientSecret');
        changeValueMap.put('RequestURL', 'http://test.com');
        changeValueMap.put('null', 'Contact');

        String changeValue = JSON.serialize(changeValueMap);

        Test.startTest();
            zz_Clvs_RE_Setup_Controller.updateUserSetting(changeValue);
            zz_Clvs_RE_Setup_Controller.updateUserSetting(null);
        Test.stopTest();

    }

    @isTest
    static void testGetUserInfo() {
        
        Profile profile = [SELECT Id FROM Profile WHERE Name='시스템 관리자']; 
        User TestUser = new User();
        TestUser.LastName = 'Remember User Test';
        TestUser.Username = 'testRemember@clvs.com';
        TestUser.Alias = 'test';
        TestUser.Email = 'testRemember@clvs.com';
        TestUser.EmailEncodingKey = 'UTF-8';
        TestUser.isRememberUser__c = true;
        TestUser.ProfileId = profile.Id;

        TestUser.TimeZoneSidKey = 'Asia/Seoul';
        TestUser.LocaleSidkey = 'ko_KR';
        TestUser.LanguageLocaleKey = 'ko';

        insert TestUser;

        Test.startTest();
            List<User> userInfo = zz_Clvs_RE_Setup_Controller.getUserInfo();
            zz_Clvs_RE_Setup_Controller.updateUserInfo(userInfo);
        Test.stopTest();

    }

    // @isTest
    // static void testLeadTrigger() {
    //     Contact contact1 = new Contact(
    //         LastName = 'Test Contact 1',
    //         MobilePhone = '1234567890',
    //         Email = 'contact1@test.com',
    //         RE_LastModifiedDate__c = DateTime.newInstance(2023, 1, 1, 12, 0, 0),
    //         RE_CardMemo__c = 'Test Memo 1',
    //         Department = 'Sales',
    //         Title = 'Manager',
    //         MailingState = 'CA',
    //         MailingCity = 'Los Angeles',
    //         MailingStreet = '123 Test Street',
    //         Fax = '123-456-7890',
    //         IsRemeberData__c = false
    //     );

    //     insert contact1;

    //     Account acct1 = new Account(
    //         name = 'testCompany'
    //     );

    //     insert acct1;

    //     Lead lead1 = new Lead(
    //         LastName = 'Test Lead 1',
    //         Company = 'Test Company',
    //         Email = 'lead1@test.com',
    //         MobilePhone = '0987654321',
    //         RE_LastModifiedDate__c = DateTime.newInstance(2023, 2, 1, 12, 0, 0),
    //         RE_CardMemo__c = 'Updated Memo 1',
    //         Department__c = 'Marketing',
    //         Title = 'Director',
    //         State = 'NY',
    //         City = 'New York',
    //         Street = '456 Lead Street',
    //         Fax = '098-765-4321',
    //         IsRemeberData__c = true,
    //         IsConverted = true,
    //         ConvertedContactId = contact1.Id,
    //         ConvertedAccountId = acct1.Id,
    //         RE_CardFront__c = 'Front URL',
    //         RE_CardBack__c = 'Back URL',
    //         RE_StackID__c = 'Stack123',
    //         RE_CardID__c = 'Card123'
    //     );

    //     insert lead1;

    //     // Step 3: Update Lead to trigger the logic
    //     lead1.RE_LastModifiedDate__c = DateTime.newInstance(2023, 3, 1, 12, 0, 0);
    //     update lead1;

    // }

    @isTest
    static void testLeadTrigger() {
        // Step 1: Create a Contact and Account
        Contact contact1 = new Contact(
            LastName = 'Test Contact',
            MobilePhone = '1234567890',
            Email = 'contact@test.com',
            RE_LastModifiedDate__c = DateTime.newInstance(2023, 1, 1, 12, 0, 0),
            RE_CardMemo__c = 'Test Memo 1',
            Department = 'Sales',
            Title = 'Manager',
            MailingState = 'CA',
            MailingCity = 'Los Angeles',
            MailingStreet = '123 Test Street',
            Fax = '123-456-7890',
            IsRemeberData__c = false
        );

        insert contact1;

        Account acct1 = new Account(
            Name = 'Test Company'
        );

        insert acct1;

        // Step 2: Create a Lead
        Lead lead1 = new Lead(
            LastName = 'Test Lead',
            Company = 'Test Company',
            Email = 'lead@test.com',
            MobilePhone = '01012341234',
            RE_LastModifiedDate__c = DateTime.newInstance(2023, 2, 1, 12, 0, 0),
            RE_CardMemo__c = 'Updated Memo 1',
            Department__c = 'Marketing',
            Street = '456 Lead Street',
            Fax = '098-765-4321',
            IsRemeberData__c = true,
            RE_CardFront__c = 'Front URL',
            RE_CardBack__c = 'Back URL',
            RE_StackID__c = 'Stack123',
            RE_CardID__c = 'Card123'
        );

        insert lead1;

        String convertedStatusApiName = [SELECT ApiName FROM LeadStatus WHERE IsConverted = true LIMIT 1].ApiName;

        Database.LeadConvert leadConvert = new Database.LeadConvert();
        leadConvert.setLeadId(lead1.Id);
        leadConvert.setConvertedStatus(convertedStatusApiName);
        leadConvert.setAccountId(acct1.Id);
        leadConvert.setContactId(contact1.Id);

        Database.LeadConvertResult result = Database.convertLead(leadConvert);
        System.assert(result.isSuccess(), 'Lead conversion failed.');

        Lead convertedLead = [SELECT ConvertedContactId, ConvertedAccountId FROM Lead WHERE Id = :lead1.Id];

        convertedLead.RE_LastModifiedDate__c = DateTime.newInstance(2023, 3, 1, 12, 0, 0);
        update convertedLead;
    }

}