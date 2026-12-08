/*
=======================================================================
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
*파일명: Sch_CaseRemarkDelete_Test
*작성자: jhahn
*생성일자: 2026-06-19
*파일설명: Sch_CaseRemarkDelete 테스트 클래스
*주요기능: 스케줄러 등록 및 실행 검증

*수정일자 :
*수정자 :
*수정사항:
***********************************************************************/
@isTest
public with sharing class Sch_CaseRemarkDelete_Test {

    @isTest
    static void test_schedule() {
        Test.startTest();
        Sch_CaseRemarkDelete scheduler = new Sch_CaseRemarkDelete();
        // 매 정시 실행 cron: 0 0 * * * ? *
        String cron = '0 0 * * * ? *';
        System.schedule('Sch_CaseRemarkDelete_Test', cron, scheduler);
        Test.stopTest();
    }
}