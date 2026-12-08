/*
=======================================================================
    Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
    무단 사용/배포/수정을 금지합니다.
    =======================================================================
     */

/**********************************************************************
 *파일명: Batch_CaseRemarkDelete_Test
 *작성자: jhahn
 *생성일자: 2026-06-19
 *파일설명: Batch_CaseRemarkDelete 테스트 클래스
 *주요기능: 삭제된 Case에 연결된 고아 Case_Remark__c 삭제 검증

 *수정일자 :
 *수정자 :
 *수정사항:
 ***********************************************************************/
@isTest
public with sharing class Batch_CaseRemarkDelete_Test {
    
    @TestSetup
    static void makeData() {
        // Case 10건 생성
        List<Case> liCases = new List<Case>();
        for (Integer i = 0; i < 10; i++) {
            liCases.add(new Case(
                Subject = '[Test] Subject' + i,
            Status  = 'New',
            Origin  = 'Email'
                ));
        }
        insert liCases;
        
        // 각 Case에 Case_Remark__c 2건씩 생성 (총 20건)
        List<Case_Remark__c> liRemarks = new List<Case_Remark__c>();
        for (Case c : liCases) {
            for (Integer j = 0; j < 2; j++) {
                liRemarks.add(new Case_Remark__c(
                    Case__c   = c.Id,
                Div__c    = 'S',
                Remark__c = '[Test] Remark ' + j
                    ));
            }
        }
        insert liRemarks;
    }
    
    @isTest
    static void test_orphanRemarksDeleted() {
        List<Case> liCases = [SELECT Id FROM Case];
        List<Case_Remark__c> liRemarks = [SELECT Id FROM Case_Remark__c];
        
        Assert.areEqual(10, liCases.size(),  'Case 10건이 생성되어야 합니다.');
        Assert.areEqual(20, liRemarks.size(), 'Case_Remark__c 20건이 생성되어야 합니다.');
        
        // Case 소프트 삭제 → 휴지통으로 이동
        delete liCases;
        
        Test.startTest();
        Database.executeBatch(new Batch_CaseRemarkDelete());
        Test.stopTest();
        
        List<Case_Remark__c> remaining = [SELECT Id FROM Case_Remark__c];
        Assert.areEqual(0, remaining.size(), '삭제된 Case에 연결된 Case_Remark__c는 모두 삭제되어야 합니다.');
    }
    
    @isTest
    static void test_noDeletedCases_nothingDeleted() {
        // Case를 삭제하지 않은 상태에서 Batch 실행 → 아무것도 삭제 안 됨
        Test.startTest();
        Database.executeBatch(new Batch_CaseRemarkDelete());
        Test.stopTest();
        
        List<Case_Remark__c> remaining = [SELECT Id FROM Case_Remark__c];
        Assert.areEqual(20, remaining.size(), 'Case가 삭제되지 않으면 Case_Remark__c도 삭제되지 않아야 합니다.');
    }
    
    @isTest
    static void test_bulk_200records() {
        // 기존 데이터 외 추가 200건 벌크 검증
        List<Case> bulkCases = new List<Case>();
        for (Integer i = 0; i < 100; i++) {
            bulkCases.add(new Case(
                Subject = '[Bulk] Subject' + i,
            Status  = 'New',
            Origin  = 'Email'
                ));
        }
        insert bulkCases;
        
        List<Case_Remark__c> bulkRemarks = new List<Case_Remark__c>();
        for (Case c : bulkCases) {
            bulkRemarks.add(new Case_Remark__c(
                Case__c   = c.Id,
            Div__c    = 'S',
            Remark__c = '[Bulk] Remark'
                ));
        }
        insert bulkRemarks;
        
        delete bulkCases;
        
        Test.startTest();
        Database.executeBatch(new Batch_CaseRemarkDelete(), 200);
        Test.stopTest();
        
        Set<Id> bulkRemarkIds = new Map<Id, Case_Remark__c>(bulkRemarks).keySet();
        List<Case_Remark__c> remaining = [
            SELECT Id FROM Case_Remark__c
            WHERE Id IN :bulkRemarkIds
        ];
        Assert.areEqual(0, remaining.size(), '벌크 삭제 Case에 연결된 Case_Remark__c는 모두 삭제되어야 합니다.');
    }
    
    @isTest
    static void test_executeException_logged() {
        // 동일 레코드를 중복으로 전달하여 Database.delete가 DmlException을 던지는 catch 분기를 유발
        Case c = new Case(
            Subject = '[Test] ExceptionCase',
        Status  = 'New',
        Origin  = 'Email'
            );
        insert c;
        Case_Remark__c remark = new Case_Remark__c(
            Case__c   = c.Id,
        Div__c    = 'S',
        Remark__c = '[Test] Remark'
            );
        insert remark;
        
        Batch_CaseRemarkDelete batch = new Batch_CaseRemarkDelete();
        
        Test.startTest();
        batch.start(null);
        batch.execute(null, new List<Case_Remark__c>{ remark, remark });
        Test.stopTest();
        
        List<Log__c> logs = [
            SELECT Id, ExceptionMessage__c
            FROM Log__c
            WHERE ClassName__c = 'Batch_CaseRemarkDelete'
            AND Status__c = 'Error'
        ];
        Assert.areEqual(1, logs.size(), '예외 발생 시 Error 상태의 Log가 기록되어야 합니다.');
        Assert.isNotNull(logs[0].ExceptionMessage__c, '예외 메시지가 기록되어야 합니다.');
    }
}