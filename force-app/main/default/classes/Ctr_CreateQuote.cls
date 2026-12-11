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

*파일명: TestDataFactory.cls
*작성자: HN
*생성일자: 2025-09-20
*파일설명: 견적 생성 화면 Controller
*주요기능:
            1. 기회 데이터 조회
            2. 견적 데이터 생성
            3. 견적 행아이템 저장
            4. 견적의 Total_Price__c 필드를 모든 견적행아이템의 Total_Price__c 합산값으로 업데이트
            5. 데이터로부터 QuoteLineItem 객체를 생성하는 헬퍼 메서드

*변경이력:
 2026-05-27 | HN | [REQ] REPAIR NO 모달 개선 — 고객불만(Case) 조회 필드 연동 추가
                   - getExistingQuoteLineItems: SOQL에 Case__c 추가, repairNoLookupId 매핑
                   - buildQuoteLineItem(헬퍼): repairNoLookupId → Case__c 저장 처리
 2026-06-23 | HN | [REQ] Repair 기회 Price Type 고정 및 Refurbish Lev 필수화
                   - getQuoteAccountOpportunityInfo: SOQL에 Opportunity.Type 추가, optyType 반환
 2026-12-11 | HS | [REQ-SAL-002] ERP 표준원가 단가 노출
                   - createQuoteLineItemFromData: priceInfo 표준원가 3개 키 → Std_Dir_Cost__c·Std_Product_Cost__c·Std_Cost_Date__c
                   - getExistingQuoteLineItems: SOQL·priceInfo 에 표준원가 3개 필드 추가
 */

