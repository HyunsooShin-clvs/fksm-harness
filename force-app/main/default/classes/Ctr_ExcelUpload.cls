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
*파일명: Ctr_ExcelUpload.cls
*작성자: hsshin
*생성일자: 2025-08-29
*파일설명: excel 파일 업로드 컨트롤러
*주요기능: excel 파일 업로드 컴포넌트에서 처리할 기능 제공


*수정일자 : 2026-05-26
*수정자 : hnryu
*수정사항: 1. 엑셀 업로드 시 Item No의 특수문자(-/.,;) 및 공백 제거 로직 추가 (normalizeItemNo)
           2. Non-Cartridge Seal 제품이면서 관련 기회의 사용처관할지(F_Use_Cust_Qrc_Div_Label__c)가 '해외'인 경우 Seal List 맵핑 필수 검증 제외

*수정일자 : 2026-05-28
*수정자 : hnryu
*수정사항: 1. Seal List 조회 PK에 BoM__c(엑셀: 품목코드), Company__c(고정값 'FKSM', 대소문자 무관) 추가
           2. Asset 쿼리의 거래처코드를 Cust_Cd__c → Rep_Cust_Cd__c(대표거래처코드)로 통일
           3. 해외(F_Use_Cust_Qrc_Div__c=='해외') OR Non-Cartridge Seal인 경우, Item No 입력 시 Seal List 미매칭이어도 에러 없이
              매칭된 경우 Equipment_Item_No__c(Lookup)에 저장, 미매칭 시 Equipment_Item_No_Text__c에 텍스트로 저장
           4. RepairNo(엑셀) → Repair_No__c(텍스트) 저장과 동시에, Case.Repair_Req_No__c 조회 후 Case__c(Lookup)에도 맵핑

*수정일자 : 2026-06-01
*수정자 : hnryu
*수정사항: 1. uploadChunk 첫 청크 처리 시 FileUpload__c(Type__c='내부공유자료') 레코드 생성 후
              ContentDocumentLink를 quoteId 직접 연결 대신 FileUpload__c에 연결
              → quoteFileManager '내부공유자료' 섹션에 엑셀 원본 파일이 노출되도록 변경
***********************************************************************/

