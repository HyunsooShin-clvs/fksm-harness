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
*파일명: Sch_MinorProjectOpportunityScheduler.cls
*작성자: CS
*생성일자: 2025-10-21
*파일설명: 마감기한이 경과한 Minor 프로젝트의 기회 자동마감 처리 스케줄러

*****************************************/
global class Sch_MinorProjectOpportunityScheduler implements Schedulable{
    public Sch_MinorProjectOpportunityScheduler() {

    }

    global void execute(SchedulableContext sc){

        Database.executeBatch(new Batch_MinorProjectOpportunity(),100);

    }

}