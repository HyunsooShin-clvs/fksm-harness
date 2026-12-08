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

public with sharing class zz_Clvs_RE_Setup_Controller {
    
    @AuraEnabled
    public static RememberAccessInfo__c getCustomSetup() {
        RememberAccessInfo__c userSetting = RememberAccessInfo__c.getOrgDefaults();
        return userSetting;
    }
    
    @AuraEnabled
    public static zz_Clvs_RE_Model_ResultMsg updateUserSetting(String changeValue) { // String 타입으로 수정
        
        zz_Clvs_RE_Model_ResultMsg calloutResultMsg = new zz_Clvs_RE_Model_ResultMsg();
        try {
            if (String.isBlank(changeValue)) {
                calloutResultMsg.status = 'fail';
                calloutResultMsg.resultMsg = '변경할 값이 없습니다.';
            }else{

                Map<String, Object> changeValueMap = (Map<String, Object>) JSON.deserializeUntyped(changeValue);
    
                // 사용자 정의 설정 개체 가져오기
                RememberAccessInfo__c userSetting = RememberAccessInfo__c.getOrgDefaults();
    
                if(userSetting == null){
                    userSetting = new RememberAccessInfo__c();
                }

                for (String fieldName : changeValueMap.keySet()) {
                    Object fieldValue = changeValueMap.get(fieldName);
    
                    switch on fieldName {
                        when 'ConvertObject' {
                            userSetting.ConvertTargetObject__c = (String) fieldValue;
                        }
                        when 'isScheduleEnabled' {
                            userSetting.CalloutActive__c = (Boolean) fieldValue;
                        }
                        when 'CalloutTime' {
                            userSetting.CalloutTime__c = (String) fieldValue;
                        }
                        when 'CalloutStandard' {
                            userSetting.CalloutStandard__c = (String) fieldValue;
                        }
                        when 'ClientKey' {
                            userSetting.ClientKey__c = (String) fieldValue;
                        }
                        when 'ClientSecret' {
                            userSetting.SecretKey__c = (String) fieldValue;
                        }
                        when 'RequestURL' {
                            userSetting.EndPointUrl__c = (String) fieldValue;
                        }
                        when else {
                            System.debug('Unrecognized field: ' + fieldName);
                        }
                    }
                }

                //사용자 정의 설정 값 update
                // Database.SaveResult liUpdateResult = Database.update(userSetting);
                // if (liUpdateResult.isSuccess()) {
                //     System.debug('Update 성공: ' + liUpdateResult.getId());
                //     zz_Clvs_RE_Schedule_Change.scheduleJob();
                // } else {
                //     for (Database.Error err : liUpdateResult.getErrors()) {
                //         System.debug('##### [오류] ' + err.getStatusCode() + ': ' + err.getMessage());
                //         System.debug('##### [오류] 필드: ' + err.getFields());
                //         calloutResultMsg.status = 'fail';
                //         calloutResultMsg.resultMsg = '[오류] 필드:' +  err.getFields();
                //     }
                // }

                Database.UpsertResult liUpdateResult = Database.upsert(userSetting);
                if (liUpdateResult.isSuccess()) {
                    System.debug('사용자 정의 설정 upsert 성공: ' + liUpdateResult.getId());
                    zz_Clvs_RE_Schedule_Change.scheduleJob();
                } else {
                    for (Database.Error err : liUpdateResult.getErrors()) {
                        System.debug('##### [오류] ' + err.getStatusCode() + ': ' + err.getMessage());
                        System.debug('##### [오류] 필드: ' + err.getFields());
                        calloutResultMsg.status = 'fail';
                        calloutResultMsg.resultMsg = '[오류] 필드:' +  err.getFields();
                    }
                }


            }

         
        } catch (Exception e) {
            calloutResultMsg.status = 'fail';
            calloutResultMsg.type = '관리자에게 문의하세요.';
            calloutResultMsg.resultMsg = e.getMessage();
            throw new AuraHandledException(JSON.serialize(calloutResultMsg));
        }
        
        System.debug(JSON.serializePretty(calloutResultMsg));
        return calloutResultMsg;

    }

    @AuraEnabled(cacheable=true)
    public static List<User> getUserInfo(){
        return [SELECT Id, LastName, Department, Title, MobilePhone, Email, isRememberUser__c, Remember_User_Id__c,  Remember_Book_Id__c, Remember_Group_Id__c
        FROM User
        WHERE isRememberUser__c = true AND IsActive = true
        ORDER BY LastName
        ];
    }

    
    @AuraEnabled()
    public static void updateUserInfo(List<User> updateUserInfos){
        update updateUserInfos;
    }


}