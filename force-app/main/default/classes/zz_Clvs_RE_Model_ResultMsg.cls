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

public with sharing class zz_Clvs_RE_Model_ResultMsg {

    @AuraEnabled public String status {get;set;}   // 성공/실패 여부 (success, fail)
    @AuraEnabled public String type {get;set;}                 // 제목
    @AuraEnabled public Object resultMsg {get;set;}            // 결과 메세지
    
    // API Callout 시
    @AuraEnabled public Integer statusCode {get;set;}           // 상태 코드 (200, 201, 400, 404 등)
    @AuraEnabled public String instance {get;set;}             // URL 정보
    @AuraEnabled public Map<String, Object> data {get;set;}    // POST 요청 시 필드 별 에러메세지 반환

    @AuraEnabled public Integer totalPages {get;set;}           //Page 수 대로 Api 요청 반복 

    public Integer page = 0;
    public Integer per = 0;

    public zz_Clvs_RE_Model_ResultMsg() {
        status = 'success';
    }

    // API Callout 오류 시 사용되는 메서드
    public zz_Clvs_RE_Model_ResultMsg(Map<String, Object> errorData) {

        if(errorData.containsKey('instance')) {
            instance = (String)errorData.get('instance');
            
            status = 'fail';

            if(errorData.containsKey('type')) {
                type = (String)errorData.get('type');
            }

            if(errorData.containsKey('title')) {
                resultMsg = (String)errorData.get('title');
            }

            if(errorData.containsKey('data')) {
                data = (Map<String, Object>)errorData.get('data');
            }

        }
    }

    public zz_Clvs_RE_Model_ResultMsg(String inputStatus, String inputType, Object inputResultMsg) {
        status = inputStatus;
        type = inputType;
        resultMsg = inputResultMsg;
    }
}