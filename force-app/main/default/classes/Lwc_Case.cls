public with sharing class Lwc_Case {
  @AuraEnabled
  public static Map<String, Object> getCaseData(Id caseId) {
    // 품목 관련 정보는 조회 안 함
    try {
      Case c = [
        SELECT
          Req_Type__c,
          Req_Dt__c,
          SalesManager__c,
          Analysys_Dept_Cd2__c,
          Item_Req_Rcpt_Dt__c,
          Item_Req__c,
          Due_Dt__c,
          Pre_OrderProduct__c,
          Pre_So_Seq__c,
          Pre_So_No__c,
          Pre_Dn_Dt__c,
          Report_Due_Dt__c,
          Pre_Job_No__c,
          Pre_Job_Seq__c,
          Delivery_Dt__c,
          Ref_Delivery_Dt__c,
          AccountId,
          Use_Cust__c,
          AssetId,
          Equip_Item_No__c,
          Fluid_Name__c,
          Req_Qty__c,
          Toxidade_Yn__c,
          MSDS__c,
          Inventory_Yn__c,
          Requalification_Test_Yn__c,
          Requalification_Test_Cost__c,
          Report_Yn2__c,
          Repair_Return_Yn__c,
          Photo_Yn__c,
          Sale_Status__c,
          Use_Dt__c,
          Warranty_Flag__c,
          Claim_Type__c,
          Claim_Rcpt_From__c,
          Claim_Issue_Time__c,
          Claim_Serious_Degree__c,
          Claim_Contents__c,
          Claim_Remark__c,
          Cust_Visit_Req__c,
          Trip_Person_Num__c,
          Trip_Day__c,
          Office_Job_Yn__c,
          Trip_Type__c,
          Charge_Yn__c,
          Cust_Tel__c,
          Cust_Dept_Nm__c,
          Cust_Duty__c,
          Cust_Etc_Remark__c,
          Sales_Mgr_Comment__c,
          Sales_Mgr_Comment_Dt__c,
          Sales_Mgr__c,
          OwnerId,
          CopyCRMCustClaimId__c,
          Repair_Req_No__c
        FROM Case
        WHERE Id = :caseId
        WITH USER_MODE
        LIMIT 1
      ];

      List<Case_Remark__c> remarks = [
        SELECT Id, Div__c, Remark__c, OwnerId
        FROM Case_Remark__c
        WHERE Case__c = :caseId
        WITH USER_MODE
        ORDER BY CreatedDate ASC
      ];

      Set<Id> ownerIds = new Set<Id>();
      for (Case_Remark__c r : remarks) {
        if (r.OwnerId != null)
          ownerIds.add(r.OwnerId);
      }

      Map<Id, String> deptByOwner = new Map<Id, String>();
      if (!ownerIds.isEmpty()) {
        for (User u : [
          SELECT Id, Department__c
          FROM User
          WHERE Id IN :ownerIds
          WITH USER_MODE
        ]) {
          deptByOwner.put(u.Id, u.Department__c != null ? u.Department__c : '');
        }
      }

      List<Map<String, Object>> remarkList = new List<Map<String, Object>>();
      for (Case_Remark__c r : remarks) {
        Map<String, Object> row = new Map<String, Object>();
        row.put('id', r.Id);
        row.put('sfId', r.Id);
        row.put('Div__c', r.Div__c);
        row.put('Remark__c', r.Remark__c);
        row.put('CreatedById', r.OwnerId);
        String deptCd = deptByOwner.containsKey(r.OwnerId)
          ? deptByOwner.get(r.OwnerId)
          : '';
        row.put('In_Dept_Cd__c', deptCd);
        row.put('_deptLabel', deptCd);
        remarkList.add(row);
      }

      Map<String, Object> result = new Map<String, Object>();
      result.put('caseRecord', c);
      result.put('remarks', remarkList);
      return result;
    } catch (Exception e) {
      throw new AuraHandledException(
        '케이스 데이터 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  // @AuraEnabled
  // public static Id updateRecord(Id caseId, String dataJson, String remarksJson) {
  //   try {
  //     Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(dataJson);

  //     for (String key : new List<String>(data.keySet())) {
  //       Object val = data.get(key);
  //       if (val instanceof String && String.isBlank((String) val)) {
  //         data.put(key, null);
  //       }
  //     }

  //     Case c = (Case) JSON.deserialize(JSON.serialize(data), Case.class);
  //     c.Id = caseId;
  //     update c;

  //     List<Object> remarkDatas = String.isNotBlank(remarksJson)
  //       ? (List<Object>) JSON.deserializeUntyped(remarksJson)
  //       : new List<Object>();

  //     List<Case_Remark__c> existingRemarks = [
  //               SELECT Id FROM Case_Remark__c WHERE Case__c = :caseId WITH USER_MODE
  //           ];

  //     Set<Id> keepIds = new Set<Id>();
  //     List<Case_Remark__c> toUpsert = new List<Case_Remark__c>();

  //     for (Object rawRow : remarkDatas) {
  //       Map<String, Object> row = (Map<String, Object>) rawRow;
  //       String sfId = (String) row.get('sfId');

  //       Case_Remark__c remark = String.isNotBlank(sfId)
  //         ? new Case_Remark__c(Id = sfId, Case__c = caseId)
  //         : new Case_Remark__c(Case__c = caseId);

  //       remark.Div__c    = (String) row.get('Div__c');
  //       remark.Remark__c = (String) row.get('Remark__c');
  //       String inputter  = (String) row.get('CreatedById');
  //       if (String.isNotBlank(inputter)) remark.OwnerId = inputter;

  //       if (String.isNotBlank(sfId)) keepIds.add(sfId);
  //       toUpsert.add(remark);
  //     }

  //     List<Case_Remark__c> toDelete = new List<Case_Remark__c>();
  //     for (Case_Remark__c existing : existingRemarks) {
  //       if (!keepIds.contains(existing.Id)) toDelete.add(existing);
  //     }

  //     if (!toDelete.isEmpty()) delete toDelete;
  //     if (!toUpsert.isEmpty()) upsert toUpsert;

  //     return caseId;

  //   } catch (AuraHandledException e) {
  //     throw e;
  //   } catch (Exception e) {
  //     throw new AuraHandledException('케이스 수정 중 오류가 발생했습니다: ' + e.getMessage());
  //   }
  // }

  @AuraEnabled
  public static void updateCaseItemFields(
    Id caseId,
    String itemCd,
    String itemNm,
    String saleItemGroup
  ) {
    try {
      Case c = [
        SELECT
          Req_Type__c,
          Req_Dt__c,
          SalesManager__c,
          Analysys_Dept_Cd2__c,
          Item_Req_Rcpt_Dt__c,
          Item_Req__c,
          Due_Dt__c,
          Pre_OrderProduct__c,
          Pre_So_Seq__c,
          Pre_So_No__c,
          Pre_Dn_Dt__c,
          Report_Due_Dt__c,
          Pre_Job_No__c,
          Pre_Job_Seq__c,
          Delivery_Dt__c,
          Ref_Delivery_Dt__c,
          AccountId,
          Use_Cust__c,
          AssetId,
          Item_Cd__c,
          Item_Name__c,
          Sale_Item_Group__c,
          Equip_Item_No__c,
          Fluid_Name__c,
          Req_Qty__c,
          Toxidade_Yn__c,
          MSDS__c,
          Inventory_Yn__c,
          Requalification_Test_Yn__c,
          Requalification_Test_Cost__c,
          Report_Yn2__c,
          Repair_Return_Yn__c,
          Photo_Yn__c,
          Sale_Status__c,
          Use_Dt__c,
          Warranty_Flag__c,
          Claim_Type__c,
          Claim_Rcpt_From__c,
          Claim_Issue_Time__c,
          Claim_Serious_Degree__c,
          Claim_Contents__c,
          Claim_Remark__c,
          Cust_Visit_Req__c,
          Trip_Person_Num__c,
          Trip_Day__c,
          Office_Job_Yn__c,
          Trip_Type__c,
          Charge_Yn__c,
          Cust_Tel__c,
          Cust_Dept_Nm__c,
          Cust_Duty__c,
          Cust_Etc_Remark__c,
          Sales_Mgr_Comment__c,
          Sales_Mgr_Comment_Dt__c,
          Sales_Mgr__c,
          OwnerId,
          CopyCRMCustClaimId__c,
          Repair_Req_No__c
        FROM Case
        WHERE Id = :caseId
        WITH USER_MODE
        LIMIT 1
      ];

      c.Item_Cd__c = itemCd;
      c.Item_Name__c = itemNm;
      c.Sale_Item_Group__c = String.isNotBlank(saleItemGroup)
        ? saleItemGroup
        : null;

      update c;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throw new AuraHandledException(
        '품목 정보 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  @AuraEnabled
  public static Id createRecord(String dataJson, String remarksJson) {
    try {
      Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(
        dataJson
      );

      // 공백 있는 문자열 처리
      for (String key : new List<String>(data.keySet())) {
        Object val = data.get(key);
        if (val instanceof String && String.isBlank((String) val)) {
          data.put(key, null);
        }
      }

      Case c = (Case) JSON.deserialize(JSON.serialize(data), Case.class);
      c.Status = '접수';

      insert c;

      // ── Case_Remark__c 처리 ──────────────────────────────────────────
      List<Object> remarkDatas = String.isNotBlank(remarksJson)
        ? (List<Object>) JSON.deserializeUntyped(remarksJson)
        : new List<Object>();

      List<Case_Remark__c> toInsert = new List<Case_Remark__c>();

      for (Object rawRow : remarkDatas) {
        Map<String, Object> row = (Map<String, Object>) rawRow;

        Case_Remark__c remark = new Case_Remark__c(Case__c = c.Id);
        remark.Div__c = (String) row.get('Div__c');
        remark.Remark__c = (String) row.get('Remark__c');
        String inputter = (String) row.get('CreatedById');
        if (String.isNotBlank(inputter))
          remark.OwnerId = inputter;

        toInsert.add(remark);
      }

      if (!toInsert.isEmpty())
        upsert toInsert;

      return c.Id;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throw new AuraHandledException(
        'AS 요청 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
