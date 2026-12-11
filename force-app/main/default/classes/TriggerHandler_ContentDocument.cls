/*
=======================================================================
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
 *파일명: TriggerHandler_ContentDocument
 *작성자: hsshin
 *생성일자: 2026-06-15
 *파일설명: ContentDocument 삭제 시 Case.MSDS__c에서 해당 공개 링크를 제거.
 *
 *         [흐름]
 *         Ctr_QuoteFileManager.deleteFile()에서 ContentDocument를 먼저 삭제하므로,
 *         before delete 시점에 FileUpload__c 레코드가 아직 존재하여
 *         Parent_Record_Id__c(Case ID)를 안전하게 조회할 수 있음.
 *
 *         [처리 순서]
 *         1. 삭제 대상 ContentDocument ID 수집
 *         2. ContentVersion.FirstPublishLocationId → FileUpload__c ID 수집
 *         3. MSDS/Case 조건 FileUpload__c에서 Parent_Record_Id__c(Case ID) 수집
 *         4. Que_RebuildCaseMsds 큐에 등록 → 커밋 후 MSDS__c 재구성
 ***********************************************************************/

public with sharing class TriggerHandler_ContentDocument extends TriggerHandler {
  private List<ContentDocument> oldList;

  public TriggerHandler_ContentDocument() {
    this.oldList = (List<ContentDocument>) Trigger.old;
  }

  protected override void beforeDelete() {
    scheduleRebuildForMsdsCases(this.oldList);
  }

  private static void scheduleRebuildForMsdsCases(
    List<ContentDocument> deletedDocs
  ) {
    Set<Id> docIds = new Set<Id>();
    for (ContentDocument cd : deletedDocs) {
      docIds.add(cd.Id);
    }

    // 삭제 대상 ContentDocument에 연결된 ContentVersion의 FirstPublishLocationId 수집
    Set<Id> fuIds = new Set<Id>();
    for (ContentVersion cv : [
      SELECT FirstPublishLocationId
      FROM ContentVersion
      WHERE ContentDocumentId IN :docIds AND FirstPublishLocationId != NULL
      WITH USER_MODE
    ]) {
      if (
        cv.FirstPublishLocationId.getSObjectType() == FileUpload__c.SObjectType
      ) {
        fuIds.add(cv.FirstPublishLocationId);
      }
    }

    if (fuIds.isEmpty()) {
      return;
    }

    // Object__c = 'Case', Type__c = 'MSDS'인 FileUpload__c의 Case ID 수집
    // (ContentDocument before delete 시점이므로 FileUpload__c가 아직 존재함)
    Set<String> caseIdStrings = new Set<String>();
    for (FileUpload__c fu : [
      SELECT Parent_Record_Id__c
      FROM FileUpload__c
      WHERE
        Id IN :fuIds
        AND Object__c = 'Case'
        AND Type__c = 'MSDS'
        AND Parent_Record_Id__c != NULL
      WITH USER_MODE
    ]) {
      caseIdStrings.add(fu.Parent_Record_Id__c);
    }

    if (!caseIdStrings.isEmpty()) {
      // 트랜잭션 커밋(ContentDocument + FileUpload__c 삭제 완료) 후 비동기로 MSDS__c 재구성
      System.enqueueJob(new Que_RebuildCaseMsds(caseIdStrings));
    }
  }
}
