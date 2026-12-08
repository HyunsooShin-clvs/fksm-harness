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
 *파일명: TriggerHandler_QuoteLineItem
 *작성자: hanna
 *생성일자: 2026-06-16
 *파일설명: 견적 라인 아이템 Trigger 핸들러
 *주요기능:
1. QuoteLineItem의 Case__c 값이 설정되면 해당 Case의 Is_Quote_Synced__c = true
2. QuoteLineItem의 Case__c 값이 제거되면 해당 Case의 Is_Quote_Synced__c = false
   - 단, 동일 Case를 참조하는 다른 QuoteLineItem이 남아있으면 true 유지
3. 견적제품 insert/update 시 기회 단계가 '네고'/'수주검토'이면 Que_QuoteEstimateSync 호출
   - Is_ERP_Synced__c false → true 변경인 경우 skip (Queueable 성공 후 업데이트이므로)
4. 견적제품 delete 시 Is_ERP_Synced__c = TRUE인 항목만 Que_QuoteLineItemDeleteSync 호출

 *수정일자 : 2026-06-18
 *수정자 : HN
 *수정사항: ERP 연동 로직 추가 (추가 로직 1, 2)
 ***********************************************************************/
public class TriggerHandler_QuoteLineItem extends TriggerHandler {

    private List<QuoteLineItem> newList;
    private List<QuoteLineItem> oldList;
    private Map<Id, QuoteLineItem> oldMap;

    private static final Set<String> ERP_SYNC_STAGES = new Set<String>{ '네고', '수주검토' };

    public TriggerHandler_QuoteLineItem() {
        this.newList = (List<QuoteLineItem>) Trigger.new;
        this.oldList = (List<QuoteLineItem>) Trigger.old;
        this.oldMap  = (Map<Id, QuoteLineItem>) Trigger.oldMap;
    }

    public override void afterInsert() {
        syncCaseQuoteFlag(newList, null);
        syncErpOnInsertUpdate();
    }

    public override void afterUpdate() {
        syncCaseQuoteFlag(newList, oldMap);
        syncErpOnInsertUpdate();
    }

    public override void afterDelete() {
        syncCaseQuoteFlag(null, null);
        syncErpOnDelete();
    }

    /**
     * Case__c 변경에 따라 연관 Case의 Is_Quote_Synced__c를 갱신한다.
     *
     * 처리 대상 Case ID를 수집한 후, 해당 Case를 참조하는 QuoteLineItem이
     * 현재 존재하는지 확인하여 플래그를 true/false로 결정한다.
     */
    private void syncCaseQuoteFlag(List<QuoteLineItem> newItems, Map<Id, QuoteLineItem> oldItems) {
        Set<Id> affectedCaseIds = new Set<Id>();

        // insert: 새로 연결된 Case 수집
        if (newItems != null && oldItems == null) {
            for (QuoteLineItem qli : newItems) {
                if (qli.Case__c != null) {
                    affectedCaseIds.add(qli.Case__c);
                }
            }
        }

        // update: 변경 전/후 Case ID 모두 수집
        if (newItems != null && oldItems != null) {
            for (QuoteLineItem qli : newItems) {
                QuoteLineItem old = oldItems.get(qli.Id);
                if (qli.Case__c != old.Case__c) {
                    if (qli.Case__c != null) affectedCaseIds.add(qli.Case__c);
                    if (old.Case__c  != null) affectedCaseIds.add(old.Case__c);
                }
            }
        }

        // delete: 연결 해제된 Case 수집
        if (newItems == null && oldList != null) {
            for (QuoteLineItem qli : oldList) {
                if (qli.Case__c != null) {
                    affectedCaseIds.add(qli.Case__c);
                }
            }
        }

        if (affectedCaseIds.isEmpty()) return;

        // 현재 각 Case를 참조하는 QuoteLineItem 존재 여부 조회
        Set<Id> caseIdsWithQli = new Set<Id>();
        for (QuoteLineItem qli : [
            SELECT Case__c
            FROM QuoteLineItem
            WHERE Case__c IN :affectedCaseIds
            WITH USER_MODE
        ]) {
            caseIdsWithQli.add(qli.Case__c);
        }

        List<Case> casesToUpdate = new List<Case>();
        for (Id caseId : affectedCaseIds) {
            casesToUpdate.add(new Case(
                Id = caseId,
                Is_Quote_Synced__c = caseIdsWithQli.contains(caseId)
            ));
        }

        update casesToUpdate;
    }

