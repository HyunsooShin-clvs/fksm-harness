public with sharing class Ctr_QuotePdfInfo {
  public String recordId { get; set; } //견적서ID
  public String quoteName { get; set; } //견적서명
  public String accountName { get; set; } //고객명
  public String accountContactName { get; set; } //고객담당자
  public String accountContactTitle { get; set; } //고객담당자 직책
  public String specificationSubmissionDate { get; set; } //명세서제출일자
  public String estRegNo { get; set; } //견적서제출번호
  public String delivStatus { get; set; } //납품조건_1
  public String delivTerm { get; set; } //납품조건_2
  public String delivTermUnit { get; set; } //납품조건_3
  public String deliveryAddress { get; set; } //납품장소
  public String paymentCondition { get; set; } //대금 지불 조건
  public String expireTerm { get; set; } //견적유효기간_1
  public String expireTermUnit { get; set; } //견적유효기간_2
  public String currencyCode { get; set; } //화폐단위
  public String owner { get; set; } //영업담당자
  public String ownerDepartment { get; set; } //영업담당자 부서
  public String ownerEngName { get; set; } //영업담당자 영문명
  public Decimal totalAmount { get; set; } //총 금액
  public String formattedTotalAmount { get; set; } //포맷팅된 총 금액
  public String externalRemarks { get; set; } //출력용 메모
  public String lang { get; set; } //언어 설정
  public String title { get; set; } //견적 요약
  public String pdfOption { get; set; } //PDF 출력 옵션
  public String productNameOption { get; set; } //품목명 출력 옵션
  public String companyName { get; set; } //회사명
  public String fax { get; set; } //회사 팩스
  public String tel { get; set; } //회사 전화번호
  public String presidentName { get; set; } //회사 대표이사
  public String address { get; set; } //회사 주소
  public String engCompanyName { get; set; } //회사 영문명
  public String engAddress { get; set; } //회사 영문 주소
  public String engPresidentName { get; set; } //회사 영문 대표이사
  public String engFax { get; set; } //회사 영문 팩스
  public String engTel { get; set; } //회사 영문 전화번호

  public List<QuoteLineItemWrapper> quoteLineItemWrappers { get; set; } //견적행아이템 래퍼 목록

  /**
   * 옵션1: 견적제품상세 출력 O (기본)
   * @return boolean
   */
  public Boolean getShowDetailItems() {
    return pdfOption == 'option1' || pdfOption == 'option2';
  }

  /**
   * 옵션2: 견적제품상세 단가 및 금액 출력 X
   * @return boolean
   */
  public Boolean getShowDetailPrices() {
    return pdfOption == 'option1';
  }

  /**
   * 옵션3: 견적제품상세 출력 X
   * @return boolean
   */
  public Boolean getShowMainItemsOnly() {
    return pdfOption == 'option3';
  }

  /**
   * 품목명 + 기타 정보 출력 여부
   * productNameWithDetails: true (기타 정보 표시)
   * productNameOnly: false (품목명만 표시)
   * @return boolean
   */
  public Boolean getShowProductNameDetails() {
    return productNameOption != 'productNameOnly';
  }

  /**
   * 대표이사 제목만 반환 (예: "대표이사")
   * @return String
   */
  public String getPresidentTitle() {
    if (String.isBlank(presidentName)) {
      return '';
    }
    String[] parts = presidentName.split(' ', 2);
    return parts.size() > 0 ? parts[0] : '';
  }

  /**
   * 대표이사 이름만 반환 (예: "김   윤   호")
   * 각 글자 사이에 공백 3개를 넣어서 자간을 넓게 표시
   * @return String
   */
  public String getPresidentNameOnly() {
    if (String.isBlank(presidentName)) {
      return '';
    }
    String[] parts = presidentName.split(' ', 2);
    if (parts.size() > 1) {
      String name = parts[1];
      // 기존 공백 제거
      name = name.replaceAll(' ', '');
      String result = '';
      for (Integer i = 0; i < name.length(); i++) {
        if (i > 0) {
          result += '    '; // 공백 3개
        }
        result += name.substring(i, i + 1);
      }
      return result;
    }
    return '';
  }

  /**
   * 영문 대표이사 제목만 반환
   * @return String
   */
  public String getEngPresidentTitle() {
    if (String.isBlank(engPresidentName)) {
      return '';
    }
    String[] parts = engPresidentName.split(' ', 2);
    return parts.size() > 0 ? parts[0] : '';
  }

  /**
   * 영문 대표이사 이름만 반환
   * @return String
   */
  public String getEngPresidentNameOnly() {
    if (String.isBlank(engPresidentName)) {
      return '';
    }
    String[] parts = engPresidentName.split(' ', 2);
    return parts.size() > 1 ? parts[1] : '';
  }

  public Ctr_QuotePdfInfo() {
    // URL 파라미터에서 id와 option 가져오기
    recordId = ApexPages.currentPage().getParameters().get('id');
    pdfOption = ApexPages.currentPage().getParameters().get('option');
    productNameOption = ApexPages.currentPage()
      .getParameters()
      .get('productNameOption');

    //메타데이터에서 회사 정보 가져와서 보여주기
    Company_Info__mdt companyInfo = [
      SELECT
        Id,
        ENG_Fax__c,
        ENG_Tel__c,
        ENG_President_Name__c,
        ENG_Address__c,
        ENG_Company_Name__c,
        FAX__c,
        TEL__c,
        President_Name__c,
        Address__c,
        Company_Name__c
      FROM Company_Info__mdt
      LIMIT 1
    ];

    //회사 정보 맵핑
    companyName = companyInfo.Company_Name__c;
    fax = companyInfo.FAX__c;
    tel = companyInfo.TEL__c;
    presidentName = companyInfo.President_Name__c;
    address = companyInfo.Address__c;
    engCompanyName = companyInfo.ENG_Company_Name__c;
    engAddress = companyInfo.ENG_Address__c;
    engPresidentName = companyInfo.ENG_President_Name__c;
    engFax = companyInfo.ENG_Fax__c;
    engTel = companyInfo.ENG_Tel__c;

    // 옵션이 없으면 기본값 설정
    if (String.isBlank(pdfOption)) {
      pdfOption = 'option1';
    }
    if (String.isBlank(productNameOption)) {
      productNameOption = 'productNameWithDetails';
    }

    if (recordId != null) {
      // 견적 데이터 조회
      Quote q = [
        SELECT
          Id,
          Name,
          Account.Name,
          Account_Contact_Owner__r.Name,
          Account_Contact_Owner__r.Title,
          Specification_Submission_Date__c,
          Est_Reg_No__c,
          Delivery_Address__c,
          Deliv_Status__c,
          Deliv_Term__c,
          Deliv_Term_Unit__c,
          Expire_Term__c,
          Expire_Term_Unit__c,
          Pay_Con__c,
          Currency__c,
          totalPrice, //한화 총액
          Sum_Total_Price_Foreign__c, //외화 총액
          External_Remarks__c,
          Lang__c,
          Owner.Name,
          OwnerId,
          Title__c
        FROM Quote
        WHERE Id = :recordId
        LIMIT 1
      ];

      // User 정보 조회 (Department__c 필드 포함)
      User ownerUser = null;
      if (q.OwnerId != null) {
        try {
          ownerUser = [
            SELECT Id, Name, Department__c, Eng_Name__c
            FROM User
            WHERE Id = :q.OwnerId
            LIMIT 1
          ];
        } catch (Exception e) {
          // Department__c 필드가 없을 경우 빈 값으로 설정
          ownerUser = null;
        }
      }

      // VF에 넘길 변수에 가공 후 세팅
      quoteName = q.Name;
      accountName = q.Account != null ? q.Account.Name : '';
      // accountContactName이 빈 문자열이거나 공백만 있을 경우 null로 설정
      String contactName = q.Account_Contact_Owner__r != null
        ? q.Account_Contact_Owner__r.Name
        : '';
      accountContactTitle = q.Account_Contact_Owner__r != null
        ? q.Account_Contact_Owner__r.Title
        : '';
      accountContactName = String.isBlank(contactName) ? null : contactName;
      specificationSubmissionDate = q.Specification_Submission_Date__c != null
        ? formatDateByLanguage(q.Specification_Submission_Date__c, q.Lang__c)
        : '';
      estRegNo = q.Est_Reg_No__c != null ? q.Est_Reg_No__c : '';
      // externalRemarks가 빈 문자열이거나 공백만 있을 경우 null로 설정
      externalRemarks = String.isBlank(q.External_Remarks__c)
        ? null
        : q.External_Remarks__c;
      lang = q.Lang__c != null ? q.Lang__c : '';
      title = q.Title__c != null ? q.Title__c : '';
      // 선택목록 필드들의 label 값 가져오기
      deliveryAddress = q.Delivery_Address__c != null
        ? q.Delivery_Address__c
        : '';
      delivStatus = mapDelivStatusByCode(
        q.Deliv_Status__c,
        getPicklistLabel('Quote', 'Deliv_Status__c', q.Deliv_Status__c)
      );
      delivTerm = q.Deliv_Term__c != null
        ? String.valueOf(q.Deliv_Term__c)
        : '';
      delivTermUnit = getPicklistLabel(
        'Quote',
        'Deliv_Term_Unit__c',
        q.Deliv_Term_Unit__c,
        true
      );
      expireTerm = q.Expire_Term__c != null
        ? String.valueOf(q.Expire_Term__c)
        : '';
      expireTermUnit = getPicklistLabel(
        'Quote',
        'Expire_Term_Unit__c',
        q.Expire_Term_Unit__c,
        true
      );
      paymentCondition = mapPaymentConditionByCode(
        q.Pay_Con__c,
        getPicklistLabel('Quote', 'Pay_Con__c', q.Pay_Con__c)
      );
      currencyCode = q.Currency__c != null
        ? (q.Currency__c.toUpperCase() == 'KRW' ? '₩' : q.Currency__c)
        : '';
      owner = q.Owner != null ? q.Owner.Name : '';

      // Department__c 필드 사용 (픽리스트 라벨 가져오기)
      if (ownerUser != null) {
        String deptValue = String.valueOf(ownerUser.get('Department__c'));
        ownerDepartment = getPicklistLabel('User', 'Department__c', deptValue);
      } else {
        ownerDepartment = '';
      }
      if (ownerUser != null) {
        if (ownerUser.get('Eng_Name__c') != null) {
          ownerEngName = String.valueOf(ownerUser.get('Eng_Name__c'));
        } else {
          ownerEngName = '';
        }
      } else {
        ownerEngName = '';
      }

      // 견적행아이템 데이터 조회 및 래퍼로 변환
      List<QuoteLineItem> quoteLineItems = [
        SELECT
          Id,
          Product2.Name,
          Product_Name__c,
          Product_Code__c,
          Product2.ProductCode,
          Quantity__c,
          Equipment_Item_No__c,
          Equipment_Item_No__r.Name,
          Cust_Item_No__c,
          Unit_Price__c, //한화 단가
          Unit_Price_Foreign__c, //외화 단가
          Total_Price__c, //한화 총액
          Total_Price_Foreign__c, //외화 총액
          Remark__c,
          DWG_No__c,
          Repair_No__c,
          Est_Unit__c
        FROM QuoteLineItem
        WHERE QuoteId = :recordId
        ORDER BY SortOrder ASC
      ];

      // currencyCode에 따라 한화/외화 결정
      Boolean isKrw =
        q.Currency__c != null &&
        q.Currency__c.toUpperCase() == 'KRW';

      // 상세 아이템들을 한 번에 조회하여 맵으로 구성 (SOQL 1회만 사용)
      Set<Id> quoteLineItemIds = new Set<Id>();
      for (QuoteLineItem qli : quoteLineItems) {
        quoteLineItemIds.add(qli.Id);
      }

      Map<Id, List<QuoteLineDetail__c>> detailMap = new Map<Id, List<QuoteLineDetail__c>>();
      if (!quoteLineItemIds.isEmpty()) {
        for (QuoteLineDetail__c detail : [
          SELECT
            Id,
            QuoteLineItem__c,
            Sort_Order__c,
            Dwg_Ref__c,
            Detail_Product_Code__c,
            Detail_Name__c,
            Unit__c,
            Quantity__c,
            Unit_Price__c, //한화 단가
            Unit_Price_Foreign__c, //외화 단가
            Total_Price__c, //한화 총액
            Total_Price_Foreign__c, //외화 총액
            Remarks__c
          FROM QuoteLineDetail__c
          WHERE QuoteLineItem__c IN :quoteLineItemIds
          ORDER BY QuoteLineItem__c, Sort_Order__c ASC NULLS LAST
        ]) {
          if (!detailMap.containsKey(detail.QuoteLineItem__c)) {
            detailMap.put(
              detail.QuoteLineItem__c,
              new List<QuoteLineDetail__c>()
            );
          }
          detailMap.get(detail.QuoteLineItem__c).add(detail);
        }
      }

      // 래퍼 클래스로 변환하여 순번 추가
      quoteLineItemWrappers = new List<QuoteLineItemWrapper>();
      for (Integer i = 0; i < quoteLineItems.size(); i++) {
        QuoteLineItemWrapper wrapper = new QuoteLineItemWrapper(
          quoteLineItems[i],
          i + 1,
          isKrw
        );

        // 상세 아이템들을 맵에서 가져와 래퍼로 변환
        List<QuoteLineDetail__c> detailItems = detailMap.containsKey(
            quoteLineItems[i].Id
          )
          ? detailMap.get(quoteLineItems[i].Id)
          : new List<QuoteLineDetail__c>();

        List<QuoteLineDetailWrapper> detailWrappers = new List<QuoteLineDetailWrapper>();
        for (QuoteLineDetail__c detailItem : detailItems) {
          detailWrappers.add(new QuoteLineDetailWrapper(detailItem, isKrw));
        }

        wrapper.detailItems = detailWrappers;
        quoteLineItemWrappers.add(wrapper);
      }

      // 총 금액은 currencyCode에 따라 한화/외화 결정
      if (isKrw) {
        totalAmount = q.totalPrice;
        formattedTotalAmount = formatCurrencyStatic(q.totalPrice);
      } else {
        totalAmount = q.Sum_Total_Price_Foreign__c;
        formattedTotalAmount = formatCurrencyStatic(
          q.Sum_Total_Price_Foreign__c
        );
      }
    }
  }

  /**
   * 선택목록 필드의 value를 받아서 해당하는 label을 반환하는 헬퍼 메서드
   * @param objectName 객체 API 이름
   * @param fieldName 필드 API 이름
   * @param fieldValue 필드 값
   * @param applyCustomMapping 커스텀 매핑 적용 여부 (MM -> 개월)
   * @return 선택목록 label 또는 원본 값
   */
  private String getPicklistLabel(
    String objectName,
    String fieldName,
    String fieldValue,
    Boolean applyCustomMapping
  ) {
    if (String.isBlank(fieldValue)) {
      return '';
    }

    // 커스텀 매핑 적용
    if (applyCustomMapping) {
      Map<String, String> customMapping;

      // 언어에 따른 매핑 설정
      if (lang == 'ENG') {
        customMapping = new Map<String, String>{
          'DD' => 'days',
          'WW' => 'weeks',
          'MM' => 'months',
          'YY' => 'years',
          'H' => 'hours',
          'M' => 'minutes',
          'S' => 'seconds'
        };
      } else {
        customMapping = new Map<String, String>{
          'DD' => '일',
          'WW' => '주',
          'MM' => '개월',
          'YY' => '년',
          'H' => '시간',
          'M' => '분',
          'S' => '초'
        };
      }

      if (customMapping.containsKey(fieldValue)) {
        return customMapping.get(fieldValue);
      }
    }

    try {
      Schema.SObjectType objectType = Schema.getGlobalDescribe()
        .get(objectName);
      if (objectType == null) {
        return fieldValue;
      }

      Schema.DescribeSObjectResult objectDescribe = objectType.getDescribe();
      Map<String, Schema.SObjectField> fieldMap = objectDescribe.fields.getMap();

      if (!fieldMap.containsKey(fieldName)) {
        return fieldValue;
      }

      Schema.DescribeFieldResult fieldDescribe = fieldMap.get(fieldName)
        .getDescribe();

      if (fieldDescribe.getType() != Schema.DisplayType.PICKLIST) {
        return fieldValue;
      }

      List<Schema.PicklistEntry> picklistValues = fieldDescribe.getPicklistValues();
      for (Schema.PicklistEntry entry : picklistValues) {
        if (entry.getValue() == fieldValue) {
          return entry.getLabel();
        }
      }

      return fieldValue; // 매칭되는 label이 없으면 원본 값 반환
    } catch (Exception e) {
      return fieldValue; // 에러 발생 시 원본 값 반환
    }
  }

  /**
   * Deliv_Status__c 코드/라벨을 언어에 따라 매핑
   * - ENG: 코드(1/2) 기준으로 영문 반환, 그 외는 라벨 반환
   */
  private String mapDelivStatusByCode(String value, String label) {
    if (lang == 'ENG') {
      if (value == '1')
        return 'upon receipt P.O';
      if (value == '2')
        return 'after approval of the drawing';
    }
    return String.isBlank(label) ? value : label;
  }

  /**
   * Pay_Con__c 코드/라벨을 언어에 따라 매핑
   * - ENG: 코드(CJ, PP, CAD, DP, T1, T2, T3, T4, LS, LU, CC, ET, AT, MT) 기준 번역
   * - 그 외: 라벨 그대로
   */
  private String mapPaymentConditionByCode(String value, String label) {
    if (String.isBlank(value) && String.isBlank(label)) {
      return '';
    }
    if (lang == 'ENG') {
      Map<String, String> mappingByCode = new Map<String, String>{
        'CJ' => 'Recurring Payment',
        'PP' => 'Advance Payment',
        'CAD' => 'Cash Against Documents',
        'DP' => 'Documents against Payment',
        'T1' => '30days after invoicing',
        'T2' => '60days after invoicing',
        'T3' => '90days after invoicing',
        'T4' => '45days after invoicing',
        'LS' => 'L/C at sight',
        'LU' => 'L/C usance',
        'CC' => 'Credit Card',
        'ET' => 'Remarks',
        'AT' => 'Wire Transfer',
        'MT' => 'Auto Debit'
      };
      if (mappingByCode.containsKey(value)) {
        return mappingByCode.get(value);
      }
    }
    return String.isBlank(label) ? value : label;
  }

  /**
   * 선택목록 필드의 value를 받아서 해당하는 label을 반환하는 헬퍼 메서드 (커스텀 매핑 없음)
   * @param objectName 객체 API 이름
   * @param fieldName 필드 API 이름
   * @param fieldValue 필드 값
   * @return 선택목록 label 또는 원본 값
   */
  private String getPicklistLabel(
    String objectName,
    String fieldName,
    String fieldValue
  ) {
    return getPicklistLabel(objectName, fieldName, fieldValue, false);
  }

  /**
   * 날짜를 언어에 따라 포맷팅하는 메서드
   * 한글: 2025년 11월 13일
   * 영문: November 13, 2025
   * @param dateValue 포맷팅할 날짜
   * @param language 언어 설정 ('ENG' 또는 그 외)
   * @return 포맷된 날짜 문자열
   */
  private String formatDateByLanguage(Date dateValue, String language) {
    if (dateValue == null) {
      return '';
    }

    Integer year = dateValue.year();
    Integer month = dateValue.month();
    Integer day = dateValue.day();

    if (language == 'ENG') {
      // 영문 형식: November 13, 2025
      Map<Integer, String> monthNames = new Map<Integer, String>{
        1 => 'January',
        2 => 'February',
        3 => 'March',
        4 => 'April',
        5 => 'May',
        6 => 'June',
        7 => 'July',
        8 => 'August',
        9 => 'September',
        10 => 'October',
        11 => 'November',
        12 => 'December'
      };
      String monthName = monthNames.containsKey(month)
        ? monthNames.get(month)
        : String.valueOf(month);
      return monthName + ' ' + day + ', ' + year;
    } else {
      // 한글 형식: 2025년 11월 13일
      return year + '년 ' + month + '월 ' + day + '일';
    }
  }

  /**
   * 숫자를 천단위 콤마가 포함된 문자열로 변환하는 정적 헬퍼 메서드
   * @param value 변환할 숫자
   * @return 포맷된 문자열
   */
  public static String formatCurrencyStatic(Decimal value) {
    if (value == null) {
      return '';
    }

    String valueStr = String.valueOf(value.setScale(0));
    String result = '';
    Integer len = valueStr.length();

    for (Integer i = 0; i < len; i++) {
      if (i > 0 && Math.mod(len - i, 3) == 0) {
        result += ',';
      }
      result += valueStr.substring(i, i + 1);
    }

    return result;
  }

  /**
   * 수량을 정수로 포맷팅하는 정적 헬퍼 메서드
   * @param value 변환할 수량
   * @return 포맷된 수량 문자열
   */
  public static String formatQuantity(Decimal value) {
    if (value == null) {
      return '';
    }

    // 소수점 이하가 0인 경우 정수로 표시
    if (value == value.setScale(0)) {
      return String.valueOf(value.intValue());
    }

    // 소수점이 있는 경우 그대로 표시
    return String.valueOf(value);
  }

  /**
   * 견적행아이템 래퍼 클래스
   */
  public class QuoteLineItemWrapper {
    public QuoteLineItem lineItem { get; set; }
    public Integer sequenceNumber { get; set; }
    public List<QuoteLineDetailWrapper> detailItems { get; set; }
    public String formattedUnitPrice { get; set; }
    public String formattedTotalPrice { get; set; }
    public String formattedQuantity { get; set; }

    public QuoteLineItemWrapper(
      QuoteLineItem item,
      Integer seqNum,
      Boolean isKrw
    ) {
      this.lineItem = item;
      this.sequenceNumber = seqNum;
      this.detailItems = new List<QuoteLineDetailWrapper>();
      // currencyCode에 따라 한화/외화 단가 및 총액 결정
      if (isKrw) {
        this.formattedUnitPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Unit_Price__c
        );
        this.formattedTotalPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Total_Price__c
        );
      } else {
        this.formattedUnitPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Unit_Price_Foreign__c
        );
        this.formattedTotalPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Total_Price_Foreign__c
        );
      }
      this.formattedQuantity = formatQuantity(item.Quantity__c);
    }
  }

  /**
   * 견적행아이템 상세 래퍼 클래스
   */
  public class QuoteLineDetailWrapper {
    public QuoteLineDetail__c detailItem { get; set; }
    public String formattedUnitPrice { get; set; }
    public String formattedTotalPrice { get; set; }
    public String formattedQuantity { get; set; }

    public QuoteLineDetailWrapper(QuoteLineDetail__c item, Boolean isKrw) {
      this.detailItem = item;
      // currencyCode에 따라 한화/외화 단가 및 총액 결정
      if (isKrw) {
        this.formattedUnitPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Unit_Price__c
        );
        this.formattedTotalPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Total_Price__c
        );
      } else {
        this.formattedUnitPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Unit_Price_Foreign__c
        );
        this.formattedTotalPrice = Ctr_QuotePdfInfo.formatCurrencyStatic(
          item.Total_Price_Foreign__c
        );
      }
      this.formattedQuantity = Ctr_QuotePdfInfo.formatQuantity(
        item.Quantity__c
      );
    }
  }
}
