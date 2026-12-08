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
*파일명: Ctr_Project
*작성자: hsshin
*생성일자: 2025-10-15
*파일설명: 프로젝트 개체 관련 컨트롤러
*주요기능: 1. 프로젝트 레코드에서 버튼을 클릭하면 아래의 자동화가 진행된다
            1) 프로젝트의 단계를 '투자취소'로  변경
            2) 프로젝트 하위의 모든 패키지의 단계를 '수주실패'로 변경
            3) 모든 패키지 하위의 모든 기회의 단계를 '수주실패' 및 마감유형을 '투자취소'로 변경


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
public with sharing class Ctr_Project {
    
    // 프로젝트 단계 변경 - 투자취소
    @AuraEnabled
    public static void changeProjectStage(String recordId){
        System.debug('=== Change Project Stage Start ===');
        System.debug('recordId === ' + recordId);

        String opptyFirstFitRecordTypeId = Schema.Opportunity.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('First_Fit').getRecordTypeId();
        String opptyAmMarketRecordTypeId = Schema.Opportunity.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('AM_Market').getRecordTypeId();
        String opptyUnitPriceContractRecordTypeId = Schema.Opportunity.SObjectType.getDescribe().getRecordTypeInfosByDeveloperName().get('UnitPrice_Contract').getRecordTypeId();
        
        
        
        try {

            // 프로젝트 단계변경 -> 투자취소
            Project__c updatePrj = [SELECT Id, Is_Project_Investment_Cancel__c, Stage__c FROM Project__c WHERE Id =: recordId];
            updatePrj.Is_Project_Investment_Cancel__c = true;
            updatePrj.Stage__c = '완료';
            update updatePrj;

            // 패키지 단계변경 -> 수주실패
            Map<Id, Package__c> mPkg = new Map<Id, Package__c>([SELECT Id, Stage__c FROM Package__c WHERE Project__c =: recordId]);
            List<Package__c> liUpdatePkg = new List<Package__c>();
            for (String key : mPkg.keySet()) {
                Package__c pkg = mPkg.get(key);
                pkg.Stage__c = '수주실패';
                liUpdatePkg.add(pkg);
            }
            update liUpdatePkg;

            // 기회 단계 및 마감유형 변경 -> 수주실패 / 투자취소
            Map<Id, Opportunity> mOppty = new Map<Id, Opportunity>([SELECT Id, StageName, CloseType__c, Other_Exception__c, RecordTypeId FROM Opportunity WHERE Package__c IN: mPkg.keySet()]);
            List<Opportunity> liUpdateOppty = new List<Opportunity>();
            for (String key : mOppty.keySet()) {
                Opportunity opp = mOppty.get(key);
                
                opp.StageName = '수주실패';
                opp.CloseType__c = '기타예외';
                if(opp.RecordTypeId == opptyFirstFitRecordTypeId){
                    opp.Other_Exception__c = '프로젝트 취소';
                } 
                
                
                liUpdateOppty.add(opp);
                System.debug(JSON.serializePretty(opp));
            }
            update liUpdateOppty;

        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}