    private void syncErpOnInsertUpdate() {
        Set<Id> quoteIds = new Set<Id>();

        for (QuoteLineItem qli : newList) {
            // Is_ERP_Synced__c가 false → true 로 변경된 경우: Queueable 성공 후 업데이트이므로 skip
            if (oldMap != null) {
                QuoteLineItem oldQli = oldMap.get(qli.Id);
                if (!oldQli.Is_ERP_Synced__c && qli.Is_ERP_Synced__c) continue;
            }
            quoteIds.add(qli.QuoteId);
        }

        if (quoteIds.isEmpty()) return;

        Map<Id, Quote> quoteMap = new Map<Id, Quote>([
            SELECT Id, OpportunityId, Opportunity.StageName
            FROM Quote
            WHERE Id IN :quoteIds
            WITH USER_MODE
        ]);

        Set<Id> oppIds = new Set<Id>();
        for (Quote q : quoteMap.values()) {
            if (ERP_SYNC_STAGES.contains(q.Opportunity.StageName)) {
                oppIds.add(q.OpportunityId);
            }
        }

        if (!oppIds.isEmpty()) {
            System.enqueueJob(new Que_QuoteEstimateSync(oppIds));
        }
    }

    private void syncErpOnDelete() {
        List<QuoteLineItem> syncedItems = new List<QuoteLineItem>();
        Set<Id> quoteIds   = new Set<Id>();
        Set<Id> product2Ids = new Set<Id>();

        for (QuoteLineItem qli : oldList) {
            if (qli.Is_ERP_Synced__c) {
                syncedItems.add(qli);
                quoteIds.add(qli.QuoteId);
                if (qli.Product2Id != null) product2Ids.add(qli.Product2Id);
            }
        }

        if (syncedItems.isEmpty()) return;

        Map<Id, Quote> quoteMap = new Map<Id, Quote>([
            SELECT Id, Est_Reg_No__c, Status, CustomIsSyncing__c, OpportunityId,
                   Opportunity.Opportunity_No__c, Opportunity.StageName,
                   Opportunity.Type, Opportunity.RecordType.Name
            FROM Quote
            WHERE Id IN :quoteIds
            WITH USER_MODE
        ]);

        Set<Id> oppIds       = new Set<Id>();
        Set<Id> validQuoteIds = new Set<Id>();
        for (Quote q : quoteMap.values()) {
            if (ERP_SYNC_STAGES.contains(q.Opportunity.StageName)) {
                oppIds.add(q.OpportunityId);
                validQuoteIds.add(q.Id);
            }
        }

        if (oppIds.isEmpty()) return;

        Map<Id, Product2> productMap = new Map<Id, Product2>([
            SELECT Id, Name FROM Product2 WHERE Id IN :product2Ids WITH USER_MODE
        ]);

        List<Map<String, Object>> deletedPayloads = new List<Map<String, Object>>();
        List<Id> deletedIds = new List<Id>();

        for (QuoteLineItem qli : syncedItems) {
            if (!validQuoteIds.contains(qli.QuoteId)) continue;

            Quote q = quoteMap.get(qli.QuoteId);
            deletedIds.add(qli.Id);

            Decimal discountRate = null;
            if (qli.List_Price__c != null && qli.List_Price__c != 0 && qli.Unit_Price__c != null) {
                discountRate = (100 - (qli.Unit_Price__c / qli.List_Price__c * 100)).setScale(2, RoundingMode.HALF_UP);
            }

            Map<String, Object> item = new Map<String, Object>();
            item.put('CoCd',            '1000');
            item.put('CRMIFFlag',       'D');
            item.put('QuoteLineItemID', qli.Id);
            item.put('QuoteLineItemSeq', qli.SortOrder);
            item.put('OpportunityID',   q.OpportunityId);
            item.put('OpportunityNo',   q.Opportunity.Opportunity_No__c);
            item.put('OpptyStatus',     q.Opportunity.StageName);
            item.put('OpptyRecordType', q.Opportunity.RecordType.Name);
            item.put('OpptyType',       q.Opportunity.Type);
            item.put('QuoteId',         qli.QuoteId);
            item.put('QuoteNo',         q.Est_Reg_No__c);
            item.put('QuoteStatus',     q.Status);
            item.put('QuoteSyncYn',     q.CustomIsSyncing__c == true ? 'Y' : 'N');
            item.put('ItemType',        productMap.containsKey(qli.Product2Id) ? productMap.get(qli.Product2Id).Name : null);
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

            deletedPayloads.add(item);
        }

        if (deletedPayloads.isEmpty()) return;

        System.enqueueJob(new Que_QuoteLineItemDeleteSync(
            oppIds, deletedPayloads, deletedIds, UserInfo.getUserId()
        ));
    }
}