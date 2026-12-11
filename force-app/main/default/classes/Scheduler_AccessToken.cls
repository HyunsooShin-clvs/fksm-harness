public with sharing class Scheduler_AccessToken implements Schedulable {
  //10시간마다 재발급 요청
  public void execute(SchedulableContext context) {
    System.enqueueJob(new Ctr_GetAccessToken());
  }
}
