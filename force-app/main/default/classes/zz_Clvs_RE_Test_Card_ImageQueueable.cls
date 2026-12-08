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
public class zz_Clvs_RE_Test_Card_ImageQueueable {
    @isTest
    static void testFrontImageProcessing() {
        
        Test.startTest();
        
            Test.setMock(HttpCalloutMock.class, new MockHttpResponse());

            Contact testContact = new Contact(
                LastName = 'Test Contact',
                RE_CardFront__c = null,
                RE_CardBack__c = null
            );
            insert testContact;

            zz_Clvs_RE_Card_ImageQueueable frontImageQueueable = 
                new zz_Clvs_RE_Card_ImageQueueable(
                    'https://mockapi.com/front_image.jpg',
                    'https://mockapi.com/back_image.jpg',
                    'Front',
                    'TestCard',
                    testContact.Id,
                    'Contact'
                );
            System.enqueueJob(frontImageQueueable);

        Test.stopTest();


    }

    @isTest
    static void testBackImageProcessing() {

        Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponse());

            Lead testLead = new Lead(
                LastName = 'Test Lead',
                Company = 'Test Company',
                RE_CardFront__c = null,
                RE_CardBack__c = null
            );
            insert testLead;

            zz_Clvs_RE_Card_ImageQueueable backImageQueueable = 
                new zz_Clvs_RE_Card_ImageQueueable(
                    null,
                    'https://mockapi.com/back_image.jpg',
                    'Back',
                    'TestCard',
                    testLead.Id,
                    'Lead'
                );

            System.enqueueJob(backImageQueueable);

        Test.stopTest();
        
    }

    // Mock HTTP Response Class
    private class MockHttpResponse implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'image/jpeg');
            res.setStatusCode(200);
            res.setBodyAsBlob(Blob.valueOf('MockImageData'));
            return res;
        }
    }
}