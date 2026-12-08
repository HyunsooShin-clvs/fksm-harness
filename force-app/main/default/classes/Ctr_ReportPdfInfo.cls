public with sharing class Ctr_ReportPdfInfo {

    public String recordId { get; set; }                 // 보고 ID
    public String reportDate { get; set; }               // 작성일자
    public String reportDatePlusOne { get; set; }               // 작성일자 + 1
    public String activityDetail { get; set; }           // 금일 실시 사항
    public String scheduledActivityDetail { get; set; }  // ???예정 사항
    public String escalationReport { get; set; }         // Escalation Report
    public String other { get; set; }                    // 그 외 기타

    public Ctr_ReportPdfInfo() {
        // URL 파라미터에서 id 가져오기
        recordId = ApexPages.currentPage().getParameters().get('id');

        System.debug('----recordId: ' + recordId);

        if (recordId != null) {

            // 보고일자 (-> 작성일자)
            // 진행사항 (-> 금일 실시 사항)
            // 진행 예정 사항 (-> ???예정 사항)
            // Escalation Report
            // 기타 사항 (-> 그 외 기타) 
            Report__c rpt = [
                SELECT 
                    Date__c, 
                    Activity_Detail__c, 
                    Scheduled_Activity_Detail__c, 
                    Escalation_Report__c, 
                    Other__c
                FROM Report__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            
            reportDate = rpt.Date__c.format();

            Date plusOneDate = rpt.Date__c.addDays(1);
            DateTime plusOneDateTime = (DateTime) plusOneDate;
            String dayOfWeek = plusOneDateTime.format('E');
            if (dayOfWeek == 'Sat') { // 토요일
                plusOneDate = plusOneDate.addDays(2);
            } else if (dayOfWeek == 'Sun') { // 일요일
                plusOneDate = plusOneDate.addDays(1);
            }
            String month = String.valueOf(plusOneDate.month());
            String day = String.valueOf(plusOneDate.day());
            if (month.length() == 1) month = '0' + month;
            if (day.length() == 1) day = '0' + day;
            reportDatePlusOne = month + '/' + day;

            activityDetail = rpt.Activity_Detail__c;
            scheduledActivityDetail = rpt.Scheduled_Activity_Detail__c;
            escalationReport = rpt.Escalation_Report__c;
            other = rpt.Other__c;
        }

    }
}