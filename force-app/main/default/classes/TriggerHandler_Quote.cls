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
*파일명: TriggerHandler_Quote.cls
*작성자: CS
*생성일자: 2025-10-16
*파일설명: Quote Trigger Handler
*주요기능: after insert, after update 처리
    - after insert : 
        1. 견적 상태가 Application 검토 && Application 담당자가 지정된 경우 Application 담당자에게 알림
        2. 견적 이름 생성 자동화 >> 기회번호_리비전번호 / 기회번호_비견적
    - after update : // 견적 상태가 Application 검토로 변경되고 && Application 담당자가 지정이 된 경우 OR 상태가 Application 검토 && Application 담당자가 변경이 된 경우 알림

[수정사항]
* 수정일자: 2025-10-17
    - 트리거 발동조건을 Application 담당자 필드로만 잡는 것으로 변경
* 수정일자: 2025-10-29
    - 견적 이름 자동화 프로세스 추가
    - 수정자: HS
*****************************************/



public with sharing class TriggerHandler_Quote extends TriggerHandler {
    
    private Map<Id, Quote> newMap;
    private Map<Id, Quote> oldMap;
    private List<Quote> newList;
    private List<Quote> oldList;
    
    private final String RECORDTYPE_COMMON = Clvs_Util.getRecordTypeLabelValueMap('Quote').get('Common');
    private final String RECORDTYPE_NONREQ = Clvs_Util.getRecordTypeLabelValueMap('Quote').get('NonQuote_Req');
    private final String RECORDTYPE_REQ = Clvs_Util.getRecordTypeLabelValueMap('Quote').get('Quote_Req');

    public TriggerHandler_Quote() {
        this.newMap = (Map<Id, Quote>)Trigger.newMap;
        this.oldMap = (Map<Id, Quote>)Trigger.oldMap;
        this.newList = (List<Quote>)Trigger.new;
        this.oldList = (List<Quote>)Trigger.old;

    }

    /*
        * Application 요청일 → 담당자 입력 시점에 해당 일자로 자동화    App_Req_Dt__c
        
    */
    public override void beforeInsert(){
        String commonId = Schema.getGlobalDescribe().get('Quote').getDescribe().getRecordTypeInfosByDeveloperName().get('Common').getRecordTypeId();
        String quoteReqId = Schema.getGlobalDescribe().get('Quote').getDescribe().getRecordTypeInfosByDeveloperName().get('Quote_Req').getRecordTypeId();
        String nonQuoteReqId = Schema.getGlobalDescribe().get('Quote').getDescribe().getRecordTypeInfosByDeveloperName().get('NonQuote_Req').getRecordTypeId();
        
        System.debug('Quote Trigger After Insert Start');
        List<Quote> liUpdateQuotes = new List<Quote>();
        Set<Id> sOpptyId = new Set<Id>();
        
        for(Quote q : newList){

            // 2025-12-16 추가
            // 관련 거래처 필드에 거래처 찍어주기
            q.Account_RelatedList__c = q.AccountId;
            
            //  App_Man_Id__c Application 담당자가 지정이 된 경우 App_Req_Dt__c 는 오늘값으로 디폴트 단, App_Req_Dt__c 가 비어있는 경우
            if(q.App_Man_Id__c != null){
                q.App_Req_Yn__c = 'Y'; // App팀 담당자가 지정이 되어있고

                if(q.App_Req_Dt__c == null){
                    q.App_Req_Dt__c = Date.today();
                }

                if(q.Est_Type__c =='1') {                   // 의뢰 구분이 견적의뢰 이면
                    q.RecordTypeId = quoteReqId;            // 견적의뢰 레코드유형으로 
                } else {                                    // 의뢰 구분이 비견적의뢰 이면
                    q.RecordTypeId = nonQuoteReqId;         // 비견적의뢰 레코드유형으로
                }   
            } else {
                q.RecordTypeId = commonId;                  // App팀 담당자가 null 인 경우는 일반견적
            }

            if (q.OpportunityId != null) {
                sOpptyId.add(q.OpportunityId);
            }
        }

        // 견적 이름 자동화
        // 리비전번호 자동화
        // 견적 레코드유형이 비견적의뢰 >> 기회번호_비견적
        // 견적 레코드유형이 견적의뢰 >> 기회번호_리비전번호
        Map<Id, Opportunity> mOpportunity = new Map<Id, Opportunity>(
            [SELECT Id, Account.Name, Opportunity_No__c FROM Opportunity WHERE Id IN :sOpptyId]
        );

        Map<Id, Decimal> mMaxSeq_Req = new Map<Id, Decimal>();
        for (AggregateResult ar : [
            SELECT OpportunityId oppId, MAX(Est_Reg_No_Rev__c) maxSeq
            FROM Quote
            WHERE OpportunityId IN :sOpptyId AND RecordTypeId != :RECORDTYPE_NONREQ
            GROUP BY OpportunityId
        ]) {
            mMaxSeq_Req.put((Id)ar.get('oppId'), (Decimal) ar.get('maxSeq'));
        }

        Decimal maxCount = 0;
        for (AggregateResult ar : [
            SELECT OpportunityId oppId, Count(Id) maxCount
            FROM Quote
            WHERE OpportunityId IN :sOpptyId AND RecordTypeId = :RECORDTYPE_NONREQ
            GROUP BY OpportunityId
        ]) {
            maxCount = (Decimal) ar.get('maxCount');
        }

        for (Quote q : newList) {
            Opportunity opp = mOpportunity.get(q.OpportunityId);
            String newName = opp.Account.Name + '_' + opp.Opportunity_No__c + '_';
            String newNo = opp.Opportunity_No__c + '_';
            if (q.RecordTypeId == RECORDTYPE_NONREQ) {
                Decimal index = maxCount + 1;
                newName += '비견적' + index;
                newNo += '비견적' + index;

                q.Name = newName;
                q.Est_Reg_No__c = newNo;
            } else {
                Decimal index = mMaxSeq_Req.get(q.OpportunityId) == null ? 0 : mMaxSeq_Req.get(q.OpportunityId) + 1;
                newName += 'R' + index;
                newNo += 'R' + index;

                q.Name = newName;
                q.Est_Reg_No__c = newNo;
                q.Est_Reg_No_Rev__c = index;
            }
        }
    }

    /*
        * Application 접수일 → Application 검토로 바꿀때 자동화         App_Recv_Dt__c
        * Application 완료일 → 검토완료 하는 날짜로 자동화              App_Done_Dt__c

        * 고객 제출완료 → Est_Reg_Dt__c
    */
    public override void beforeUpdate(){

        String commonId = Schema.getGlobalDescribe().get('Quote').getDescribe().getRecordTypeInfosByDeveloperName().get('Common').getRecordTypeId();
        String quoteReqId = Schema.getGlobalDescribe().get('Quote').getDescribe().getRecordTypeInfosByDeveloperName().get('Quote_Req').getRecordTypeId();
        String nonQuoteReqId = Schema.getGlobalDescribe().get('Quote').getDescribe().getRecordTypeInfosByDeveloperName().get('NonQuote_Req').getRecordTypeId();
        

        for(Id key : newMap.keySet()){
            Quote newQ = newMap.get(key);
            Quote oldQ = oldMap.get(key);
            // 2025-12-16 추가
            // 관련 거래처 필드에 거래처 찍어주기
            if(newQ.AccountId != oldQ.AccountId){
                newQ.Account_RelatedList__c = newQ.AccountId;
            }


            if(newQ.App_Man_Id__c != null && oldQ.App_Man_Id__c == null){
                newQ.App_Req_Yn__c = 'Y';
                if(newQ.App_Req_Dt__c == null){
                    newQ.App_Req_Dt__c = Date.today();
                }
            } else if(newQ.App_Man_Id__c == null && oldQ.App_Man_Id__c != null){
                newQ.App_Req_Yn__c = 'N';
            }

            if(newQ.App_Man_Id__c != null && newQ.App_Req_Yn__c == 'Y'){
                if(newQ.App_Recv_Dt__c == null && newQ.Status != oldQ.Status && newQ.Status == 'Application 검토'){
                    newQ.App_Recv_Dt__c = Date.today();
                }

                if(newQ.App_Done_Dt__c == null  && newQ.Status != oldQ.Status && newQ.Status == '검토완료'){
                     newQ.App_Done_Dt__c = Date.today();
                }
            }

            if(newQ.Est_Reg_Dt__c == null  && newQ.Status != oldQ.Status && newQ.Status == '고객 제출완료'){
                newQ.Est_Reg_Dt__c = Date.today();
            }
            
            // 2026-01-13 추가
            //  App_Man_Id__c Application 담당자가 지정이 된 경우 App_Req_Dt__c 는 오늘값으로 디폴트 단, App_Req_Dt__c 가 비어있는 경우
            if(newQ.App_Man_Id__c != null){
                newQ.App_Req_Yn__c = 'Y'; // App팀 담당자가 지정이 되어있고

                if(newQ.App_Req_Dt__c == null){
                    newQ.App_Req_Dt__c = Date.today();
                }

                if(newQ.Est_Type__c =='1') {                   // 의뢰 구분이 견적의뢰 이면
                    newQ.RecordTypeId = quoteReqId;            // 견적의뢰 레코드유형으로 
                } else {                                    // 의뢰 구분이 비견적의뢰 이면
                    newQ.RecordTypeId = nonQuoteReqId;         // 비견적의뢰 레코드유형으로
                }   
            } else if (newQ.App_Man_Id__c == null && newQ.Est_Type__c == null && newQ.App_Req_Yn__c == 'N') {
                newQ.RecordTypeId = commonId;                  // App팀 담당자가 null 인 경우는 일반견적
            }
        }      
    }

    /*
    * 상태 : Status
        - 초안, Application 검토, 검토완료, 고객 제출완료, 의뢰취소, 마감
    * Application 의뢰여부 : App_Req_Yn__c 
        - Y, N
    * 견적서 이름 : Name

     */

    public override void afterInsert(){
        
        // 견적 상태가 Application 검토 && Application 담당자가 지정된 경우 Application 담당자에게 알림
        // -> 견적 상태가 초안 && Application 담당자가 지정된 경우로 변경함
        String notificationTypeId = Clvs_Util.getCustomNotificationTypeIdUsingDeveloperName('Common_Notification');
        
        for(Id key : newMap.keySet()){
            Quote q = newMap.get(key);
            if(q.Status == '초안' && q.App_Man_Id__c != null && q.App_Req_Yn__c == 'Y'){
                sendQuoteReqNotification(notificationTypeId, q);
            }
        }
    }

    public override void afterUpdate(){

        // 견적 상태가 Application 검토로 변경되고 && Application 담당자가 지정이 된 경우 
        // OR 상태가 Application 검토 && Application 담당자가 변경이 된 경우 알림
        // -> 견적 상태와 Application 담당자가 null 이 아니고 상태가 초안으로 바뀌거나 Application 담당자가 바뀐 경우

        String notificationTypeId = Clvs_Util.getCustomNotificationTypeIdUsingDeveloperName('Common_Notification');
        
        for(Id key : newMap.keySet()){
            Quote newQ = newMap.get(key);
            Quote oldQ = oldMap.get(key);
            if(newQ.App_Man_Id__c != null && newQ.App_Req_Yn__c == 'Y' &&
                ((oldQ.Status != '초안' && newQ.Status == '초안') || (newQ.Status == '초안' && newQ.App_Man_Id__c != oldQ.App_Man_Id__c))
            ){
                sendQuoteReqNotification(notificationTypeId, newQ);
            }
        }
    }

    public void sendQuoteReqNotification(String notificationTypeId, Quote q){
        Map<String,String> estTypePickList = Clvs_Util.getPicklistValueLabelMap('Quote', 'Est_Type__c');
        String estType = q.Est_Type__c != null ? estTypePickList.get(q.Est_Type__c) :'';
        String dateInfo = '';
        if(q.App_Req_Dt__c != null){
            String year = String.valueOf(q.App_Req_Dt__c.year());
            String month = String.valueOf(q.App_Req_Dt__c.month());
            month= month.leftPad(2, '0');
            String day = String.valueOf(q.App_Req_Dt__c.day());
            day= day.leftPad(2, '0');
            dateInfo = year+'-'+month+'-'+day;
        }
        
        Set<String> recipientIds = new Set<String>{q.App_Man_Id__c};
        String targetId = q.Id;
        String t = '[견적의뢰 알림]';
        String b = '<'+q.Name + '> '+ estType +' 접수되었습니다.\n';
        b += '요청일 : ' + dateInfo;
        
        Clvs_Util.sendCustomNotification(notificationTypeId, recipientIds, targetId, t, b);
    }
}