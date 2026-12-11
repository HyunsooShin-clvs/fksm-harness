public with sharing class Ctr_QuoteLineDetail {
  /**
   * 견적 행아이템 상세 조회
   * 특정 견적 행아이템의 상세 정보들을 조회
   */
  @AuraEnabled
  public static List<Map<String, Object>> getQuoteLineDetails(
    Id quoteLineItemId
  ) {
    try {
      System.debug('getQuoteLineDetails 실행');
      System.debug('quoteLineItemId: ' + quoteLineItemId);

      // CRUD 권한 검증
      if (!Schema.sObjectType.QuoteLineDetail__c.isAccessible()) {
        throw new AuraHandledException(
          '견적 행아이템 상세 조회 권한이 없습니다.'
        );
      }

      // 견적 행아이템 상세 조회
      List<QuoteLineDetail__c> details = [
        SELECT
          Id,
          QuoteLineItem__c,
          // Account__c,
          Sort_Order__c,
          Dwg_Ref__c,
          Detail_Product_Code__c,
          Detail_Name__c,
          Unit__c,
          Quantity__c,
          Unit_Price__c,
          Unit_Price_Foreign__c,
          Total_Price__c,
          Total_Price_Foreign__c,
          Remarks__c
        FROM QuoteLineDetail__c
        WHERE QuoteLineItem__c = :quoteLineItemId
        ORDER BY Sort_Order__c ASC
      ];

      System.debug('조회된 견적 행아이템 상세 수: ' + details.size());

      List<Map<String, Object>> result = new List<Map<String, Object>>();

      for (QuoteLineDetail__c detail : details) {
        Map<String, Object> detailData = convertQuoteLineDetailToMap(detail);
        result.add(detailData);
      }

      System.debug(
        '변환된 견적 행아이템 상세 데이터: ' + JSON.serializePretty(result)
      );

      return result;
    } catch (Exception e) {
      System.debug('견적 행아이템 상세 조회 중 오류: ' + e.getMessage());
      System.debug(
        '견적 행아이템 상세 조회 중 오류: ' + e.getStackTraceString()
      );
      throw new AuraHandledException(
        '견적 행아이템 상세 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 견적 행아이템 상세 저장
   * 생성, 수정, 삭제 작업을 한번에 처리
   */
  @AuraEnabled
  public static String saveQuoteLineDetails(
    Id quoteLineItemId,
    List<Object> detailsToCreate,
    List<Object> detailsToUpdate,
    List<String> detailsToDelete
  ) {
    try {
      System.debug('saveQuoteLineDetails 실행');
      System.debug('quoteLineItemId: ' + quoteLineItemId);
      System.debug('detailsToCreate: ' + JSON.serializePretty(detailsToCreate));
      System.debug('detailsToUpdate: ' + JSON.serializePretty(detailsToUpdate));
      System.debug('detailsToDelete: ' + detailsToDelete);

      // 1. 삭제 작업 먼저 실행
      if (detailsToDelete != null && !detailsToDelete.isEmpty()) {
        List<QuoteLineDetail__c> detailsToDeleteList = [
          SELECT Id
          FROM QuoteLineDetail__c
          WHERE Id IN :detailsToDelete
        ];

        if (!detailsToDeleteList.isEmpty()) {
          delete detailsToDeleteList;
          System.debug(
            '삭제된 견적 행아이템 상세: ' + detailsToDeleteList.size() + '개'
          );
        }
      }

      // 2. 생성 작업
      if (detailsToCreate != null && !detailsToCreate.isEmpty()) {
        List<QuoteLineDetail__c> createList = new List<QuoteLineDetail__c>();

        for (Object detailData : detailsToCreate) {
          QuoteLineDetail__c detail = createQuoteLineDetailFromData(
            quoteLineItemId,
            detailData
          );
          createList.add(detail);
        }

        if (!createList.isEmpty()) {
          insert createList;
          System.debug(
            '생성된 견적 행아이템 상세: ' + createList.size() + '개'
          );
        }
      }

      // 3. 업데이트 작업
      if (detailsToUpdate != null && !detailsToUpdate.isEmpty()) {
        List<QuoteLineDetail__c> updateList = new List<QuoteLineDetail__c>();

        for (Object detailData : detailsToUpdate) {
          QuoteLineDetail__c detail = createQuoteLineDetailFromData(
            quoteLineItemId,
            detailData
          );
          updateList.add(detail);
        }

        if (!updateList.isEmpty()) {
          update updateList;
          System.debug(
            '업데이트된 견적 행아이템 상세: ' + updateList.size() + '개'
          );
        }
      }

      return 'SUCCESS';
    } catch (Exception e) {
      System.debug('견적 행아이템 상세 저장 중 오류: ' + e.getMessage());
      System.debug(
        '견적 행아이템 상세 저장 중 오류: ' + e.getStackTraceString()
      );
      throw new AuraHandledException(
        '견적 행아이템 상세 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * QuoteLineDetail__c를 Map으로 변환하는 헬퍼 메서드
   */
  private static Map<String, Object> convertQuoteLineDetailToMap(
    QuoteLineDetail__c detail
  ) {
    Map<String, Object> detailData = new Map<String, Object>();

    // 기본 필드들 매핑
    detailData.put('Id', detail.Id);
    detailData.put('salesforceId', detail.Id);
    detailData.put('quoteLineItemId', detail.QuoteLineItem__c);
    detailData.put(
      'order',
      detail.Sort_Order__c != null ? detail.Sort_Order__c : 1
    );
    detailData.put(
      'dwgRef',
      detail.Dwg_Ref__c != null ? detail.Dwg_Ref__c : ''
    );
    detailData.put(
      'productCode',
      detail.Detail_Product_Code__c != null ? detail.Detail_Product_Code__c : ''
    );
    detailData.put(
      'productName',
      detail.Detail_Name__c != null ? detail.Detail_Name__c : ''
    );
    detailData.put('unit', detail.Unit__c != null ? detail.Unit__c : '');
    detailData.put(
      'quantity',
      detail.Quantity__c != null ? detail.Quantity__c.toString() : ''
    );
    detailData.put(
      'unitPrice',
      detail.Unit_Price__c != null ? detail.Unit_Price__c.toString() : ''
    );
    detailData.put(
      'unitPriceForeign',
      detail.Unit_Price_Foreign__c != null
        ? detail.Unit_Price_Foreign__c.toString()
        : ''
    );
    detailData.put(
      'totalPrice',
      detail.Total_Price__c != null ? detail.Total_Price__c.toString() : ''
    );
    detailData.put(
      'totalPriceForeign',
      detail.Total_Price_Foreign__c != null
        ? detail.Total_Price_Foreign__c.toString()
        : ''
    );
    detailData.put(
      'remarks',
      detail.Remarks__c != null ? detail.Remarks__c : ''
    );

    return detailData;
  }

  /**
   * 데이터로부터 QuoteLineDetail__c 객체를 생성하는 헬퍼 메서드
   */
  private static QuoteLineDetail__c createQuoteLineDetailFromData(
    Id quoteLineItemId,
    Object detailData
  ) {
    // 안전한 타입 변환을 위해 JSON을 사용
    String jsonString = JSON.serialize(detailData);
    Map<String, Object> detail = (Map<String, Object>) JSON.deserializeUntyped(
      jsonString
    );

    // 견적 행아이템 상세 생성
    QuoteLineDetail__c qld = new QuoteLineDetail__c();

    // ID 설정
    setQuoteLineDetailId(qld, detail, quoteLineItemId);

    // 기본 필드들 매핑
    setQuoteLineDetailFields(qld, detail);

    return qld;
  }

  /**
   * QuoteLineDetail__c ID 설정 헬퍼 메서드
   */
  private static void setQuoteLineDetailId(
    QuoteLineDetail__c qld,
    Map<String, Object> detail,
    Id quoteLineItemId
  ) {
    if (
      detail.get('salesforceId') != null &&
      String.isNotBlank((String) detail.get('salesforceId'))
    ) {
      qld.Id = (String) detail.get('salesforceId');
    } else {
      qld.QuoteLineItem__c = quoteLineItemId;
    }
  }

  /**
   * QuoteLineDetail__c 필드 설정 헬퍼 메서드
   */
  private static void setQuoteLineDetailFields(
    QuoteLineDetail__c qld,
    Map<String, Object> detail
  ) {
    // 기본 필드들 매핑
    System.debug(
      '견적 행아이템 상세 필드 설정 시작 - 입력 데이터: ' +
      JSON.serializePretty(detail)
    );

    if (detail.get('order') != null) {
      qld.Sort_Order__c = (Decimal) detail.get('order');
      System.debug('Sort_Order__c 설정: ' + qld.Sort_Order__c);
    }

    if (detail.get('dwgRef') != null) {
      qld.Dwg_Ref__c = (String) detail.get('dwgRef');
      System.debug('Dwg_Ref__c 설정: ' + qld.Dwg_Ref__c);
    }

    if (detail.get('productCode') != null) {
      qld.Detail_Product_Code__c = (String) detail.get('productCode');
      System.debug(
        'Detail_Product_Code__c 설정: ' + qld.Detail_Product_Code__c
      );
    }

    if (detail.get('productName') != null) {
      qld.Detail_Name__c = (String) detail.get('productName');
      System.debug('Detail_Name__c 설정: ' + qld.Detail_Name__c);
    }

    if (detail.get('unit') != null) {
      qld.Unit__c = (String) detail.get('unit');
      System.debug('Unit__c 설정: ' + qld.Unit__c);
    }

    // Quantity 필드 처리
    if (
      detail.get('quantity') != null &&
      String.isNotBlank((String) detail.get('quantity'))
    ) {
      qld.Quantity__c = Decimal.valueOf((String) detail.get('quantity'));
      System.debug('Quantity__c 설정: ' + qld.Quantity__c);
    } else {
      qld.Quantity__c = 1; // 기본값 1
      System.debug('Quantity__c 기본값 설정: ' + qld.Quantity__c);
    }

    // Unit_Price__c 필드 처리
    if (
      detail.get('unitPrice') != null &&
      String.isNotBlank((String) detail.get('unitPrice'))
    ) {
      qld.Unit_Price__c = Decimal.valueOf(
        ((String) detail.get('unitPrice')).replaceAll(',', '')
      );
      System.debug('Unit_Price__c 설정: ' + qld.Unit_Price__c);
    } else {
      qld.Unit_Price__c = 0; // 기본값 0
      System.debug('Unit_Price__c 기본값 설정: ' + qld.Unit_Price__c);
    }

    // Total_Price__c 필드 처리 (화면에서 계산된 값을 사용)
    if (
      detail.get('totalPrice') != null &&
      String.isNotBlank((String) detail.get('totalPrice'))
    ) {
      qld.Total_Price__c = Decimal.valueOf(
        ((String) detail.get('totalPrice')).replaceAll(',', '')
      );
      System.debug('Total_Price__c 화면에서 받은 값: ' + qld.Total_Price__c);
    } else {
      qld.Total_Price__c = 0;
      System.debug('Total_Price__c 기본값 설정: ' + qld.Total_Price__c);
    }

    // Unit_Price_Foreign__c 필드 처리
    if (
      detail.get('unitPriceForeign') != null &&
      String.isNotBlank((String) detail.get('unitPriceForeign'))
    ) {
      qld.Unit_Price_Foreign__c = Decimal.valueOf(
        ((String) detail.get('unitPriceForeign')).replaceAll(',', '')
      );
      System.debug('Unit_Price_Foreign__c 설정: ' + qld.Unit_Price_Foreign__c);
    } else {
      qld.Unit_Price_Foreign__c = 0; // 기본값 0
      System.debug(
        'Unit_Price_Foreign__c 기본값 설정: ' + qld.Unit_Price_Foreign__c
      );
    }

    // Total_Price_Foreign__c 필드 처리 (화면에서 계산된 값을 사용)
    if (
      detail.get('totalPriceForeign') != null &&
      String.isNotBlank((String) detail.get('totalPriceForeign'))
    ) {
      qld.Total_Price_Foreign__c = Decimal.valueOf(
        ((String) detail.get('totalPriceForeign')).replaceAll(',', '')
      );
      System.debug(
        'Total_Price_Foreign__c 화면에서 받은 값: ' + qld.Total_Price_Foreign__c
      );
    } else {
      qld.Total_Price_Foreign__c = 0;
      System.debug(
        'Total_Price_Foreign__c 기본값 설정: ' + qld.Total_Price_Foreign__c
      );
    }

    if (detail.get('remarks') != null) {
      qld.Remarks__c = (String) detail.get('remarks');
      System.debug('Remarks__c 설정: ' + qld.Remarks__c);
    }

    System.debug(
      '견적 행아이템 상세 필드 설정 완료 - 최종 객체: ' +
      JSON.serializePretty(qld)
    );
  }

  /**
   * 견적 행아이템 상세 일괄 저장
   * 여러 견적 행아이템의 상세 정보를 한번에 저장
   */
  @AuraEnabled
  public static String saveAllQuoteLineDetails(
    Map<String, Object> allDetailsData
  ) {
    try {
      System.debug('saveAllQuoteLineDetails 실행');
      System.debug('allDetailsData: ' + JSON.serializePretty(allDetailsData));

      // 각 견적 행아이템별로 상세 정보 저장
      for (String quoteLineItemId : allDetailsData.keySet()) {
        Map<String, Object> detailData = (Map<String, Object>) allDetailsData.get(
          quoteLineItemId
        );

        List<Object> detailsToCreate = (List<Object>) detailData.get(
          'detailsToCreate'
        );
        List<Object> detailsToUpdate = (List<Object>) detailData.get(
          'detailsToUpdate'
        );
        List<String> detailsToDelete = (List<String>) detailData.get(
          'detailsToDelete'
        );

        if (
          detailsToCreate != null ||
          detailsToUpdate != null ||
          detailsToDelete != null
        ) {
          saveQuoteLineDetails(
            (Id) quoteLineItemId,
            detailsToCreate,
            detailsToUpdate,
            detailsToDelete
          );
        }
      }

      return 'SUCCESS';
    } catch (Exception e) {
      System.debug('견적 행아이템 상세 일괄 저장 중 오류: ' + e.getMessage());
      System.debug(
        '견적 행아이템 상세 일괄 저장 중 오류: ' + e.getStackTraceString()
      );
      throw new AuraHandledException(
        '견적 행아이템 상세 일괄 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 견적의 환율 관련 필드 업데이트
   * QuoteLineItem을 통해 QuoteId를 찾아 현재 환율 정보를 Quote의 Last 필드에 저장
   */
  public static void updateQuoteExchangeRateFields(Id quoteLineItemId) {
    try {
      System.debug(
        'updateQuoteExchangeRateFields 실행 - quoteLineItemId: ' +
        quoteLineItemId
      );

      // QuoteLineItem을 통해 QuoteId 조회
      List<QuoteLineItem> qliList = [
        SELECT Id, QuoteId, Quote.Currency__c
        FROM QuoteLineItem
        WHERE Id = :quoteLineItemId
        LIMIT 1
      ];

      if (qliList.isEmpty()) {
        System.debug('QuoteLineItem을 찾을 수 없습니다: ' + quoteLineItemId);
        return;
      }

      Id quoteId = qliList[0].QuoteId;
      String currencyCode = qliList[0].Quote?.Currency__c;

      System.debug('조회된 Quote의 Currency__c: ' + currencyCode);

      // Currency가 비어있으면 업데이트 불필요
      if (String.isBlank(currencyCode)) {
        System.debug('Currency가 비어있어 환율 정보 업데이트를 건너뜁니다.');
        return;
      }

      // 현재 환율 정보 조회
      String exchangeRate = '';
      String currencyType = currencyCode;
      Date exchangeRateDate = Date.today();

      // KRW인 경우 환율을 1로 설정 (KRW는 기준 통화)
      if (currencyCode == 'KRW') {
        exchangeRate = '1';
        currencyType = 'KRW';
        System.debug('Currency가 KRW이므로 환율을 1로 설정합니다.');
      } else {
        // 다른 환종인 경우 CurrencyType에서 ConversionRate 조회
        try {
          // 대상 통화의 ConversionRate 조회
          List<CurrencyType> targetCurrency = [
            SELECT IsoCode, ConversionRate
            FROM CurrencyType
            WHERE IsoCode = :currencyCode
            LIMIT 1
          ];

          if (!targetCurrency.isEmpty()) {
            // ConversionRate를 그대로 저장
            Decimal targetRate = targetCurrency[0].ConversionRate;
            exchangeRate = String.valueOf(targetRate);
          }
        } catch (Exception e) {
          System.debug('CurrencyType 조회 중 오류: ' + e.getMessage());
        }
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
}
