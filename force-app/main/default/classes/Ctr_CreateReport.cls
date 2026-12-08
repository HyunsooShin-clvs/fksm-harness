public with sharing class Ctr_CreateReport {

    public class Request {
        @InvocableVariable(required=true)
        public Date baseDate;
    }

    @InvocableMethod(label='일일보고 생성' description='일일보고 생성')
    public static void createReport(List<Request> requests) {

        Request req = requests[0];
        System.debug('----reqBaseDate=' + req.baseDate);       

        // Id, 역할 이름, 관련항목 이름, 활동내용
        List<Task> tasks = [
            SELECT Id, OwnerId, What.Name, Report__c
            FROM Task
            WHERE Is_DailyReport__c = true
                AND DAY_ONLY(CompletedDateTime) = :req.baseDate
                AND Status = 'Completed'
                AND Owner.Type = 'User'
        ];

        System.debug('----tasks start----');
        for(Task t : tasks) {
            System.debug('----Id='+t.Id+','+'Department__c'+t.OwnerId+','+'WhatName'+t.What.Name+','+'Report__c'+t.Report__c);
        }
        System.debug('----tasks end----');

        Set<Id> ownerIds = new Set<Id>();
        for(Task t : tasks) {
            ownerIds.add(t.OwnerId);
        }

        Map<Id, User> userMap = new Map<Id, User>(
            [SELECT Id, Department__c
             FROM User
             WHERE Id IN :ownerIds]
        );

        Map<String, List<Task>> userRoleAndTasksMap = new Map<String, List<Task>>();
        for (Task t : tasks) {
            User ownerUser = userMap.get(t.OwnerId);
            String deptApi = ownerUser.Department__c;

            if (!userRoleAndTasksMap.containsKey(deptApi)) {
                userRoleAndTasksMap.put(deptApi, new List<Task>());
            }
            userRoleAndTasksMap.get(deptApi).add(t);
        }
      
        List<String> reportLines = new List<String>();

        // 사용자 부서 api명-레이블명 매핑
        List<Schema.PicklistEntry> picklistEntries = Schema.SObjectType.User.fields.Department__c.getPicklistValues();
        Map<String, String> deptApiToLabelMap = new Map<String, String>();
        for (Schema.PicklistEntry entry : picklistEntries) {
            deptApiToLabelMap.put(entry.getValue(), entry.getLabel());
        }

        for (String userRole : userRoleAndTasksMap.keySet()) {
            reportLines.add('<span style="color:#0083fd;">■ ' + deptApiToLabelMap.get(userRole) + '</span>');

            // 관련 항목 이름 오름차순 정렬
            List<Task> taskList = userRoleAndTasksMap.get(userRole);
            WhatNameCompare whatNameCompare = new WhatNameCompare();
            taskList.sort(whatNameCompare);
            
            for (Task t : taskList) {
                String line = '';

                if (t.What.Name != null) {
                    line += '[' + t.What.Name + '] : ';
                }

                if (String.isNotBlank(t.Report__c)) {
                    line += t.Report__c;
                }

                reportLines.add(line);
            }
        }   

        String finalText = String.join(reportLines, '<br>');
        System.debug('-----finalText='+finalText);
        Report__c rpt = new Report__c();
        rpt.Activity_Detail__c = finalText;
        rpt.Date__c = req.baseDate;
        rpt.Report_Type__c = '일일보고';

        insert rpt;
    }

    public class WhatNameCompare implements Comparator<Task> {
        public Integer compare(Task t1, Task t2) {
            if(t1?.What.Name == null && t2?.What.Name == null) {
                return 0;
            } else if(t1?.What.Name == null) { 
                return -1; 
            } else if(t2?.What.Name == null) {
                return 1;
            }        
            return t1.What.Name.compareTo(t2.What.Name);
        }
    }
}