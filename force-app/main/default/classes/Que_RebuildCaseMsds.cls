/*
=======================================================================
  Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
  무단 사용/배포/수정을 금지합니다.
  =======================================================================
   */

/**********************************************************************
 *파일명: Que_RebuildCaseMsds
 *작성자: hsshin
 *생성일자: 2026-06-12
 *파일설명: 주어진 Case ID 목록에 대해 Case.MSDS__c를 현재 남아있는
 *         MSDS FileUpload__c 파일들의 공개 링크로 전면 재구성.
 *
 *         [호출 지점]
 *         - Que_CreateContentDistribution     : 파일 업로드 후 MSDS__c 업데이트
 *         - TriggerHandler_ContentDocument    : ContentDocument 삭제 후 MSDS__c 재구성
 *
 *         [동작]
 *         삭제된 FileUpload__c는 조회에서 자동 제외되므로,
 *         호출 시점(트랜잭션 커밋 후)에 살아있는 레코드의 링크만 집계됨.
 *         남은 파일이 없으면 MSDS__c를 null로 초기화.
 ***********************************************************************/

public class Que_RebuildCaseMsds implements Queueable {
  
  private Set<String> caseIdStrings;
  
  public Que_RebuildCaseMsds(Set<String> caseIdStrings) {
    this.caseIdStrings = caseIdStrings;
  }
  
  public void execute(QueueableContext context) {
    rebuildMsds(caseIdStrings);
  }
  
  /**
   * caseIdStrings에 해당하는 Case들의 MSDS__c를 재구성.
   * 남아있는 모든 MSDS FileUpload__c 레코드의 공개 링크를 쉼표(, )로 연결.
   */
  public static void rebuildMsds(Set<String> caseIdStrings) {
    // 유효한 Case ID만 추출
    Set<Id> allCaseIds = new Set<Id>();
    for (String s : caseIdStrings) {
      try {
        allCaseIds.add(Id.valueOf(s));
      } catch (StringException e) {
        // 유효하지 않은 ID 형식 건너뜀
      }
    }
    
    if (allCaseIds.isEmpty()) {
      return;
    }
    
    // 남아있는 MSDS FileUpload__c 레코드 조회 (삭제된 레코드는 자동 제외)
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
        // 유효하지 않은 ID 형식 건너뜀
      }
    }
    
    // Case별 URL 목록 초기화 (파일이 없는 Case는 null로 초기화되도록)
    Map<Id, List<String>> caseUrlMap = new Map<Id, List<String>>();
    for (Id caseId : allCaseIds) {
      caseUrlMap.put(caseId, new List<String>());
    }
    
    if (!fuToCaseId.isEmpty()) {
      // 남은 FileUpload__c에 업로드된 ContentVersion → ContentDocumentId 수집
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
      
      if (!docIdToCaseId.isEmpty()) {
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
          if (caseId != null && caseUrlMap.containsKey(caseId)) {
            caseUrlMap.get(caseId).add(dist.DistributionPublicUrl);
          }
        }
      }
    }
    
    List<Case> casesToUpdate = new List<Case>();
    for (Id caseId : allCaseIds) {
      List<String> urls = caseUrlMap.get(caseId);
      casesToUpdate.add(new Case(
        Id = caseId,
      MSDS__c = urls.isEmpty() ? null : String.join(urls, ', ')
        ));
    }
    
    Database.update(casesToUpdate, AccessLevel.USER_MODE);
  }
}