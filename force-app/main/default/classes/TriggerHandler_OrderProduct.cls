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
 *파일명: TriggerHandler_OrderProduct
 *작성자: hsshin
 *생성일자: 2026-06-12
 *파일설명: 수주 Trigger 핸들러
 *주요기능:
1. 등록된 수주에 고객불만이 맵핑되어있으면, 고객불만에 '수주등록완료' 플래그 표시

  
 *수정일자 :
 *수정자 :
 *수정사항:
 ***********************************************************************/
public with sharing class TriggerHandler_OrderProduct extends TriggerHandler {
    
    private List<OrderProduct__c> oldList;
    private List<OrderProduct__c> newList;
    private Map<Id, OrderProduct__c> oldMap;
    private Map<Id, OrderProduct__c> newMap;

    public TriggerHandler_OrderProduct() {
        this.oldList = (List<OrderProduct__c>) Trigger.old;
        this.newList = (List<OrderProduct__c>) Trigger.new;
        this.oldMap = (Map<Id, OrderProduct__c>) Trigger.oldMap;
        this.newMap = (Map<Id, OrderProduct__c>) Trigger.newMap;
    }

    public override void afterInsert() {
        List<Case> updateCases = buildCompletedCases(this.newList, null);
        if (!updateCases.isEmpty()) update updateCases;
    }

    public override void afterUpdate() {
        List<Case> updateCases = buildCompletedCases(this.newList, this.oldMap);
        if (!updateCases.isEmpty()) update updateCases;

        updateCaseCompletedFlag(collectClearedCaseIds());
    }

    public override void afterDelete() {
        Set<Id> deletedCaseIds = new Set<Id>();
        for (OrderProduct__c op : this.oldList) {
            if (op.Case__c != null) deletedCaseIds.add(op.Case__c);
        }
        updateCaseCompletedFlag(deletedCaseIds);
    }

    private List<Case> buildCompletedCases(List<OrderProduct__c> ops, Map<Id, OrderProduct__c> oldMap) {
        List<Case> cases = new List<Case>();
        Map<Id, OrderProduct__c> caseMap = new Map<Id, OrderProduct__c>();
        for (OrderProduct__c op : ops) {
            
            if (op.Case__c == null) continue;
            if (oldMap != null) {
                if ((oldMap.get(op.Id).Performance__c == null && op.Performance__c != null) || 
                     oldMap.get(op.Id).Performance__c != op.Performance__c) 
                     continue;
            }
            
            // Case c = new Case();
            // c.Id = op.Case__c;
            // c.Is_Order_Completed__c = true;
            // c.Final_Charge_Yn__c = (op.So_Type__c == 'ASY' || op.So_Type__c == 'ASYG') ? 'Y' : 'N';
            // cases.add(c);
            if (op.So_Type__c == 'FSO') {
                if (caseMap.get(op.Case__c) == null) caseMap.put(op.Case__c, op);
            } else {
                caseMap.put(op.Case__c, op);
            }
        }

        for (Id cs : caseMap.keySet()) {
            Case newCase = new Case();
            OrderProduct__c op = caseMap.get(cs);
            newCase.Id = cs;
            newCase.Is_Order_Completed__c = true;
            if (op.So_Type__c != '	FSO') {
                newCase.Final_Charge_Yn__c = (op.So_Type__c == 'ASY' || op.So_Type__c == 'ASYG') ? 'Y' : 'N';
            }
            cases.add(newCase);
        }
        return cases;
    }

    private Set<Id> collectClearedCaseIds() {
        Set<Id> clearedCaseIds = new Set<Id>();
        for (OrderProduct__c op : this.newList) {
            OrderProduct__c oldOp = this.oldMap.get(op.Id);
            if (oldOp.Case__c != null && op.Case__c == null) {
                clearedCaseIds.add(oldOp.Case__c);
            }
        }
        return clearedCaseIds;
    }

    private void updateCaseCompletedFlag(Set<Id> caseIds) {
        if (caseIds.isEmpty()) return;

        Set<Id> caseIdsWithOrders = new Set<Id>();
        for (OrderProduct__c op : [
            SELECT Case__c FROM OrderProduct__c
            WHERE Case__c IN :caseIds
            WITH USER_MODE
        ]) {
            caseIdsWithOrders.add(op.Case__c);
        }

        List<Case> updateCases = new List<Case>();
        for (Id caseId : caseIds) {
            if (!caseIdsWithOrders.contains(caseId)) {
                updateCases.add(new Case(Id = caseId, Is_Order_Completed__c = false, Final_Charge_Yn__c = 'N'));
            } else {

            }
        }
        if (!updateCases.isEmpty()) update updateCases;
    }
}