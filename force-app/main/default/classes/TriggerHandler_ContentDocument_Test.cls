/*
=======================================================================
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
 *파일명: TriggerHandler_ContentDocument_Test
 *작성자: hnryu
 *생성일자: 2026-06-22
 *파일설명: TriggerHandler_ContentDocument 테스트 클래스
 *
 *         [테스트 범위]
 *         ContentDocument 삭제 시 MSDS 조건 판별 및
 *         Que_RebuildCaseMsds enqueue 여부 검증
 *
 *         [시나리오]
 *         1. Positive  : MSDS FileUpload__c 연결 ContentDocument 삭제 → 큐 등록
 *         2. Negative  : FileUpload__c 미연결(Case 직접 첨부) → 큐 미등록
 *         3. Negative  : FileUpload__c 있으나 Type__c != 'MSDS' → 큐 미등록
 *         4. Negative  : FileUpload__c 있으나 Object__c != 'Case' → 큐 미등록
 *         5. Bulk      : 200개 ContentDocument 동시 삭제 → 큐 1회 등록
 *
 *         [격리 전략]
 *         Tri_ContentVersion(after insert) → Que_CreateContentDistribution,
 *         Que_RebuildCaseMsds 실행 후 Case update → TriggerHandler_Case 연쇄 잡 발생.
 *         두 핸들러를 bypass하여 다른 자동화 간섭 차단.
 *
 *         [검증 방법]
 *         Limits.getQueueableJobs()는 무관한 org 자동화(Flow 등)까지 합산하므로
 *         AsyncApexJob을 직접 조회하여 Que_RebuildCaseMsds enqueue 여부만 정확히 검증.
 ***********************************************************************/
@isTest
private class TriggerHandler_ContentDocument_Test {

    @TestSetup
    static void makeData() {
        // ContentVersion insert 시 Tri_ContentVersion → Que_CreateContentDistribution 가 enqueue되므로 bypass
        TriggerHandler.bypass('TriggerHandler_ContentVersion');

        Case c = new Case(Subject = '[Test] MSDS Case', Status = 'New', Origin = 'Email');
        insert c;

        FileUpload__c fu = new FileUpload__c(
            Object__c = 'Case',
            Type__c = 'MSDS',
            Parent_Record_Id__c = c.Id
        );
        insert fu;

        ContentVersion cv = new ContentVersion(
            Title = '[Test] MSDS Document',
            PathOnClient = 'msds_test.pdf',
            VersionData = Blob.valueOf('MSDS content'),
            FirstPublishLocationId = fu.Id
        );
        insert cv;

        TriggerHandler.clearBypass('TriggerHandler_ContentVersion');
    }

    private static Integer getRebuildJobCount() {
        return [
            SELECT COUNT() FROM AsyncApexJob
            WHERE JobType = 'Queueable'
            AND ApexClass.Name = 'Que_RebuildCaseMsds'
        ];
    }

    // =========================================================================
    // 1. Positive: MSDS 타입 FileUpload__c에 연결된 ContentDocument 삭제
    //    → Que_RebuildCaseMsds 큐가 1회 등록되어야 함
    // =========================================================================
    @isTest
    static void test_msdsDocument_delete_enqueuesRebuildJob() {
        TriggerHandler.bypass('TriggerHandler_Case');

        ContentVersion cv = [SELECT ContentDocumentId FROM ContentVersion LIMIT 1];

        Test.startTest();
        delete new ContentDocument(Id = cv.ContentDocumentId);
        Test.stopTest();

        Assert.areEqual(1, getRebuildJobCount(),
            'MSDS FileUpload__c에 연결된 ContentDocument 삭제 시 Que_RebuildCaseMsds가 1회 enqueue되어야 함');
    }

    // =========================================================================
    // 2. Negative: ContentVersion이 FileUpload__c 아닌 Case에 직접 연결
    //    → getSObjectType() 체크 실패 → fuIds 미수집 → 큐 미등록
    // =========================================================================
    @isTest
    static void test_documentDirectlyLinkedToCase_delete_noJobEnqueued() {
        TriggerHandler.bypass('TriggerHandler_ContentVersion');
        TriggerHandler.bypass('TriggerHandler_Case');

        Case c = [SELECT Id FROM Case LIMIT 1];

        ContentVersion cv = new ContentVersion(
            Title = '[Test] Direct Case File',
            PathOnClient = 'direct.pdf',
            VersionData = Blob.valueOf('direct content'),
            FirstPublishLocationId = c.Id
        );
        insert cv;

        ContentVersion insertedCv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

        Test.startTest();
        delete new ContentDocument(Id = insertedCv.ContentDocumentId);
        Test.stopTest();

        Assert.areEqual(0, getRebuildJobCount(),
            'FileUpload__c가 아닌 Case에 직접 연결된 ContentDocument 삭제 시 Que_RebuildCaseMsds가 등록되지 않아야 함');
    }

