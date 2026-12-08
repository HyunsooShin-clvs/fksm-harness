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
*파일명: TriggerHandler_Product
*작성자: hsshin
*생성일자: 2025-10-21
*파일설명: Product Trigger
*주요기능: 1. 품목정보 연동으로 Insert 될 때, Standard Pricebook 맵핑


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
public with sharing class TriggerHandler_Product extends TriggerHandler  {
    
    public static Boolean isProductTriggerRunning = false;
    
    private Map<Id, Product2> newMap;
    private Map<Id, Product2> oldMap;
    
    public TriggerHandler_Product() {
        this.newMap = (Map<Id, Product2>) Trigger.newMap;
        this.oldMap = (Map<Id, Product2>) Trigger.oldMap;
    }

    public override void afterInsert() {
        if (isProductTriggerRunning) return;
        isProductTriggerRunning = true;
        Id pricebookId;
        if(!Test.isRunningTest()){
            pricebookId = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;    
        } else {
            pricebookId = Test.getStandardPricebookId();    
        }

        List<String> liCurrencies = new List<String>();
        for (CurrencyType ct : [SELECT IsoCode, ConversionRate, IsActive FROM CurrencyType WHERE IsActive = TRUE]) {
            liCurrencies.add(ct.IsoCode);
        }
        
        List<PricebookEntry> liPricebookEntries = new List<PricebookEntry>();
        for (String key : newMap.keySet()) {
            for (String cu : liCurrencies) {
                PricebookEntry pe = new PricebookEntry(
                    Pricebook2Id = pricebookId,
                    Product2id = key,
                    UnitPrice = 0,
                    CurrencyIsoCode = cu,
                    IsActive = true
                );
                liPricebookEntries.add(pe);
            }
        }
        insert liPricebookEntries;
    }
}