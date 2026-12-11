/*
=======================================================================
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

@isTest
private class Que_CreateContentDistribution_Test {
  @testSetup
  static void setup() {
    Case c = new Case(Status = 'New', Origin = 'Phone');
    insert c;

    FileUpload__c fu = new FileUpload__c(
      Name = 'Test FU',
      Object__c = 'Case',
      Type__c = 'MSDS',
      Parent_Record_Id__c = String.valueOf(c.Id)
    );
    insert fu;

    ContentVersion cv = new ContentVersion(
      Title = 'Test MSDS',
      PathOnClient = 'msds.pdf',
      VersionData = Blob.valueOf('msds content'),
      FirstPublishLocationId = fu.Id
    );
    insert cv;
  }

  // 빈 ID 목록 → execute 즉시 리턴
  @isTest
  static void testExecute_emptyVersionIds() {
    Test.startTest();
    System.enqueueJob(new Que_CreateContentDistribution(new List<Id>()));
    Test.stopTest();
  }

  // FileUpload__c가 아닌 위치에 업로드된 ContentVersion → fuVersions 비어서 리턴
  @isTest
  static void testExecute_noFileUploadLocation() {
    ContentVersion cv = new ContentVersion(
      Title = 'Non-FU File',
      PathOnClient = 'other.pdf',
      VersionData = Blob.valueOf('other content')
    );
    insert cv;
    cv = [SELECT Id FROM ContentVersion WHERE Id = :cv.Id];

    Test.startTest();
    System.enqueueJob(new Que_CreateContentDistribution(new List<Id>{ cv.Id }));
    Test.stopTest();
  }

  // 정상 경로: ContentDistribution 생성 + MSDS Case 업데이트 경로
  @isTest
  static void testExecute_createDistribution() {
    ContentVersion cv = [SELECT Id FROM ContentVersion LIMIT 1];

    Test.startTest();
    System.enqueueJob(new Que_CreateContentDistribution(new List<Id>{ cv.Id }));
    Test.stopTest();
  }

  // 이미 ContentDistribution 존재 → 중복 방지 로직 경로
  @isTest
  static void testExecute_alreadyLinked() {
    ContentVersion cv = [SELECT Id FROM ContentVersion LIMIT 1];

    ContentDistribution cd = new ContentDistribution(
      Name = 'Existing',
      ContentVersionId = cv.Id,
      PreferencesAllowViewInBrowser = true
    );
    insert cd;

    Test.startTest();
    System.enqueueJob(new Que_CreateContentDistribution(new List<Id>{ cv.Id }));
    Test.stopTest();
  }
}
