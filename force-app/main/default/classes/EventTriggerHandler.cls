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
 *파일명: EventTriggerHandler.cls
 *작성자: CS
 *생성일자: 2025-10-14
 *파일설명: Event Trigger Handler Class
 *주요기능: before insert, before update 처리

 관련항목이 기회인 경우
1) event 생성시
- 프로젝트 필드가 비어있으면 기회의 프로젝트 자동매핑 (기회에 프로젝트 정보가 없으면 매핑되지 않음)
- 관련 거래처가 비어있는 경우 기회의 거래처를 자동 매핑 
2) event 업데이트시
- 관련항목이 바뀐 경우(예: A기회 -> B기회 또는 프로젝트 -> A기회)
- 프로젝트 필드가 비어있으면 기회의 프로젝트 자동매핑 (기회에 프로젝트 정보가 없으면 매핑되지 않음)
- 관련 거래처가 비어있는 경우 기회의 거래처를 자동 매핑
 *****************************************/
public with sharing class EventTriggerHandler extends TriggerHandler {
    private Map<Id, Event> newMap;
    private Map<Id, Event> oldMap;
    private List<Event> newList;
    private List<Event> oldList;    
    
    public EventTriggerHandler() {
        this.newMap = (Map<Id,Event>) Trigger.newMap;
        this.oldMap = (Map<Id,Event>) Trigger.oldMap;
        this.newList = (List<Event>) Trigger.new;
        this.oldList = (List<Event>) Trigger.old;
    }

    public override void beforeInsert(){
        Set<Id> sOpportunityIds = new Set<Id>();
        Map<Id, Opportunity> mOpportunityMap = new Map<Id, Opportunity>();

        List<Event> liTempEvent = new List<Event>();

        // Event의 WhatId가 기회인 레코드 확인
        for (Event e : this.newList) {
            String whatId = e.WhatId;
            if (whatId != null) {
                String objApiName;
                Map<String, Object> result = Clvs_Util.getSObjectInfoMapByRecordId(whatId);
                // System.debug('======================');
                // System.debug('WhatId : ' + result);
                // System.debug('======================');
                System.debug(JSON.serializePretty(result));

                objApiName = (String) result.get('apiName');
                if (objApiName == 'Opportunity') {
                    sOpportunityIds.add(whatId);
                    liTempEvent.add(e);
                } 
                
                /* else if(objApiName == 'Account') {
                    e.Related_Account__c = whatId;
                } else if(objApiName == 'Project__c') {
                    e.Project__c = whatId;
                } */

            }
        }

    
        // 기회의 Project__c 추출을 위한 SOQL
        mOpportunityMap = new Map<Id, Opportunity>([SELECT Id, Project__c, AccountId FROM Opportunity WHERE Id IN :sOpportunityIds]);

        // 추출한 Project__c를 Event의 RelatedAccountId의 값으로 세팅
        for (Event e : this.newList) {
            String whatId = e.WhatId;
                if (whatId != null) {
                    String objApiName;
                    Map<String, Object> result = Clvs_Util.getSObjectInfoMapByRecordId(whatId);
                    objApiName = (String) result.get('apiName');

                    if (objApiName == 'Opportunity') {
                        if (mOpportunityMap.containsKey(whatId)) {

                            if(e.Project__c == null){
                                e.Project__c = mOpportunityMap.get(whatId).Project__c;
                            }
                            if(e.Related_Account__c == null){
                                e.Related_Account__c = mOpportunityMap.get(whatId).AccountId;     
                            }
                            
                        }
                    }
                }
        }
    
    }

    public override void beforeUpdate(){
    // whatId가 새로 입력되거나, 기존 내용이 변경되었는지 확인
    // 만약 입력된 whatId가 기회의 ID 인 경우
    // 관련된 프로젝트를 찾은 후 값 변경

        Set<Id> sOpportunityIds = new Set<Id>();
        List<Id> liTargetEventIds = new List<Id>();
        Map<Id, Opportunity> mOpportunityMap = new Map<Id, Opportunity>();

        for (Id eventId : this.newMap.keySet()) {
            Event newEvent = this.newMap.get(eventId);
            Event oldEvent = this.oldMap.get(eventId);

            if (newEvent.WhatId != null && oldEvent.WhatId != newEvent.WhatId) {
                String newEventWhatId = newEvent.WhatId;
                String objApiName;
                Map<String, Object> result = Clvs_Util.getSObjectInfoMapByRecordId(newEventWhatId);
                // System.debug('======================');
                // System.debug('WhatId : ' + result);
                // System.debug('======================');
                System.debug(JSON.serializePretty(result));
                objApiName = (String) result.get('apiName');

                if (objApiName == 'Opportunity') {
                    sOpportunityIds.add(newEventWhatId);
                    liTargetEventIds.add(eventId);
                } 
                /* else if(objApiName == 'Account') {
                    newEvent.Related_Account__c = newEventWhatId;
                    
                    newEvent.Project__c = null;
                } else if(objApiName == 'Project__c'){
                    newEvent.Project__c = newEventWhatId;
                    
                    newEvent.Related_Account__c = null;
                } */
            }
        }
        System.debug('sOpportunityIds : ' + sOpportunityIds);
        System.debug('liTargetEventIds : ' + liTargetEventIds);
                
        mOpportunityMap = new Map<Id, Opportunity>([SELECT Id, Project__c, AccountId FROM Opportunity WHERE Id IN :sOpportunityIds]);
        
        for (Id eventId : liTargetEventIds) {
            Event newEvent = this.newMap.get(eventId);
            if (mOpportunityMap.containsKey(newEvent.WhatId)) {
                String projectId = mOpportunityMap.get(newEvent.WhatId).Project__c;
                System.debug('PROJECT ID : ' + projectId);
                if(newEvent.Project__c ==null){
                    newEvent.Project__c = projectId;
                }
                
                if(newEvent.Related_Account__c == null){
                    newEvent.Related_Account__c = mOpportunityMap.get(newEvent.WhatId).AccountId;
                }
                
            }
        }
    
    }
}