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

/**********************************************************************
*파일명: TriggerHandler_Package
*작성자: hsshin
*생성일자: 2025-10-02
*파일설명: 패키지 단계 변경 자동화 Trigger
*주요기능: 패키지의 단계가 변경될 때


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
public with sharing class TriggerHandler_Package extends TriggerHandler {
  public static Boolean isPackageTriggerRunning = false;
  public static final String FIRSTFIT = Clvs_Util.getRecordTypeLabelValueMap(
      'Opportunity'
    )
    .get('First_Fit');

  private List<Package__c> newList;
  private Map<Id, Package__c> oldMap;

  public TriggerHandler_Package() {
    this.newList = (List<Package__c>) Trigger.new;
    this.oldMap = (Map<Id, Package__c>) Trigger.oldMap;
  }

  public override void afterUpdate() {
    if (isPackageTriggerRunning)
      return;
    isPackageTriggerRunning = true;

    List<Opportunity> liUpdateOpportunity = new List<Opportunity>();

    try {
      for (Package__c pkg : newList) {
        Package__c oldPkg = oldMap.get(pkg.Id);

        if (pkg.Type__c == 'EPC Bidding') {
          if (pkg.Stage__c == '수주성공' && oldPkg.Stage__c != '수주성공') {
            for (Opportunity opp : [
              SELECT
                Id,
                StageName,
                CloseType__c,
                Other_Exception__c,
                Reason_Fail__c
              FROM Opportunity
              WHERE
                Package__c = :pkg.Id
                AND Type = '프로젝트_예산용'
                AND RecordTYpeId = :FIRSTFIT
            ]) {
              if (opp.StageName != '수주') {
                opp.StageName = '수주';
                opp.CloseType__c = 'OEM 전환';
                opp.Other_Exception__c = '';
                opp.Reason_Fail__c = '';
                liUpdateOpportunity.add(opp);
              }
            }
          } else if (
            pkg.Stage__c == '수주실패' &&
            oldPkg.Stage__c != '수주실패'
          ) {
            for (Opportunity opp : [
              SELECT
                Id,
                StageName,
                CloseType__c,
                Other_Exception__c,
                Reason_Success__c
              FROM Opportunity
              WHERE
                Package__c = :pkg.Id
                AND Type = '프로젝트_예산용'
                AND RecordTYpeId = :FIRSTFIT
            ]) {
              if (opp.StageName != '수주실패') {
                opp.StageName = '수주실패';
                opp.CloseType__c = 'EPC 수주실패';
                opp.Other_Exception__c = '';
                opp.Reason_Success__c = '';
                liUpdateOpportunity.add(opp);
              }
            }
          }
        } else if (pkg.Type__c == 'OEM Bidding') {
          if (pkg.Stage__c == '수주성공' && oldPkg.Stage__c != '수주성공') {
            for (Opportunity opp : [
              SELECT
                Id,
                StageName,
                CloseType__c,
                Other_Exception__c,
                Reason_Fail__c
              FROM Opportunity
              WHERE
                Package__c = :pkg.Id
                AND Type = '프로젝트_구매용'
                AND RecordTYpeId = :FIRSTFIT
            ]) {
              if (opp.StageName != '수주') {
                opp.StageName = '수주';
                opp.CloseType__c = '우회수주';
                opp.Other_Exception__c = '';
                opp.Reason_Fail__c = '';
                liUpdateOpportunity.add(opp);
              }
            }
          } else if (
            pkg.Stage__c == '수주실패' &&
            oldPkg.Stage__c != '수주실패'
          ) {
            for (Opportunity opp : [
              SELECT
                Id,
                StageName,
                CloseType__c,
                Other_Exception__c,
                Reason_Success__c
              FROM Opportunity
              WHERE
                Package__c = :pkg.Id
                AND Type = '프로젝트_구매용'
                AND RecordTYpeId = :FIRSTFIT
            ]) {
              if (opp.StageName != '수주실패') {
                opp.StageName = '수주실패';
                opp.CloseType__c = 'OEM 수주실패';
                opp.Other_Exception__c = '';
                opp.Reason_Success__c = '';
                liUpdateOpportunity.add(opp);
              }
            }
          }
        }
      }

      if (!liUpdateOpportunity.isEmpty())
        update liUpdateOpportunity;
      isPackageTriggerRunning = false;
    } catch (DmlException de) {
      System.debug('!!!Catch DmlException');
      for (Package__c pkg : newList) {
        pkg.addError(de.getDmlMessage(0));
      }
    } catch (Exception e) {
      System.debug('!!!Catch Exception');
      for (Package__c pkg : newList) {
        pkg.addError(e.getMessage());
      }
    }
  }
}
