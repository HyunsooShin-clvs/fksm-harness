public with sharing class Ctr_CopyQuoteToOpportunity {
  @AuraEnabled
  public static Map<String, String> checkSyncing(Id quoteId) {
    try {
      System.debug('quoteId=' + quoteId);
      Quote quote = [
        SELECT Id, OpportunityId
        FROM Quote
        WHERE Id = :quoteId
        LIMIT 1
      ];
      System.debug('quote=' + quote);
      Opportunity opp = [
        SELECT Id, SyncedQuote__c
        FROM Opportunity
        WHERE Id = :quote.OpportunityId
        LIMIT 1
      ];
      System.debug('opp=' + opp);
      if (opp.SyncedQuote__c != null) {
        if (opp.SyncedQuote__c == quoteId) {
          return null;
        } else {
          Quote qt = [
            SELECT Id, Name
            FROM Quote
            WHERE Id = :opp.SyncedQuote__c
            LIMIT 1
          ];
          Map<String, String> result = new Map<String, String>();
          result.put('id', opp.SyncedQuote__c);
          result.put('name', qt.Name);
          return result;
        }
      } else {
        return null;
      }
    } catch (Exception e) {
      System.debug('동기화된 견적 확인 중 오류: ' + e.getMessage());
      System.debug('동기화된 견적 확인 중 오류: ' + e.getStackTraceString());
      throw new AuraHandledException(
        '동기화된 견적 확인 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  @AuraEnabled
  public static Boolean copyToOpp(Id quoteId) {
    try {
      Quote quote = [
        SELECT
          Id,
          Last_Applied_Exchange_Rate__c,
          OpportunityId,
          Quote_Received_Date__c,
          Est_Reg_Dt__c,
          Currency__c
        FROM Quote
        WHERE Id = :quoteId
        LIMIT 1
      ];

      Opportunity opp = [
        SELECT
          Id,
          Name,
          SyncedQuote__c,
          Pricebook2Id,
          Quotation_Request_Date__c,
          Quotation_Submission_Date__c
        FROM Opportunity
        WHERE Id = :quote.OpportunityId
        LIMIT 1
      ];

      // 기회에 가격 목록이 없다면 할당해주기
      if (opp.Pricebook2Id == null) {
        Pricebook2 pb2 = [
          SELECT Id
          FROM Pricebook2
          WHERE IsStandard = TRUE
          LIMIT 1
        ];
        opp.Pricebook2Id = pb2.Id;
      }

      if (quote.Quote_Received_Date__c != null) {
        opp.Quotation_Request_Date__c = quote.Quote_Received_Date__c;
      } else {
        opp.Quotation_Request_Date__c = null;
      }

      if (quote.Est_Reg_Dt__c != null) {
        opp.Quotation_Submission_Date__c = quote.Est_Reg_Dt__c;
      } else {
        opp.Quotation_Submission_Date__c = null;
      }

      if (quote.Currency__c != null) {
        opp.Currency__c = quote.Currency__c;
      } else {
        opp.Currency__c = null;
      }

      if (quote.Last_Applied_Exchange_Rate__c != null) {
        opp.Exch_Rate__c = quote.Last_Applied_Exchange_Rate__c;
      } else {
        opp.Exch_Rate__c = null;
      }

      update opp;

      // 이전 견적서의 동기화 필드 체크 해제
      if (opp.SyncedQuote__c != null) {
        Quote oldQuote = [
          SELECT Id, CustomIsSyncing__c
          FROM Quote
          WHERE Id = :opp.SyncedQuote__c
          LIMIT 1
        ];
        oldQuote.CustomIsSyncing__c = false;
        update oldQuote;
      }

      // 현재 견적서의 동기화 필드 체크
      quote.CustomIsSyncing__c = true;
      update quote;

      // 현재 견적서의 기회의 동기화 된 견적서 ID 업데이트
      opp.SyncedQuote__c = quoteId;
      update opp;

      // 존재하는 기회제품 및 기회제품상세 삭제
      List<OpportunityLineItem> existingOliList = [
        SELECT Id
        FROM OpportunityLineItem
        WHERE OpportunityId = :opp.Id
      ];
      if (!existingOliList.isEmpty()) {
        List<OpportunityLineDetail__c> existingOldList = [
          SELECT Id
          FROM OpportunityLineDetail__c
          WHERE OpportunityLineItem__c IN :existingOliList
        ];
        if (!existingOldList.isEmpty()) {
          delete existingOldList;
        }
        delete existingOliList;
      }

      // 견적 제품을 기회 제품으로 복사
      List<QuoteLineItem> qliList = [
        SELECT
          Id,
          API_Plan__c,
          // Item_no__c,
          DE_NDE__c,
          List_Price__c,
          List_Price_Total__c,
          Product__c,
          Service__c,
          ServiceDate,
          DWG_No__c,
          Description,
          Subtotal,
          Quantity,
          // Order_Unit_Price__c,
          Quantity__c,
          // Order_Total_Price__c,
          // Is_Order_Completed__c,
          Equipment_Quantity__c,
          Equipment_Type__c,
          ListPrice,
          System_ProductName__c,
          TotalPrice,
          UnitPrice,
          Product2Id,
          Product2.Name,
          Product_Code__c,
          Product_Name__c,
          Discount,
          Cost__c,
          Total_Cost__c,
          Direct_Cost__c,
          Direct_Cost_Total__c,
          Unit_Price__c,
          Total_Price__c,
          DWG_Rev__c,
          DWG_Sheet_No__c,
          List_Price_Foreign__c,
          List_Price_Total_Foreign__c,
          Total_Price_Foreign__c,
          Unit_Price_Foreign__c,
          Currency_List_Price__c,
          Repair_No__c,
          Reference_No__c,
          // Cust_Item_No__c,
          Item_No_SurveySheet__c,
          Equipment_Item_No__c,
          Equipment_Item_No_Text__c,
          Lead_Time__c,
          Case__c,
          Reference_Level__c
        FROM QuoteLineItem
        WHERE QuoteId = :quote.Id
      ];

      Set<Id> productIds = new Set<Id>();
      for (QuoteLineItem q : qliList) {
        productIds.add(q.Product2Id);
      }

      Map<Id, String> productName = new Map<Id, String>();
      for (Product2 p : [
        SELECT Id, Name
        FROM Product2
        WHERE Id IN :productIds
      ]) {
        productName.put(p.Id, p.Name);
      }

      List<OpportunityLineItem> oliForInsert = new List<OpportunityLineItem>();
      List<OpportunityLineDetail__c> olidForInsert = new List<OpportunityLineDetail__c>();
      for (QuoteLineItem q : qliList) {
        OpportunityLineItem o = new OpportunityLineItem();
        o.API_Plan__c = q.API_Plan__c;
        // o.Item_No__c = q.Item_no__c;
        o.DE_NDE__c = q.DE_NDE__c;
        o.List_Price__c = q.List_Price__c;
        o.List_Price_Total__c = q.List_Price_Total__c;
        o.OpportunityId = quote.OpportunityId;
        o.ServiceDate = q.ServiceDate;
        o.DWG_Rev__c = q.DWG_Rev__c;
        o.DWG_Sheet_No__c = q.DWG_Sheet_No__c;
        o.DWG_No__c = q.DWG_No__c;
        // o.Order_Quantity__c = null;
        // o.Order_Completed_Quantity__c = null;
        o.Description = q.Description;
        // 읽기전용    // o.Subtotal = q.Subtotal;
        o.Quantity__c = q.Quantity__c;
        o.Quantity = q.Quantity;
        o.Cost__c = q.Cost__c;
        o.Total_Cost__c = q.Total_Cost__c;
        // o.Order_Unit_Price__c = q.Order_Unit_Price__c;
        // o.Is_Order_Completed__c = q.Is_Order_Completed__c;
        // o.Order_Total_Price__c = q.Order_Total_Price__c;
        o.Product__c = q.Product__c;
        o.Service__c = q.Service__c;
        o.Equipment_Quantity__c = q.Equipment_Quantity__c;
        o.Equipment_Type__c = q.Equipment_Type__c;
        // 읽기전용    // o.ListPrice = q.ListPrice;
        // o.System_ProductName__c = q.System_ProductName__c;
        o.Direct_Cost__c = q.Direct_Cost__c;
        o.Direct_Cost_Total__c = q.Direct_Cost_Total__c;
        o.Total_Price__c = q.Total_Price__c;
        // UnitPrice 중 둘 중 하나    // o.TotalPrice = q.TotalPrice;
        o.Unit_Price__c = q.Unit_Price__c;
        o.UnitPrice = q.UnitPrice;
        o.Product2Id = q.Product2Id;
        // 읽기전용    // o.ProductCode = q.Product_Code__c;
        o.Product_Code__c = q.Product_Code__c;
        o.Product_Name__c = q.Product_Name__c;
        o.Discount = q.Discount;
        o.System_ProductName__c = productName.get(q.Product2Id);
        o.List_Price_Foreign__c = q.List_Price_Foreign__c;
        o.List_Price_Total_Foreign__c = q.List_Price_Total_Foreign__c;
        o.Total_Price_Foreign__c = q.Total_Price_Foreign__c;
        o.Unit_Price_Foreign__c = q.Unit_Price_Foreign__c;
        o.Currency_List_Price__c = q.Currency_List_Price__c;
        o.Repair_No__c = q.Repair_No__c;
        o.Reference_No__c = q.Reference_No__c;
        o.Item_No_SurveySheet__c = q.Item_No_SurveySheet__c;
        // o.Cust_Item_No__c = q.Cust_Item_No__c;
        o.Equipment_Item_No__c = q.Equipment_Item_No__c;
        o.Equipment_Item_No_Text__c = q.Equipment_Item_No_Text__c;
        o.Lead_Time__c = q.Lead_Time__c;
        o.Case__c = q.Case__c;
        o.Reference_Level__c = q.Reference_Level__c;

        oliForInsert.add(o);
      }
      insert oliForInsert;

      // 견적제품ID, 기회제품ID
      Map<Id, Id> quoteToOppLineMap = new Map<Id, Id>();
      for (Integer i = 0; i < oliForInsert.size(); i++) {
        quoteToOppLineMap.put(qliList[i].Id, oliForInsert[i].Id);
      }

      // 견적 제품 상세 조회
      List<QuoteLineDetail__c> qldList = [
        SELECT
          Id,
          Dwg_Ref__c,
          // Account__c,
          Total_Price__c,
          Total_Price_Foreign__c,
          // OpportunityLineItem
          Unit_Price__c,
          Unit_Price_Foreign__c,
          Unit__c,
          Remarks__c,
          Quantity__c,
          Sort_Order__c,
          CurrencyIsoCode,
          Detail_Name__c,
          Detail_Product_Code__c,
          QuoteLineItem__c // for 매핑
        FROM QuoteLineDetail__c
        WHERE QuoteLineItem__c IN :quoteToOppLineMap.keySet()
      ];

      List<OpportunityLineDetail__c> oldList = new List<OpportunityLineDetail__c>();
      for (QuoteLineDetail__c qld : qldList) {
        OpportunityLineDetail__c od = new OpportunityLineDetail__c();
        if (qld.Detail_Product_Code__c != null) {
          od.Name = qld.Detail_Product_Code__c;
        } else {
          od.Name = '품목코드를 입력하세요.';
        }
        od.Dwg_Ref__c = qld.Dwg_Ref__c;
        // od.Account__c = qld.Account__c;
        od.Total_Price__c = qld.Total_Price__c;
        od.OpportunityLineItem__c = quoteToOppLineMap.get(qld.QuoteLineItem__c); // 매핑
        od.Unit_Price__c = qld.Unit_Price__c;
        od.Unit__c = qld.Unit__c;
        od.Remarks__c = qld.Remarks__c;
        od.Quantity__c = qld.Quantity__c;
        od.Sort_Order__c = qld.Sort_Order__c;
        od.CurrencyIsoCode = qld.CurrencyIsoCode;
        od.Detail_Name__c = qld.Detail_Name__c;
        od.Detail_Product_Code__c = qld.Detail_Product_Code__c;
        od.Total_Price_Foreign__c = qld.Total_Price_Foreign__c;
        od.Unit_Price_Foreign__c = qld.Unit_Price_Foreign__c;
        oldList.add(od);
      }
      insert oldList;

      return true;
    } catch (DmlException de) {
      System.debug('!!!Catch DmlException');
      throw new AuraHandledException(de.getDmlMessage(0));
    } catch (Exception e) {
      System.debug('기회에 견적 정보 복사 중 오류: ' + e.getMessage());
      System.debug('기회에 견적 정보 복사 중 오류: ' + e.getStackTraceString());
      throw new AuraHandledException(
        '기회에 견적 정보 복사 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
