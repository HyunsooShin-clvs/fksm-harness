trigger Tri_Project on Project__c(after insert, after update) {
  if (TriggerHelper_Project.isAfterUpdateRunning) {
    // System.debug('----isAfterUpdateRunning----' + TriggerHelper_Project.isAfterUpdateRunning);
    // System.debug('----Project__c Trigger Start----');
    // // 프로젝트 등록 요청 API 호출
    new TriggerHandler_Project().run();
    // System.debug('----Project__c Trigger End----');
  }
}