    // =========================================================================
    // 3. Negative: FileUpload__c 있으나 Type__c = 'MSDS' 아닌 경우
    //    → FileUpload__c SOQL 조건 불일치 → caseIdStrings 미수집 → 큐 미등록
    // =========================================================================
    @isTest
    static void test_nonMsdsTypeFileUpload_delete_noJobEnqueued() {
        TriggerHandler.bypass('TriggerHandler_ContentVersion');
        TriggerHandler.bypass('TriggerHandler_Case');

        Case c = [SELECT Id FROM Case LIMIT 1];

        FileUpload__c fu = new FileUpload__c(
            Object__c = 'Case',
            Parent_Record_Id__c = c.Id
            // Type__c 미설정(null) — MSDS 조건 불일치
        );
        insert fu;

        ContentVersion cv = new ContentVersion(
            Title = '[Test] Non-MSDS File',
            PathOnClient = 'non_msds.pdf',
            VersionData = Blob.valueOf('non-msds content'),
            FirstPublishLocationId = fu.Id
        );
        insert cv;

        ContentVersion insertedCv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

        Test.startTest();
        delete new ContentDocument(Id = insertedCv.ContentDocumentId);
        Test.stopTest();

        Assert.areEqual(0, getRebuildJobCount(),
            'Type__c != MSDS 인 FileUpload__c에 연결된 ContentDocument 삭제 시 Que_RebuildCaseMsds가 등록되지 않아야 함');
    }

    // =========================================================================
    // 4. Negative: FileUpload__c 있으나 Object__c = 'Case' 아닌 경우
    //    → FileUpload__c SOQL 조건 불일치 → 큐 미등록
    // =========================================================================
    @isTest
    static void test_nonCaseObjectFileUpload_delete_noJobEnqueued() {
        TriggerHandler.bypass('TriggerHandler_ContentVersion');
        TriggerHandler.bypass('TriggerHandler_Case');

        FileUpload__c fu = new FileUpload__c(
            // Object__c 미설정(null) — Case 조건 불일치
            Parent_Record_Id__c = null
        );
        insert fu;

        ContentVersion cv = new ContentVersion(
            Title = '[Test] Non-Case Object File',
            PathOnClient = 'non_case.pdf',
            VersionData = Blob.valueOf('non-case content'),
            FirstPublishLocationId = fu.Id
        );
        insert cv;

        ContentVersion insertedCv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

        Test.startTest();
        delete new ContentDocument(Id = insertedCv.ContentDocumentId);
        Test.stopTest();

        Assert.areEqual(0, getRebuildJobCount(),
            'Object__c != Case 인 FileUpload__c에 연결된 ContentDocument 삭제 시 Que_RebuildCaseMsds가 등록되지 않아야 함');
    }

    // =========================================================================
    // 5. Bulk: 200개 MSDS ContentDocument 동시 삭제
    //    → 벌크 처리 후 Que_RebuildCaseMsds가 1회만 enqueue되어야 함
    // =========================================================================
    @isTest
    static void test_bulk_200MsdsDocuments_enqueuesOneJob() {
        TriggerHandler.bypass('TriggerHandler_ContentVersion');
        TriggerHandler.bypass('TriggerHandler_Case');

        Case c = [SELECT Id FROM Case LIMIT 1];

        List<FileUpload__c> fuList = new List<FileUpload__c>();
        for (Integer i = 0; i < 200; i++) {
            fuList.add(new FileUpload__c(
                Object__c = 'Case',
                Type__c = 'MSDS',
                Parent_Record_Id__c = c.Id
            ));
        }
        insert fuList;

        List<ContentVersion> cvList = new List<ContentVersion>();
        for (Integer i = 0; i < 200; i++) {
            cvList.add(new ContentVersion(
                Title = '[Test] MSDS Bulk File ' + i,
                PathOnClient = 'msds_bulk_' + i + '.pdf',
                VersionData = Blob.valueOf('MSDS bulk content ' + i),
                FirstPublishLocationId = fuList.get(i).Id
            ));
        }
        insert cvList;

        Set<Id> cvIds = new Set<Id>();
        for (ContentVersion cv : cvList) {
            cvIds.add(cv.Id);
        }
        List<ContentVersion> queriedCvs = [SELECT ContentDocumentId FROM ContentVersion WHERE Id IN :cvIds];
        List<ContentDocument> docs = new List<ContentDocument>();
        for (ContentVersion cv : queriedCvs) {
            docs.add(new ContentDocument(Id = cv.ContentDocumentId));
        }

        Test.startTest();
        delete docs;
        Test.stopTest();

        Assert.areEqual(1, getRebuildJobCount(),
            '200개 MSDS ContentDocument 일괄 삭제 시 Que_RebuildCaseMsds가 1회만 enqueue되어야 함');
    }
}