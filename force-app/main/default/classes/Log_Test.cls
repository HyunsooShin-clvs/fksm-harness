@isTest
public with sharing class Log_Test {

    public static final String RECORDTYPEID = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Outbound API').getRecordTypeId();

    @isTest
    public static void getLogTest() {

        Log.LogWrapper wp = new Log.LogWrapper();
        wp.recordTypeId = RECORDTYPEID;
        wp.method = 'POST';
        wp.status = 'Success';
        wp.statusCode = '200';
        wp.endpoint = '/test/';
        wp.requestBody = 'test';
        wp.requestTime = Datetime.now();
        wp.responseBody = 'test';
        wp.responseTime = Datetime.now();
        wp.relatedObject = 'test';
        wp.relatedRecordId = new List<String>{'test','test'};
        wp.exceptionMessage = 'test';
        wp.externalKey = new List<String>{'test'};
        wp.type = 'Batch';
        wp.className = 'test';
        wp.jobId = 'test';
        wp.startTime = Datetime.now();
        wp.endTime = Datetime.now();
        wp.totalCount = 1;
        wp.successCount = 1;
        wp.failureCount = 1;
        wp.errorMessage = 'test';

        Log.createLog(wp);
    }
}