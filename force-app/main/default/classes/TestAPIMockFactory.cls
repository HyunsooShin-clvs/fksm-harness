/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.

*파일명: TestAPIMockFactory.cls
*작성자: HS
*생성일자: 2025-06-27
*파일설명: Salesforce API MOCK 테스트 데이터 생성
*주요기능: 
        1. endpoint별로 분기처리하여 response body 생성
        2. API명세에 따라 코드를 수정하여 사용
            1) response body에 활용할 파라미터를 생성자로 전달
            2) response body를 생성하는 createResponseBody() 메소드 수정 또는 새로운 메소드를 생성하여 활용


*수정일자 : 
*수정자 : 
*수정사항: 

========================================================================
*/


@isTest
global with sharing class TestAPIMockFactory implements HttpCalloutMock {
    
    private Integer statusCode;
    private String statusMessage;
    private List<Object> liBody;
    
    public TestAPIMockFactory(Integer statusCode, String statusMessage, List<Object> liBody) {
        this.statusCode = statusCode;
        this.statusMessage = statusMessage;
        this.liBody = liBody;
    }

    global HttpResponse respond(HttpRequest req) {

        HttpResponse res = new HttpResponse();
        string endpoint = req.getEndpoint();
        Map<String, Object> responseBody = new Map<String, Object>();
        
        // endpoint 별로 분기처리해서 response를 생성
        if (endpoint.endsWith('account/insert') || endpoint.endsWith('account/update')) {
            responseBody = createResponseBody(statusCode, statusMessage, liBody);
        
        // 예시: Access Token
        } else if (endpoint.endsWith('oauth2/token')) {
            // responseBody = createResponseBodyForAuth(statusCode, liBody);
        }

        res.setHeader('Content-Type', 'application/json');
        res.setStatusCode(statusCode);
        res.setBody(JSON.serialize(responseBody));
        return res;
    }


    // API 명세에 따라 responseBody 구조에 맞춰 코드 수정 필요
    public Map<String, Object> createResponseBody(Integer statusCode, String statusMessage, List<Object> liBody) {
        Map<String, Object> mResponseBody = new Map<String, Object>();
        mResponseBody.put('status', statusCode);
        mResponseBody.put('message', statusMessage);
        mResponseBody.put('result', liBody);
        mResponseBody.put('timestamp', Datetime.now());
        return mResponseBody;
    }

    
}