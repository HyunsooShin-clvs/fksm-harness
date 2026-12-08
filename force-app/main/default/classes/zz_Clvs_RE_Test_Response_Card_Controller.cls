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
public with sharing class zz_Clvs_RE_Test_Response_Card_Controller implements HttpCalloutMock {
    public zz_Clvs_RE_Test_Response_Card_Controller() {}

    public HttpResponse respond(HttpRequest request){

        System.debug('@@@@ zz_Clvs_RE_Test_Response_Card_Controller@@@@ ' + request);

        if(request.getEndpoint().contains('/testImage')){
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'image/jpeg');
            response.setStatusCode(200);
            response.setBodyAsBlob(Blob.valueOf('MockImageData'));
            return response;
        }else{

            // Response 세팅
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'application/json');
            // 샘플 응답 JSON 설정
            // Step 2: API Response JSON (Partial Example)
            String responseBody = '{'
            + '"stacks": [' 
            + '{'
            + '     "id": 123,'
            + '     "main_card": {'
            + '         "id": 123,'
            + '         "name": "오상식",'
            + '         "company": "원인터내셔널",'
            + '         "department": "영업3팀",'
            + '         "position": "과장",'
            + '         "mobile": {'
            + '             "international_code": "82",'
            + '             "national_number": "01012345678",'
            + '             "normalized_number": "821012345678"'
            + '         },'
            + '         "fax": {'
            + '             "international_code": "82",'
            + '             "national_number": "0212345678",'
            + '             "normalized_number": "82212345678"'
            + '         },'
            + '         "tel": {'
            + '             "international_code": "82",'
            + '             "national_number": "0212345678",'
            + '             "normalized_number": "82212345678"'
            + '         },'
            + '         "image_url": {'
            + '             "front": "https://image.com/front/testImage",'
            + '             "back" :  "https://image.com/back/testImage"'
            + '         },'
            + '         "email": "ss.oh@oneinternational.co.kr",'
            + '         "address": {'
            + '             "default": "서울시 강남구 언주로85길 24",'
            + '             "detail": "2층 (역삼동, 유니팜타워)"'
            + '         },'
            + '         "user": {'
            + '             "id": 123,'
            + '             "email": "user@dramancompany.com",'
            + '             "created_at": "2017-09-12T12:55:10.110+09:00",'
            + '             "updated_at": "2023-06-27T12:55:10.110+09:00"'
            + '         },'
            + '         "created_at": "2024-11-12T12:55:10.110+09:00",'
            + '         "updated_at": "2024-11-13T12:55:10.110+09:00"'
            + '        },'
            + '         "sub_cards": ['
            + '             {'
            + '                 "id": 124,'
            + '                 "name": "오상식",'
            + '                 "company": "원 인터내셔널",'
            + '                 "department": "영업 1팀",'
            + '                 "position": "대리",'
            + '                 "mobile": {'
            + '                 "international_code": "82",'
            + '                 "national_number": "01012345678",'
            + '                 "normalized_number": "821012345678"'
            + '             },'
            + '             "email": "ss.oh@oneinternational.co.kr",'
            + '             "address": {'
            + '                 "default": "서울시 강남구 언주로85길 24",'
            + '                 "detail": "3층 (역삼동, 유니팜타워)"'
            + '              }'
            + '            }'
            + '        ],'
            + '         "memos": [{'
            + '             "id": 123,'
            + '             "value": "우리쪽 사무실에서 미팅",'
            + '             "user": null,'
            + '             "created_at": "2017-09-12T12:55:10.110+09:00",'
            + '             "updated_at": "2023-06-27T12:55:10.110+09:00"'
            + '         }],'
            + '         "groups": [{'
            + '             "id": 123,'
            + '             "name": "우리주식회사",'
            + '             "created_at": "2017-09-12T12:55:10.110+09:00",'
            + '             "updated_at": "2023-06-27T12:55:10.110+09:00"'
            + '         }],'
            + '         "team": {'
            + '             "id": 123,'
            + '             "name": "우리주식회사",'
            + '             "created_at": "2017-09-12T12:55:10.110+09:00",'
            + '             "updated_at": "2023-06-27T12:55:10.110+09:00"'
            + '         },'
            + '         "book": {'
            + '             "id": 123,'
            + '             "name": "사업본부",'
            + '             "created_at": "2017-09-12T12:55:10.110+09:00",'
            + '             "updated_at": "2023-06-27T12:55:10.110+09:00"'
            + '         },'
            + '         "created_at": "2024-11-12T12:55:10.110+09:00",'
            + '         "updated_at": "2024-11-13T12:55:10.110+09:00",'
            + '        "trashed_at": null,'
            + '        "deleted_at": null'
            + ' }'
            + '],' //stack end
            + '"metainfo": {'
            + '     "page": 1,'
            + '     "per": 10,'
            + '     "total_count": 1,'
            + '     "total_pages": 1'
            + '}'
            + '}';  // End of JSON string
    
    
            response.setBody(responseBody);
    
            response.setStatusCode(200);
    
            return response;
        }
    }



}