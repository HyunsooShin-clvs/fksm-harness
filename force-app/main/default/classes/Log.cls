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

*파일명: Log.cls
*작성자: HS
*생성일자: 2025-07-03
*파일설명: Log를 생성하는 클래스
*주요기능: 
            1. 유형별로 Log를 생성 (Outbound API / Inbound API / Automation)
            2. LogWrapper Class에 선언된 변수들에 값을 담아서 사용하세요.
            3. 각 변수의 타입은 아래 주석으로 처리된 내용을 확인하세요.
            4. Log 생성 시, 유형에 따라 레코드 유형 Id값을 전달해주세요.
            5. Log 개체 레코드 유형
                - Outbound API
                - Inbound API
                - Automation : Batch / Queueable / Trigger / Flow와 같은 자동화 유형에 대한 Log를 기록

*수정일자 : 
*수정자 : 
*수정사항: 

========================================================================
*/
public with sharing class Log {
  
    public class LogWrapper {
                                                // 필드명                유형           값        
        public String recordTypeId;             // 레코드유형             텍스트         Outbound API / Inbound API / Automation
        public String method;                   // Method               선택목록        GET / POST / PUT / PATCH / DELETE
        public String status;                   // Status               선택목록        Success / In Progress / Error
        public String statusCode;               // Status Code          텍스트
        public String endpoint;                 // Endpoint             텍스트
        public String requestBody;              // Request Body         긴 텍스트 영역
        public Datetime requestTime;            // Request Time         날짜/시간
        public String responseBody;             // Response Body        긴 텍스트 영역
        public Datetime responseTime;           // Response Time        날짜/시간
        public String relatedObject;            // Related Object       텍스트
        public List<String> relatedRecordId;    // Related RecordId     긴 텍스트 영역
        public String exceptionMessage;         // Exception Message    긴 텍스트 영역
        public List<String> externalKey;        // External Key         긴 텍스트 영역
        public String type;                     // Type                 선택목록        Batch / Queueable / Flow / Trigger
        public String className;                // Class Name           텍스트
        public String jobId;                    // Job Id               텍스트
        public Datetime startTime;              // Start Time           날짜/시간
        public Datetime endTime;                // End Time             날짜/시간
        public Integer totalCount;              // Total Count          숫자
        public Integer successCount;            // Success Count        숫자
        public Integer failureCount;            // Failure Count        숫자
        public String errorMessage;             // Error Message        긴 텍스트 영역

    }

    public static void createLog(LogWrapper wrapper) {
        
        try {
            Log__c log = new Log__c();
            log.RecordTypeId = wrapper.recordTypeId;
            log.Method__c = wrapper.method;
            log.Status__c = wrapper.status;
            log.StatusCode__c = wrapper.statusCode;
            log.Endpoint__c = wrapper.endpoint;
            log.RequestBody__c = wrapper.requestBody;
            log.RequestTime__c = wrapper.requestTime;
            log.ResponseBody__c = wrapper.responseBody;
            log.ResponseTime__c = wrapper.responseTime;
            log.ExceptionMessage__c = wrapper.exceptionMessage;
            log.RelatedRecordId__c = String.valueOf(wrapper.relatedRecordId);
            log.RelatedObject__c = wrapper.relatedObject;
            log.ExternalKey__c = String.valueOf(wrapper.externalKey);
            log.ErrorMessage__c = wrapper.errorMessage;
            log.Type__c = wrapper.type;
            log.ClassName__c = wrapper.className;
            log.JobId__c = wrapper.jobId;
            log.startTime__c = wrapper.startTime;
            log.endTime__c = wrapper.endTime;
            log.TotalCount__c = wrapper.totalCount;
            log.SuccessCount__c = wrapper.successCount;
            log.FailureCount__c = wrapper.failureCount;

            insert log;
        } catch(Exception e) {
            System.debug(e);
        }
    }
}