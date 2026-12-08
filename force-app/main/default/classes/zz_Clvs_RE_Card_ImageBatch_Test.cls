@isTest
public class zz_Clvs_RE_Card_ImageBatch_Test {
    

    @isTest
    static void imgTest(){
        Test.startTest();
        
            Test.setMock(HttpCalloutMock.class, new zz_Clvs_RE_Test_Response_Card_Controller());

            Contact testContact = new Contact(
                LastName = 'Test Contact',
                RE_CardFront__c = 'https://mockapi.com/front_image.jpg',
                RE_CardBack__c = 'https://mockapi.com/back_image.jpg',
                RE_CLVS_Batch_Id__c = 'abc'
            );
            insert testContact;

            zz_Clvs_RE_Card_ImageBatch b = 
                new zz_Clvs_RE_Card_ImageBatch(
                   'abc'
                );
            
            Database.executeBatch(b,1);
        Test.stopTest();
    }

    /**
     * 앞면/뒷면 명함 이미지가 모두 있는 경우 한 execute 트랜잭션에서 ContentVersion이 2회 insert됨.
     * TriggerHandler_ContentVersion 우회로 "Too many queueable jobs added to the queue: 2" 미발생 검증.
     */
    @isTest
    static void imgFrontAndBackBypassTest(){
        Contact testContact = new Contact(
            LastName = 'Card Contact',
            RE_CardFront_Url__c = 'https://image.com/front/testImage',
            RE_CardBack_Url__c = 'https://image.com/back/testImage',
            RE_CLVS_Batch_Id__c = 'bypass'
        );
        insert testContact;

        Test.startTest();
            Test.setMock(HttpCalloutMock.class, new zz_Clvs_RE_Test_Response_Card_Controller());
            Database.executeBatch(new zz_Clvs_RE_Card_ImageBatch('bypass'), 1);
        Test.stopTest();

        Contact result = [
            SELECT Id, RE_CardFront__c, RE_CardBack__c
            FROM Contact
            WHERE Id = :testContact.Id
        ];
        Assert.isTrue(result.RE_CardFront__c != null && result.RE_CardFront__c.contains('<img'), '앞면 이미지가 저장되어야 합니다.');
        Assert.isTrue(result.RE_CardBack__c != null && result.RE_CardBack__c.contains('<img'), '뒷면 이미지가 저장되어야 합니다.');

        List<ContentDocumentLink> links = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :testContact.Id
        ];
        Assert.areEqual(2, links.size(), '앞면/뒷면 파일 2건이 Contact에 연결되어야 합니다.');

        Assert.areEqual(0, [SELECT COUNT() FROM ContentDistribution], 'ContentVersion 트리거 핸들러가 우회되어 공개 링크가 생성되지 않아야 합니다.');
        Assert.isFalse(TriggerHandler.isBypassed('TriggerHandler_ContentVersion'), 'execute 종료 후 bypass가 해제되어야 합니다.');
    }
}