public with sharing class Ctr_CreateQuote {
  /**
   * 기회 데이터 조회
   */
  @AuraEnabled(cacheable=true)
  public static List<Opportunity> getOpportunityData(Id opportunityId) {
    try {
      System.debug('getOpportunityData 실행');
      List<Opportunity> oppList = [
        SELECT
          Id,
          Name,
          Use_Cust__c,
          Use_Cust__r.Use_Cust_Qrc_Div__c,
          Account.Name,
          Project__c,
          Package__c,
          // Package__r.Equipment_Type__c,
          Project__r.Application_Owners__c,
          Equipment_Type__c,
          AccountId,
          OwnerId,
          RecordType.Name,
          EPC__c
        FROM Opportunity
        WHERE Id = :opportunityId
        LIMIT 1
      ];
      System.debug('getOpportunityData 조회 결과: ');
      System.debug(Json.serializePretty(oppList));

      return oppList;
    } catch (Exception e) {
      throw new AuraHandledException(
        '기회 데이터를 가져오는 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * Application 팀 사용자 목록 조회
   */
  @AuraEnabled(cacheable=true)
  public static List<User> getApplicationTeamUsers() {
    try {
      System.debug('getApplicationTeamUsers 실행');

      // Department__c가 'FK150143'인 활성 사용자 조회
      List<User> appTeamUsers = [
        SELECT Id, Name
        FROM User
        WHERE Department__c = 'FK150143' AND IsActive = TRUE
        ORDER BY Name
      ];

      System.debug(
        'Application 팀 사용자 조회 결과: ' + appTeamUsers.size() + '명'
      );
      System.debug(Json.serializePretty(appTeamUsers));

      return appTeamUsers;
    } catch (Exception e) {
      throw new AuraHandledException(
        'Application 팀 사용자를 가져오는 중 오류가 발생했습니다: ' +
        e.getMessage()
      );
    }
  }

  /**
   * 견적 데이터 생성
   */
  @AuraEnabled
  public static String createQuote(Map<String, Object> quoteData) {
    try {
      System.debug('createQuote 실행');
      System.debug('견적 데이터: ' + JSON.serializePretty(quoteData));

      // 견적 레코드 생성
      Quote newQuote = new Quote();

      // 필수 필드들 설정
      newQuote.OpportunityId = (Id) quoteData.get('opportunityId');

      // OpportunityId를 통해 Opportunity의 AccountId 가져와서 Account_RelatedList__c에 설정
      if (newQuote.OpportunityId != null) {
        List<Opportunity> oppList = [
          SELECT AccountId
          FROM Opportunity
          WHERE Id = :newQuote.OpportunityId
          LIMIT 1
        ];
        if (!oppList.isEmpty() && oppList[0].AccountId != null) {
          newQuote.Account_RelatedList__c = oppList[0].AccountId;
          System.debug(
            'Opportunity의 AccountId를 Account_RelatedList__c에 설정: ' +
            oppList[0].AccountId
          );
        }
      }

      newQuote.OwnerId = (Id) quoteData.get('ownerId');

      // 견적 이름 생성: '거래처이름'_견적생성날짜(yyyyMMdd)
      String accountName = null;

      // LWC에서 전달된 accountName 사용 (Opportunity의 Account.Name)
      if (quoteData.get('accountName') != null) {
        accountName = String.valueOf(quoteData.get('accountName'));
        System.debug('LWC에서 전달된 거래처 이름: ' + accountName);
      }

      // 거래처 이름이 있으면 견적 이름 생성
      if (String.isNotBlank(accountName)) {
        Date today = Date.today();
        DateTime dt = DateTime.newInstance(
          today.year(),
          today.month(),
          today.day()
        );
        String formattedDate = dt.format('yyyyMMdd');
        newQuote.Name = accountName + '_' + formattedDate;
      }

      // Standard Pricebook 설정
      if (Test.isRunningTest()) {
        // 테스트 컨텍스트에서는 Test.getStandardPricebookId() 사용
        newQuote.Pricebook2Id = Test.getStandardPricebookId();
      } else {
        // 프로덕션에서는 쿼리로 표준 Pricebook 찾기
        Pricebook2 standardPricebook = [
          SELECT Id
          FROM Pricebook2
          WHERE IsStandard = TRUE
          LIMIT 1
        ];
        newQuote.Pricebook2Id = standardPricebook.Id;
      }

      // 날짜 필드들 - 모두 Date로 저장
      if (quoteData.get('quoteReceivedDate') != null) {
        // Salesforce Date 형식 문자열을 Date로 변환
        String dateStr = (String) quoteData.get('quoteReceivedDate');
        newQuote.Quote_Received_Date__c = Date.valueOf(dateStr);
      }
      if (quoteData.get('requestedDueDate') != null) {
        // Salesforce Date 형식 문자열을 Date로 변환
        String dateStr = (String) quoteData.get('requestedDueDate');
        newQuote.Req_Deliv_Dt__c = Date.valueOf(dateStr);
      }
      if (quoteData.get('adjustedDueDate') != null) {
        // Salesforce Date 형식 문자열을 Date로 변환
        String dateStr = (String) quoteData.get('adjustedDueDate');
        newQuote.Adj_Deliv_Dt__c = Date.valueOf(dateStr);
      }
      if (quoteData.get('specificationSubmissionDate') != null) {
        // Salesforce Date 형식 문자열을 Date로 변환
        String dateStr = (String) quoteData.get('specificationSubmissionDate');
        newQuote.Specification_Submission_Date__c = Date.valueOf(dateStr);
      }

      // 조회 필드들
      if (quoteData.get('endUser') != null) {
        newQuote.Use_Cust__c = (Id) quoteData.get('endUser');
      }
      if (quoteData.get('epc') != null) {
        newQuote.Epc_Cust__c = (Id) quoteData.get('epc');
      }
      if (quoteData.get('project') != null) {
        newQuote.Project__c = (Id) quoteData.get('project');
      }

      if (quoteData.get('package') != null) {
        newQuote.Est_Reg_No_Pkg__c = (Id) quoteData.get('package');
      }
      if (quoteData.get('accountContactOwner') != null) {
        newQuote.Account_Contact_Owner__c = (Id) quoteData.get(
          'accountContactOwner'
        );
      }
      if (quoteData.get('appManId') != null) {
        newQuote.App_Man_Id__c = (Id) quoteData.get('appManId');
      }

      // 선택 목록 필드들
      if (quoteData.get('equipmentType') != null) {
        System.debug('equipmentType: ' + quoteData.get('equipmentType'));
        newQuote.Est_Equip_Type__c = (String) quoteData.get('equipmentType');
        System.debug(
          'newQuote.Est_Equip_Type__c: ' + newQuote.Est_Equip_Type__c
        );
      }
      if (quoteData.get('requestType') != null) {
        newQuote.Est_Type__c = (String) quoteData.get('requestType');
      }
      if (quoteData.get('baseCurrencyUnit') != null) {
        newQuote.Currency__c = (String) quoteData.get('baseCurrencyUnit');
      }
      if (quoteData.get('language') != null) {
        newQuote.Lang__c = (String) quoteData.get('language');
      }
      if (quoteData.get('payCondition') != null) {
        newQuote.Pay_Con__c = (String) quoteData.get('payCondition');
      }

      // 텍스트 필드들
      if (quoteData.get('title') != null) {
        newQuote.Title__c = (String) quoteData.get('title');
      }

      // 견적유효기간 필드들
      if (quoteData.get('expireTerm') != null) {
        String expireTermStr = (String) quoteData.get('expireTerm');
        newQuote.Expire_Term__c = Decimal.valueOf(expireTermStr);
      }
      if (quoteData.get('expireTermUnit') != null) {
        newQuote.Expire_Term_Unit__c = (String) quoteData.get('expireTermUnit');
      }

      // 납품조건 필드들
      if (quoteData.get('delivStatus') != null) {
        newQuote.Deliv_Status__c = (String) quoteData.get('delivStatus');
      }
      if (quoteData.get('delivTerm') != null) {
        String delivTermStr = (String) quoteData.get('delivTerm');
        newQuote.Deliv_Term__c = Decimal.valueOf(delivTermStr);
      }
      if (quoteData.get('delivTermUnit') != null) {
        newQuote.Deliv_Term_Unit__c = (String) quoteData.get('delivTermUnit');
      }

      if (quoteData.get('deliveryAddress') != null) {
        newQuote.Delivery_Address__c = (String) quoteData.get(
          'deliveryAddress'
        );
      }
      if (quoteData.get('internalRemarks') != null) {
        newQuote.Internal_Remarks__c = (String) quoteData.get(
          'internalRemarks'
        );
      }
      if (quoteData.get('externalRemarks') != null) {
        newQuote.External_Remarks__c = (String) quoteData.get(
          'externalRemarks'
        );
      }
      if (quoteData.get('appReqYn') != null) {
        Boolean appReqYn = (Boolean) quoteData.get('appReqYn');
        newQuote.App_Req_Yn__c = appReqYn ? 'Y' : 'N';
      }

      //임의로 system admin의 id로 owner를 설정했을때, 바뀌는지 확인 필요
      // newQuote.OwnerId = '005JP000001HamTYAS';

      System.debug('newQuote.RecordTypeId: ' + newQuote.RecordTypeId);
      // 견적 레코드 삽입
      insert newQuote;

      System.debug('견적 레코드 생성 성공: ' + newQuote.Id);

      return newQuote.Id;
    } catch (Exception e) {
      System.debug('견적 생성 중 오류: ' + e.getMessage());
      System.debug('견적 생성 중 오류: ' + e.getStackTraceString());
      System.debug('견적 생성 중 오류: ' + e.getLineNumber());
      throw new AuraHandledException(
        '견적 생성 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 견적 행아이템 저장
   */
  @AuraEnabled
  public static Map<String, Object> saveQuoteLineItems(
    Id quoteId,
    List<Object> itemsToCreate,
    List<Object> itemsToUpdate,
    List<String> itemsToDelete,
    String appliedExchangeRate,
    String appliedCurrencyType,
    String appliedExchangeRateDate
  ) {
    try {
      System.debug('saveQuoteLineItems 실행');
      System.debug('quoteId: ' + quoteId);
      System.debug('itemsToCreate: ' + JSON.serializePretty(itemsToCreate));
      System.debug('itemsToUpdate: ' + JSON.serializePretty(itemsToUpdate));
      System.debug('itemsToDelete: ' + itemsToDelete);
      System.debug('appliedExchangeRate: ' + appliedExchangeRate);
      System.debug('appliedCurrencyType: ' + appliedCurrencyType);
      System.debug('appliedExchangeRateDate: ' + appliedExchangeRateDate);

      Map<String, Object> result = new Map<String, Object>();
      List<String> createdItemIds = new List<String>();

      // 1. 삭제 작업 먼저 실행
      if (itemsToDelete != null && !itemsToDelete.isEmpty()) {
        List<QuoteLineItem> itemsToDeleteList = [
          SELECT Id
          FROM QuoteLineItem
          WHERE Id IN :itemsToDelete
        ];

        if (!itemsToDeleteList.isEmpty()) {
          delete itemsToDeleteList;
          System.debug(
            '삭제된 견적 행아이템: ' + itemsToDeleteList.size() + '개'
          );
        }
      }

      // 2. 생성 작업
      if (itemsToCreate != null && !itemsToCreate.isEmpty()) {
        List<QuoteLineItem> createList = new List<QuoteLineItem>();

        for (Object rowData : itemsToCreate) {
          QuoteLineItem qli = createQuoteLineItemFromData(quoteId, rowData);
          createList.add(qli);
        }

        if (!createList.isEmpty()) {
          insert createList;
          System.debug('생성된 견적 행아이템: ' + createList.size() + '개');

          // 생성된 아이템들의 ID를 수집
          for (QuoteLineItem qli : createList) {
            createdItemIds.add(qli.Id);
          }
        }
      }

      // 3. 업데이트 작업
      if (itemsToUpdate != null && !itemsToUpdate.isEmpty()) {
        List<QuoteLineItem> updateList = new List<QuoteLineItem>();

        for (Object rowData : itemsToUpdate) {
          QuoteLineItem qli = createQuoteLineItemFromData(quoteId, rowData);
          updateList.add(qli);
        }

        if (!updateList.isEmpty()) {
          update updateList;
          System.debug('업데이트된 견적 행아이템: ' + updateList.size() + '개');
        }
      }

      // 5. 견적의 환율 관련 필드 업데이트 (LWC에서 전달받은 적용 환율 정보 사용)
      updateQuoteExchangeRateFields(
        quoteId,
        appliedExchangeRate,
        appliedCurrencyType,
        appliedExchangeRateDate
      );

      result.put('status', 'SUCCESS');
      result.put('createdItemIds', createdItemIds);

      return result;
    } catch (Exception e) {
      System.debug('견적 행아이템 저장 중 오류: ' + e.getMessage());
      System.debug('견적 행아이템 저장 중 오류: ' + e.getStackTraceString());
      throw new AuraHandledException(
        '견적 행아이템 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 데이터로부터 QuoteLineItem 객체를 생성하는 헬퍼 메서드
   */
  private static QuoteLineItem createQuoteLineItemFromData(
    Id quoteId,
    Object rowData
  ) {
    // 안전한 타입 변환을 위해 JSON을 사용
    String jsonString = JSON.serialize(rowData);
    Map<String, Object> row = (Map<String, Object>) JSON.deserializeUntyped(
      jsonString
    );

    // 견적 행아이템 생성
    QuoteLineItem qli = new QuoteLineItem();

    // ID가 있으면 업데이트용으로 설정
    if (
      row.get('salesforceId') != null &&
      String.isNotBlank((String) row.get('salesforceId'))
    ) {
      qli.Id = (String) row.get('salesforceId');
    } else {
      // 새로 생성하는 경우에만 QuoteId 설정 (업데이트 시에는 수정 불가)
      qli.QuoteId = quoteId;
    }

    // 기본 필드들 매핑
    if (row.get('referenceNo') != null) {
      qli.Reference_No__c = (String) row.get('referenceNo');
    }
    if (row.get('productCode') != null) {
      qli.Product_Code__c = (String) row.get('productCode');
    }
    if (row.get('refBOM') != null) {
      qli.Ref_BOM__c = (String) row.get('refBOM');
    }
    if (row.get('productName') != null) {
      qli.Product_Name__c = (String) row.get('productName');
    }
    if (row.get('drawingNo') != null) {
      qli.DWG_No__c = (String) row.get('drawingNo');
    }
    if (row.get('dwgRev') != null) {
      qli.DWG_Rev__c = (String) row.get('dwgRev');
    }
    if (row.get('dwgSheetNo') != null) {
      qli.DWG_Sheet_No__c = (String) row.get('dwgSheetNo');
    }
    // Equipment_Item_No__c 필드는 null로 명시적으로 설정할 수 있어야 함 (조회 필드 삭제 시)
    if (row.containsKey('equipmentItemNoId')) {
      qli.Equipment_Item_No__c = row.get('equipmentItemNoId') != null
        ? (Id) row.get('equipmentItemNoId')
        : null; // Equip Item No (Equipment_Item_No__c)
    }
    // Equipment_Item_No_Text__c 필드 처리 (텍스트 필드)
    if (row.get('equipmentItemNoText') != null) {
      qli.Equipment_Item_No_Text__c = (String) row.get('equipmentItemNoText');
    }
    if (row.get('custItemNo') != null) {
      qli.Cust_Item_No__c = (String) row.get('custItemNo'); // 고객자재번호 (Cust_Item_No__c)
    }
    if (row.get('unit') != null) {
      qli.Est_Unit__c = (String) row.get('unit');
    }
    // Quantity 필드는 항상 1로 고정
    qli.Quantity = 1;

    // Quantity__c 커스텀 필드 처리 (화면에서 입력한 수량)
    if (
      row.get('quantity') != null &&
      String.isNotBlank((String) row.get('quantity'))
    ) {
      qli.Quantity__c = Decimal.valueOf(
        ((String) row.get('quantity'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    } else {
      qli.Quantity__c = 1; // 기본값 1
    }

    // UnitPrice 필드 처리 - totalPrice 값을 사용
    if (
      row.get('totalPrice') != null &&
      String.isNotBlank((String) row.get('totalPrice'))
    ) {
      qli.UnitPrice = Decimal.valueOf(
        ((String) row.get('totalPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    } else {
      qli.UnitPrice = 0; // 기본값 0
    }

    // Unit_Price__c 커스텀 필드 처리 (단가가 직접 입력 가능한 경우에만 값 설정)
    if (
      row.get('unitPrice') != null &&
      String.isNotBlank((String) row.get('unitPrice'))
    ) {
      qli.Unit_Price__c = Decimal.valueOf(
        ((String) row.get('unitPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
      System.debug('Unit_Price__c 설정: ' + qli.Unit_Price__c);
    } else {
      qli.Unit_Price__c = null; // 단가 입력 불가능한 경우 null로 설정
      System.debug('Unit_Price__c null 설정 (단가 입력 불가능)');
    }

    // Total_Price__c 필드 처리 (화면에서 계산된 값을 사용)
    if (
      row.get('totalPrice') != null &&
      String.isNotBlank((String) row.get('totalPrice'))
    ) {
      qli.Total_Price__c = Decimal.valueOf(
        ((String) row.get('totalPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
      System.debug('Total_Price__c 화면에서 받은 값: ' + qli.Total_Price__c);
    } else {
      qli.Total_Price__c = 0;
      System.debug('Total_Price__c 기본값 설정: ' + qli.Total_Price__c);
    }

    // Unit_Price_Foreign__c 필드 처리 (외화 단가)
    if (
      row.get('unitPriceForeign') != null &&
      String.isNotBlank((String) row.get('unitPriceForeign'))
    ) {
      qli.Unit_Price_Foreign__c = Decimal.valueOf(
        ((String) row.get('unitPriceForeign'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
      System.debug('Unit_Price_Foreign__c 설정: ' + qli.Unit_Price_Foreign__c);
    } else {
      qli.Unit_Price_Foreign__c = null; // 값이 없으면 null로 설정
      System.debug('Unit_Price_Foreign__c null 설정 (외화 단가 입력 없음)');
    }

    // Total_Price_Foreign__c 필드 처리 (외화 금액 - 화면에서 계산된 값을 사용)
    if (
      row.get('totalPriceForeign') != null &&
      String.isNotBlank((String) row.get('totalPriceForeign'))
    ) {
      qli.Total_Price_Foreign__c = Decimal.valueOf(
        ((String) row.get('totalPriceForeign'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
      System.debug(
        'Total_Price_Foreign__c 화면에서 받은 값: ' + qli.Total_Price_Foreign__c
      );
    } else {
      qli.Total_Price_Foreign__c = 0; // 기본값 0
      System.debug(
        'Total_Price_Foreign__c 기본값 설정: ' + qli.Total_Price_Foreign__c
      );
    }

    if (row.get('repairNo') != null) {
      qli.Repair_No__c = (String) row.get('repairNo');
    }
    String repairNoLookupId = (String) row.get('repairNoLookupId');
    if (String.isNotBlank(repairNoLookupId)) {
      qli.Case__c = (Id) repairNoLookupId;
    } else {
      qli.Case__c = null;
    }
    if (row.get('note') != null) {
      qli.Remark__c = (String) row.get('note');
    }

    // shouldShowPriceInfo가 true일 때 추가되는 필드들 저장
    if (row.get('deNde') != null) {
      qli.DE_NDE__c = (String) row.get('deNde');
    }
    if (row.get('equipmentType') != null) {
      qli.Equipment_Type__c = (String) row.get('equipmentType');
    }
    if (
      row.get('equipmentQuantity') != null &&
      String.isNotBlank((String) row.get('equipmentQuantity'))
    ) {
      qli.Equipment_Quantity__c = Decimal.valueOf(
        ((String) row.get('equipmentQuantity'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }
    if (row.get('service') != null) {
      qli.Service__c = (String) row.get('service');
    }
    if (row.get('product') != null) {
      qli.Product__c = (String) row.get('product');
    }
    if (row.get('apiPlan') != null) {
      qli.API_Plan__c = (String) row.get('apiPlan');
    }

    if (
      row.get('listPrice') != null &&
      String.isNotBlank((String) row.get('listPrice'))
    ) {
      qli.List_Price__c = Decimal.valueOf(
        ((String) row.get('listPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }
    if (
      row.get('listPriceTotal') != null &&
      String.isNotBlank((String) row.get('listPriceTotal'))
    ) {
      qli.List_Price_Total__c = Decimal.valueOf(
        ((String) row.get('listPriceTotal'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }

    // Direct Cost fields
    if (
      row.get('directPrice') != null &&
      String.isNotBlank((String) row.get('directPrice'))
    ) {
      qli.Direct_Cost__c = Decimal.valueOf(
        ((String) row.get('directPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }
    if (
      row.get('directTotalPrice') != null &&
      String.isNotBlank((String) row.get('directTotalPrice'))
    ) {
      qli.Direct_Cost_Total__c = Decimal.valueOf(
        ((String) row.get('directTotalPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }

    // Cost field
    if (
      row.get('cost2') != null && String.isNotBlank((String) row.get('cost2'))
    ) {
      qli.Cost__c = Decimal.valueOf(
        ((String) row.get('cost2'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }

    // Cost Total field
    if (
      row.get('costTotalPrice') != null &&
      String.isNotBlank((String) row.get('costTotalPrice'))
    ) {
      qli.Total_Cost__c = Decimal.valueOf(
        ((String) row.get('costTotalPrice'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }

    // 필터값들 저장
    if (row.get('priceType') != null) {
      qli.Price_Type__c = (String) row.get('priceType');
    }
    // refurbishLevel과 referenceFlag는 항상 설정 (row에서 직접 가져옴, priceInfo와 무관)
    if (row.containsKey('refurbishLevel')) {
      String refurbishLevel = (String) row.get('refurbishLevel');
      qli.Ref_Level__c = String.isNotBlank(refurbishLevel)
        ? refurbishLevel
        : null;
    }
    if (row.containsKey('referenceFlag')) {
      String referenceFlag = (String) row.get('referenceFlag');
      qli.Reference_Flag__c = String.isNotBlank(referenceFlag)
        ? referenceFlag
        : null;
    }
    // surcharge 필드들도 row에서 직접 가져옴 (priceInfo와 무관)
    if (
      row.containsKey('surchargeOring') &&
      row.get('surchargeOring') != null &&
      String.isNotBlank((String) row.get('surchargeOring'))
    ) {
      qli.Material_Change_Oring__c = Decimal.valueOf(
        ((String) row.get('surchargeOring'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }
    if (
      row.containsKey('surchargeFace') &&
      row.get('surchargeFace') != null &&
      String.isNotBlank((String) row.get('surchargeFace'))
    ) {
      qli.Material_Change_Face__c = Decimal.valueOf(
        ((String) row.get('surchargeFace'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }
    if (
      row.containsKey('surchargeMatl') &&
      row.get('surchargeMatl') != null &&
      String.isNotBlank((String) row.get('surchargeMatl'))
    ) {
      qli.Material_Change_Metal__c = Decimal.valueOf(
        ((String) row.get('surchargeMatl'))
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '')
      );
    }

    // PricebookEntryId 매핑 (productCategory 필드에서 PricebookEntry Id 가져오기)
    // 기존 QLI의 경우 PricebookEntryId 수정할 수 없으므로 새로 생성하는 경우에만 설정
    if (
      qli.Id == null &&
      row.get('productCategory') != null &&
      String.isNotBlank((String) row.get('productCategory'))
    ) {
      qli.PricebookEntryId = (Id) row.get('productCategory');
    }

    // 순서 설정
    if (row.get('order') != null) {
      qli.SortOrder = (Integer) row.get('order');
    }

    // 단가정보 매핑 — priceInfo가 있으면 빈 값도 포함해서 무조건 덮어씀 (null로 클리어)
    if (row.get('priceInfo') != null) {
      String priceInfoJson = JSON.serialize(row.get('priceInfo'));
      Map<String, Object> priceInfo = (Map<String, Object>) JSON.deserializeUntyped(
        priceInfoJson
      );

      String prevPrice = (String) priceInfo.get('Previous_Price__c');
      qli.Previous_Price__c = String.isNotBlank(prevPrice)
        ? Decimal.valueOf(
            prevPrice.trim().replaceAll(' ', '').replaceAll(',', '')
          )
        : null;

      String baseCost = (String) priceInfo.get('Base_Cost__c');
      qli.Base_Cost__c = String.isNotBlank(baseCost)
        ? Decimal.valueOf(
            baseCost.trim().replaceAll(' ', '').replaceAll(',', '')
          )
        : null;

      String salesPrice = (String) priceInfo.get('Sales_Price__c');
      qli.Sales_Price__c = String.isNotBlank(salesPrice)
        ? Decimal.valueOf(
            salesPrice.trim().replaceAll(' ', '').replaceAll(',', '')
          )
        : null;

      // List_Price__c는 사용자가 직접 입력하는 값이므로 priceInfo 객체 대신 row 객체에서 가져옴
      if (
        row.get('listPrice') != null &&
        String.isNotBlank((String) row.get('listPrice'))
      ) {
        qli.List_Price__c = Decimal.valueOf(
          ((String) row.get('listPrice'))
            .trim()
            .replaceAll(' ', '')
            .replaceAll(',', '')
        );
      }

      // List_Price_API__c는 API에서 조회한 값이므로 priceInfo 객체에서 가져옴
      String listPriceApi = (String) priceInfo.get('List_Price_API__c');
      if (String.isNotBlank(listPriceApi)) {
        Decimal listPriceApiDecimal = Decimal.valueOf(
          listPriceApi.trim().replaceAll(' ', '').replaceAll(',', '')
        );
        qli.List_Price_API__c = listPriceApiDecimal.setScale(
          0,
          System.RoundingMode.DOWN
        );
      } else {
        qli.List_Price_API__c = null;
      }

      String priceKu = (String) priceInfo.get('Price_Ku__c');
      qli.Price_Ku__c = String.isNotBlank(priceKu) ? priceKu : null;

      String baseDate = (String) priceInfo.get('Base_Date__c');
      qli.Base_Date__c = String.isNotBlank(baseDate)
        ? Date.valueOf(baseDate)
        : null;

      String expDelivery = (String) priceInfo.get('EXP_Delivery__c');
      qli.EXP_Delivery__c = String.isNotBlank(expDelivery)
        ? Date.valueOf(expDelivery)
        : null;

      String leadTime = (String) priceInfo.get('Lead_Time__c');
      qli.Lead_Time__c = String.isNotBlank(leadTime) ? leadTime : null;

      String referenceLevel = (String) priceInfo.get('Reference_Level__c');
      qli.Reference_Level__c = String.isNotBlank(referenceLevel)
        ? referenceLevel
        : null;

      // REQ-SAL-002: ERP 표준원가 3개 값 (IF-ERP-001 응답 StdDirCost·StdProductCost·StdCostDate)
      qli.Std_Dir_Cost__c = toStdCost(
        (String) priceInfo.get('Std_Dir_Cost__c')
      );
      qli.Std_Product_Cost__c = toStdCost(
        (String) priceInfo.get('Std_Product_Cost__c')
      );
      String stdCostDate = (String) priceInfo.get('Std_Cost_Date__c');
      qli.Std_Cost_Date__c = String.isNotBlank(stdCostDate)
        ? Date.valueOf(stdCostDate.trim())
        : null;
      // Ref_Level__c, Reference_Flag__c, Material_Change 필드들은 row에서 직접 가져옴
      // priceInfo에서는 읽지 않음 (필드명 통일)
    }

    return qli;
  }

  /**
   * REQ-SAL-002: 표준원가 금액 문자열 → Decimal(소수 2자리, HALF_UP). 빈 값이면 null
   */
  private static Decimal toStdCost(String value) {
    if (String.isBlank(value)) {
      return null;
    }
    return Decimal.valueOf(value.trim().replaceAll(' ', '').replaceAll(',', ''))
      .setScale(2, System.RoundingMode.HALF_UP);
  }

  // /**
  //  * 기존 견적 행아이템 조회
  //  */
  @AuraEnabled(cacheable=false)
  public static List<Map<String, Object>> getExistingQuoteLineItems(
    Id quoteId
  ) {
    try {
      System.debug('getExistingQuoteLineItems 실행');
      System.debug('quoteId: ' + quoteId);

      // 기존 견적 행아이템 조회
      List<QuoteLineItem> existingItems = [
        SELECT
          Id,
          Reference_No__c,
          Product_Code__c,
          Ref_BOM__c,
          Product_Name__c,
          DWG_No__c,
          DWG_Rev__c,
          DWG_Sheet_No__c,
          Equipment_Item_No__c,
          Equipment_Item_No__r.Name,
          Equipment_Item_No_Text__c,
          Cust_Item_No__c,
          Est_Unit__c,
          Repair_No__c,
          Case__c,
          Remark__c,
          SortOrder,
          Previous_Price__c,
          Base_Cost__c,
          Sales_Price__c,
          Price_Ku__c,
          Base_Date__c,
          EXP_Delivery__c,
          Lead_Time__c,
          Ref_Level__c,
          Reference_Flag__c,
          Material_Change_Oring__c,
          Material_Change_Face__c,
          Material_Change_Metal__c,
          Product2Id,
          Product2.Name,
          Quantity__c,
          Unit_Price__c,
          Unit_Price_Foreign__c,
          Total_Price__c,
          Total_Price_Foreign__c,
          LineNumber,
          PricebookEntryId,
          quoteId,
          Price_Type__c,
          Reference_Level__c,
          Std_Dir_Cost__c,
          Std_Product_Cost__c,
          Std_Cost_Date__c,
          // shouldShowPriceInfo가 true일 때 추가되는 필드들
          DE_NDE__c,
          Equipment_Type__c,
          Equipment_Quantity__c,
          Service__c,
          Product__c,
          API_Plan__c,
          // Order_Unit_Price__c,
          // Order_Total_Price__c,
          Direct_Cost__c,
          Direct_Cost_Total__c,
          Cost__c,
          Total_Cost__c,
          // List Price 관련 필드들
          List_Price__c,
          List_Price_API__c,
          List_Price_Total__c
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
        ORDER BY SortOrder ASC
      ];

      System.debug('조회된 견적 행아이템 수: ' + existingItems.size());
      System.debug(
        '조회된 견적 행아이템: ' + JSON.serializePretty(existingItems)
      );

      List<Map<String, Object>> result = new List<Map<String, Object>>();

      for (QuoteLineItem item : existingItems) {
        Map<String, Object> rowData = new Map<String, Object>();

        // 기본 필드들 매핑
        rowData.put('Id', item.Id);
        rowData.put('salesforceId', item.Id); // Salesforce ID를 별도 필드로 저장
        rowData.put('order', item.SortOrder != null ? item.SortOrder : 1);
        rowData.put(
          'referenceNo',
          item.Reference_No__c != null ? item.Reference_No__c : ''
        );
        rowData.put(
          'productCode',
          item.Product_Code__c != null ? item.Product_Code__c : ''
        );
        rowData.put('refBOM', item.Ref_BOM__c != null ? item.Ref_BOM__c : '');
        rowData.put(
          'productName',
          item.Product_Name__c != null ? item.Product_Name__c : ''
        );
        rowData.put(
          'productCategory',
          item.PricebookEntryId != null ? item.PricebookEntryId : ''
        ); // PricebookEntryId를 productCategory로 매핑
        rowData.put('drawingNo', item.DWG_No__c != null ? item.DWG_No__c : '');
        rowData.put('dwgRev', item.DWG_Rev__c != null ? item.DWG_Rev__c : '');
        rowData.put(
          'dwgSheetNo',
          item.DWG_Sheet_No__c != null ? item.DWG_Sheet_No__c : ''
        );
        rowData.put(
          'equipmentItemNoId',
          item.Equipment_Item_No__c != null ? item.Equipment_Item_No__c : null
        ); // Equip Item No (Equipment_Item_No__c) - 조회 필드 ID
        rowData.put(
          'equipmentItemNo',
          item.Equipment_Item_No__r != null &&
            item.Equipment_Item_No__r.Name != null
            ? item.Equipment_Item_No__r.Name
            : ''
        ); // Equip Item No 표시명
        rowData.put(
          'equipmentItemNoText',
          item.Equipment_Item_No_Text__c != null
            ? item.Equipment_Item_No_Text__c
            : ''
        ); // Equip Item No Text (Equipment_Item_No_Text__c) - 텍스트 필드
        rowData.put(
          'custItemNo',
          item.Cust_Item_No__c != null ? item.Cust_Item_No__c : ''
        ); // 고객자재번호 (Cust_Item_No__c)
        rowData.put('unit', item.Est_Unit__c != null ? item.Est_Unit__c : '');

        rowData.put(
          'quantity',
          item.Quantity__c != null ? item.Quantity__c.toString() : ''
        );
        rowData.put(
          'unitPrice',
          item.Unit_Price__c != null ? item.Unit_Price__c.toString() : ''
        );
        rowData.put(
          'unitPriceForeign',
          item.Unit_Price_Foreign__c != null
            ? item.Unit_Price_Foreign__c.toString()
            : ''
        );
        rowData.put(
          'totalPrice',
          item.Total_Price__c != null ? item.Total_Price__c.toString() : ''
        );
        rowData.put(
          'totalPriceForeign',
          item.Total_Price_Foreign__c != null
            ? item.Total_Price_Foreign__c.toString()
            : ''
        );
        rowData.put(
          'repairNo',
          item.Repair_No__c != null ? item.Repair_No__c : ''
        );
        rowData.put(
          'repairNoLookupId',
          item.Case__c != null ? (String) item.Case__c : null
        );
        rowData.put('note', item.Remark__c != null ? item.Remark__c : '');

        // shouldShowPriceInfo가 true일 때 추가되는 필드들 매핑
        rowData.put('deNde', item.DE_NDE__c != null ? item.DE_NDE__c : '');
        rowData.put(
          'equipmentType',
          item.Equipment_Type__c != null ? item.Equipment_Type__c : ''
        );
        rowData.put(
          'equipmentQuantity',
          item.Equipment_Quantity__c != null
            ? item.Equipment_Quantity__c.toString()
            : ''
        );
        rowData.put('service', item.Service__c != null ? item.Service__c : '');
        rowData.put('product', item.Product__c != null ? item.Product__c : '');
        rowData.put(
          'apiPlan',
          item.API_Plan__c != null ? item.API_Plan__c : ''
        );
        // rowData.put('orderUnitPrice', item.Order_Unit_Price__c != null ? item.Order_Unit_Price__c.toString() : '');
        // rowData.put('orderTotalPrice', item.Order_Total_Price__c != null ? item.Order_Total_Price__c.toString() : '');
        rowData.put(
          'directPrice',
          item.Direct_Cost__c != null ? item.Direct_Cost__c.toString() : ''
        );
        rowData.put(
          'directTotalPrice',
          item.Direct_Cost_Total__c != null
            ? item.Direct_Cost_Total__c.toString()
            : ''
        );
        rowData.put(
          'cost2',
          item.Cost__c != null ? item.Cost__c.toString() : ''
        );
        rowData.put(
          'costTotalPrice',
          item.Total_Cost__c != null ? item.Total_Cost__c.toString() : ''
        );

        rowData.put(
          'listPrice',
          item.List_Price__c != null ? item.List_Price__c.toString() : ''
        );
        rowData.put(
          'listPriceTotal',
          item.List_Price_Total__c != null
            ? item.List_Price_Total__c.toString()
            : ''
        );

        // 필터값들 매핑
        rowData.put(
          'priceType',
          item.Price_Type__c != null ? item.Price_Type__c : ''
        );
        rowData.put(
          'refurbishLevel',
          item.Ref_Level__c != null ? item.Ref_Level__c : ''
        );
        rowData.put(
          'referenceFlag',
          item.Reference_Flag__c != null ? item.Reference_Flag__c : ''
        );
        rowData.put(
          'surchargeOring',
          item.Material_Change_Oring__c != null
            ? item.Material_Change_Oring__c.toString()
            : '0'
        );
        rowData.put(
          'surchargeFace',
          item.Material_Change_Face__c != null
            ? item.Material_Change_Face__c.toString()
            : '0'
        );
        rowData.put(
          'surchargeMatl',
          item.Material_Change_Metal__c != null
            ? item.Material_Change_Metal__c.toString()
            : '0'
        );

        // UI 상태 필드들
        rowData.put('priceRowId', item.Id + '_price');
        rowData.put('detailRowId', item.Id + '_detail');
        rowData.put('selectedClass', '');
        rowData.put('priceExpanded', false);
        rowData.put('detailExpanded', false);
        rowData.put('details', new List<Object>());

        // 단가정보 매핑
        Map<String, Object> priceInfo = new Map<String, Object>();
        priceInfo.put(
          'Previous_Price__c',
          item.Previous_Price__c != null
            ? item.Previous_Price__c.toString()
            : ''
        );
        priceInfo.put(
          'Base_Cost__c',
          item.Base_Cost__c != null ? item.Base_Cost__c.toString() : ''
        );
        priceInfo.put(
          'Sales_Price__c',
          item.Sales_Price__c != null ? item.Sales_Price__c.toString() : ''
        );
        priceInfo.put(
          'List_Price_API__c',
          item.List_Price_API__c != null
            ? item.List_Price_API__c.toString()
            : ''
        );
        priceInfo.put(
          'Price_Ku__c',
          item.Price_Ku__c != null ? item.Price_Ku__c : ''
        );
        priceInfo.put(
          'Base_Date__c',
          item.Base_Date__c != null ? item.Base_Date__c : null
        );
        priceInfo.put(
          'EXP_Delivery__c',
          item.EXP_Delivery__c != null ? item.EXP_Delivery__c : null
        );
        priceInfo.put(
          'Lead_Time__c',
          item.Lead_Time__c != null ? item.Lead_Time__c : ''
        );
        priceInfo.put(
          'Reference_Level__c',
          item.Reference_Level__c != null ? item.Reference_Level__c : ''
        );
        // REQ-SAL-002: ERP 표준원가 3개 값
        priceInfo.put(
          'Std_Dir_Cost__c',
          item.Std_Dir_Cost__c != null ? item.Std_Dir_Cost__c.toString() : ''
        );
        priceInfo.put(
          'Std_Product_Cost__c',
          item.Std_Product_Cost__c != null
            ? item.Std_Product_Cost__c.toString()
            : ''
        );
        priceInfo.put('Std_Cost_Date__c', item.Std_Cost_Date__c);
        // Ref_Level__c, Reference_Flag__c, Material_Change 필드들은 row의 refurbishLevel, referenceFlag, surchargeOring/Face/Matl로 직접 매핑되므로 priceInfo에는 포함하지 않음

        rowData.put('priceInfo', priceInfo);

        result.add(rowData);
      }

      System.debug('변환된 데이터: ' + JSON.serializePretty(result));

      return result;
    } catch (Exception e) {
      System.debug('기존 견적 행아이템 조회 중 오류: ' + e.getMessage());
      System.debug(
        '기존 견적 행아이템 조회 중 오류: ' + e.getStackTraceString()
      );
      throw new AuraHandledException(
        '기존 견적 행아이템 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 견적의 Account/Opportunity 정보 조회
   */
  @AuraEnabled(cacheable=false)
  public static Map<String, String> getQuoteAccountOpportunityInfo(Id quoteId) {
    try {
      System.debug('getQuoteAccountOpportunityInfo 실행 - quoteId: ' + quoteId);

      List<Quote> quoteList = [
        SELECT
          Id,
          AccountId,
          Account.Cust_Cd__c,
          Account.Co_Cd__c,
          Account.Assign_Yn__c, //사용여부
          Use_Cust__c, // 사용처
          Use_Cust__r.Rep_Cust_Cd__c, // 사용처의 대표거래처코드
          Use_Cust__r.Cust_Cd__c, // 사용처의 거래처코드
          Currency__c, // 현재 시점 화폐단위
          Last_Applied_Exchange_Rate__c, //최종 적용 환율
          Last_Applied_Currency_Type__c, // 최종 적용 화폐단위
          Last_Exchange_Rate_Date__c, // 최종 적용 환율 일자
          Opportunity.recordTypeId,
          Opportunity.RecordType.DeveloperName,
          Opportunity.RecordType.Name,
          Opportunity.Type
        FROM Quote
        WHERE Id = :quoteId
        LIMIT 1
      ];

      Map<String, String> result = new Map<String, String>();

      if (!quoteList.isEmpty()) {
        result.put('custCd', quoteList[0].Account?.Cust_Cd__c ?? '');
        result.put('coCd', quoteList[0].Account?.Co_Cd__c ?? '');
        result.put('assignYn', quoteList[0].Account?.Assign_Yn__c ?? '');
        result.put(
          'useCustId',
          quoteList[0].Use_Cust__c != null
            ? String.valueOf(quoteList[0].Use_Cust__c)
            : ''
        );
        result.put(
          'useCustRepCustCd',
          quoteList[0].Use_Cust__r?.Rep_Cust_Cd__c ?? ''
        );
        result.put('useCustCustCd', quoteList[0].Use_Cust__r?.Cust_Cd__c ?? '');
        result.put('currency', quoteList[0].Currency__c ?? '');

        // CurrencyType에서 ConversionRate 가져오기 (계산은 JS에서 수행)
        String currencyCode = quoteList[0].Currency__c;
        String krwConversionRate = '';
        String targetConversionRate = '';

        if (String.isNotBlank(currencyCode) && currencyCode != 'KRW') {
          try {
            // KRW의 ConversionRate 조회
            List<CurrencyType> krwCurrency = [
              SELECT IsoCode, ConversionRate
              FROM CurrencyType
              WHERE IsoCode = 'KRW'
              LIMIT 1
            ];

            // 대상 통화의 ConversionRate 조회
            List<CurrencyType> targetCurrency = [
              SELECT IsoCode, ConversionRate
              FROM CurrencyType
              WHERE IsoCode = :currencyCode
              LIMIT 1
            ];

            if (!krwCurrency.isEmpty()) {
              krwConversionRate = String.valueOf(krwCurrency[0].ConversionRate);
            }

            if (!targetCurrency.isEmpty()) {
              targetConversionRate = String.valueOf(
                targetCurrency[0].ConversionRate
              );
            }
          } catch (Exception e) {
            System.debug('CurrencyType 조회 중 오류: ' + e.getMessage());
          }
        }

        result.put('krwConversionRate', krwConversionRate);
        result.put('targetConversionRate', targetConversionRate);
        result.put(
          'optyRecordTypeName',
          quoteList[0].Opportunity?.RecordType?.DeveloperName ?? ''
        );
        result.put('optyType', quoteList[0].Opportunity?.Type ?? '');

        // Last 환율 정보 추가
        result.put(
          'lastAppliedExchangeRate',
          quoteList[0].Last_Applied_Exchange_Rate__c ?? ''
        );
        result.put(
          'lastAppliedCurrencyType',
          quoteList[0].Last_Applied_Currency_Type__c ?? ''
        );
        result.put(
          'lastExchangeRateDate',
          quoteList[0].Last_Exchange_Rate_Date__c != null
            ? String.valueOf(quoteList[0].Last_Exchange_Rate_Date__c)
            : ''
        );
      } else {
        // 기본값 설정
        result.put('custCd', '');
        result.put('coCd', '1000');
        result.put('assignYn', '');
        result.put('currency', '');
        result.put('krwConversionRate', '');
        result.put('targetConversionRate', '');
        result.put('optyRecordTypeName', '');
        result.put('lastAppliedExchangeRate', '');
        result.put('lastAppliedCurrencyType', '');
        result.put('lastExchangeRateDate', '');
        result.put('useCustId', null);
        result.put('useCustRepCustCd', null);
        result.put('useCustCustCd', null);
      }

      System.debug('Account Opportunity 정보 조회 결과: ' + result);
      return result;
    } catch (Exception e) {
      System.debug(
        '견적 Account Opportunity 정보 조회 중 오류: ' + e.getMessage()
      );
      throw new AuraHandledException(
        '견적 Account Opportunity 정보 조회 중 오류가 발생했습니다: ' +
        e.getMessage()
      );
    }
  }

  /**
   * 활성화된 제품(PriceBookEntry) 조회
   */
  @AuraEnabled(cacheable=false)
  public static List<Map<String, String>> getActivePricebookEntries() {
    try {
      System.debug('getActivePricebookEntries 실행');

      // Is_Basic__c = TRUE 인 활성화된 PricebookEntry 조회
      List<PricebookEntry> pricebookEntries;
      if (Test.isRunningTest()) {
        // 테스트 컨텍스트에서는 Test.getStandardPricebookId() 사용
        Id standardPricebookId = Test.getStandardPricebookId();
        pricebookEntries = [
          SELECT
            Id,
            Name,
            Product2Id,
            Product2.Name,
            Product2.ProductCode,
            Product2.Product_Code__c,
            UnitPrice,
            Product2.Is_Basic__c,
            Product2.Is_Basic_AM__c
          FROM PricebookEntry
          WHERE
            (Product2.Is_Basic__c = TRUE
            OR Product2.Is_Basic_AM__c = TRUE)
            AND IsActive = TRUE
          ORDER BY Product2.Name ASC
        ];
      } else {
        pricebookEntries = [
          SELECT
            Id,
            Name,
            Product2Id,
            Product2.Name,
            Product2.ProductCode,
            Product2.Product_Code__c,
            UnitPrice,
            Product2.Is_Basic__c,
            Product2.Is_Basic_AM__c
          FROM PricebookEntry
          WHERE
            (Product2.Is_Basic__c = TRUE
            OR Product2.Is_Basic_AM__c = TRUE)
            AND IsActive = TRUE
            AND CurrencyIsoCode = 'KRW'
          ORDER BY Product2.Name ASC
        ];
      }

      System.debug('조회된 활성 PricebookEntry 수: ' + pricebookEntries.size());

      List<Map<String, String>> result = new List<Map<String, String>>();

      for (PricebookEntry entry : pricebookEntries) {
        Map<String, String> entryOption = new Map<String, String>();
        entryOption.put('value', entry.Id); // 선택값으로 PricebookEntry Id 사용
        entryOption.put('label', entry.Product2.Name); // 표시용으로 Product Name 사용
        entryOption.put('productId', entry.Product2Id); // Product2Id (참조용)
        entryOption.put(
          'productCode',
          entry.Product2.ProductCode != null ? entry.Product2.ProductCode : ''
        ); // ProductCode (참조용)
        entryOption.put(
          'productCodeCustom',
          entry.Product2.Product_Code__c != null
            ? entry.Product2.Product_Code__c
            : ''
        ); // Product_Code__c (커스텀 필드)
        entryOption.put(
          'unitPrice',
          entry.UnitPrice != null ? entry.UnitPrice.toString() : ''
        ); // 단가 (참조용)
        entryOption.put(
          'isBasic',
          String.valueOf(
            entry.Product2.Is_Basic__c != null
              ? entry.Product2.Is_Basic__c
              : false
          )
        );
        entryOption.put(
          'isBasicAM',
          String.valueOf(
            entry.Product2.Is_Basic_AM__c != null
              ? entry.Product2.Is_Basic_AM__c
              : false
          )
        );
        result.add(entryOption);
      }

      System.debug(
        '변환된 PricebookEntry 옵션: ' + JSON.serializePretty(result)
      );

      return result;
    } catch (Exception e) {
      System.debug('활성 PricebookEntry 조회 중 오류: ' + e.getMessage());
      System.debug(
        '활성 PricebookEntry 조회 중 오류: ' + e.getStackTraceString()
      );
      throw new AuraHandledException(
        '활성 PricebookEntry 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 견적의 환율 관련 필드 업데이트
   * LWC에서 적용된 환율 정보를 Quote의 Last 필드에 저장
   * @param quoteId 견적 ID
   * @param appliedExchangeRate LWC에서 적용된 환율 (null이면 현재 환율 조회)
   * @param appliedCurrencyType LWC에서 적용된 화폐단위 (null이면 Currency__c 사용)
   * @param appliedExchangeRateDate LWC에서 적용된 환율 일자 (null이면 오늘 날짜)
   */
  private static void updateQuoteExchangeRateFields(
    Id quoteId,
    String appliedExchangeRate,
    String appliedCurrencyType,
    String appliedExchangeRateDate
  ) {
    try {
      System.debug('updateQuoteExchangeRateFields 실행 - quoteId: ' + quoteId);
      System.debug('appliedExchangeRate: ' + appliedExchangeRate);
      System.debug('appliedCurrencyType: ' + appliedCurrencyType);
      System.debug('appliedExchangeRateDate: ' + appliedExchangeRateDate);

      // Quote 조회
      List<Quote> quoteList = [
        SELECT Id, Currency__c
        FROM Quote
        WHERE Id = :quoteId
        LIMIT 1
      ];

      if (quoteList.isEmpty()) {
        System.debug('견적을 찾을 수 없습니다: ' + quoteId);
        return;
      }

      Quote quote = quoteList[0];
      String currencyCode = quote.Currency__c;

      System.debug('조회된 Quote의 Currency__c: ' + currencyCode);

      // Currency가 비어있으면 업데이트 불필요
      if (String.isBlank(currencyCode)) {
        System.debug('Currency가 비어있어 환율 정보 업데이트를 건너뜁니다.');
        return;
      }

      // LWC에서 전달받은 환율 정보 사용
      String exchangeRate = '';
      String currencyType = '';
      Date exchangeRateDate = null;

      // LWC에서 환율 정보를 전달받은 경우 해당 값 사용
      if (String.isNotBlank(appliedExchangeRate)) {
        exchangeRate = appliedExchangeRate;
        currencyType = String.isNotBlank(appliedCurrencyType)
          ? appliedCurrencyType
          : currencyCode;

        // 날짜 문자열을 Date로 변환
        if (String.isNotBlank(appliedExchangeRateDate)) {
          try {
            exchangeRateDate = Date.valueOf(appliedExchangeRateDate);
          } catch (Exception e) {
            System.debug('날짜 변환 실패, 오늘 날짜 사용: ' + e.getMessage());
            exchangeRateDate = Date.today();
          }
        } else {
          exchangeRateDate = Date.today();
        }

        System.debug(
          'LWC에서 전달받은 환율 정보 사용: ExchangeRate=' +
            exchangeRate +
            ', CurrencyType=' +
            currencyType +
            ', Date=' +
            exchangeRateDate
        );
      } else {
        // LWC에서 환율 정보를 전달받지 않은 경우 업데이트하지 않음
        // (기존 값 유지 - "현재 환율 적용" 버튼을 누르지 않았으면 기존 값으로 저장되어야 함)
        System.debug(
          'LWC에서 환율 정보를 전달받지 않아 기존 값 유지 (업데이트하지 않음)'
        );
        return;
      }

      // exchangeRate가 설정되었을 때만 업데이트
      if (String.isNotBlank(exchangeRate)) {
        // Quote 업데이트
        Quote quoteToUpdate = new Quote(Id = quoteId);
        quoteToUpdate.Last_Applied_Exchange_Rate__c = exchangeRate;
        quoteToUpdate.Last_Applied_Currency_Type__c = currencyType;
        quoteToUpdate.Last_Exchange_Rate_Date__c = exchangeRateDate;

        update quoteToUpdate;

        System.debug(
          '환율 정보 업데이트 완료: ExchangeRate=' +
            exchangeRate +
            ', CurrencyType=' +
            currencyType +
            ', Date=' +
            exchangeRateDate
        );
      } else {
        System.debug('환율 정보가 설정되지 않아 업데이트를 건너뜁니다.');
      }
    } catch (Exception e) {
      System.debug('환율 정보 업데이트 중 오류: ' + e.getMessage());
      System.debug('환율 정보 업데이트 중 오류: ' + e.getStackTraceString());
      // 오류가 발생해도 저장 프로세스는 계속 진행되도록 예외를 던지지 않음
    }
  }

  /**
   * Asset을 Item_No__c 필드와 사용처(AccountId)로 검색
   * @param itemNo Item_No__c 값
   * @param useCustId 사용처 Account ID (Use_Cust__c)
   * @return Asset ID (없으면 null)
   */
  @AuraEnabled(cacheable=false)
  public static Id searchAssetByItemNo(
    String itemNo,
    Id useCustId,
    String useCustRepCustCd,
    String useCustCustCd
  ) {
    try {
      if (String.isBlank(itemNo)) {
        return null;
      }

      List<Asset> assets = new List<Asset>();

      // Rep_Cust_Cd__c가 있으면 그것을 사용, 없으면 Cust_Cd__c 사용
      if (String.isNotBlank(useCustRepCustCd)) {
        // F_Account_Rep_Cust_Cd__c로 검색
        assets = [
          SELECT Id
          FROM Asset
          WHERE
            Item_No__c = :itemNo
            AND F_Account_Rep_Cust_Cd__c = :useCustRepCustCd
          LIMIT 1
        ];
      } else if (String.isNotBlank(useCustCustCd)) {
        // F_Account_Cust_Cd__c로 검색
        assets = [
          SELECT Id
          FROM Asset
          WHERE Item_No__c = :itemNo AND F_Account_Cust_Cd__c = :useCustCustCd
          LIMIT 1
        ];
      }

      if (assets.size() > 0) {
        return assets[0].Id;
      }

      return null;
    } catch (Exception e) {
      throw new AuraHandledException(
        'Asset 검색 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
