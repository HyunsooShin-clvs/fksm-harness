/*
=======================================================================
  Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
  무단 사용/배포/수정을 금지합니다.
  =======================================================================
   */

/**********************************************************************
 *파일명: Que_CreateContentDistribution
 *작성자: hsshin
 *생성일자: 2026-06-12
 *파일설명: ContentVersion 업로드 후 ContentDistribution(공개 링크)를 비동기로 생성.
 *
 *         [처리 대상]
 *         FirstPublishLocationId = 첨부파일(FileUpload__c) 레코드인 파일만 처리.
 *
 *         [MSDS 자동 업데이트]
 *         FileUpload__c.Object__c = 'Case'
 *         FileUpload__c.Type__c   = 'MSDS'
 *         인 경우, 해당 FileUpload__c에 업로드된 모든 파일의 공개 링크를
 *         FileUpload__c.Parent_Record_Id__c의 Case 레코드 MSDS__c 필드에
 *         쉼표(, )로 구분하여 업데이트.
 ***********************************************************************/

public class Que_CreateContentDistribution implements Queueable {
  
  private List<Id> contentVersionIds;
  
  public Que_CreateContentDistribution(List<Id> contentVersionIds) {
    this.contentVersionIds = contentVersionIds;
  }
  
  public void execute(QueueableContext context) {
    List<ContentVersion> versions = [
      SELECT Id, Title, ContentDocumentId, FirstPublishLocationId
      FROM ContentVersion
      WHERE Id IN :contentVersionIds
      WITH USER_MODE
    ];
    
    if (versions.isEmpty()) {
      return;
    }
    
    // FirstPublishLocationId가 FileUpload__c인 버전만 처리
    List<ContentVersion> fuVersions = new List<ContentVersion>();
    Set<Id> fileUploadIds = new Set<Id>();
    for (ContentVersion cv : versions) {
      if (cv.FirstPublishLocationId != null
      && cv.FirstPublishLocationId.getSObjectType() == FileUpload__c.SObjectType) {
        fuVersions.add(cv);
        fileUploadIds.add(cv.FirstPublishLocationId);
      }
    }
    
    if (fuVersions.isEmpty()) {
      return;
    }
    
    // 이미 공개 링크가 존재하는 ContentVersion은 건너뜀 (중복 방지)
    Set<Id> alreadyLinkedIds = new Set<Id>();
    for (ContentDistribution existing : [
      SELECT ContentVersionId
      FROM ContentDistribution
      WHERE ContentVersionId IN :contentVersionIds
      WITH USER_MODE
    ]) {
      alreadyLinkedIds.add(existing.ContentVersionId);
    }
    
    List<ContentDistribution> toInsert = new List<ContentDistribution>();
    for (ContentVersion cv : fuVersions) {
      if (alreadyLinkedIds.contains(cv.Id)) {
        continue;
      }
      ContentDistribution cd = new ContentDistribution();
      cd.Name = cv.Title;
      cd.ContentVersionId = cv.Id;
      cd.PreferencesAllowViewInBrowser = true;
      cd.PreferencesLinkLatestVersion = true;
      cd.PreferencesNotifyOnVisit = false;
      cd.PreferencesPasswordRequired = false;
      cd.PreferencesAllowOriginalDownload = true;
      toInsert.add(cd);
    }
    
    if (!toInsert.isEmpty()) {
      Database.insert(toInsert, AccessLevel.USER_MODE);
    }
    
    // Object__c = 'Case', Type__c = 'MSDS'인 경우 Case.MSDS__c 업데이트
    updateCaseMsds(fileUploadIds);
  }
  
