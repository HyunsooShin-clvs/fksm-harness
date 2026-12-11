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
 *파일명: TaskTriggerHandler.cls
 *작성자: CS
 *생성일자: 2025-10-02
 *파일설명: Task Trigger Handler Class
 *주요기능: before insert, before update 처리

 관련항목이 기회인 경우
1) task 생성시
- 프로젝트 필드가 비어있으면 기회의 프로젝트 자동매핑 (기회에 프로젝트 정보가 없으면 매핑되지 않음)
- 관련 거래처가 비어있는 경우 기회의 거래처를 자동 매핑 
2) task 업데이트시
- 관련항목이 바뀐 경우(예: A기회 -> B기회 또는 프로젝트 -> A기회)
- 프로젝트 필드가 비어있으면 기회의 프로젝트 자동매핑 (기회에 프로젝트 정보가 없으면 매핑되지 않음)
- 관련 거래처가 비어있는 경우 기회의 거래처를 자동 매핑

 *****************************************/
public with sharing class TaskTriggerHandler extends TriggerHandler {
  private Map<Id, Task> newMap;
  private Map<Id, Task> oldMap;
  private List<Task> newList;
  private List<Task> oldList;

  public TaskTriggerHandler() {
    this.newMap = (Map<Id, Task>) Trigger.newMap;
    this.oldMap = (Map<Id, Task>) Trigger.oldMap;
    this.newList = (List<Task>) Trigger.new;
    this.oldList = (List<Task>) Trigger.old;
  }

  public override void beforeInsert() {
    applyWhatIdMappings(this.newList);
  }

  public override void beforeUpdate() {
    List<Task> changedTasks = new List<Task>();
    for (Task newTask : this.newList) {
      Task oldTask = this.oldMap.get(newTask.Id);
      if (newTask.WhatId != null && newTask.WhatId != oldTask.WhatId) {
        changedTasks.add(newTask);
      }
    }
    applyWhatIdMappings(changedTasks);
  }

  // 관련거래처 맵핑 로직
  private void applyWhatIdMappings(List<Task> tasks) {
    Map<Id, String> whatIdToApiName = new Map<Id, String>();
    Set<Id> accountIds = new Set<Id>();
    Set<Id> opportunityIds = new Set<Id>();
    Set<Id> quoteIds = new Set<Id>();
    Set<Id> projectIds = new Set<Id>();
    Set<Id> packageIds = new Set<Id>();
    Set<Id> assetIds = new Set<Id>();
    Set<Id> caseIds = new Set<Id>();

    for (Task t : tasks) {
      if (t.WhatId == null)
        continue;
      if (!whatIdToApiName.containsKey(t.WhatId)) {
        Map<String, Object> info = Clvs_Util.getSObjectInfoMapByRecordId(
          t.WhatId
        );
        whatIdToApiName.put(t.WhatId, (String) info.get('apiName'));
      }
      String apiName = whatIdToApiName.get(t.WhatId);
      if (apiName == 'Account')
        accountIds.add(t.WhatId);
      else if (apiName == 'Opportunity')
        opportunityIds.add(t.WhatId);
      else if (apiName == 'Quote')
        quoteIds.add(t.WhatId);
      else if (apiName == 'Project__c')
        projectIds.add(t.WhatId);
      else if (apiName == 'Package__c')
        packageIds.add(t.WhatId);
      else if (apiName == 'Asset')
        assetIds.add(t.WhatId);
      else if (apiName == 'Case')
        caseIds.add(t.WhatId);
    }

    Map<Id, Account> accountMap = accountIds.isEmpty()
      ? new Map<Id, Account>()
      : new Map<Id, Account>(
          [SELECT Id FROM Account WHERE Id IN :accountIds WITH USER_MODE]
        );
    Map<Id, Opportunity> opportunityMap = opportunityIds.isEmpty()
      ? new Map<Id, Opportunity>()
      : new Map<Id, Opportunity>(
          [
            SELECT Id, Project__c, AccountId
            FROM Opportunity
            WHERE Id IN :opportunityIds
            WITH USER_MODE
          ]
        );
    Map<Id, Quote> quoteMap = quoteIds.isEmpty()
      ? new Map<Id, Quote>()
      : new Map<Id, Quote>(
          [
            SELECT Id, Project__c, AccountId
            FROM Quote
            WHERE Id IN :quoteIds
            WITH USER_MODE
          ]
        );
    Map<Id, Project__c> projectMap = projectIds.isEmpty()
      ? new Map<Id, Project__c>()
      : new Map<Id, Project__c>(
          [
            SELECT Id, Use_Cust__c
            FROM Project__c
            WHERE Id IN :projectIds
            WITH USER_MODE
          ]
        );
    Map<Id, Package__c> packageMap = packageIds.isEmpty()
      ? new Map<Id, Package__c>()
      : new Map<Id, Package__c>(
          [
            SELECT Id, Project__c, EPC__c
            FROM Package__c
            WHERE Id IN :packageIds
            WITH USER_MODE
          ]
        );
    Map<Id, Asset> assetMap = assetIds.isEmpty()
      ? new Map<Id, Asset>()
      : new Map<Id, Asset>(
          [SELECT Id, AccountId FROM Asset WHERE Id IN :assetIds WITH USER_MODE]
        );
    Map<Id, Case> caseMap = caseIds.isEmpty()
      ? new Map<Id, Case>()
      : new Map<Id, Case>(
          [SELECT Id, AccountId FROM Case WHERE Id IN :caseIds WITH USER_MODE]
        );

    for (Task t : tasks) {
      if (t.WhatId == null)
        continue;
      String apiName = whatIdToApiName.get(t.WhatId);

      if (apiName == 'Account' && accountMap.containsKey(t.WhatId)) {
        if (t.Related_Account__c == null)
          t.Related_Account__c = accountMap.get(t.WhatId).Id;
      } else if (
        apiName == 'Opportunity' && opportunityMap.containsKey(t.WhatId)
      ) {
        Opportunity opp = opportunityMap.get(t.WhatId);
        if (t.Project__c == null)
          t.Project__c = opp.Project__c;
        if (t.Related_Account__c == null)
          t.Related_Account__c = opp.AccountId;
      } else if (apiName == 'Quote' && quoteMap.containsKey(t.WhatId)) {
        Quote qt = quoteMap.get(t.WhatId);
        if (t.Project__c == null)
          t.Project__c = qt.Project__c;
        if (t.Related_Account__c == null)
          t.Related_Account__c = qt.AccountId;
      } else if (apiName == 'Project__c' && projectMap.containsKey(t.WhatId)) {
        Project__c proj = projectMap.get(t.WhatId);
        if (t.Project__c == null)
          t.Project__c = proj.Id;
        if (t.Related_Account__c == null)
          t.Related_Account__c = proj.Use_Cust__c;
      } else if (apiName == 'Package__c' && packageMap.containsKey(t.WhatId)) {
        Package__c pkg = packageMap.get(t.WhatId);
        if (t.Project__c == null)
          t.Project__c = pkg.Project__c;
        if (t.Related_Account__c == null)
          t.Related_Account__c = pkg.EPC__c;
      } else if (apiName == 'Asset' && assetMap.containsKey(t.WhatId)) {
        if (t.Related_Account__c == null)
          t.Related_Account__c = assetMap.get(t.WhatId).AccountId;
      } else if (apiName == 'Case' && caseMap.containsKey(t.WhatId)) {
        if (t.Related_Account__c == null)
          t.Related_Account__c = caseMap.get(t.WhatId).AccountId;
      }
    }
  }
}
