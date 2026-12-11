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
/*****************************************
*파일명: Batch_MinorProjectOpportunity.cls
*작성자: CS
*생성일자: 2025-10-21
*파일설명: 마감기한이 경과한 Minor 프로젝트의 기회 자동마감 처리 

*****************************************/

global with sharing class Batch_MinorProjectOpportunity implements Database.Batchable<sObject>, Database.Stateful {
  private String query;
  private Datetime startDateTime;
  private DateTime endDateTime;
  private Integer totalCount;
  private Integer successCount;
  private Integer failCount;
  private List<String> relatedRecordId;
  private String errMsg;

  private Boolean isErrorTest = false;
  private Integer testMode = 0;
  public Batch_MinorProjectOpportunity() {
    this.query = 'SELECT Id, StageName, CloseDate, Project__r.Name, Project__r.Project_Type__c FROM Opportunity ';
    this.query += ' WHERE Project__r.Project_Type__c = \'Minor\'';
    this.query += ' AND IsClosed = false AND CloseDate < TODAY ';
  }

  public Batch_MinorProjectOpportunity(String query) {
    this.query = query;
  }

  global database.querylocator start(Database.BatchableContext BC) {
    if (Test.isRunningTest() && this.isErrorTest) {
      this.startDateTime = System.now();
      this.endDateTime = System.now();
      this.totalCount = 100;
      this.failCount = 0;
      this.successCount = 100;
      this.errMsg = '';
      this.relatedRecordId = new List<String>();
    } else {
      this.startDateTime = Datetime.now();
      this.totalCount = 0;
      this.failCount = 0;
      this.successCount = 0;
      this.relatedRecordId = new List<String>();
    }

    return Database.getQueryLocator(query);
  }

  global void execute(Database.BatchableContext bc, List<Opportunity> liOppty) {
    System.debug('execute ==============');

    this.totalCount += liOppty.size();
    Integer tempSuccessCount = this.successCount;
    Integer tempFailCount = this.failCount;
    try {
      Integer i = 0;
      for (Opportunity opp : liOppty) {
        System.debug('OPPTY INFO<><><><><><><><><><><><>');
        System.debug(JSON.serializePretty(opp));

        opp.StageName = '수주실패';
        opp.CloseType__c = '기타예외';
        opp.Other_Exception__c = '자동마감';
        if (Test.isRunningTest()) {
          if (this.isErrorTest && i == 1) {
            throw new MyCustomException('ERROR_TEST');
          }
        }

        i++;
      }

      Database.SaveResult[] results = Database.update(liOppty, false);

      for (Database.SaveResult sr : results) {
        if (sr.isSuccess()) {
          System.debug('Successfully updated ID: ' + sr.getId());
          this.relatedRecordId.add(sr.getId());
          this.successCount++;
        } else {
          for (Database.Error err : sr.getErrors()) {
            System.debug('Error updating record: ' + err.getMessage());
            String tempId = '';
            if (sr.getId() != null)
              tempId = sr.getId();
            this.errMsg += tempId + ' : ' + err.getMessage() + '\n';
          }
          this.failCount++;
        }
      }
    } catch (Exception e) {
      System.debug('execute Exception = ' + e.getMessage());

      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Automation')
        .getRecordTypeId();
      exceptionLog.className = 'Batch_MinorProjectOpportunity';
      exceptionLog.type = 'Batch';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();

      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
    }
  }

  global void finish(Database.BatchableContext bc) {
    this.endDateTime = Datetime.now();
    System.debug('startDateTime = ' + this.startDateTime);
    System.debug('endDateTime = ' + this.endDateTime);
    System.debug('totalCount = ' + this.totalCount);
    System.debug('successCount = ' + this.successCount);
    System.debug('failCount = ' + this.failCount);

    Log.LogWrapper successLog = new Log.LogWrapper();
    successLog.recordTypeId = Schema.getGlobalDescribe()
      .get('Log__c')
      .getDescribe()
      .getRecordTypeInfosByName()
      .get('Automation')
      .getRecordTypeId();
    successLog.className = 'Batch_MinorProjectOpportunity';
    successLog.status = 'Success';
    successLog.relatedObject = 'Opportunity';
    successLog.type = 'Batch';
    successLog.jobId = bc.getJobId();
    successLog.totalCount = this.totalCount;
    successLog.successCount = this.successCount;
    successLog.failureCount = this.failCount;
    successLog.relatedRecordId = this.relatedRecordId;
    successLog.errorMessage = this.errMsg;
    successLog.startTime = this.startDateTime;
    successLog.endTime = this.endDateTime;

    Log.createLog(successLog);
  }

  public void setIsErrorTest(Boolean isErrorTest) {
    this.isErrorTest = isErrorTest;
  }
  public void setTestMode(Integer testMode) {
    this.testMode = testMode;
  }

  class MyCustomException extends Exception {
  }
}
