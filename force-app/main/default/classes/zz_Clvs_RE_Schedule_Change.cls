/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀    
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

 Copyright 2024. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

public with sharing class zz_Clvs_RE_Schedule_Change {
    public zz_Clvs_RE_Schedule_Change() {}

    public static void scheduleJob() {
        
        RememberAccessInfo__c CustomSetupOBJ = RememberAccessInfo__c.getOrgDefaults();
        String startHour     = CustomSetupOBJ.CalloutStandard__c;
        String intervalHours = CustomSetupOBJ.CalloutTime__c;
        String jobId         = CustomSetupOBJ.scheduleJobId__c;
        Boolean calloutActive = CustomSetupOBJ.CalloutActive__c;

        // 기존에 설정된 스케줄 취소
        if(jobId != null){
            System.abortJob(jobId);
        }
        
        if(calloutActive && startHour != null && intervalHours != null){
            
            String cronExpression = buildCronExpression(startHour, intervalHours);
            
            // 새 스케줄 예약 후 jobId 입력
            String newScheduleJobId = System.schedule('Remember Job Schedule', cronExpression, new zz_Clvs_RE_Schedule_Execute());
            System.debug('스케줄 작업 Id 확인 --- ' + newScheduleJobId);
            CustomSetupOBJ.scheduleJobId__c = newScheduleJobId;

        }else{
            CustomSetupOBJ.scheduleJobId__c = null;
        }

        update CustomSetupOBJ;
    }
    
    
    public static String buildCronExpression(String startHour, String intervalHours) {
        
        if (intervalHours == '0') {
            return '0 0/30 ' + '* * * ?';
        } else if (intervalHours == '24') {
            return '0 0 ' + startHour + ' * * ?';
        } else {
            return '0 0 ' + startHour + '/' + intervalHours + ' * * ?';
        }
    }
    
}


    // private static void abortJob() {
    //     // 기존의 zz_Clvs_RE_Schedule_Execute 스케줄을 검색하여 취소
    //     List<CronTrigger> scheduledJobs = [SELECT Id FROM CronTrigger WHERE JobType = 'ScheduledApex' AND State = 'WAITING' AND CronJobDetail.Name = 'Remember Job Schedule'];
    //     for (CronTrigger job : scheduledJobs) {
    //         System.abortJob(job.Id);
    //     }
    // }