public with sharing class Ctr_ExcelUpload {
  public static final String PRODUCT_SEAL = 'seal';
  public static final String PRODUCT_CARTRIDGE_SEAL = 'cartridge seal';
  public static final String PRODUCT_NON_CARTRIDGE_SEAL = 'non cartridge seal';
  public static final String PRODUCT_INBOARD = 'inboard plan';
  public static final String PRODUCT_OUTBOARD = 'outboard plan';
  public static final String PRODUCT_QUENCH = 'quench plan';
  public static final String PRODUCT_SPARE = 'spare';
  public static final String PRODUCT_PART = 'part';
  public static final String PRODUCT_SYSTEM = 'system';
  public static final String PRODUCT_OTHER = '기타';

  @AuraEnabled
  public static string getUserInfo() {
    try {
      return UserInfo.getSessionId();
    } catch (Exception e) {
      throw new AuraHandledException(e.getMessage());
    }
  }

  // 제품 데이터 가공
  @AuraEnabled
  public static List<Object> createPumpModel(List<Map<String, Object>> data) {
    List<PumpWrapper> liPW = new List<PumpWrapper>();
    try {
      /* 데이터 Wrapper */
      for (Object obj : data) {
        PumpWrapper wr = createPumpWrapper((Map<String, Object>) obj);

        /* Validation */
        String errorMessage = '';
        if (wr.currencyNetEach == null || wr.currencyListPrice == null) {
          if (wr.currencyNetEach == null)
            errorMessage += errorMessage == ''
              ? 'Currency Net Each'
              : ',Currency Net Each';
          if (wr.currencyListPrice == null)
            errorMessage += errorMessage == ''
              ? 'Currency List Price'
              : ',Currency List Price';
        }
        if (String.isNotEmpty(errorMessage))
          throw new CalloutException(
            '다음의 필수값이 누락되었습니다: ' + errorMessage
          );
        liPW.add(wr);
      }
    } catch (Exception e) {
      throw new AuraHandledException(
        '엑셀파일에 잘못된 데이터가 있습니다 / ' + e.getMessage()
      );
    }

    try {
      List<Map<String, Object>> liResults = new List<Map<String, Object>>();
      if (liPW.size() > 0) {
        /* 통화 조회 */
        Map<String, Decimal> mExchangeRatio = new Map<String, Decimal>();
        for (CurrencyType ct : [
          SELECT IsoCode, ConversionRate
          FROM CurrencyType
        ]) {
          mExchangeRatio.put(ct.IsoCode, ct.ConversionRate);
        }

        Integer i = 1;
        for (PumpWrapper wr : liPW) {
          Boolean containsBB = wr.apiType.contains('BB');

          if (wr.seal_Quantity > 0) {
            if (containsBB) {
              Map<String, Object> result1 = createItem(
                i,
                wr,
                PRODUCT_SEAL,
                'DE',
                mExchangeRatio
              );
              i++;
              Map<String, Object> result2 = createItem(
                i,
                wr,
                PRODUCT_SEAL,
                'NDE',
                mExchangeRatio
              );
              i++;
              liResults.add(result1);
              liResults.add(result2);
            } else {
              Map<String, Object> result = createItem(
                i,
                wr,
                PRODUCT_SEAL,
                null,
                mExchangeRatio
              );
              i++;
              liResults.add(result);
            }
          }

          if (wr.inboard_Quantity > 0) {
            if (containsBB) {
              Map<String, Object> result1 = createItem(
                i,
                wr,
                PRODUCT_INBOARD,
                'DE',
                mExchangeRatio
              );
              i++;
              Map<String, Object> result2 = createItem(
                i,
                wr,
                PRODUCT_INBOARD,
                'NDE',
                mExchangeRatio
              );
              i++;
              liResults.add(result1);
              liResults.add(result2);
            } else {
              Map<String, Object> result = createItem(
                i,
                wr,
                PRODUCT_INBOARD,
                null,
                mExchangeRatio
              );
              i++;
              liResults.add(result);
            }
          }

          if (wr.outboard_Quantity > 0) {
            if (containsBB) {
              Map<String, Object> result1 = createItem(
                i,
                wr,
                PRODUCT_OUTBOARD,
                'DE',
                mExchangeRatio
              );
              i++;
              Map<String, Object> result2 = createItem(
                i,
                wr,
                PRODUCT_OUTBOARD,
                'NDE',
                mExchangeRatio
              );
              i++;
              liResults.add(result1);
              liResults.add(result2);
            } else {
              Map<String, Object> result = createItem(
                i,
                wr,
                PRODUCT_OUTBOARD,
                null,
                mExchangeRatio
              );
              i++;
              liResults.add(result);
            }
          }

          if (wr.quench_Quantity > 0) {
            if (containsBB) {
              Map<String, Object> result1 = createItem(
                i,
                wr,
                PRODUCT_QUENCH,
                'DE',
                mExchangeRatio
              );
              i++;
              Map<String, Object> result2 = createItem(
                i,
                wr,
                PRODUCT_QUENCH,
                'NDE',
                mExchangeRatio
              );
              i++;
              liResults.add(result1);
              liResults.add(result2);
            } else {
              Map<String, Object> result = createItem(
                i,
                wr,
                PRODUCT_QUENCH,
                null,
                mExchangeRatio
              );
              i++;
              liResults.add(result);
            }
          }

          if (wr.spare_Quantity > 0) {
            if (containsBB) {
              Map<String, Object> result1 = createItem(
                i,
                wr,
                PRODUCT_SPARE,
                'DE',
                mExchangeRatio
              );
              i++;
              Map<String, Object> result2 = createItem(
                i,
                wr,
                PRODUCT_SPARE,
                'NDE',
                mExchangeRatio
              );
              i++;
              liResults.add(result1);
              liResults.add(result2);
            } else {
              Map<String, Object> result = createItem(
                i,
                wr,
                PRODUCT_SPARE,
                null,
                mExchangeRatio
              );
              i++;
              liResults.add(result);
            }
          }
        }
      }

      return liResults;
    } catch (Exception e) {
      throw new AuraHandledException(e.getMessage());
    }
  }

  public static Map<String, Object> createItem(
    Integer index,
    PumpWrapper wr,
    String productCategory,
    String typeBB,
    Map<String, Decimal> mExchangeRatio
  ) {
    Integer quantity = 0;
    Decimal unitPrice = 0;
    Decimal totalPrice = 0;
    Decimal listPrice = 0;
    Decimal listPriceTotal = 0;
    Decimal directCost = 0;
    Decimal directCostTotal = 0;
    Decimal cost = 0;
    Decimal costTotal = 0;
    String productName = '';
    Integer divideIndex = 2;
    Decimal costRatio = productCategory == PRODUCT_SEAL ||
      productCategory == PRODUCT_SPARE
      ? 1.35
      : 1.05;

    String currencyPrice = wr.currencyNetEach;
    String currencyListPrice = wr.currencyListPrice;
    Decimal exchangeRatio_Price = mExchangeRatio.get(currencyPrice);
    Decimal exchangeRatio_ListPrice = mExchangeRatio.get(CurrencyListPrice);

    switch on productCategory {
      when 'seal' {
        // if (String.isNotEmpty(wr.seal_TypeInner) || String.isNotEmpty(wr.seal_TypeOuter)) productName += wr.seal_TypeInner + '/' + wr.seal_TypeOuter + ' ';
        // if (String.isNotEmpty(wr.seal_SizeInner) || String.isNotEmpty(wr.seal_SizeOuter)) productName += wr.seal_SizeInner + '/' + wr.seal_SizeOuter + ' ';
        // if (String.isNotEmpty(wr.seal_MaterialsInner) || String.isNotEmpty(wr.seal_MaterialsOuter)) productName += wr.seal_MaterialsInner + '/' + wr.seal_MaterialsOuter;

        if (String.isNotEmpty(wr.seal_TypeInner)) {
          productName += wr.seal_TypeInner + '/';
        } else {
          productName += '/';
        }
        if (String.isNotEmpty(wr.seal_TypeOuter)) {
          productName += wr.seal_TypeOuter + ' ';
        } else {
          productName += ' ';
        }

        if (String.isNotEmpty(wr.seal_SizeInner)) {
          productName += wr.seal_SizeInner + '/';
        } else {
          productName += '/';
        }
        if (String.isNotEmpty(wr.seal_SizeOuter)) {
          productName += wr.seal_SizeOuter + ' ';
        } else {
          productName += ' ';
        }

        if (String.isNotEmpty(wr.seal_MaterialsInner)) {
          productName += wr.seal_MaterialsInner + '/';
        } else {
          productName += '/';
        }
        if (String.isNotEmpty(wr.seal_MaterialsOuter))
          productName += wr.seal_MaterialsOuter;

        quantity = wr.seal_Quantity;
        unitPrice = wr.seal_UnitPrice;
        totalPrice = wr.seal_TotalPrice;
        listPrice = wr.seal_ListPrice;
        directCost = wr.seal_DirectCost;
        directCostTotal = wr.seal_DirectCost_Total;
        cost = String.isNotEmpty(String.valueOf(wr.seal_Cost))
          ? wr.seal_Cost
          : null;
        costTotal = String.isNotEmpty(String.valueOf(wr.seal_Cost_Total))
          ? wr.seal_Cost_Total
          : null;
      }
      when 'inboard plan' {
        productName = wr.inboard_Name;
        quantity = wr.inboard_Quantity;
        unitPrice = wr.inboard_UnitPrice;
        totalPrice = wr.inboard_TotalPrice;
        listPrice = wr.inboard_ListPrice;
        directCost = wr.inboard_DirectCost;
        directCostTotal = wr.inboard_DirectCost_Total;
        cost = String.isNotEmpty(String.valueOf(wr.inboard_Cost))
          ? wr.inboard_Cost
          : null;
        costTotal = String.isNotEmpty(String.valueOf(wr.inboard_Cost_Total))
          ? wr.inboard_Cost_Total
          : null;
      }
      when 'outboard plan' {
        productName = wr.outboard_Name;
        quantity = wr.outboard_Quantity;
        unitPrice = wr.outboard_UnitPrice;
        totalPrice = wr.outboard_TotalPrice;
        listPrice = wr.outboard_ListPrice;
        directCost = wr.outboard_DirectCost;
        directCostTotal = wr.outboard_DirectCost_Total;
        cost = String.isNotEmpty(String.valueOf(wr.outboard_Cost))
          ? wr.outboard_Cost
          : null;
        costTotal = String.isNotEmpty(String.valueOf(wr.outboard_Cost_Total))
          ? wr.outboard_Cost_Total
          : null;
      }
      when 'quench plan' {
        productName = wr.quench_Name;
        quantity = wr.quench_Quantity;
        unitPrice = wr.quench_UnitPrice;
        totalPrice = wr.quench_TotalPrice;
        listPrice = wr.quench_ListPrice;
        directCost = wr.quench_DirectPrice;
        directCostTotal = wr.quench_DirectPrice_Total;
        cost = String.isNotEmpty(String.valueOf(wr.quench_Cost))
          ? wr.quench_Cost
          : null;
        costTotal = String.isNotEmpty(String.valueOf(wr.quench_Cost_Total))
          ? wr.quench_Cost_Total
          : null;
      }
      when 'spare' {
        productName = wr.spare_Name;
        quantity = wr.spare_Quantity;
        unitPrice = wr.spare_UnitPrice;
        totalPrice = wr.spare_TotalPrice;
        listPrice = wr.spare_ListPrice;
        directCost = wr.spare_DirectCost;
        directCostTotal = wr.spare_DirectCost_Total;
        cost = String.isNotEmpty(String.valueOf(wr.spare_Cost))
          ? wr.spare_Cost
          : null;
        costTotal = String.isNotEmpty(String.valueOf(wr.spare_Cost_Total))
          ? wr.spare_Cost_Total
          : null;
      }
    }

    listPriceTotal = listPrice != null ? listPrice * quantity : null;
    if (cost == null)
      cost = directCost != null ? directCost * costRatio : null;
    if (costTotal == null)
      costTotal = directCost != null ? directCost * quantity * costRatio : null;

    if (typeBB == 'DE' || typeBB == 'NDE') {
      quantity = quantity / divideIndex;
      totalPrice = totalPrice != null ? totalPrice / divideIndex : null;
      listPriceTotal = listPriceTotal != null
        ? listPriceTotal / divideIndex
        : null;
      directCostTotal = directCostTotal != null
        ? directCostTotal / divideIndex
        : null;
      costTotal = costTotal != null ? costTotal / divideIndex : null;
    }

    /* return */
    Map<String, Object> result = new Map<String, Object>();
    result.put('Id', String.valueOf(index));
    result.put('ProductCategory', productCategory);
    result.put('DE/NDE', typeBB);
    result.put('Equipment_Item_No_Text__c', wr.itemNo);
    result.put('Equipment_Type__c', wr.apiType);
    result.put('Equipment_Quantity__c', wr.pump_Quantity);
    result.put('Service__c', wr.service);
    result.put('Product__c', wr.product);
    result.put('API_Plan__c', wr.apiPlan);
    result.put('Product_Name__c', productName);
    result.put('Quantity', quantity);
    result.put('Direct_Cost__c', directCost);
    result.put('Direct_Cost_Total__c', directCostTotal);
    result.put('Cost__c', cost);
    result.put('Total_Cost__c', costTotal);
    result.put('Ref_BOM__c', wr.referenceBom);

    result.put('Currency_Price__c', currencyPrice);
    result.put('Currency_List_Price__c', currencyListPrice);
    if (currencyPrice == 'KRW') {
      result.put('UnitPrice', unitPrice);
      result.put('TotalPrice', totalPrice);
    } else {
      result.put(
        'UnitPrice',
        unitPrice != null ? unitPrice / exchangeRatio_Price : null
      );
      result.put(
        'TotalPrice',
        totalPrice != null ? totalPrice / exchangeRatio_Price : null
      );
      result.put('Unit_Price_Foreign__c', unitPrice);
      result.put('Total_Price_Foreign__c', totalPrice);
    }

    if (currencyListPrice == 'KRW') {
      result.put('List_Price__c', listPrice);
      result.put('List_Price_Total__c', listPriceTotal);
    } else {
      result.put(
        'List_Price__c',
        listPrice != null ? listPrice / exchangeRatio_ListPrice : null
      );
      result.put(
        'List_Price_Total__c',
        listPriceTotal != null ? listPriceTotal / exchangeRatio_ListPrice : null
      );
      result.put('List_Price_Foreign__c', listPrice);
      result.put('List_Price_Total_Foreign__c', listPriceTotal);
    }
    return result;
  }

  @AuraEnabled
  public static List<Map<String, Object>> createCommonModel(
    String quoteId,
    List<Map<String, Object>> data
  ) {
    Boolean isOverseas = false;
    if (String.isNotEmpty(quoteId)) {
      Quote qt = [
        SELECT F_Use_Cust_Qrc_Div__c
        FROM Quote
        WHERE Id = :quoteId
        LIMIT 1
      ];
      isOverseas = qt.F_Use_Cust_Qrc_Div__c == '해외';
    }

    List<CommonWrapper> liCW = new List<CommonWrapper>();

    try {
      /* 데이터 Wrapper */
      for (Object obj : data) {
        CommonWrapper wr = createCommonWrapper((Map<String, Object>) obj);
        /* Validation */

        if (
          wr.productCategory != PRODUCT_SEAL &&
          wr.productCategory != PRODUCT_CARTRIDGE_SEAL &&
          wr.productCategory != PRODUCT_NON_CARTRIDGE_SEAL &&
          wr.productCategory != PRODUCT_SYSTEM &&
          wr.productCategory != PRODUCT_SPARE &&
          wr.productCategory != PRODUCT_PART &&
          wr.productCategory != PRODUCT_OTHER
        ) {
          throw new CalloutException(
            '잘못된 품목분류의 값이 있습니다. 품목분류는 [Seal, Cartridge Seal, Non Cartridge Seal, System, Part, Spare, 기타] 입니다.'
          );
        }

        /* Validation */
        String errorMessage = '';
        if (
          wr.productCategory == null ||
          wr.quantity == null ||
          wr.unitPrice == null
        ) {
          if (wr.productCategory == null)
            errorMessage += errorMessage == '' ? '품목분류' : ',품목분류';
          if (wr.quantity == null)
            errorMessage += errorMessage == '' ? '수량' : ',수량';
          if (wr.unitPrice == null)
            errorMessage += errorMessage == '' ? '단가' : ',단가';
        }

        if (String.isNotEmpty(errorMessage))
          throw new CalloutException(
            '다음 필수값이 누락되었습니다: ' + errorMessage
          );

        if (
          !isOverseas &&
          wr.productCategory == PRODUCT_CARTRIDGE_SEAL &&
          String.isEmpty(wr.itemNo)
        ) {
          throw new CalloutException('Cartridge Seal은 Item No가 필수입니다.');
        }

        liCW.add(wr);
      }
    } catch (Exception e) {
      throw new AuraHandledException(
        '엑셀파일에 잘못된 데이터가 있습니다 / Error: ' + e.getMessage()
      );
    }

    try {
      List<Map<String, Object>> liResults = new List<Map<String, Object>>();

      if (liCW.size() > 0) {
        for (CommonWrapper wr : liCW) {
          String productCategory = wr.productCategory;
          Decimal costRatio = productCategory == PRODUCT_CARTRIDGE_SEAL ||
            productCategory == PRODUCT_NON_CARTRIDGE_SEAL ||
            productCategory == PRODUCT_SPARE ||
            productCategory == PRODUCT_PART
            ? 1.35
            : 1.05;
          String unit = wr.unit;
          Integer quantity = wr.quantity;
          Decimal directCost = wr.directCost;
          Decimal cost = directCost != null ? directCost * costRatio : null;
          Decimal totalCost = directCost != null
            ? directCost * quantity * costRatio
            : null;

          liResults.add(
            new Map<String, Object>{
              'ProductCategory' => productCategory,
              'Product_Code__c' => wr.productCode,
              'DWG_No__c' => wr.dwgNo,
              'Product_Name__c' => wr.productDetail,
              'Equipment_Item_No__c' => wr.itemNo,
              'Cust_Item_No__c' => wr.custItemNo,
              'Repair_No__c' => wr.repairNo,
              'Est_Unit__c' => unit,
              'Quantity' => quantity,
              'UnitPrice' => wr.unitPrice,
              'TotalPrice' => wr.totalPrice,
              'Remark__c' => wr.remark,
              'DWG_Rev__c' => wr.dwgRev,
              'DWG_Sheet_No__c' => wr.dwgSheetNo,
              'List_Price__c' => wr.listPrice,
              'List_Price_Total__c' => wr.listPrice_Total,
              'Direct_Cost__c' => directCost,
              'Direct_Cost_Total__c' => wr.directCost_Total,
              'DE_NDE__c' => wr.deNde,
              'Equipment_Type__c' => wr.equipmentType,
              'Equipment_Quantity__c' => wr.equipmentQuantity,
              'Service__c' => wr.service,
              'Product__c' => wr.product,
              'API_Plan__c' => wr.plan,
              'Cost__c' => cost,
              'Total_Cost__c' => totalCost,
              'Ref_BOM__c' => wr.referenceBom
            }
          );
        }
      }
      return liResults;
    } catch (Exception e) {
      throw new AuraHandledException(e.getMessage());
    }
  }

  // 엑셀 저장
  @AuraEnabled
  public static Map<String, Object> saveData(
    Id quoteId,
    String type,
    List<Object> data
  ) {
    System.debug('saveData 실행');
    System.debug('quoteId === ' + quoteId);
    System.debug('type === ' + type);
    System.debug('data === ' + data);

    try {
      // 제품 조회
      Map<String, Id> mProducts = new Map<String, Id>();
      List<Product2> liProducts = new List<Product2>();
      if (type == 'SFDC_UPLOAD_PUMP') {
        liProducts = [SELECT Id, Name FROM Product2 WHERE Is_Basic__c = TRUE];
      } else {
        liProducts = [
          SELECT Id, Name
          FROM Product2
          WHERE
            Is_Basic_AM__c = TRUE
            OR Product_Code__c = 'Dummy_Seal'
            OR Product_Code__c = 'Dummy_Spare'
        ];
      }
      for (Product2 prd : liProducts) {
        mProducts.put(prd.Name.toLowerCase(), prd.Id);
      }

      // 견적 조회
      Quote qt = [
        SELECT
          Id,
          Name,
          Account.Name,
          Use_Cust__c,
          Use_Cust__r.Name,
          Use_Cust__r.Rep_Cust_Cd__c,
          Pricebook2Id,
          CurrencyIsoCode,
          Currency__c,
          Opportunity.recordTypeId,
          F_Use_Cust_Qrc_Div__c
        FROM Quote
        WHERE Id = :quoteId
      ];
      String currentCurrency = qt.CurrencyIsoCode;
      Boolean isOverseas = qt.F_Use_Cust_Qrc_Div__c == '해외';
      // 견적의 PricebookId가 없을 경우 Standard Pricebook 업데이트
      if (qt.Pricebook2Id == null) {
        qt.Pricebook2Id = [
          SELECT Id, Name
          FROM Pricebook2
          WHERE isStandard = TRUE
          LIMIT 1
        ]
        .Id;
      }
      Map<Object, Object> mData_0 = (Map<Object, Object>) data[0];
      if (String.isNotEmpty(String.valueOf(mData_0.get('Currency_Price__c'))))
        qt.Currency__c = String.valueOf(mData_0.get('Currency_Price__c'));
      update qt;

      // 견적 제품 조회
      List<QuoteLineItem> liDeleteQli = [
        SELECT Id
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
      ];

      // 가격목록 항목 조회
      List<PricebookEntry> liPricebookEntries = [
        SELECT Id, Product2Id, Product2.Name, CurrencyIsoCode
        FROM PricebookEntry
        WHERE
          Pricebook2Id = :qt.Pricebook2Id
          AND Product2Id = :mProducts.values()
      ];
      Map<String, Id> mPricebookEntries = new Map<String, Id>();
      for (PricebookEntry pe : liPricebookEntries) {
        mPricebookEntries.put(pe.Product2Id + pe.CurrencyIsoCode, pe.Id);
      }

      // Case(고객불만) 조회 - RepairNo → Case.Repair_Req_No__c 매칭 후 Case__c 맵핑
      Set<String> sRepairNos = new Set<String>();
      for (Object obj : data) {
        Map<Object, Object> mData = (Map<Object, Object>) obj;
        if (mData.get('Repair_No__c') != null) {
          sRepairNos.add(String.valueOf(mData.get('Repair_No__c')));
        }
      }
      Map<String, Id> mCases = new Map<String, Id>();
      for (Case c : [
        SELECT Id, Repair_Req_No__c
        FROM Case
        WHERE Repair_Req_No__c IN :sRepairNos
      ]) {
        mCases.put(c.Repair_Req_No__c, c.Id);
      }

      // Seal List 조회
      Set<String> sEquipItemCd = new Set<String>();
      for (Object obj : data) {
        Map<Object, Object> mData = (Map<Object, Object>) obj;
        if (mData.get('Equipment_Item_No__c') != null) {
          String rawItemNo = String.valueOf(mData.get('Equipment_Item_No__c'));
          sEquipItemCd.add(rawItemNo);
          sEquipItemCd.add(normalizeItemNo(rawItemNo));
        }
      }
      Map<String, Id> mExistingSeal = new Map<String, Id>();
      for (Asset ast : [
        SELECT
          Id,
          Item_No__c,
          dwg_No__c,
          Account.Rep_Cust_Cd__c,
          BoM__c,
          Company__c
        FROM Asset
        WHERE Item_No__c IN :sEquipItemCd
      ]) {
        mExistingSeal.put(
          normalizeItemNo(ast.Item_No__c) +
            ast.dwg_No__c +
            ast.Account.Rep_Cust_Cd__c +
            (ast.BoM__c != null ? ast.BoM__c : '') +
            (ast.Company__c != null ? ast.Company__c.toLowerCase() : ''),
          ast.Id
        );
      }

      /* Validation - Seal List 검증 */
      // 해외(F_Use_Cust_Qrc_Div__c=='해외') OR Non-Cartridge Seal인 경우 Seal List 미매칭 시 에러 제외 → Equipment_Item_No_Text__c에 텍스트 저장
      List<Map<String, Object>> liErrorMaps = new List<Map<String, Object>>();
      for (Object obj : data) {
        Map<Object, Object> mData = (Map<Object, Object>) obj;

        if (mData.get('Equipment_Item_No__c') != null) {
          Boolean isSealListOptional =
            isOverseas ||
            String.valueOf(mData.get('ProductCategory')).toLowerCase() !=
            PRODUCT_CARTRIDGE_SEAL;
          String pk = '';
          pk += normalizeItemNo(
            String.valueOf(mData.get('Equipment_Item_No__c'))
          );
          pk += String.valueOf(mData.get('DWG_No__c'));
          if (String.isNotEmpty(qt.Use_Cust__c)) {
            if (String.isNotEmpty(qt.Use_Cust__r.Rep_Cust_Cd__c))
              pk += qt.Use_Cust__r.Rep_Cust_Cd__c;
          }
          pk += (mData.get('Product_Code__c') != null
            ? String.valueOf(mData.get('Product_Code__c'))
            : '');
          pk += 'fksm';
          System.debug('pk ===' + pk);
          System.debug('mExistingSeal ===' + mExistingSeal);
          if (mExistingSeal.get(pk) == null && !isSealListOptional) {
            liErrorMaps.add(
              new Map<String, String>{
                'Item No' => String.valueOf(mData.get('Equipment_Item_No__c')),
                '도면번호' => String.valueOf(mData.get('DWG_No__c')),
                '품목코드' => String.valueOf(mData.get('Product_Code__c'))
              }
            );
          }
        }
      }

      if (liErrorMaps.size() > 0) {
        if (String.isEmpty(qt.Use_Cust__c)) {
          liErrorMaps.add(
            new Map<String, String>{
              '견적에 사용처가 등록되어있지 않습니다' => '견적서 이름 : ' +
              qt.Name
            }
          );
        } else if (String.isEmpty(qt.Use_Cust__r.Rep_Cust_Cd__c)) {
          liErrorMaps.add(
            new Map<String, String>{
              '사용처의 대표거래처코드가 없습니다' => qt.Use_Cust__r.Name
            }
          );
        } else {
          liErrorMaps.add(
            new Map<String, String>{
              '견적 사용처정보' => qt.Use_Cust__r.Name +
              ' / ' +
              qt.Use_Cust__r.Rep_Cust_Cd__c
            }
          );
        }
        throw new CalloutException(
          'Seal List 정보를 찾을 수 없습니다' + liErrorMaps.toString()
        );
      }

      // 견적행 아이템 생성
      List<QuoteLineItem> liInsert = new List<QuoteLineItem>();
      Integer qliNo = 1;
      for (Object obj : data) {
        QuoteLineItem qli = new QuoteLineItem();
        Map<Object, Object> mData = (Map<Object, Object>) obj;

        qli.QuoteId = qt.Id;
        qli.Product2Id = mProducts.get(
          String.valueOf(mData.get('ProductCategory')).toLowerCase()
        );
        qli.PricebookEntryId = mPricebookEntries.get(
          mProducts.get(
            String.valueOf(mData.get('ProductCategory')).toLowerCase()
          ) + currentCurrency
        );
        qli.System_ProductName__c = String.valueOf(
          mData.get('ProductCategory')
        );
        qli.SortOrder = qliNo;
        qliNo++;
        if (mData.get('Equipment_Item_No__c') != null) {
          Boolean isSealListOptional =
            isOverseas ||
            String.valueOf(mData.get('ProductCategory')).toLowerCase() ==
            PRODUCT_NON_CARTRIDGE_SEAL;
          String pk =
            normalizeItemNo(String.valueOf(mData.get('Equipment_Item_No__c'))) +
            String.valueOf(mData.get('DWG_No__c')) +
            qt.Use_Cust__r.Rep_Cust_Cd__c +
            (mData.get('Product_Code__c') != null
              ? String.valueOf(mData.get('Product_Code__c'))
              : '') +
            'fksm';
          Id sealId = mExistingSeal.get(pk);
          if (sealId != null) {
            qli.Equipment_Item_No__c = sealId;
          } else if (isSealListOptional) {
            qli.Equipment_Item_No_Text__c = String.valueOf(
              mData.get('Equipment_Item_No__c')
            );
          }
        }
        if (mData.get('Equipment_Item_No_Text__c') != null) {
          qli.Equipment_Item_No_Text__c = String.valueOf(
            mData.get('Equipment_Item_No_Text__c')
          );
        }
        if (mData.get('Equipment_Type__c') != null)
          qli.Equipment_Type__c = String.valueOf(
            mData.get('Equipment_Type__c')
          );
        if (mData.get('Equipment_Quantity__c') != null)
          qli.Equipment_Quantity__c = Decimal.valueOf(
            String.valueOf(mData.get('Equipment_Quantity__c'))
          );
        if (mData.get('Service__c') != null)
          qli.Service__c = String.valueOf(mData.get('Service__c'));
        if (mData.get('Product__c') != null)
          qli.Product__c = String.valueOf(mData.get('Product__c'));
        if (mData.get('DE/NDE') != null)
          qli.DE_NDE__c = String.valueOf(mData.get('DE/NDE'));
        if (mData.get('Product_Name__c') != null)
          qli.Product_Name__c = String.valueOf(mData.get('Product_Name__c'));
        if (mData.get('DWG_No__c') != null) {
          qli.DWG_No__c = String.valueOf(mData.get('DWG_No__c'));
        } else {
          qli.DWG_No__c = 'TBD';
        }
        if (mData.get('Product_Code__c') != null) {
          qli.Product_Code__c = String.valueOf(mData.get('Product_Code__c'));
        } else {
          qli.Product_Code__c = 'TBD';
        }
        if (mData.get('API_Plan__c') != null)
          qli.API_Plan__c = String.valueOf(mData.get('API_Plan__c'));
        if (mData.get('Quantity') != null) {
          qli.Quantity = Integer.valueOf(mData.get('Quantity'));
          qli.Quantity__c = Integer.valueOf(mData.get('Quantity'));
        }
        if (mData.get('UnitPrice') != null) {
          qli.UnitPrice = Decimal.valueOf(
            String.valueOf(mData.get('UnitPrice'))
          );
          qli.Unit_Price__c = Decimal.valueOf(
            String.valueOf(mData.get('UnitPrice'))
          );
        }
        if (mData.get('TotalPrice') != null)
          qli.Total_Price__c = Decimal.valueOf(
            String.valueOf(mData.get('TotalPrice'))
          );
        if (mData.get('Direct_Cost__c') != null)
          qli.Direct_Cost__c = Decimal.valueOf(
            String.valueOf(mData.get('Direct_Cost__c'))
          );
        if (mData.get('Direct_Cost_Total__c') != null)
          qli.Direct_Cost_Total__c = Decimal.valueOf(
            String.valueOf(mData.get('Direct_Cost_Total__c'))
          );
        if (mData.get('List_Price__c') != null)
          qli.List_Price__c = Decimal.valueOf(
            String.valueOf(mData.get('List_Price__c'))
          );
        if (mData.get('List_Price_Total__c') != null)
          qli.List_Price_Total__c = Decimal.valueOf(
            String.valueOf(mData.get('List_Price_Total__c'))
          );

        if (mData.get('Cust_Item_No__c') != null)
          qli.Cust_Item_No__c = String.valueOf(mData.get('Cust_Item_No__c'));
        if (mData.get('Repair_No__c') != null) {
          qli.Repair_No__c = String.valueOf(mData.get('Repair_No__c'));
          qli.Case__c = mCases.get(String.valueOf(mData.get('Repair_No__c')));
        }
        if (mData.get('Est_Unit__c') != null)
          qli.Est_Unit__c = String.valueOf(mData.get('Est_Unit__c'));
        if (mData.get('Remark__c') != null)
          qli.Remark__c = String.valueOf(mData.get('Remark__c'));
        if (mData.get('DWG_Rev__c') != null)
          qli.DWG_Rev__c = String.valueOf(mData.get('DWG_Rev__c'));
        if (mData.get('DWG_Sheet_No__c') != null)
          qli.DWG_Sheet_No__c = String.valueOf(mData.get('DWG_Sheet_No__c'));
        if (mData.get('Cost__c') != null)
          qli.Cost__c = Decimal.valueOf(String.valueOf(mData.get('Cost__c')));
        if (mData.get('Total_Cost__c') != null)
          qli.Total_Cost__c = Decimal.valueOf(
            String.valueOf(mData.get('Total_Cost__c'))
          );
        if (mData.get('Unit_Price_Foreign__c') != null)
          qli.Unit_Price_Foreign__c = Decimal.valueOf(
            String.valueOf(mData.get('Unit_Price_Foreign__c'))
          );
        if (mData.get('Total_Price_Foreign__c') != null)
          qli.Total_Price_Foreign__c = Decimal.valueOf(
            String.valueOf(mData.get('Total_Price_Foreign__c'))
          );
        if (mData.get('Currency_List_Price__c') != null)
          qli.Currency_List_Price__c = String.valueOf(
            mData.get('Currency_List_Price__c')
          );
        if (mData.get('List_Price_Foreign__c') != null)
          qli.List_Price_Foreign__c = Decimal.valueOf(
            String.valueOf(mData.get('List_Price_Foreign__c'))
          );
        if (mData.get('List_Price_Total_Foreign__c') != null)
          qli.List_Price_Total_Foreign__c = Decimal.valueOf(
            String.valueOf(mData.get('List_Price_Total_Foreign__c'))
          );
        if (mData.get('Ref_BOM__c') != null)
          qli.Ref_BOM__c = String.valueOf(mData.get('Ref_BOM__c'));
        qli.Est_Unit__c = 'SET';
        liInsert.add(qli);
      }

      // 견적행 아이템 Insert
      List<Database.SaveResult> results = Database.insert(liInsert);
      List<Object> liSuccess = new List<Object>();
      List<Object> liErrors = new List<Object>();
      for (Database.SaveResult dsr : results) {
        if (dsr.isSuccess()) {
          liSuccess.add(dsr.getId());
        } else {
          liErrors.add(dsr.getErrors());
        }
      }

      // return 설정
      Map<String, Object> mResult = new Map<String, Object>();
      if (liErrors.size() > 0) {
        mResult.put('status', 'fail');
        mResult.put('statusCode', 400);
        mResult.put('message', liErrors);
      } else {
        mResult.put('status', 'success');
        mResult.put('statusCode', 200);
        mResult.put('message', liSuccess);

        // 성공하면 기존 견적제품 삭제
        if (liDeleteQli.size() > 0)
          delete liDeleteQli;
      }

      return mResult;
    } catch (Exception e) {
      throw new AuraHandledException(
        '저장에 실패하였습니다. 관리자에게 문의하세요. / ' + e.getMessage()
      );
    }
  }

  @AuraEnabled
  public static Id uploadChunk(
    String chunkData,
    Boolean isFirstChunk,
    Id contentVersionId,
    String fileName,
    String quoteId
  ) {
    System.debug('uploadChunk start');
    System.debug('chunkData === ' + chunkData);
    System.debug('isFirstChunk === ' + isFirstChunk);
    System.debug('contentVersionId === ' + contentVersionId);
    System.debug('fileName === ' + fileName);
    System.debug('quoteId === ' + quoteId);

    Blob chunkBlob = EncodingUtil.base64Decode(chunkData);

    if (isFirstChunk) {
      // FileUpload__c 레코드 생성 → fileFolderingManager '내부공유자료' 섹션에 노출
      FileUpload__c fu = new FileUpload__c(
        Parent_Record_Id__c = quoteId,
        Object__c = 'Quote',
        Type__c = '내부공유자료',
        Name = fileName
      );
      insert fu;

      // 첫 chunk → ContentVersion 생성
      ContentVersion cv = new ContentVersion(
        Title = fileName,
        PathOnClient = fileName,
        VersionData = chunkBlob,
        IsMajorVersion = false
      );
      insert cv;

      // ContentDocumentId가 필요하면 insert 후 다시 조회
      cv = [
        SELECT Id, ContentDocumentId
        FROM ContentVersion
        WHERE Id = :cv.Id
        LIMIT 1
      ];

      // FileUpload__c에 ContentDocumentLink 연결 (quoteFileManager '내부공유자료' 노출)
      ContentDocumentLink cdl = new ContentDocumentLink(
        ContentDocumentId = cv.ContentDocumentId,
        LinkedEntityId = fu.Id,
        ShareType = 'V',
        Visibility = 'AllUsers'
      );
      insert cdl;

      return cv.Id;
    } else {
      ContentVersion cv = [
        SELECT Id, VersionData
        FROM ContentVersion
        WHERE Id = :contentVersionId
        LIMIT 1
      ];
      cv.VersionData = appendBlob(cv.VersionData, chunkBlob);
      update cv;

      // 필요시, 나중에 한 번에 합쳐서 update
      return contentVersionId;
    }
  }

  // 안전한 Blob append (문자 변환 사용하지 않음)
  private static Blob appendBlob(Blob a, Blob b) {
    return EncodingUtil.base64Decode(
      EncodingUtil.base64Encode(a) + EncodingUtil.base64Encode(b)
    );
  }

  private static String normalizeItemNo(String itemNo) {
    if (String.isEmpty(itemNo))
      return itemNo;
    return itemNo.replaceAll('[-/.,; ]', '');
  }

  public class PumpWrapper {
    public String currencyNetEach;
    public String currencyListPrice;
    public String apiType;
    public String service;
    public String product;
    public String apiPlan;
    public Integer pump_Quantity;
    public String itemNo;
    public Integer seal_Quantity;
    public String seal_TypeInner;
    public String seal_TypeOuter;
    public String seal_SizeInner;
    public String seal_SizeOuter;
    public String seal_MaterialsInner;
    public String seal_MaterialsOuter;
    public Decimal seal_UnitPrice;
    public Decimal seal_TotalPrice;
    public Decimal seal_ListPrice;
    public Decimal seal_ListPrice_Total;
    public Decimal seal_DirectCost;
    public Decimal seal_DirectCost_Total;
    public Decimal seal_Cost;
    public Decimal seal_Cost_Total;
    public Integer inboard_Quantity;
    public String inboard_Name;
    public Decimal inboard_UnitPrice;
    public Decimal inboard_TotalPrice;
    public Decimal inboard_ListPrice;
    public Decimal inboard_ListPrice_Total;
    public Decimal inboard_DirectCost;
    public Decimal inboard_DirectCost_Total;
    public Decimal inboard_Cost;
    public Decimal inboard_Cost_Total;
    public Integer outboard_Quantity;
    public String outboard_Name;
    public Decimal outboard_UnitPrice;
    public Decimal outboard_TotalPrice;
    public Decimal outboard_ListPrice;
    public Decimal outboard_ListPrice_Total;
    public Decimal outboard_DirectCost;
    public Decimal outboard_DirectCost_Total;
    public Decimal outboard_Cost;
    public Decimal outboard_Cost_Total;
    public Integer quench_Quantity;
    public String quench_Name;
    public Decimal quench_UnitPrice;
    public Decimal quench_TotalPrice;
    public Decimal quench_ListPrice;
    public Decimal quench_ListPrice_Total;
    public Decimal quench_DirectPrice;
    public Decimal quench_DirectPrice_Total;
    public Decimal quench_Cost;
    public Decimal quench_Cost_Total;
    public Integer spare_Quantity;
    public String spare_Name;
    public Decimal spare_UnitPrice;
    public Decimal spare_TotalPrice;
    public Decimal spare_ListPrice;
    public Decimal spare_ListPrice_Total;
    public Decimal spare_DirectCost;
    public Decimal spare_DirectCost_Total;
    public Decimal spare_Cost;
    public Decimal spare_Cost_Total;
    public String referenceBom;
  }

  public static PumpWrapper createPumpWrapper(Map<String, Object> data) {
    PumpWrapper wr = new PumpWrapper();
    wr.currencyNetEach = String.valueOf(data.get('CurrencyNetEach'));
    wr.currencyListPrice = String.valueOf(data.get('CurrencyListPrice'));
    wr.apiType = String.valueOf(data.get('API610Type'));
    wr.service = String.valueOf(data.get('Service'));
    wr.product = String.valueOf(data.get('Product'));
    wr.apiPlan = String.valueOf(data.get('APIplan'));
    wr.itemNo = normalizeItemNo(String.valueOf(data.get('ItemNo')));

    wr.seal_TypeInner = String.valueOf(data.get('SealType-Inner'));
    wr.seal_TypeOuter = String.valueOf(data.get('SealType-Outer'));
    wr.seal_SizeInner = String.valueOf(data.get('SealSize-Inner'));
    wr.seal_SizeOuter = String.valueOf(data.get('SealSize-Outer'));
    wr.seal_MaterialsInner = String.valueOf(data.get('SealMaterials-Inner'));
    wr.seal_MaterialsOuter = String.valueOf(data.get('SealMaterials-Outer'));
    wr.referenceBom = String.valueOf(data.get('참조BOM'));

    wr.inboard_Name = String.valueOf(
      data.get('ADDITIONALDETAILS_SYSTEMS_InboardSystem')
    );
    wr.outboard_Name = String.valueOf(
      data.get('ADDITIONALDETAILS_SYSTEMS_OutboardSystem')
    );
    wr.quench_Name = String.valueOf(
      data.get('ADDITIONALDETAILS_SYSTEMS_QuenchorAtmosphericSystem')
    );
    wr.spare_Name = String.valueOf(data.get('SEALSPARETOTAL_품목명'));
    wr.spare_Name = String.valueOf(data.get('SEALSPARETOTAL_품목명'));

    /* 숫자정보 처리 */
    wr.pump_Quantity = String.isNotEmpty(
        String.valueOf(data.get('QuantityofPumps'))
      )
      ? Integer.valueOf(String.valueOf(data.get('QuantityofPumps')))
      : null;
    wr.seal_Quantity = String.isNotEmpty(
        String.valueOf(data.get('CommercialSurvey_SealPrices_TotalQty'))
      )
      ? Integer.valueOf(
          String.valueOf(data.get('CommercialSurvey_SealPrices_TotalQty'))
        )
      : null;
    wr.inboard_Quantity = String.isNotEmpty(
        String.valueOf(data.get('CommercialSurvey_TotalQtyInboardAPIPlan'))
      )
      ? Integer.valueOf(
          String.valueOf(data.get('CommercialSurvey_TotalQtyInboardAPIPlan'))
        )
      : null;
    wr.outboard_Quantity = String.isNotEmpty(
        String.valueOf(data.get('CommercialSurvey_TotalQtyOutboardAPIPlan'))
      )
      ? Integer.valueOf(
          String.valueOf(data.get('CommercialSurvey_TotalQtyOutboardAPIPlan'))
        )
      : null;
    wr.quench_Quantity = String.isNotEmpty(
        String.valueOf(
          data.get('CommercialSurvey_TotalQtyQuenchorAtmosphericAPIPlan')
        )
      )
      ? Integer.valueOf(
          String.valueOf(
            data.get('CommercialSurvey_TotalQtyQuenchorAtmosphericAPIPlan')
          )
        )
      : null;
    wr.spare_Quantity = String.isNotEmpty(String.valueOf(data.get('Spare수량')))
      ? Integer.valueOf(String.valueOf(data.get('Spare수량')))
      : null;

    wr.seal_UnitPrice = String.isNotEmpty(
        String.valueOf(data.get('SEAL-NETEach'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('SEAL-NETEach')))
      : null;
    wr.seal_TotalPrice = String.isNotEmpty(
        String.valueOf(data.get('SEAL-TotalLineNET'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('SEAL-TotalLineNET')))
      : null;
    wr.seal_ListPrice = String.isNotEmpty(
        String.valueOf(data.get('LISTPRICE(단가)SEAL'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('LISTPRICE(단가)SEAL')))
      : null;
    wr.seal_DirectCost = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(단가)SEAL'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('예상직접비(단가)SEAL')))
      : null;
    wr.seal_DirectCost_Total = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(합계)SEAL'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('예상직접비(합계)SEAL')))
      : null;
    wr.seal_Cost = String.isNotEmpty(String.valueOf(data.get('원가(단가)SEAL')))
      ? Decimal.valueOf(String.valueOf(data.get('원가(단가)SEAL')))
      : null;
    wr.seal_Cost_Total = String.isNotEmpty(
        String.valueOf(data.get('원가(합계)SEAL'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('원가(합계)SEAL')))
      : null;
    wr.inboard_UnitPrice = String.isNotEmpty(
        String.valueOf(data.get('InboardAPIPlan-NETEach'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('InboardAPIPlan-NETEach')))
      : null;
    wr.inboard_TotalPrice = String.isNotEmpty(
        String.valueOf(data.get('InboardAPIPlan-TOTALNET'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('InboardAPIPlan-TOTALNET')))
      : null;
    wr.inboard_ListPrice = String.isNotEmpty(
        String.valueOf(data.get('LISTPRICE(단가)InboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('LISTPRICE(단가)InboardPlan')))
      : null;
    wr.inboard_ListPrice_Total = String.isNotEmpty(
        String.valueOf(data.get('LISTPRICE(단가)InboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('LISTPRICE(단가)InboardPlan')))
      : null;
    wr.inboard_DirectCost = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(단가)InboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('예상직접비(단가)InboardPlan')))
      : null;
    wr.inboard_DirectCost_Total = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(합계)InboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('예상직접비(합계)InboardPlan')))
      : null;
    wr.inboard_Cost = String.isNotEmpty(
        String.valueOf(data.get('원가(단가)InboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('원가(단가)InboardPlan')))
      : null;
    wr.inboard_Cost_Total = String.isNotEmpty(
        String.valueOf(data.get('원가(합계)InboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('원가(합계)InboardPlan')))
      : null;
    wr.outboard_UnitPrice = String.isNotEmpty(
        String.valueOf(data.get('OutboardAPIPlan-NETEach'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('OutboardAPIPlan-NETEach')))
      : null;
    wr.outboard_TotalPrice = String.isNotEmpty(
        String.valueOf(data.get('OutboardAPIPlan-TOTALNET'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('OutboardAPIPlan-TOTALNET')))
      : null;
    wr.outboard_ListPrice = String.isNotEmpty(
        String.valueOf(data.get('LISTPRICE(단가)OutboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('LISTPRICE(단가)OutboardPlan')))
      : null;
    wr.outboard_DirectCost = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(단가)OutboardPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('예상직접비(단가)OutboardPlan'))
        )
      : null;
    wr.outboard_DirectCost_Total = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(합계)OutboardPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('예상직접비(합계)OutboardPlan'))
        )
      : null;
    wr.outboard_Cost = String.isNotEmpty(
        String.valueOf(data.get('원가(단가)OutboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('원가(단가)OutboardPlan')))
      : null;
    wr.outboard_Cost_Total = String.isNotEmpty(
        String.valueOf(data.get('원가(합계)OutboardPlan'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('원가(합계)OutboardPlan')))
      : null;
    wr.quench_UnitPrice = String.isNotEmpty(
        String.valueOf(data.get('QuenchorAtmosphericAPIPlan-NETEach'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('QuenchorAtmosphericAPIPlan-NETEach'))
        )
      : null;
    wr.quench_TotalPrice = String.isNotEmpty(
        String.valueOf(data.get('QuenchorAtmosphericAPIPlan-TOTALNET'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('QuenchorAtmosphericAPIPlan-TOTALNET'))
        )
      : null;
    wr.quench_ListPrice = String.isNotEmpty(
        String.valueOf(data.get('LISTPRICE(단가)QuenchorAtmosphericPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('LISTPRICE(단가)QuenchorAtmosphericPlan'))
        )
      : null;
    wr.quench_DirectPrice = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(단가)QuenchorAtmosphericPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('예상직접비(단가)QuenchorAtmosphericPlan'))
        )
      : null;
    wr.quench_DirectPrice_Total = String.isNotEmpty(
        String.valueOf(data.get('예상직접비(합계)QuenchorAtmosphericPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('예상직접비(합계)QuenchorAtmosphericPlan'))
        )
      : null;
    wr.quench_Cost = String.isNotEmpty(
        String.valueOf(data.get('원가(단가)QuenchorAtmosphericPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('원가(단가)QuenchorAtmosphericPlan'))
        )
      : null;
    wr.quench_Cost_Total = String.isNotEmpty(
        String.valueOf(data.get('원가(합계)QuenchorAtmosphericPlan'))
      )
      ? Decimal.valueOf(
          String.valueOf(data.get('원가(합계)QuenchorAtmosphericPlan'))
        )
      : null;
    wr.spare_UnitPrice = String.isNotEmpty(
        String.valueOf(data.get('Spare견적가(단가)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Spare견적가(단가)')))
      : null;
    wr.spare_TotalPrice = String.isNotEmpty(
        String.valueOf(data.get('Spare견적가(합계)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Spare견적가(합계)')))
      : null;
    wr.spare_ListPrice = String.isNotEmpty(
        String.valueOf(data.get('SpareLISTPRICE(단가)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('SpareLISTPRICE(단가)')))
      : null;
    wr.spare_DirectCost = String.isNotEmpty(
        String.valueOf(data.get('Spare직접비(단가)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Spare직접비(단가)')))
      : null;
    wr.spare_DirectCost_Total = String.isNotEmpty(
        String.valueOf(data.get('Spare직접비(합계)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Spare직접비(합계)')))
      : null;
    wr.spare_Cost = String.isNotEmpty(
        String.valueOf(data.get('Spare원가(단가)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Spare원가(단가)')))
      : null;
    wr.spare_Cost_Total = String.isNotEmpty(
        String.valueOf(data.get('Spare원가(합계)'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Spare원가(합계)')))
      : null;

    if (wr.currencyNetEach == '0')
      wr.apiType = null;
    if (wr.currencyListPrice == '0')
      wr.apiType = null;
    if (wr.apiType == '0')
      wr.apiType = null;
    if (wr.service == '0')
      wr.service = null;
    if (wr.product == '0')
      wr.product = null;
    if (wr.apiPlan == '0')
      wr.apiPlan = null;
    if (wr.itemNo == '0')
      wr.itemNo = null;
    if (wr.seal_TypeInner == '0')
      wr.seal_TypeInner = null;
    if (wr.seal_TypeOuter == '0')
      wr.seal_TypeOuter = null;
    if (wr.seal_SizeInner == '0')
      wr.seal_SizeInner = null;
    if (wr.seal_SizeOuter == '0')
      wr.seal_SizeOuter = null;
    if (wr.seal_MaterialsInner == '0')
      wr.seal_MaterialsInner = null;
    if (wr.seal_MaterialsOuter == '0')
      wr.seal_MaterialsOuter = null;
    if (wr.referenceBom == '0')
      wr.referenceBom = null;

    if (wr.inboard_Name == '0')
      wr.inboard_Name = null;
    if (wr.outboard_Name == '0')
      wr.outboard_Name = null;
    if (wr.quench_Name == '0')
      wr.quench_Name = null;
    if (wr.spare_Name == '0')
      wr.spare_Name = null;
    if (wr.spare_Name == '0')
      wr.spare_Name = null;

    if (wr.seal_TotalPrice == 0)
      wr.seal_TotalPrice = null;
    if (wr.seal_ListPrice == 0)
      wr.seal_ListPrice = null;
    if (wr.seal_DirectCost == 0)
      wr.seal_DirectCost = null;
    if (wr.seal_DirectCost_Total == 0)
      wr.seal_DirectCost_Total = null;
    if (wr.seal_Cost == 0)
      wr.seal_Cost = null;
    if (wr.seal_Cost_Total == 0)
      wr.seal_Cost_Total = null;
    if (wr.inboard_UnitPrice == 0)
      wr.inboard_UnitPrice = null;
    if (wr.inboard_TotalPrice == 0)
      wr.inboard_TotalPrice = null;
    if (wr.inboard_ListPrice == 0)
      wr.inboard_ListPrice = null;
    if (wr.inboard_ListPrice_Total == 0)
      wr.inboard_ListPrice_Total = null;
    if (wr.inboard_DirectCost == 0)
      wr.inboard_DirectCost = null;
    if (wr.inboard_DirectCost_Total == 0)
      wr.inboard_DirectCost_Total = null;
    if (wr.inboard_Cost == 0)
      wr.inboard_Cost = null;
    if (wr.inboard_Cost_Total == 0)
      wr.inboard_Cost_Total = null;
    if (wr.outboard_UnitPrice == 0)
      wr.outboard_UnitPrice = null;
    if (wr.outboard_TotalPrice == 0)
      wr.outboard_TotalPrice = null;
    if (wr.outboard_ListPrice == 0)
      wr.outboard_ListPrice = null;
    if (wr.outboard_DirectCost == 0)
      wr.outboard_DirectCost = null;
    if (wr.outboard_DirectCost_Total == 0)
      wr.outboard_DirectCost_Total = null;
    if (wr.outboard_Cost == 0)
      wr.outboard_Cost = null;
    if (wr.outboard_Cost_Total == 0)
      wr.outboard_Cost_Total = null;
    if (wr.quench_UnitPrice == 0)
      wr.quench_UnitPrice = null;
    if (wr.quench_TotalPrice == 0)
      wr.quench_TotalPrice = null;
    if (wr.quench_ListPrice == 0)
      wr.quench_ListPrice = null;
    if (wr.quench_DirectPrice == 0)
      wr.quench_DirectPrice = null;
    if (wr.quench_DirectPrice_Total == 0)
      wr.quench_DirectPrice_Total = null;
    if (wr.quench_Cost == 0)
      wr.quench_Cost = null;
    if (wr.quench_Cost_Total == 0)
      wr.quench_Cost_Total = null;
    if (wr.spare_UnitPrice == 0)
      wr.spare_UnitPrice = null;
    if (wr.spare_TotalPrice == 0)
      wr.spare_TotalPrice = null;
    if (wr.spare_ListPrice == 0)
      wr.spare_ListPrice = null;
    if (wr.spare_DirectCost == 0)
      wr.spare_DirectCost = null;
    if (wr.spare_DirectCost_Total == 0)
      wr.spare_DirectCost_Total = null;
    if (wr.spare_Cost == 0)
      wr.spare_Cost = null;
    if (wr.spare_Cost_Total == 0)
      wr.spare_Cost_Total = null;

    return wr;
  }

  public class CommonWrapper {
    public String productCategory;
    public String unit;
    public Integer quantity;
    public String productCode;
    public String dwgNo;
    public String productDetail;
    public String itemNo;
    public String custItemNo;
    public String repairNo;
    public String remark;
    public String dwgRev;
    public String dwgSheetNo;
    public Decimal unitPrice;
    public Decimal totalPrice;
    public Decimal listPrice;
    public Decimal listPrice_Total;
    public Decimal directCost;
    public Decimal directCost_Total;
    public String deNde;
    public String equipmentType;
    public Integer equipmentQuantity;
    public String service;
    public String product;
    public String plan;
    public String referenceBom;
  }

  public static CommonWrapper createCommonWrapper(Map<String, Object> data) {
    CommonWrapper wr = new CommonWrapper();
    wr.productCategory = String.valueOf(data.get('품목분류')).toLowerCase();
    wr.service = String.valueOf(data.get('장비명'));
    wr.product = String.valueOf(data.get('유체명'));
    wr.productCode = String.valueOf(data.get('품목코드'));
    wr.productDetail = String.valueOf(data.get('품목상세'));
    wr.plan = String.valueOf(data.get('Plan'));
    wr.deNde = String.valueOf(data.get('DE/NDE'));
    wr.equipmentType = String.valueOf(data.get('장비타입'));
    wr.itemNo = normalizeItemNo(String.valueOf(data.get('ItemNo')));
    wr.custItemNo = String.valueOf(data.get('고객자재번호'));
    wr.unit = String.isNotEmpty(String.valueOf(data.get('단위')))
      ? String.valueOf(data.get('단위'))
      : 'SET';
    wr.dwgNo = String.valueOf(data.get('도면번호'));
    wr.dwgRev = String.valueOf(data.get('도면rev'));
    wr.dwgSheetNo = String.valueOf(data.get('도면Sheetno'));
    wr.repairNo = String.valueOf(data.get('RepairNo'));
    wr.remark = String.valueOf(data.get('Remark'));
    wr.referenceBom = String.valueOf(data.get('참조BOM'));

    if (wr.service == '0')
      wr.service = null;
    if (wr.product == '0')
      wr.product = null;
    if (wr.productCode == '0')
      wr.productCode = null;
    if (wr.productDetail == '0')
      wr.productDetail = null;
    if (wr.plan == '0')
      wr.plan = null;
    if (wr.deNde == '0')
      wr.deNde = null;
    if (wr.equipmentType == '0')
      wr.equipmentType = null;
    if (wr.itemNo == '0')
      wr.itemNo = null;
    if (wr.custItemNo == '0')
      wr.custItemNo = null;
    if (wr.unit == '0')
      wr.unit = null;
    if (wr.dwgNo == '0')
      wr.dwgNo = null;
    if (wr.dwgRev == '0')
      wr.dwgRev = null;
    if (wr.dwgSheetNo == '0')
      wr.dwgSheetNo = null;
    if (wr.repairNo == '0')
      wr.repairNo = null;
    if (wr.remark == '0')
      wr.remark = null;
    if (wr.referenceBom == '0')
      wr.referenceBom = null;

    /* 금액관련 처리 */
    wr.quantity = String.isNotEmpty(String.valueOf(data.get('Quantity')))
      ? Integer.valueOf(String.valueOf(data.get('Quantity')))
      : null;
    wr.equipmentQuantity = String.isNotEmpty(
        String.valueOf(data.get('QuantityofEquipment'))
      )
      ? Integer.valueOf(String.valueOf(data.get('QuantityofEquipment')))
      : null;
    wr.unitPrice = String.isNotEmpty(String.valueOf(data.get('판매가단가')))
      ? Decimal.valueOf(String.valueOf(data.get('판매가단가')))
      : null;
    wr.totalPrice = String.isNotEmpty(String.valueOf(data.get('판매가합계')))
      ? Decimal.valueOf(String.valueOf(data.get('판매가합계')))
      : null;
    wr.listPrice = String.isNotEmpty(String.valueOf(data.get('Listprice단가')))
      ? Decimal.valueOf(String.valueOf(data.get('Listprice단가')))
      : null;
    wr.listPrice_Total = String.isNotEmpty(
        String.valueOf(data.get('Listprice합계'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('Listprice합계')))
      : null;
    wr.directCost = String.isNotEmpty(String.valueOf(data.get('직접비단가')))
      ? Decimal.valueOf(String.valueOf(data.get('직접비단가')))
      : null;
    wr.directCost_Total = String.isNotEmpty(
        String.valueOf(data.get('직접비합계'))
      )
      ? Decimal.valueOf(String.valueOf(data.get('직접비합계')))
      : null;
    if (wr.quantity == 0)
      wr.quantity = null;
    if (wr.equipmentQuantity == 0)
      wr.equipmentQuantity = null;
    if (wr.unitPrice == 0)
      wr.unitPrice = null;
    if (wr.totalPrice == 0)
      wr.totalPrice = null;
    if (wr.listPrice == 0)
      wr.listPrice = null;
    if (wr.listPrice_Total == 0)
      wr.listPrice_Total = null;
    if (wr.directCost == 0)
      wr.directCost = null;
    if (wr.directCost_Total == 0)
      wr.directCost_Total = null;

    return wr;
  }
}
