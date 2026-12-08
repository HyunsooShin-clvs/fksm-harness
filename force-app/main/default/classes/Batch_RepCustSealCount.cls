/*****************************************
*파일명: Batch_RepCustSealCount.cls
*작성자: HN
*생성일자: 2026-06-16
*파일설명: 대표거래처(Is_RepCust__c = true) Seal 카운트 일괄 갱신 배치
*주요기능: Account.Cnt_Seal__c / Cnt_New_Seal__c / Cnt_Active_Seal__c /
*         Cnt_FKSM_Seal__c / Cnt_Competitor_Seal__c 재집계
*실행방법: Database.executeBatch(new Batch_RepCustSealCount(), 200);
*****************************************/
public with sharing class Batch_RepCustSealCount implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Rep_Cust_Cd__c
            FROM Account
            WHERE Is_RepCust__c = true
            AND Rep_Cust_Cd__c != null
            WITH USER_MODE
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Account> scope) {
        Set<String> repCustCodes = new Set<String>();
        for (Account acc : scope) {
            repCustCodes.add(acc.Rep_Cust_Cd__c);
        }

        Map<String, Integer> totalByCode      = new Map<String, Integer>();
        Map<String, Integer> newByCode        = new Map<String, Integer>();
        Map<String, Integer> activeByCode     = new Map<String, Integer>();
        Map<String, Integer> fksmByCode       = new Map<String, Integer>();
        Map<String, Integer> competitorByCode = new Map<String, Integer>();
        for (String code : repCustCodes) {
            totalByCode.put(code, 0);
            newByCode.put(code, 0);
            activeByCode.put(code, 0);
            fksmByCode.put(code, 0);
            competitorByCode.put(code, 0);
        }

        for (Asset ast : [
            SELECT F_Account_Rep_Cust_Cd__c, Status, Company__c
            FROM Asset
            WHERE F_Account_Rep_Cust_Cd__c IN :repCustCodes
            WITH USER_MODE
        ]) {
            String code = ast.F_Account_Rep_Cust_Cd__c;
            if (!totalByCode.containsKey(code)) continue;
            totalByCode.put(code, totalByCode.get(code) + 1);
            if (ast.Status == '신규') newByCode.put(code, newByCode.get(code) + 1);
            if (ast.Status == '활성') activeByCode.put(code, activeByCode.get(code) + 1);
            if (ast.Company__c == 'FKSM') {
                fksmByCode.put(code, fksmByCode.get(code) + 1);
            } else {
                competitorByCode.put(code, competitorByCode.get(code) + 1);
            }
        }

        List<Account> toUpdate = new List<Account>();
        for (Account acc : scope) {
            String code = acc.Rep_Cust_Cd__c;
            acc.Cnt_Seal__c            = totalByCode.get(code);
            acc.Cnt_New_Seal__c        = newByCode.get(code);
            acc.Cnt_Active_Seal__c     = activeByCode.get(code);
            acc.Cnt_FKSM_Seal__c       = fksmByCode.get(code);
            acc.Cnt_Competitor_Seal__c = competitorByCode.get(code);
            toUpdate.add(acc);
        }

        if (!toUpdate.isEmpty()) {
            TriggerHandler_Account.setUpdatingFromSealCount(true);
            update toUpdate;
            TriggerHandler_Account.setUpdatingFromSealCount(false);
        }
    }

    public void finish(Database.BatchableContext bc) {}
}