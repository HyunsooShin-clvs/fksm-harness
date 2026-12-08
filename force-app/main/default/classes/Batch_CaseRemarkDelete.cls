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
 *파일명: Batch_CaseRemarkDelete
 *작성자: jhahn
 *생성일자: 2026-06-19
 *파일설명: 고아 Case_Remark__c 삭제 Batch
 *주요기능: Case가 삭제된 경우, 해당 Case에 연결된 고아 Case_Remark__c 레코드 삭제

 *수정일자 :
 *수정자 :
 *수정사항:
 ***********************************************************************/
global with sharing class Batch_CaseRemarkDelete implements Database.Batchable<sObject>, Database.Stateful {
    
    private Datetime startTime;
    private DateTime endTime;
    private Integer totalCount;
    private Integer successCount;
    private Integer failCount;
    private List<String> relatedRecordId;
    private String errorMessage;
    
    private static final String RECORDTYPEID = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Automation').getRecordTypeId();
    private static final String CLASSNAME = 'Batch_CaseRemarkDelete';
    private static final String LOGTYPE = 'Batch';
    private static final String RELATEDOBJECT = 'Case_Remark__c';
    
    global database.querylocator start(Database.BatchableContext bc) {
        this.startTime = Datetime.now();
        this.totalCount = 0;
        this.successCount = 0;
        this.failCount = 0;
        this.relatedRecordId = new List<String>();
        
        return Database.getQueryLocator([
            SELECT Id, Case__c
            FROM Case_Remark__c
            WHERE Case__c = null
        ]);
    }
    
    global void execute(Database.BatchableContext bc, List<Case_Remark__c> remarks) {
        this.totalCount += remarks.size();
        
        try {
            
            List<Database.DeleteResult> results = Database.delete(remarks, false);
            for (Database.DeleteResult dr : results) {
                if (dr.isSuccess()) {
                    this.relatedRecordId.add(dr.getId());
                    this.successCount++;
                } else {
                    Database.Error error = dr.getErrors()[0];
                    String errMsg = dr.getId() + ' : ' + error.getStatusCode() + ' / ' + error.getMessage();
                    this.errorMessage = (this.errorMessage != null ? this.errorMessage : '') + errMsg + '\n';
                    this.failCount++;
                }
            }
            
        } catch (Exception e) {
            Log.LogWrapper exceptionLog = new Log.LogWrapper();
            exceptionLog.recordTypeId = RECORDTYPEID;
            exceptionLog.className = CLASSNAME;
            exceptionLog.type = LOGTYPE;
            exceptionLog.status = 'Error';
            exceptionLog.relatedObject = RELATEDOBJECT;
            exceptionLog.errorMessage = 'Case Remark 삭제 오류';
            exceptionLog.exceptionMessage = e.getMessage();
            exceptionLog.startTime = Datetime.now();
            Log.createLog(exceptionLog);
        }
    }
    
    global void finish(Database.BatchableContext bc) {
        this.endTime = Datetime.now();
        
        Log.LogWrapper successLog = new Log.LogWrapper();
        successLog.recordTypeId = RECORDTYPEID;
        successLog.className = CLASSNAME;
        successLog.status = this.failCount > 0 ? 'Error' : 'Success';
        successLog.relatedObject = RELATEDOBJECT;
        successLog.type = LOGTYPE;
        successLog.jobId = bc.getJobId();
        successLog.totalCount = this.totalCount;
        successLog.successCount = this.successCount;
        successLog.failureCount = this.failCount;
        successLog.relatedRecordId = this.relatedRecordId;
        successLog.errorMessage = this.errorMessage;
        successLog.startTime = this.startTime;
        successLog.endTime = this.endTime;
        Log.createLog(successLog);
    }
}