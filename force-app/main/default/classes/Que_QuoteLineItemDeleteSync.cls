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

/**********************************************************************
*파일명: Que_QuoteLineItemDeleteSync
*작성자: HN
*생성일자: 2026-06-18
*파일설명: 견적제품 삭제 시 ERP API 전송 전용 Queueable
*주요기능: 1. Is_ERP_Synced__c = TRUE인 견적제품 삭제 시 CRMIFFlag: "D"로 ERP 전송
*          2. 전송 실패(200 외) 시 삭제 항목 자동 복원(Undelete)
*          3. 실패 시 담당자·시스템어드민에게 인앱 알림 발송

*수정일자 :
*수정자 :
*수정사항:
***********************************************************************/
public class Que_QuoteLineItemDeleteSync implements Queueable, Database.AllowsCallouts {

    private Set<Id> opportunityIds;
    private List<Map<String, Object>> deletedItemPayloads;
    private List<Id> deletedItemIds;
    private Id requestUserId;

    public static Datetime requestTime;
    public static Datetime responseTime;
    public static Final String ENDPOINT = 'http://CRMIF.ksm.co.kr:8080/api/forecast';
    public static Final String CLASSNAME = 'Que_QuoteLineItemDeleteSync';
    public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap('Log__c').get('OutboundAPI');

    public Que_QuoteLineItemDeleteSync(
        Set<Id> opportunityIds,
        List<Map<String, Object>> deletedItemPayloads,
        List<Id> deletedItemIds,
        Id requestUserId
    ) {
        this.opportunityIds      = opportunityIds;
        this.deletedItemPayloads = deletedItemPayloads;
        this.deletedItemIds      = deletedItemIds;
        this.requestUserId       = requestUserId;
    }

    public void execute(QueueableContext context) {
        if (deletedItemPayloads == null || deletedItemPayloads.isEmpty()) return;

        List<String> oppIdList = new List<String>();
        for (Id oppId : opportunityIds) { oppIdList.add(oppId); }

        sendRequest(deletedItemPayloads, oppIdList);
    }

    private void sendRequest(List<Map<String, Object>> reqBody, List<String> oppIdList) {

        HttpResponse res;
        Integer statusCode;
        Log.LogWrapper lw = new Log.LogWrapper();

        try {
            List<FKSM_ACCESS_TOKEN__c> accessTokenList = [SELECT Id, access_token__c FROM FKSM_ACCESS_TOKEN__c LIMIT 1];
            String accessToken = accessTokenList.isEmpty() ? null : accessTokenList[0].access_token__c;

            Http http = new Http();
            HttpRequest req = new HttpRequest();
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setEndpoint(ENDPOINT);
            req.setMethod('POST');
            req.setBody(JSON.serialize(reqBody));
            requestTime = Datetime.now();

            res = http.send(req);
            responseTime = Datetime.now();
            statusCode = res.getStatusCode();

            lw.recordTypeId    = recordTypeId;
            lw.method          = 'POST';
            lw.statusCode      = String.valueOf(statusCode);
            lw.endpoint        = ENDPOINT;
            lw.requestBody     = JSON.serialize(reqBody);
            lw.requestTime     = requestTime;
            lw.responseBody    = res.getBody();
            lw.responseTime    = responseTime;
            lw.relatedObject   = 'QuoteLineItem';
            lw.relatedRecordId = oppIdList;
            lw.className       = CLASSNAME;

            if (statusCode >= 200 && statusCode < 300) {
                lw.status = 'Success';

            } else {
                lw.status = 'Error';
                if (statusCode == 401) {
                    Ctr_GetAccessToken.getAccessToken();
                    lw.errorMessage = '401 Unauthorized - Access Token 갱신';
                } else if (statusCode == 400) {
                    lw.errorMessage = 'Validation Error';
                } else if (statusCode > 400 && statusCode < 500) {
                    lw.errorMessage = 'Client Error';
                } else if (statusCode >= 500) {
                    lw.errorMessage = 'Server Error';
                }
                handleFailure();
            }

            Log.createLog(lw);

        } catch (Exception e) {
            lw.recordTypeId     = recordTypeId;
            lw.method           = 'POST';
            lw.status           = 'Error';
            lw.requestBody      = JSON.serialize(reqBody);
            lw.requestTime      = requestTime;
            lw.responseTime     = responseTime;
            lw.relatedObject    = 'QuoteLineItem';
            lw.relatedRecordId  = oppIdList;
            lw.className        = CLASSNAME;
            lw.errorMessage     = 'API Exception';
            lw.exceptionMessage = e.getMessage();
            Log.createLog(lw);
            handleFailure();
        }
    }

    private void handleFailure() {
        if (deletedItemIds != null && !deletedItemIds.isEmpty()) {
            Database.undelete(deletedItemIds, false);
        }
        sendNotification();
    }

    private void sendNotification() {
        Set<String> targetUserIds = new Set<String>();

        if (requestUserId != null) {
            targetUserIds.add(String.valueOf(requestUserId));
        }

        for (User u : [
            SELECT Id FROM User
            WHERE Profile.Name = 'System Administrator'
            AND IsActive = true
            WITH USER_MODE
        ]) {
            targetUserIds.add(String.valueOf(u.Id));
        }

        if (targetUserIds.isEmpty()) return;

        List<CustomNotificationType> notifTypes = [
            SELECT Id FROM CustomNotificationType
            WHERE DeveloperName = 'Common_Notification'
            LIMIT 1
        ];
        if (notifTypes.isEmpty()) return;

        // payload에서 견적번호·기회번호·QLI ID·견적ID 추출
        String oppNo    = '';
        String quoteNo  = '';
        Id     targetId = null;
        List<String> qliIds = new List<String>();

        for (Map<String, Object> item : deletedItemPayloads) {
            if (String.isBlank(oppNo)   && item.get('OpportunityNo')    != null) oppNo   = String.valueOf(item.get('OpportunityNo'));
            if (String.isBlank(quoteNo) && item.get('QuoteNo')          != null) quoteNo = String.valueOf(item.get('QuoteNo'));
            if (targetId == null        && item.get('QuoteId')           != null) targetId = (Id) item.get('QuoteId');
            if (item.get('QuoteLineItemID') != null) qliIds.add(String.valueOf(item.get('QuoteLineItemID')));
        }

        // 견적 ID가 없으면 Opportunity로 fallback
        if (targetId == null) targetId = opportunityIds.iterator().next();

        // 알림 본문 구성 (Salesforce CustomNotification body 상한 ~750자)
        String body = '삭제한 견적제품의 ERP 연동이 실패하여 항목이 복원되었습니다. 관리자에게 확인 요청하세요.';
        if (String.isNotBlank(oppNo))   body += '\n기회번호: ' + oppNo;
        if (String.isNotBlank(quoteNo)) body += '\n견적번호: ' + quoteNo;
        if (!qliIds.isEmpty()) {
            String joined = String.join(qliIds, ', ');
            if (joined.length() > 300) joined = joined.substring(0, 297) + '...';
            body += '\n견적제품 ID: ' + joined;
        }

        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('견적제품 ERP 연동 실패');
        notification.setBody(body);
        notification.setNotificationTypeId(notifTypes[0].Id);
        notification.setTargetId(targetId);
        notification.send(targetUserIds);
    }
}