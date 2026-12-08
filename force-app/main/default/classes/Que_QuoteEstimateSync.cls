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
*파일명: Que_QuoteEstimateSync
*작성자: HN
*생성일자: 2026-06-16
*파일설명: 기회 단계 변경 시 견적/견적제품 정보 외부 API 전송
*주요기능: 기회 단계가 '네고' 또는 '수주검토'로 변경될 때 Trigger에서 호출
*          1. 기회 하위 견적/견적제품 조회
*          2. 외부 ERP API로 POST 전송 (견적제품 건별 배열)

*수정일자 :
*수정자 :
*수정사항:
***********************************************************************/
public class Que_QuoteEstimateSync implements Queueable, Database.AllowsCallouts {

    private Set<Id> opportunityIds;

    public static Datetime requestTime;
    public static Datetime responseTime;
    public static Final String ENDPOINT = 'http://CRMIF.ksm.co.kr:8080/api/forecast';
    public static Final String CLASSNAME = 'Que_QuoteEstimateSync';
    public static Final String CO_CD = '1000';
    public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap('Log__c').get('OutboundAPI');

    public Que_QuoteEstimateSync(Set<Id> opportunityIds) {
        this.opportunityIds = opportunityIds;
    }

    public void execute(QueueableContext context) {

        List<QuoteLineItem> lineItems = [
            SELECT
                Id,
                SortOrder,
                QuoteId,
                Quote.Est_Reg_No__c,
                Quote.Status,
                Quote.CustomIsSyncing__c,
                Quote.OpportunityId,
                Quote.Opportunity.Opportunity_No__c,
                Quote.Opportunity.StageName,
                Quote.Opportunity.Type,
                Quote.Opportunity.RecordType.Name,
                Product2.Name,
                Product_Code__c,
                Ref_BOM__c,
                DWG_No__c,
                DWG_Rev__c,
                DWG_Sheet_No__c,
                Product_Name__c,
                F_Equipment_Item_No__c,
                Cust_Item_No__c,
                F_Repair_No__c,
                Est_Unit__c,
                Quantity__c,
                Unit_Price__c,
                Total_Price__c,
                Unit_Price_Foreign__c,
                Total_Price_Foreign__c,
                Remark__c,
                List_Price__c,
                List_Price_Total__c,
                Direct_Cost__c,
                Direct_Cost_Total__c,
                DE_NDE__c,
                Equipment_Type__c,
                Equipment_Quantity__c,
                Service__c,
                Product__c,
                API_Plan__c,
                F_Cost__c,
                Total_Cost__c
            FROM QuoteLineItem
            WHERE Quote.OpportunityId IN :opportunityIds
            WITH USER_MODE
            ORDER BY QuoteId, SortOrder
        ];

        if (lineItems.isEmpty()) return;

        List<Map<String, Object>> reqBody = buildRequestBody(lineItems);

        List<String> oppIdList = new List<String>();
        for (Id oppId : opportunityIds) { oppIdList.add(oppId); }

        List<Id> lineItemIds = new List<Id>();
        for (QuoteLineItem qli : lineItems) { lineItemIds.add(qli.Id); }

        sendRequest(reqBody, oppIdList, lineItemIds);
    }

