public with sharing class Ctr_RegisterCompetitorSealV2 {
  public static final String SEALNAME = 'Seal';
  public static final String NA = 'N/A';
  public static final String COMPETITOR = '경쟁사';

  @AuraEnabled
  public static void getOppItems(Id opportunityId) {
    try {
      List<Product2> foundProducts = [
        SELECT Id
        FROM Product2
        WHERE Name = :SEALNAME
        WITH USER_MODE
        LIMIT 1
      ];
      if (foundProducts.isEmpty()) {
        throwAuraException('Seal 품목 정보를 찾을 수 없습니다.');
      }

      List<Opportunity> foundOpps = [
        SELECT
          Id,
          C_Seal_Status__c,
          Competitor__c,
          Competitor_ETC_Detail__c,
          (
            SELECT Id
            FROM OpportunityLineItems
            WHERE Product2Id = :foundProducts[0].Id
          )
        FROM Opportunity
        WHERE Id = :opportunityId
        WITH USER_MODE
        LIMIT 1
      ];

      // Validation
      if (foundOpps.isEmpty()) {
        throwAuraException('기회 정보 조회에 오류가 발생했습니다.');
      }
      Opportunity opp = foundOpps[0];

      if (String.isEmpty(opp.Competitor__c)) {
        throwAuraException('기회에 경쟁사 정보가 없습니다');
      }
      if (
        opp.Competitor__c == 'ETC' &&
        String.isEmpty(opp.Competitor_ETC_Detail__c)
      ) {
        throwAuraException(
          '기회에 경쟁사상세 정보가 없습니다. 경쟁사가 ETC인 경우에는 경쟁사상세 정보를 입력해주세요.'
        );
      }
      if (opp.OpportunityLineItems.isEmpty()) {
        throwAuraException('기회에 Seal인 품목이 없습니다.');
      }
      if (
        opp.C_Seal_Status__c == '경쟁자산 등록' ||
        opp.C_Seal_Status__c == '다른 기회에서 경쟁자산 등록'
      ) {
        throwAuraException('이미 경쟁사 Seal 등록이 처리된 기회입니다.');
      }
    } catch (Exception e) {
      throwAuraException(e.getMessage());
    }
  }

  @AuraEnabled
  public static Boolean saveCompetitorSeal(Id opportunityId) {
    try {
      List<Product2> foundProducts = [
        SELECT Id
        FROM Product2
        WHERE Name = :SEALNAME
        WITH USER_MODE
        LIMIT 1
      ];
      if (foundProducts.isEmpty()) {
        throwAuraException('Seal 품목 정보를 찾을 수 없습니다.');
      }

      List<Opportunity> foundOpps = [
        SELECT
          Id,
          Competitor__c,
          Competitor_ETC_Detail__c,
          Use_Cust__c,
          Use_Cust__r.Cust_Cd__c,
          AccountId,
          C_Seal_Status__c,
          C_Seal_DateTime__c,
          Equipment_Type__c,
          Package__c,
          (
            SELECT
              Id,
              F_Equipment_Item_No__c,
              Service__c,
              Product__c,
              Equipment_Type__c,
              DE_NDE__c,
              Equipment_Quantity__c,
              Quantity__c,
              Equipment_Item_No_Text__c,
              Product2Id
            FROM OpportunityLineItems
            WHERE Product2Id = :foundProducts[0].Id
          )
        FROM Opportunity
        WHERE Id = :opportunityId
        WITH USER_MODE
        LIMIT 1
      ];

      // Validation
      if (foundOpps.isEmpty()) {
        throwAuraException('기회 정보 조회에 오류가 발생했습니다.');
      }
      Opportunity opp = foundOpps[0];

      if (opp.Use_Cust__r.Cust_Cd__c == null) {
        throwAuraException('사용처의 거래처코드가 없습니다.');
      }

      Map<String, Asset> mInsertSeal = new Map<String, Asset>();
      for (OpportunityLineItem oi : opp.OpportunityLineItems) {
        // Validation
        if (String.isEmpty(oi.Equipment_Item_No_Text__c)) {
          throwAuraException('품목에 Equipment Item No가 없습니다.');
        }

        String assetName = oi.Equipment_Item_No_Text__c;
        String itemNo = assetName.replaceAll('[-/.,;]', ' ').deleteWhitespace();

        Asset asset = new Asset();
        asset.Competitor__c = opp.Competitor__c; // 경쟁사
        asset.Competitor_ETC_Detail__c = opp.Competitor_ETC_Detail__c; // 경쟁사 상세
        asset.AccountId = opp.Use_Cust__c; // End User
        asset.Related_Cust__c = opp.AccountId; // 거래처
        asset.Est_Equip_Type__c = opp.Equipment_Type__c; // 장치구분(기회)
        asset.Product2Id = oi.Product2Id; // 품목 = Seal
        asset.Service__c = oi.Service__c; // Service
        asset.Product__c = oi.Product__c; // Product
        asset.Equipment_Qty_1__c = oi.Equipment_Quantity__c; // 장비수량

        asset.IsCompetitorProduct = true; // 경쟁사 Seal = 체크
        asset.C_Seal_OpportunityId__c = opportunityId; // 기회 Id
        asset.Name = assetName;
        asset.Item_No__c = itemNo;
        asset.Dwg_No__c = NA; // Dwg No
        asset.BoM__c = NA; // BOM
        asset.Company__c = COMPETITOR; // Company
        asset.Status = '신규'; // Status
        if (String.isNotEmpty(oi.Equipment_Type__c)) {
          asset.Equipment_Type__c = oi.Equipment_Type__c; // 장비타입(기회제품)
          asset.Equipment_Qty_2__c = oi.Equipment_Type__c.contains('BB')
            ? oi.Quantity__c * 2
            : oi.Quantity__c;
        } else {
          asset.Equipment_Qty_2__c = oi.Quantity__c; // Seal수량
        }

        String pk =
          asset.Item_No__c +
          asset.Dwg_No__c +
          opp.Use_Cust__r.Cust_Cd__c +
          asset.BoM__c +
          asset.Company__c;
        asset.PK__c = pk;

        mInsertSeal.put(pk, asset);
      }

      if (!mInsertSeal.values().isEmpty()) {
        insert mInsertSeal.values();

        // 현재 기회
        List<Opportunity> updateOpps = new List<Opportunity>();
        opp.C_Seal_Status__c = '경쟁자산 등록';
        opp.C_Seal_DateTime__c = Datetime.now();
        updateOpps.add(opp);

        // 패키지의 다른 기회들
        if (opp.Package__c != null) {
          for (Opportunity op : [
            SELECT Id, C_Seal_Status__c
            FROM Opportunity
            WHERE Package__c = :opp.Package__c AND Id != :opportunityId
            WITH USER_MODE
          ]) {
            Opportunity upOpp = new Opportunity(
              Id = op.Id,
              C_Seal_Status__c = '다른 기회에서 경쟁자산 등록'
            );
            updateOpps.add(upOpp);
          }
        }
        if (!updateOpps.isEmpty())
          update updateOpps;

        return true;
      }
      return false;
    } catch (Exception e) {
      throwAuraException(
        '경쟁사 Seal 데이터 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
      return false;
    }
  }

  public static void throwAuraException(String message) {
    AuraHandledException e = new AuraHandledException(message);
    e.setMessage(message);
    throw e;
  }
}