  /**
   * 트리거된 FileUpload__c의 Parent_Record_Id__c(Case ID)를 기준으로,
   * 동일한 Case에 연결된 모든 MSDS 타입 FileUpload__c 레코드의 공개 링크를 집계하여
   * Case.MSDS__c를 업데이트.
   * FileUpload__c 1건 = 파일 1개이며, 같은 Case의 여러 FileUpload__c 파일 링크를
   * 쉼표(, )로 구분하여 하나의 MSDS__c 필드에 저장.
   */
  private static void updateCaseMsds(Set<Id> fileUploadIds) {
    // 트리거된 FileUpload__c 중 Object__c = 'Case', Type__c = 'MSDS'인 것만 조회
    List<FileUpload__c> triggeringUploads = [
      SELECT Id, Parent_Record_Id__c
      FROM FileUpload__c
      WHERE Id IN :fileUploadIds
      AND Object__c = 'Case'
      AND Type__c = 'MSDS'
      AND Parent_Record_Id__c != null
      WITH USER_MODE
    ];
    
    if (triggeringUploads.isEmpty()) {
      return;
    }
    
    // 영향받는 Case ID(문자열) 수집
    Set<String> caseIdStrings = new Set<String>();
    for (FileUpload__c fu : triggeringUploads) {
      caseIdStrings.add(fu.Parent_Record_Id__c);
    }
    
    // 동일한 Parent_Record_Id__c를 가진 모든 MSDS FileUpload__c 레코드 조회
    // (현재 업로드 건뿐 아니라 기존에 존재하는 것도 포함)
    Map<Id, Id> fuToCaseId = new Map<Id, Id>();
    for (FileUpload__c fu : [
      SELECT Id, Parent_Record_Id__c
      FROM FileUpload__c
      WHERE Parent_Record_Id__c IN :caseIdStrings
      AND Object__c = 'Case'
      AND Type__c = 'MSDS'
      WITH USER_MODE
    ]) {
      try {
        fuToCaseId.put(fu.Id, Id.valueOf(fu.Parent_Record_Id__c));
      } catch (StringException e) {
        // Parent_Record_Id__c가 유효하지 않은 ID 형식이면 건너뜀
      }
    }
    
    if (fuToCaseId.isEmpty()) {
      return;
    }
    
    // 모든 대상 FileUpload__c에 업로드된 ContentVersion의 ContentDocumentId 수집
    Map<Id, Id> docIdToCaseId = new Map<Id, Id>();
    for (ContentVersion cv : [
      SELECT ContentDocumentId, FirstPublishLocationId
      FROM ContentVersion
      WHERE FirstPublishLocationId IN :fuToCaseId.keySet()
      WITH USER_MODE
    ]) {
      Id caseId = fuToCaseId.get(cv.FirstPublishLocationId);
      docIdToCaseId.put(cv.ContentDocumentId, caseId);
    }
    
    if (docIdToCaseId.isEmpty()) {
      return;
    }
    
    // ContentDocument별 공개 링크 수집 → Case별 URL 목록 구성
    Map<Id, List<String>> caseUrlMap = new Map<Id, List<String>>();
    for (ContentDistribution dist : [
      SELECT ContentDocumentId, DistributionPublicUrl
      FROM ContentDistribution
      WHERE ContentDocumentId IN :docIdToCaseId.keySet()
      WITH USER_MODE
    ]) {
      if (dist.DistributionPublicUrl == null) {
        continue;
      }
      Id caseId = docIdToCaseId.get(dist.ContentDocumentId);
      if (caseId == null) {
        continue;
      }
      if (!caseUrlMap.containsKey(caseId)) {
        caseUrlMap.put(caseId, new List<String>());
      }
      caseUrlMap.get(caseId).add(dist.DistributionPublicUrl);
    }
    
    if (caseUrlMap.isEmpty()) {
      return;
    }
    
    List<Case> casesToUpdate = new List<Case>();
    for (Id caseId : caseUrlMap.keySet()) {
      casesToUpdate.add(new Case(
        Id = caseId,
      MSDS__c = String.join(caseUrlMap.get(caseId), ', ')
        ));
    }
    
    Database.update(casesToUpdate, AccessLevel.USER_MODE);
  }
}