    private List<Map<String, Object>> buildRequestBody(List<QuoteLineItem> lineItems) {

        List<Map<String, Object>> result = new List<Map<String, Object>>();

        for (QuoteLineItem qli : lineItems) {

            // 할인률 계산: (100 - (단가 / List Price × 100)), 소수점 2자리
            Decimal discountRate = null;
            if (qli.List_Price__c != null && qli.List_Price__c != 0 && qli.Unit_Price__c != null) {
                discountRate = (100 - (qli.Unit_Price__c / qli.List_Price__c * 100)).setScale(2, RoundingMode.HALF_UP);
            }

            Map<String, Object> item = new Map<String, Object>();

            item.put('CoCd',            CO_CD);
            item.put('CRMIFFlag',       'C');
            item.put('QuoteLineItemID', qli.Id);
            item.put('QuoteLineItemSeq',         qli.SortOrder);                          

            item.put('OpportunityID',       qli.Quote.OpportunityId);
            item.put('OpportunityNo',       qli.Quote.Opportunity.Opportunity_No__c);
            item.put('OpptyStatus',         qli.Quote.Opportunity.StageName);
            item.put('OpptyRecordType',     qli.Quote.Opportunity.RecordType.Name);
            item.put('OpptyType',           qli.Quote.Opportunity.Type);

            item.put('QuoteId',             qli.QuoteId);
            item.put('QuoteNo',             qli.Quote.Est_Reg_No__c);
            item.put('QuoteStatus',         qli.Quote.Status);
            item.put('QuoteSyncYn',         qli.Quote.CustomIsSyncing__c == true ? 'Y' : 'N');             

            item.put('ItemType',        qli.Product2.Name);
            item.put('ItemCd',          qli.Product_Code__c);

            item.put('RefBom',          qli.Ref_BOM__c);
            item.put('DwgNo',           qli.DWG_No__c);
            item.put('DwgRev',          qli.DWG_Rev__c);
            item.put('DwgSheetNo',      qli.DWG_Sheet_No__c);

            item.put('ItemNm',          qli.Product_Name__c);
            item.put('EquipItemNo',     qli.F_Equipment_Item_No__c);
            item.put('CustMatNo',       qli.Cust_Item_No__c);
            item.put('RepairNo',        qli.F_Repair_No__c);

            item.put('EstUnit',         qli.Est_Unit__c);
            item.put('EstQty',          qli.Quantity__c);
            item.put('EstPriceLoc',     qli.Unit_Price__c);
            item.put('EstAmtLoc',       qli.Total_Price__c);
            item.put('EstPrice',        qli.Unit_Price_Foreign__c);
            item.put('EstAmt',          qli.Total_Price_Foreign__c);

            item.put('Remark',          qli.Remark__c);

            item.put('ListPricePrice',  qli.List_Price__c);
            item.put('ListPriceAmt',    qli.List_Price_Total__c);
            item.put('DirPrice',        qli.Direct_Cost__c);
            item.put('DirAmt',          qli.Direct_Cost_Total__c);
            item.put('DiscountRate',    discountRate);

            item.put('DeNde',           qli.DE_NDE__c);
            item.put('EquipType',       qli.Equipment_Type__c);
            item.put('EquipQty',        qli.Equipment_Quantity__c);
            item.put('EquipNm',         qli.Service__c);
            item.put('FluidNm',         qli.Product__c);
            item.put('ApiPlan',         qli.API_Plan__c);

            item.put('CostPrice',       qli.F_Cost__c);
            item.put('CostAmt',         qli.Total_Cost__c);

            result.add(item);
        }

        return result;
    }

    private void sendRequest(List<Map<String, Object>> reqBody, List<String> oppIdList, List<Id> lineItemIds) {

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
            lw.relatedObject   = 'Opportunity / Quote / QuoteLineItem';
            lw.relatedRecordId = oppIdList;
            lw.className       = CLASSNAME;

            if (statusCode >= 200 && statusCode < 300) {
                lw.status = 'Success';
                updateSyncedFlag(lineItemIds);

            } else if (statusCode == 401) {
                Ctr_GetAccessToken.getAccessToken();
                lw.status = 'Error';
                lw.errorMessage = '401 Unauthorized - Access Token 갱신';

            } else if (statusCode == 400) {
                lw.status = 'Error';
                lw.errorMessage = 'Validation Error';

            } else if (statusCode > 400 && statusCode < 500) {
                lw.status = 'Error';
                lw.errorMessage = 'Client Error';

            } else if (statusCode >= 500) {
                lw.status = 'Error';
                lw.errorMessage = 'Server Error';
            }

            Log.createLog(lw);

        } catch (Exception e) {
            lw.recordTypeId     = recordTypeId;
            lw.method           = 'POST';
            lw.status           = 'Error';
            lw.requestBody      = JSON.serialize(reqBody);
            lw.requestTime      = requestTime;
            lw.responseTime     = responseTime;
            lw.relatedObject    = 'Opportunity / Quote / QuoteLineItem';
            lw.relatedRecordId  = oppIdList;
            lw.className        = CLASSNAME;
            lw.errorMessage     = 'API Exception';
            lw.exceptionMessage = e.getMessage();
            Log.createLog(lw);
        }
    }

    private void updateSyncedFlag(List<Id> lineItemIds) {
        if (lineItemIds == null || lineItemIds.isEmpty()) return;
        // 이미 true인 항목을 true로 재update하면 afterUpdate 트리거가 다시 실행되어 무한루프 발생
        List<QuoteLineItem> toUpdate = [
            SELECT Id FROM QuoteLineItem
            WHERE Id IN :lineItemIds AND Is_ERP_Synced__c = false
            WITH USER_MODE
        ];
        if (toUpdate.isEmpty()) return;
        for (QuoteLineItem qli : toUpdate) {
            qli.Is_ERP_Synced__c = true;
        }
        update toUpdate;
    }
}