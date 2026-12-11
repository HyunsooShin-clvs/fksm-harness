public class Que_CaseErpSync implements Queueable, Database.AllowsCallouts {
  private List<Id> caseIds;
  private String flag;
  private Integer retryCount;
  private static final Integer MAX_RETRY = 1;
  private static final String CLASSNAME = 'Que_CaseErpSync';
  private static final String AUTOMATION = Schema.getGlobalDescribe()
    .get('Log__c')
    .getDescribe()
    .getRecordTypeInfosByName()
    .get('Automation')
    .getRecordTypeId();

  public Que_CaseErpSync(List<Id> caseIds, String flag) {
    this(caseIds, flag, 0);
  }

  public Que_CaseErpSync(List<Id> caseIds, String flag, Integer retryCount) {
    this.caseIds = caseIds;
    this.flag = flag;
    this.retryCount = retryCount;
  }

  public void execute(QueueableContext context) {
    List<Id> retryableFailedIds = new List<Id>();
    List<Id> failedIds = new List<Id>();
    Integer lastFailedStatusCode;

    for (Id caseId : caseIds) {
      Map<String, Object> result = Client_Case.requestApi(caseId, flag);

      if (result == null) {
        continue;
      }

      Integer statusCode = (Integer) result.get('statusCode');
      String status = (String) result.get('status');

      if (status == 'error' && statusCode != null) {
        lastFailedStatusCode = statusCode;

        if (statusCode == 401 || statusCode >= 500) {
          retryableFailedIds.add(caseId); // 재시도 대상
        } else {
          failedIds.add(caseId); // 최종 실패 대상 or 재시도X
        }
      }
    }

    if (!retryableFailedIds.isEmpty() && retryCount < MAX_RETRY) {
      // 재시도
      if (!Test.isRunningTest()) {
        System.enqueueJob(
          new Que_CaseErpSync(retryableFailedIds, flag, retryCount + 1)
        );
      }
    } else {
      failedIds.addAll(retryableFailedIds);
    }

    if (failedIds.isEmpty()) {
      return;
    }

    // 삭제 실패 시, 데이터 복원
    if (flag == 'D') {
      List<Database.UndeleteResult> result = Database.undelete(
        failedIds,
        false
      );

      List<Id> successIds = new List<Id>();
      List<String> undeleteFailedIds = new List<String>();

      for (Integer i = 0; i < result.size(); i++) {
        if (result[i].isSuccess()) {
          successIds.add(failedIds[i]);
        } else {
          undeleteFailedIds.add(failedIds[i]);
        }
      }

      if (!successIds.isEmpty()) {
        List<Case> restoredCases = [
          SELECT Id, OwnerId, CaseNumber
          FROM Case
          WHERE Id IN :successIds
          WITH USER_MODE
        ];

        Set<String> recipientIds = new Set<String>();
        List<String> caseIds = new List<String>();
        for (Case c : restoredCases) {
          recipientIds.add(c.OwnerId);
          caseIds.add(c.ID);
        }

        String notificationTypeId = Clvs_Util.getCustomNotificationTypeIdUsingDeveloperName(
          'Common_Notification'
        );
        String targetId = restoredCases.size() == 1
          ? restoredCases[0].Id
          : null;
        String t = '[Repair/AS 알림]';
        String b = 'Repair/AS 삭제에 실패하여 레코드가 복원되었습니다.\n';
        b += '복원된 Repair/AS ID : ' + String.join(caseIds, ', ');

        Clvs_Util.sendCustomNotification(
          notificationTypeId,
          recipientIds,
          targetId,
          t,
          b
        );
      }

      if (!undeleteFailedIds.isEmpty()) {
        Log.LogWrapper undeleteLog = new Log.LogWrapper();
        undeleteLog.recordTypeId = AUTOMATION;
        undeleteLog.type = 'Queueable';
        undeleteLog.className = CLASSNAME;
        undeleteLog.status = 'Error';
        undeleteLog.errorMessage = 'ERP 연동 실패 후 복원(undelete) 실패';
        undeleteLog.relatedObject = 'Case';
        undeleteLog.relatedRecordId = undeleteFailedIds;
        undeleteLog.startTime = Datetime.now();
        Log.createLog(undeleteLog);
      }
    }
  }
}
