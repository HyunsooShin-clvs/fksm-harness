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
*파일명: Ctr_CreateRecord
*작성자: hsshin
*생성일자: 2025-09-19
*파일설명: 패키지 / 기회 생성화면 데이터 Controller
*주요기능: 프로젝트 / 패키지 정보 조회


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
public with sharing class Ctr_CreateRecord {
    
    @AuraEnabled
    public static Map<String, Object> getPackageNo(Id projectId, String packageType, String equipmentType){
        System.debug('getPackageSeq Start');
        System.debug('projectId === ' + projectId);
        System.debug('packageType === ' + packageType);
        System.debug('equipmentType === ' + equipmentType);

        try {

            //  레코드에서 조합별 최대 순번 조회
            List<AggregateResult> results = [
                SELECT Type__c, Equipment_Type_Package__c, Max(Seq__c) maxSeq
                FROM Package__c
                WHERE Project__c = :projectId 
                AND Type__c = :packageType
                AND Equipment_Type_Package__c = :equipmentType
                GROUP BY Type__c, Equipment_Type_Package__c
            ];

            System.debug('results === ' + results);
            Decimal index = results.size() > 0 ? (Decimal) results[0].get('maxSeq') + 1 : 1;
           
            String packageNo = '';
            if (packageType == 'OEM Bidding') {
                packageNo += 'OEM '; 
            } else if (packageType == 'EPC Bidding') {
                packageNo = 'EPC ';
            }

            switch on equipmentType {
                when '201' {
                    packageNo += 'P';
                }
                when '202' {
                    packageNo += 'M';
                }
                when '203' {
                    packageNo += 'C';
                }
                when '204' {
                    packageNo += 'S';
                }
                when '210' {
                    packageNo += 'O';
                }
                when '209' {
                    packageNo += 'E';
                }
            }
            packageNo += String.valueOf(index);
            
            return new Map<String, Object>{
                'seq' => Integer.valueOf(index),
                'packageNo' => packageNo
            };
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}