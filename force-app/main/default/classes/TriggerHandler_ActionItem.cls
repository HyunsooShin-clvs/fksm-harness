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
=======================================================================
*/
/*****************************************
 *파일명: TriggerHandler_ActionItem.cls
 *작성자: HS
 *생성일자: 2025-12-08
 *파일설명: Action Item Trigger Handler Class
 *주요기능: after insert 처리


 *****************************************/
public with sharing class TriggerHandler_ActionItem extends TriggerHandler {
    
    private Map<Id, Action_Item__c> newMap;
    private Map<Id, Action_Item__c> oldMap;
    
    public TriggerHandler_ActionItem() {
        this.newMap = (Map<Id, Action_Item__c>) Trigger.newMap;
        this.oldMap = (Map<Id, Action_Item__c>) Trigger.oldMap;
    }

    public override void afterInsert() {
        String notificationTypeId = Clvs_Util.getCustomNotificationTypeIdUsingDeveloperName('Common_Notification');

        for (Id key : newMap.keySet()) {
            sendActionItemNotification(notificationTypeId, newMap.get(key));
        }
    }

    public override void afterUpdate() {
        String notificationTypeId = Clvs_Util.getCustomNotificationTypeIdUsingDeveloperName('Common_Notification');
        
        for (Id key : newMap.keySet()) {
            // 소유자가 현재의 로그인한 사용자와 같을 경우 > 알림 X
            // 소유자가 다른 사용자로 변경될 경우 > 알림 O
            sendActionItemNotification(notificationTypeId, newMap.get(key));
            
        }
    }

    public void sendActionItemNotification(String notificationTypeId, Action_Item__c ac) {

        String dateInfo = '';
        if(ac.Date_Due__c != null){
            String year = String.valueOf(ac.Date_Due__c.year());
            String month = String.valueOf(ac.Date_Due__c.month());
            month= month.leftPad(2, '0');
            String day = String.valueOf(ac.Date_Due__c.day());
            day= day.leftPad(2, '0');
            dateInfo = year+'-'+month+'-'+day;
        }

        Set<String> recipientIds = new Set<String>{ac.User__c};
        String targetId = ac.Id;
        String t = '[Action Item 할당 알림]';
        String b = '<' + ac.Name + '>이 할당 되었습니다.\n';
        b += '기한 : ' + dateInfo;

        Clvs_Util.sendCustomNotification(notificationTypeId, recipientIds, targetId, t, b);
    }
}