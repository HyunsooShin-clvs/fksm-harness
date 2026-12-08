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

public with sharing class zz_Clvs_RE_Schedule_Execute implements Schedulable {

    private Date startDate;
    private Date endDate;
    private Boolean isAuto = false;

    public zz_Clvs_RE_Schedule_Execute(Date startDate){
        this.startDate = startDate;    
    }

    public zz_Clvs_RE_Schedule_Execute(Date startDate, Date endDate){
        this.startDate = startDate;
        this.endDate = endDate;
    }


    public zz_Clvs_RE_Schedule_Execute (){
        this.isAuto = true;
    }

    public void execute(SchedulableContext sc) {


        this.startDate = Date.today();
            
        if(this.endDate == null){
            this.endDate = this.startDate.addDays(1);
        }

        if(this.isAuto){
            this.startDate = Date.today();
            this.endDate = this.startDate.addDays(1);
        }
            
        zz_Clvs_RE_CalloutQueable cq = new zz_Clvs_RE_CalloutQueable(this.startDate, this.endDate);
        Id jobID = System.enqueueJob(cq);
        System.debug('JOB ID : ' + jobId);
    }


    /* 
    public void execute(SchedulableContext sc) {

        RememberAccessInfo__c CustomSetupOBJ = RememberAccessInfo__c.getOrgDefaults();
        String convertTargetObjApiName     = CustomSetupOBJ.ConvertTargetObject__c;
        
        // 현재 날짜 가져오기
        // Date today = Date.today();
        if(this.today == null){
            today = Date.today();
        }
        Date tomorrow = today.addDays(1);
        Integer currentPage = 1;

        // DateTime으로 변환하여 문자열 생성
        String startDateTime = DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)).format('yyyy-MM-dd\'T\'HH:mm:ss.SSSXXX', 'Asia/Seoul');
        String endDateTime   = DateTime.newInstance(tomorrow, Time.newInstance(0, 0, 0, 0)).format('yyyy-MM-dd\'T\'HH:mm:ss.SSSXXX', 'Asia/Seoul');

        Integer totalPages = rememberCalloutConvert(startDateTime, endDateTime, convertTargetObjApiName, currentPage);

        for(Integer i=currentPage+1; i<=totalPages; i++){
            zz_Clvs_RE_Card_Controller.performCallout(startDateTime, endDateTime, convertTargetObjApiName, i);
        }
        
        //System.debug('zz_Clvs_RE_Schedule_Execute 실행됨 == ' + startDateTime + '------' + endDateTime);
    }


    public Integer rememberCalloutConvert(String startDateTime, String endDateTime, String convertTargetObjApiName, Integer currentPage){
        zz_Clvs_RE_Model_ResultMsg result = zz_Clvs_RE_Card_Controller.rememberCalloutConvert(startDateTime, endDateTime, convertTargetObjApiName, currentPage);
        return result.totalPages;
    }

    */

}