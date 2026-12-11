public with sharing class Ctr_DuplicateRecord {
  @AuraEnabled(cacheable=true)
  public static Map<String, Object> getOpportunity(Id recordId) {
    System.debug('=== getOpportunity Start ===');
    System.debug('recrodId === ' + recordId);

    try {
      Quote qte = [
        SELECT
          Id,
          Name,
          Quote_Received_Date__c,
          Adj_Deliv_Dt__c,
          Req_Deliv_Dt__c,
          Opportunity.Name,
          Opportunity.StageName,
          Opportunity.CloseDate,
          Opportunity.AccountId
        FROM Quote
        WHERE Id = :recordId
      ];

      return new Map<String, Object>{
        'Name' => qte.Opportunity.Name,
        'AccountId' => qte.Opportunity.AccountId,
        'StageName' => qte.Opportunity.StageName,
        'CloseDate' => qte.Opportunity.CloseDate,
        'QuoteName' => qte.Name,
        'Quote_Received_Date__c' => qte.Quote_Received_Date__c,
        'Adj_Deliv_Dt__c' => qte.Adj_Deliv_Dt__c,
        'Req_Deliv_Dt__c' => qte.Req_Deliv_Dt__c
      };
    } catch (Exception e) {
      throw new AuraHandledException(e.getMessage());
    }
  }

  @AuraEnabled
  public static Map<String, String> duplicateOpportunityAndQuote(Object data) {
    System.debug('=== duplicateOpportunityAndQuote Start ===');
    System.debug('data === ' + data);

    String quoteReqRecordTypeId = Clvs_Util.getRecordTypeLabelValueMap('Quote')
      .get('Quote_Req');

    try {
      Map<Object, Object> mData = (Map<Object, Object>) data;
      String recordId = String.valueOf(mData.get('Id'));

      /* 현재 레코드 조회 */
      Quote qte = [
        SELECT
          RecordTypeId,
          App_Man_Id__c,
          Application_Expected_Completion_Date__c,
          App_Done_Dt__c,
          App_Req_Dt__c,
          App_Req_Yn__c,
          App_Recv_Dt__c,
          Epc_Cust__c,
          GTEC_Request__c,
          Lead_Time__c,
          CurrencyIsoCode,
          Title__c,
          Quote_Received_Date__c,
          Est_Reg_No__c,
          Est_Reg_Dt__c,
          Pay_Con__c,
          IsReqCancel__c,
          Account_Contact_Owner__c,
          OpportunityId,
          Delivery_Address__c,
          Deliv_Status__c,
          Deliv_Term__c,
          Deliv_Term_Unit__c,
          Payment_Condition__c,
          Est_Reg_No_Rev__c,
          Expire_Term__c,
          Expire_Term_Unit__c,
          Specification_Submission_Date__c,
          Co_Cd__c,
          Internal_Remarks__c,
          External_Remarks__c,
          Use_Cust__c,
          Status,
          Description,
          Approver__c,
          Lang__c,
          Sales_Requested_Delivery_Date__c,
          Req_Deliv_Dt__c,
          Est_Type__c,
          Est_Equip_Type__c,
          Est_Reg_No_Suffix__c,
          Adj_Deliv_Dt__c,
          Last_Applied_Exchange_Rate__c,
          Last_Applied_Currency_Type__c,
          Last_Exchange_Rate_Date__c,
          Est_Reg_No_Pkg__c,
          Project__c,
          Currency__c,
          Exch_Rate__c,
          Exch_Dt__c,
          Pricebook2Id,
          OwnerId,
          FKSM_Request_No__c,
          GTEC_Request_Date__c,
          GTEC_Request_Due_Date__c,
          GTEC_Adjusted_Delivery_Date__c,
          GTEC_First_Quotation_Receipt_Date__c,
          GTEC_Final_Quotation_Receipt_Date__c,
          Re_Review_Required__c,
          Job_Type__c,
          Review_Remarks__c,
          (
            SELECT
              SortOrder,
              API_Plan__c,
              DE_NDE__c,
              Equipment_Item_No__c,
              Equipment_Item_No_Text__c,
              Item_No_SurveySheet__c,
              Lead_Time__c,
              List_Price__c,
              List_Price_Foreign__c,
              List_Price_Total__c,
              List_Price_Total_Foreign__c,
              Currency_List_Price__c,
              List_Price_API__c,
              Price_Type__c,
              Reference_Flag__c,
              Ref_Level__c,
              Repair_No__c,
              Case__c,
              QuoteId,
              Cust_Item_No__c,
              Total_Price__c,
              Total_Price_Foreign__c,
              Base_Cost__c,
              Base_Date__c,
              Std_Dir_Cost__c, // REQ-SAL-002: 표준원가 복제
              Std_Product_Cost__c,
              Std_Cost_Date__c,
              Unit_Price__c,
              Unit_Price_Foreign__c,
              Price_Ku__c,
              Est_Unit__c,
              DWG_Rev__c,
              DWG_Sheet_No__c,
              DWG_No__c,
              Remark__c,
              Quantity__c,
              Quantity,
              EXP_Delivery__c,
              Cost__c,
              Total_Cost__c,
              Product__c,
              Service__c,
              Equipment_Quantity__c,
              Equipment_Type__c,
              Material_Change_Face__c,
              Material_Change_Metal__c,
              Material_Change_Oring__c,
              ListPrice,
              System_ProductName__c,
              Previous_Price__c,
              Direct_Cost__c,
              Direct_Cost_Total__c,
              Ref_BOM__c,
              Reference_No__c,
              Sales_Price__c,
              UnitPrice,
              Product2Id,
              Product_Name__c,
              Product_Code__c,
              PricebookEntryId,
              Reference_Level__c,
              (
                SELECT
                  Id,
                  Dwg_Ref__c,
                  Total_Price__c,
                  Total_Price_Foreign__c,
                  Unit_Price__c,
                  Unit_Price_Foreign__c,
                  Unit__c,
                  Remarks__c,
                  OwnerId,
                  Quantity__c,
                  Sort_Order__c,
                  Detail_Name__c,
                  Detail_Product_Code__c,
                  CurrencyIsoCode
                FROM QuoteLineDetail__r
              )
            FROM QuoteLineItems
          )
        FROM Quote
        WHERE Id = :recordId
      ];

      /* 기회 복제 */
      Opportunity opp = [
        SELECT
          Name,
          EPC__c,
          AccountId,
          Forecast_Status__c,
          Quotation_Request_Date__c,
          Quotation_Submission_Date__c,
          Competitor__c,
          Competitor_ETC_Detail__c,
          C_Seal_Status__c,
          C_Seal_DateTime__c,
          Other_Exception__c,
          StageName,
          CloseType__c,
          CloseDate,
          Use_Cust__c,
          RecordTypeId,
          Reason_Detail__c,
          Description,
          Probability,
          Reason_Success__c,
          Reason_Fail__c,
          Expected_CloseDate__c,
          Type,
          ForecastCategoryName,
          Amount,
          Equipment_Type__c,
          Pricebook2Id,
          Package__c,
          Project__c,
          Project_Stage__c,
          CurrencyIsoCode,
          OwnerId,
          (
            SELECT
              Id,
              PricebookEntryId,
              API_Plan__c,
              DE_NDE__c,
              Equipment_Item_No__c,
              Equipment_Item_No_Text__c,
              Item_No_SurveySheet__c,
              Lead_Time__c,
              List_Price__c,
              List_Price_Foreign__c,
              List_Price_Total__c,
              List_Price_Total_Foreign__c,
              Currency_List_Price__c,
              Repair_No__c,
              Case__c,
              Total_Price__c,
              Total_Price_Foreign__c,
              UnitPrice,
              Unit_Price__c,
              Unit_Price_Foreign__c,
              Name,
              DWG_Sheet_No__c,
              DWG_No__c,
              Description,
              Quantity__c,
              Quantity,
              Cost__c,
              Total_Cost__c,
              Product__c,
              Service__c,
              Equipment_Quantity__c,
              Equipment_Type__c,
              System_ProductName__c,
              Direct_Cost__c,
              Direct_Cost_Total__c,
              Reference_No__c,
              Product2Id,
              Product_Name__c,
              Product_Code__c,
              Reference_Level__c,
              (
                SELECT
                  Id,
                  Dwg_Ref__c,
                  Total_Price__c,
                  Total_Price_Foreign__c,
                  Unit_Price__c,
                  Unit_Price_Foreign__c,
                  Unit__c,
                  Remarks__c,
                  Quantity__c,
                  Sort_Order__c,
                  Detail_Name__c,
                  Detail_Product_Code__c,
                  CurrencyIsoCode,
                  Name
                FROM OpportunityLineDetail__r
              )
            FROM OpportunityLineItems
          )
        FROM Opportunity
        WHERE Id = :qte.OpportunityId
      ];

      Opportunity newOpp = opp.clone(false, false, false, false);
      newOpp.Name = String.valueOf(mData.get('Name'));
      newOpp.AccountId = String.valueOf(mData.get('AccountId'));
      newOpp.StageName = String.valueOf(mData.get('StageName'));
      newOpp.CloseDate = Date.valueOf(String.valueOf(mData.get('CloseDate')));
      newOpp.Quotation_Submission_Date__c = null;
      insert newOpp;
      System.debug('newOpp === ' + newOpp);
      System.debug('newOpp.Pricebook2Id === ' + newOpp.Pricebook2Id);
      System.debug('newOpp.CurrencyIsoCode === ' + newOpp.CurrencyIsoCode);

      /* 기회제품 복제 */
      List<OpportunityLineItem> liNewOli = new List<OpportunityLineItem>();
      for (OpportunityLineItem oli : opp.OpportunityLineItems) {
        OpportunityLineItem newOli = oli.clone(false, false, false, false);
        newOli.OpportunityId = newOpp.Id;
        liNewOli.add(newOli);
      }
      insert liNewOli;
      System.debug('liNewOli === ' + liNewOli);

      Map<Id, Id> mOliId = new Map<Id, Id>();
      for (Integer i = 0; i < opp.OpportunityLineItems.size(); i++) {
        mOliId.put(opp.OpportunityLineItems[i].Id, liNewOli[i].Id);
      }

      /* 기회품목 복제 */
      List<OpportunityLineDetail__c> liNewOld = new List<OpportunityLineDetail__c>();
      for (OpportunityLineItem oli : opp.OpportunityLineItems) {
        Id newOliId = mOliId.get(oli.Id);

        for (OpportunityLineDetail__c old : oli.OpportunityLineDetail__r) {
          OpportunityLineDetail__c newOld = old.clone(
            false,
            false,
            false,
            false
          );
          newOld.OpportunityLineItem__c = newOliId;
          liNewOld.add(newOld);
        }
      }

      if (!liNewOld.isEmpty())
        insert liNewOld;

      System.debug('liNewOld === ' + liNewOld);

      /* 견적 복제 */
      Quote newQte = qte.clone(false, false, false, false);
      newQte.Name = String.valueOf(mData.get('QuoteName'));
      newQte.OpportunityId = newOpp.Id;
      newQte.Status = '초안';
      newQte.Est_Reg_No_Rev__c = null;
      newQte.Est_Reg_Dt__c = null;
      newQte.Specification_Submission_Date__c = null;
      newQte.Quote_Received_Date__c = mData.get('Quote_Received_Date__c') !=
        null
        ? Date.valueOf(String.valueOf(mData.get('Quote_Received_Date__c')))
        : null;
      newQte.Adj_Deliv_Dt__c = mData.get('Adj_Deliv_Dt__c') != null
        ? Date.valueOf(String.valueOf(mData.get('Adj_Deliv_Dt__c')))
        : null;
      newQte.Req_Deliv_Dt__c = mData.get('Req_Deliv_Dt__c') != null
        ? Date.valueOf(String.valueOf(mData.get('Req_Deliv_Dt__c')))
        : null;
      newQte.App_Req_Yn__c = 'N';
      newQte.App_Man_Id__c = null;
      newQte.App_Req_Dt__c = null;
      newQte.App_Recv_Dt__c = null;
      newQte.Application_Expected_Completion_Date__c = null;
      newQte.App_Done_Dt__c = null;
      newQte.GTEC_Request__c = false;
      newQte.GTEC_Request_Date__c = null;
      newQte.Job_Type__c = null;
      newQte.GTEC_Request_Due_Date__c = null;
      newQte.GTEC_Adjusted_Delivery_Date__c = null;
      newQte.GTEC_First_Quotation_Receipt_Date__c = null;
      newQte.GTEC_Final_Quotation_Receipt_Date__c = null;
      newQte.Re_Review_Required__c = false;
      newQte.Review_Remarks__c = null;

      insert newQte;

      /* 견적제품 복제 — 하위 쿼리 결과는 for 문으로 옮겨 쓴다 (200건 이상이면 직접 인덱스 접근 시 QueryException) */
      List<QuoteLineItem> liSrcQli = new List<QuoteLineItem>();
      for (QuoteLineItem qli : qte.QuoteLineItems) {
        liSrcQli.add(qli);
      }
      List<QuoteLineItem> liNewQli = new List<QuoteLineItem>();
      for (QuoteLineItem qli : liSrcQli) {
        QuoteLineItem newQli = qli.clone(false, false, false, false);
        newQli.QuoteId = newQte.Id;
        liNewQli.add(newQli);
      }
      insert liNewQli;

      Map<Id, Id> mQteId = new Map<Id, Id>();
      for (Integer i = 0; i < liSrcQli.size(); i++) {
        mQteId.put(liSrcQli[i].Id, liNewQli[i].Id);
      }

      /* 견적제품상세 복제 */
      List<QuoteLineDetail__c> liNewQld = new List<QuoteLineDetail__c>();
      for (QuoteLineItem qli : liSrcQli) {
        Id newQliId = mQteId.get(qli.Id);

        for (QuoteLineDetail__c qld : qli.QuoteLineDetail__r) {
          QuoteLineDetail__c newQld = qld.clone(false, false, false, false);
          newQld.QuoteLineItem__c = newQliId;
          liNewQld.add(newQld);
        }
      }

      if (!liNewQld.isEmpty())
        insert liNewQld;

      return new Map<String, String>{
        'OpportunityId' => newOpp.Id,
        'QuoteId' => newQte.Id,
        'OpportunityName' => newOpp.Name,
        'QuoteName' => newQte.Name
      };
    } catch (DmlException de) {
      System.debug('!!!Catch DmlException');
      throw new AuraHandledException(de.getDmlMessage(0));
    } catch (Exception e) {
      System.debug(e.getMessage());
      throw new AuraHandledException(e.getMessage());
    }
  }

  @AuraEnabled
  public static Map<String, String> duplicateQuote(Object data) {
    System.debug('=== duplicateQuote Start ===');
    System.debug('data === ' + data);

    String quoteCommonRecordTypeId = Clvs_Util.getRecordTypeLabelValueMap(
        'Quote'
      )
      .get('Common');

    try {
      Map<Object, Object> mData = (Map<Object, Object>) data;
      String recordId = String.valueOf(mData.get('Id'));

      /* 현재 레코드 조회 */
      Quote qte = [
        SELECT
          RecordTypeId,
          App_Man_Id__c,
          Application_Expected_Completion_Date__c,
          App_Done_Dt__c,
          App_Req_Dt__c,
          App_Req_Yn__c,
          App_Recv_Dt__c,
          Epc_Cust__c,
          GTEC_Request__c,
          Lead_Time__c,
          CurrencyIsoCode,
          Title__c,
          Quote_Received_Date__c,
          Est_Reg_No__c,
          Est_Reg_Dt__c,
          Pay_Con__c,
          IsReqCancel__c,
          Account_Contact_Owner__c,
          OpportunityId,
          Delivery_Address__c,
          Deliv_Status__c,
          Deliv_Term__c,
          Deliv_Term_Unit__c,
          Payment_Condition__c,
          Est_Reg_No_Rev__c,
          Expire_Term__c,
          Expire_Term_Unit__c,
          Specification_Submission_Date__c,
          Co_Cd__c,
          Internal_Remarks__c,
          External_Remarks__c,
          Use_Cust__c,
          Status,
          Description,
          Approver__c,
          Lang__c,
          Sales_Requested_Delivery_Date__c,
          Req_Deliv_Dt__c,
          Est_Type__c,
          Est_Equip_Type__c,
          Est_Reg_No_Suffix__c,
          Adj_Deliv_Dt__c,
          Last_Applied_Exchange_Rate__c,
          Last_Applied_Currency_Type__c,
          Last_Exchange_Rate_Date__c,
          Est_Reg_No_Pkg__c,
          Project__c,
          Currency__c,
          Exch_Rate__c,
          Exch_Dt__c,
          Pricebook2Id,
          OwnerId,
          FKSM_Request_No__c,
          GTEC_Request_Date__c,
          GTEC_Request_Due_Date__c,
          GTEC_Adjusted_Delivery_Date__c,
          GTEC_First_Quotation_Receipt_Date__c,
          GTEC_Final_Quotation_Receipt_Date__c,
          Re_Review_Required__c,
          Job_Type__c,
          Review_Remarks__c,
          (
            SELECT
              SortOrder,
              API_Plan__c,
              DE_NDE__c,
              Equipment_Item_No__c,
              Equipment_Item_No_Text__c,
              Item_No_SurveySheet__c,
              Lead_Time__c,
              List_Price__c,
              List_Price_Foreign__c,
              List_Price_Total__c,
              List_Price_Total_Foreign__c,
              Currency_List_Price__c,
              List_Price_API__c,
              Price_Type__c,
              Reference_Flag__c,
              Ref_Level__c,
              Repair_No__c,
              Case__c,
              QuoteId,
              Cust_Item_No__c,
              Total_Price__c,
              Total_Price_Foreign__c,
              Base_Cost__c,
              Base_Date__c,
              Std_Dir_Cost__c, // REQ-SAL-002: 표준원가 복제
              Std_Product_Cost__c,
              Std_Cost_Date__c,
              Unit_Price__c,
              Unit_Price_Foreign__c,
              Price_Ku__c,
              Est_Unit__c,
              DWG_Rev__c,
              DWG_Sheet_No__c,
              DWG_No__c,
              Remark__c,
              Quantity__c,
              Quantity,
              EXP_Delivery__c,
              Cost__c,
              Total_Cost__c,
              Product__c,
              Service__c,
              Equipment_Quantity__c,
              Equipment_Type__c,
              Material_Change_Face__c,
              Material_Change_Metal__c,
              Material_Change_Oring__c,
              ListPrice,
              System_ProductName__c,
              Previous_Price__c,
              Direct_Cost__c,
              Direct_Cost_Total__c,
              Ref_BOM__c,
              Reference_No__c,
              Sales_Price__c,
              UnitPrice,
              Product2Id,
              Product_Name__c,
              Product_Code__c,
              PricebookEntryId,
              Reference_Level__c,
              (
                SELECT
                  Id,
                  Dwg_Ref__c,
                  Total_Price__c,
                  Total_Price_Foreign__c,
                  Unit_Price__c,
                  Unit_Price_Foreign__c,
                  Unit__c,
                  Remarks__c,
                  OwnerId,
                  Quantity__c,
                  Sort_Order__c,
                  Detail_Name__c,
                  Detail_Product_Code__c,
                  CurrencyIsoCode
                FROM QuoteLineDetail__r
              )
            FROM QuoteLineItems
          )
        FROM Quote
        WHERE Id = :recordId
      ];

      /* 견적 복제 */
      Quote newQte = qte.clone(false, false, false, false);
      newQte.Name = String.valueOf(mData.get('Name'));
      newQte.Status = '초안';
      newQte.App_Req_Yn__c = 'N';
      newQte.App_Man_Id__c = null;
      newQte.App_Req_Dt__c = null;
      newQte.App_Recv_Dt__c = null;
      newQte.Application_Expected_Completion_Date__c = null;
      newQte.App_Done_Dt__c = null;
      newQte.Specification_Submission_Date__c = null;
      newQte.Est_Reg_Dt__c = null;
      newQte.Quote_Received_Date__c = mData.get('Quote_Received_Date__c') !=
        null
        ? Date.valueOf(String.valueOf(mData.get('Quote_Received_Date__c')))
        : null;
      newQte.Adj_Deliv_Dt__c = mData.get('Adj_Deliv_Dt__c') != null
        ? Date.valueOf(String.valueOf(mData.get('Adj_Deliv_Dt__c')))
        : null;
      newQte.Req_Deliv_Dt__c = mData.get('Req_Deliv_Dt__c') != null
        ? Date.valueOf(String.valueOf(mData.get('Req_Deliv_Dt__c')))
        : null;
      newQte.GTEC_Request__c = false;
      newQte.GTEC_Request_Date__c = null;
      newQte.Job_Type__c = null;
      newQte.GTEC_Request_Due_Date__c = null;
      newQte.GTEC_Adjusted_Delivery_Date__c = null;
      newQte.GTEC_First_Quotation_Receipt_Date__c = null;
      newQte.GTEC_Final_Quotation_Receipt_Date__c = null;
      newQte.Re_Review_Required__c = false;
      newQte.Review_Remarks__c = null;
      insert newQte;

      /* 견적제품 복제 — 하위 쿼리 결과는 for 문으로 옮겨 쓴다 (200건 이상이면 직접 인덱스 접근 시 QueryException) */
      List<QuoteLineItem> liSrcQli = new List<QuoteLineItem>();
      for (QuoteLineItem qli : qte.QuoteLineItems) {
        liSrcQli.add(qli);
      }
      List<QuoteLineItem> liNewQli = new List<QuoteLineItem>();
      for (QuoteLineItem qli : liSrcQli) {
        QuoteLineItem newQli = qli.clone(false, false, false, false);
        newQli.QuoteId = newQte.Id;
        liNewQli.add(newQli);
      }
      insert liNewQli;

      Map<Id, Id> mQteId = new Map<Id, Id>();
      for (Integer i = 0; i < liSrcQli.size(); i++) {
        mQteId.put(liSrcQli[i].Id, liNewQli[i].Id);
      }

      /* 견적항목 복제 */
      List<QuoteLineDetail__c> liNewQld = new List<QuoteLineDetail__c>();
      for (QuoteLineItem qli : liSrcQli) {
        Id newQliId = mQteId.get(qli.Id);

        for (QuoteLineDetail__c qld : qli.QuoteLineDetail__r) {
          QuoteLineDetail__c newQld = qld.clone(false, false, false, false);
          newQld.QuoteLineItem__c = newQliId;
          liNewQld.add(newQld);
        }
      }

      if (!liNewQld.isEmpty())
        insert liNewQld;

      /* 기존 견적 상태 마감 처리 */
      Quote updateQte = new Quote();
      updateQte.id = qte.Id;
      updateQte.Status = '마감';
      update updateQte;

      return new Map<String, String>{
        'Id' => newQte.Id,
        'Name' => newQte.Name
      };
    } catch (DmlException de) {
      System.debug('!!!Catch DmlException');
      throw new AuraHandledException(de.getDmlMessage(0));
    } catch (Exception e) {
      System.debug(e.getMessage());
      throw new AuraHandledException(e.getMessage());
    }
  }
}
