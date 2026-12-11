import { LightningElement, api, wire } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { CurrentPageReference } from "lightning/navigation";
import saveQuoteLineItems from "@salesforce/apex/Ctr_CreateQuote.saveQuoteLineItems";
import getExistingQuoteLineItems from "@salesforce/apex/Ctr_CreateQuote.getExistingQuoteLineItems";
import getActivePricebookEntries from "@salesforce/apex/Ctr_CreateQuote.getActivePricebookEntries";
import getQuoteAccountOpportunityInfo from "@salesforce/apex/Ctr_CreateQuote.getQuoteAccountOpportunityInfo";
import getQuoteLineDetails from "@salesforce/apex/Ctr_QuoteLineDetail.getQuoteLineDetails";
import saveQuoteLineDetails from "@salesforce/apex/Ctr_QuoteLineDetail.saveQuoteLineDetails";
import getListPrice from "@salesforce/apex/Ctr_GetListPrice.getListPrice";
import getItemSearch from "@salesforce/apex/Ctr_ItemVerify.getItemSearch";
import searchAssetByItemNo from "@salesforce/apex/Ctr_CreateQuote.searchAssetByItemNo";
import getRepairSearch from "@salesforce/apex/Ctr_RepairSearch.getRepairSearch";
import searchCaseByRepairReqNo from "@salesforce/apex/Ctr_RepairSearch.searchCaseByRepairReqNo";
import { getPicklistValues } from "lightning/uiObjectInfoApi"; // Picklist 값들 가져오기
import UNIT_FIELD from "@salesforce/schema/QuoteLineItem.Est_Unit__c"; // 단위 필드
import refreshAccessToken from "@salesforce/apex/Ctr_GetAccessToken.refreshAccessTokenViaLwc";
/* 사용자 정의 라벨 */
import buttonCancel from "@salesforce/label/c.Button_Cancel";
import buttonClose from "@salesforce/label/c.Button_Close";
import buttonSave from "@salesforce/label/c.Button_Save";
import buttonNext from "@salesforce/label/c.Button_Next";
import buttonPrevious from "@salesforce/label/c.Button_Previous";
// REQ-SAL-002: ERP 표준원가
import stdDirCost from "@salesforce/label/c.QuoteLineItem_StdDirCost";
import stdProductCost from "@salesforce/label/c.QuoteLineItem_StdProductCost";
import stdCostDate from "@salesforce/label/c.QuoteLineItem_StdCostDate";
import stdCostInvalid from "@salesforce/label/c.QuoteLineItem_StdCostInvalid";

/**
 * 견적 행아이템 생성 컴포넌트
 * 상위 견적 테이블과 하위 견적상세 테이블을 관리하는 2단계 테이블 구조
 * 각 상위 행을 클릭하면 해당 행의 상세 정보를 하위 테이블에서 관리할 수 있음
 */
export default class CreateQuoteLineItemV2 extends NavigationMixin(
  LightningElement
) {
  /* 사용자 정의 라벨 변수 */
  label = {
    buttonCancel,
    buttonClose,
    buttonSave,
    buttonNext,
    buttonPrevious,
    stdDirCost,
    stdProductCost,
    stdCostDate,
    stdCostInvalid
  };

  @api quoteId; // 부모 컴포넌트로부터 받은 견적 ID (createQuote에서 사용)
  urlRecordId; // URL에서 받은 recordId (견적 사용자 버튼에서 사용)
  actualQuoteId; // 실제 사용할 견적 ID (quoteId 또는 urlRecordId 중 하나)

  // 사용 경로 구분 플래그
  isFromCreateQuote = false;
  isFromQuoteButton = false;

  // Equipment Item No 표시 정보 (lightning-record-picker용)
  get equipmentItemNoDisplayInfo() {
    return {
      primaryField: "Item_No__c",
      additionalFields: ["F_PK_Label__c"]
    };
  }

  get repairNoDisplayInfo() {
    return { primaryField: "Repair_Req_No__c" };
  }

  // Equipment Item No 필터 (Use_Cust__c의 Rep_Cust_Cd__c 또는 Cust_Cd__c와 일치하는 Asset만 표시)
  get equipmentItemNoFilter() {
    const useCustRepCustCd =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.useCustRepCustCd;
    const useCustCustCd =
      this.accountOpportunityInfo && this.accountOpportunityInfo.useCustCustCd;

    // Rep_Cust_Cd__c가 있으면 그것을 사용, 없으면 Cust_Cd__c 사용
    const hasRepCustCd = useCustRepCustCd && useCustRepCustCd.trim() !== "";
    const filterValue = hasRepCustCd
      ? useCustRepCustCd
      : useCustCustCd && useCustCustCd.trim() !== ""
        ? useCustCustCd
        : "NONEXISTENT_VALUE";

    const fieldPath = hasRepCustCd
      ? "F_Account_Rep_Cust_Cd__c"
      : "F_Account_Cust_Cd__c";

    return {
      criteria: [
        {
          fieldPath: fieldPath,
          operator: "eq",
          value: filterValue
        }
      ]
    };
  }

  // Equipment Item No 매칭 정보 (검색 시 Name과 Item_No__c 필드에서 검색)
  get equipmentItemNoMatchingInfo() {
    return {
      primaryField: { fieldPath: "Name", mode: "contains" },
      additionalFields: [{ fieldPath: "Item_No__c" }]
    };
  }

  data = []; // 상위 견적 테이블 데이터 (각 행은 details 배열을 포함)
  selectedRow = null; // 선택된 행 정보
  accountOpportunityInfo = {}; // 견적의 Account Opportunity 정보

  /**
   * 가격 포맷팅 헬퍼 함수
   * 세자리마다 콤마 추가, 소수점 절삭
   * @param {String|Number} value - 포맷팅할 값
   * @returns {String} - 포맷팅된 값
   */
  formatPrice(value) {
    if (!value || value === "" || value === null || value === undefined)
      return "";

    // 숫자로 변환
    const numValue = parseFloat(value);
    if (isNaN(numValue)) return value;

    // 소수점 절삭하고 세자리마다 콤마 추가
    return Math.floor(numValue).toLocaleString("ko-KR");
  }

  /**
   * REQ-SAL-002: ERP 표준원가 금액 정리 — 쉼표·공백을 지운 숫자 문자열
   * @param {String|Number} raw - ERP 응답 값
   * @returns {{value: String, invalid: Boolean}} - 값이 없으면 "", 숫자가 아니면 "" + invalid
   */
  normalizeStdCost(raw) {
    if (raw === undefined || raw === null) return { value: "", invalid: false };
    const text = String(raw).replace(/[,\s]/g, "");
    if (text === "") return { value: "", invalid: false };
    if (!/^-?\d+(\.\d+)?$/.test(text)) return { value: "", invalid: true };
    return { value: text, invalid: false };
  }

  /**
   * REQ-SAL-002: ERP 표준원가 기준일 정리 — YYYY-MM-DD 만 받는다
   * @param {String} raw - ERP 응답 값
   * @returns {{value: String, invalid: Boolean}} - 값이 없으면 "", 형식·날짜가 틀리면 "" + invalid
   */
  normalizeStdCostDate(raw) {
    if (raw === undefined || raw === null) return { value: "", invalid: false };
    const text = String(raw).trim();
    if (text === "") return { value: "", invalid: false };
    const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(text);
    if (!match) return { value: "", invalid: true };
    const [year, month, day] = [
      Number(match[1]),
      Number(match[2]),
      Number(match[3])
    ];
    const date = new Date(Date.UTC(year, month - 1, day));
    const isValid =
      date.getUTCFullYear() === year &&
      date.getUTCMonth() === month - 1 &&
      date.getUTCDate() === day;
    return isValid
      ? { value: text, invalid: false }
      : { value: "", invalid: true };
  }

  // 데이터 getter
  get processedData() {
    return this.data.map((row) => {
      // 상세 데이터가 있고 단가가 입력된 경우, 총합이 다른지 확인
      let showUnitPriceWarning = false;
      if (
        row.details &&
        row.details.length > 0 &&
        row.unitPrice &&
        row.unitPrice.toString().trim() !== ""
      ) {
        const detailTotal = this.calculateRowTotalPrice(row.details);
        const unitPriceTotal =
          (parseFloat(row.quantity) || 0) * (parseFloat(row.unitPrice) || 0);
        showUnitPriceWarning = parseFloat(detailTotal) !== unitPriceTotal;
      }

      // Currency__c가 'KRW'가 아닌 경우 일반 단가 필드 비활성화
      const isCurrencyNotKRW =
        this.accountOpportunityInfo &&
        this.accountOpportunityInfo.currency !== "KRW";

      // 상세 데이터가 있고 외화 단가가 입력된 경우, 총합이 다른지 확인 (외화일 때만)
      let showUnitPriceForeignWarning = false;
      if (
        isCurrencyNotKRW &&
        row.details &&
        row.details.length > 0 &&
        row.unitPriceForeign &&
        row.unitPriceForeign.toString().trim() !== ""
      ) {
        const detailTotalForeign = this.calculateRowTotalPriceForeign(
          row.details
        );
        const unitPriceForeignTotal =
          (parseFloat(row.quantity) || 0) *
          (parseFloat(row.unitPriceForeign) || 0);
        showUnitPriceForeignWarning =
          parseFloat(detailTotalForeign) !== unitPriceForeignTotal;
      }

      // 단가정보 제목 생성
      const priceInfoTitle = row.productName || row.productCode || "품목";

      // 선택 상태 확인 - 현재 행이 선택된 행인지 확인
      const isSelected = this.selectedRow && row.Id === this.selectedRow.Id;

      // priceInfo의 가격 필드들 포맷팅
      const formattedPriceInfo = { ...row.priceInfo };
      formattedPriceInfo.List_Price_API__c_Formatted = this.formatPrice(
        formattedPriceInfo.List_Price_API__c
      );
      formattedPriceInfo.Sales_Price__c_Formatted = this.formatPrice(
        formattedPriceInfo.Sales_Price__c
      );
      formattedPriceInfo.Previous_Price__c_Formatted = this.formatPrice(
        formattedPriceInfo.Previous_Price__c
      );
      formattedPriceInfo.Base_Cost__c_Formatted = this.formatPrice(
        formattedPriceInfo.Base_Cost__c
      );
      // REQ-SAL-002: 표준원가 금액은 기본비용과 같은 표시 (천 단위 쉼표)
      formattedPriceInfo.Std_Dir_Cost__c_Formatted = this.formatPrice(
        formattedPriceInfo.Std_Dir_Cost__c
      );
      formattedPriceInfo.Std_Product_Cost__c_Formatted = this.formatPrice(
        formattedPriceInfo.Std_Product_Cost__c
      );

      // 할인률 포맷팅 (값이 있으면 % 기호 추가)
      const formattedDiscountRate =
        row.discountRate && row.discountRate.toString().trim() !== ""
          ? `${row.discountRate}%`
          : "";

      // Currency__c가 'KRW'가 아닌 경우 일반 단가 필드 비활성화
      const unitPriceDisabled = row.unitPriceDisabled || isCurrencyNotKRW;

      // AM Market일 때 Cartridge Seal인 경우 Equip Item No 필수 여부 확인
      let isEquipItemNoRequired = false;
      if (
        !this.shouldShowPriceInfo &&
        row.productCategory &&
        row.productCategory.toString().trim() !== ""
      ) {
        // productCategoryOptionsAll에서 해당 품목분류 찾기
        const productCategoryOption = this.productCategoryOptionsAll.find(
          (option) => option.value === row.productCategory
        );

        if (productCategoryOption && productCategoryOption.productCodeCustom) {
          const productCodeCustom = productCategoryOption.productCodeCustom;
          // Product_Code__c가 "Dummy_Cartridge_Seal"인 경우 Equip Item No 필수
          if (productCodeCustom === "Dummy_Cartridge_Seal") {
            isEquipItemNoRequired = true;
          }
        }
      }

      // Surcharge 필드 상태 업데이트
      const updatedRow = this.updateSurchargeFieldStates({
        ...row,
        priceInfo: formattedPriceInfo,
        isSelected: isSelected,
        showUnitPriceWarning: showUnitPriceWarning,
        showUnitPriceForeignWarning: showUnitPriceForeignWarning,
        priceInfoTitle: priceInfoTitle,
        formattedDiscountRate: formattedDiscountRate,
        unitPriceDisabled: unitPriceDisabled,
        isEquipItemNoRequired: isEquipItemNoRequired
      });

      return updatedRow;
    });
  }

  // 선택된 행의 제목 getter
  get selectedRowTitle() {
    if (!this.selectedRow) return "선택된 품목";
    return (
      this.selectedRow.productName ||
      this.selectedRow.productCode ||
      "선택된 품목"
    );
  }

  // 총합계 계산 getter
  get summaryTotals() {
    if (!this.data || this.data.length === 0) {
      return {
        salesTotal: "0",
        directTotal: "0",
        costTotal: "0",
        listPriceTotal: "0"
      };
    }

    let salesTotal = 0;
    let directTotal = 0;
    let costTotal = 0;
    let listPriceTotal = 0;

    this.data.forEach((row) => {
      salesTotal += parseFloat(row.totalPrice) || 0;
      directTotal += parseFloat(row.directTotalPrice) || 0;
      costTotal += parseFloat(row.costTotalPrice) || 0;
      listPriceTotal += parseFloat(row.listPriceTotal) || 0;
    });

    return {
      salesTotal: this.formatPrice(salesTotal),
      directTotal: this.formatPrice(directTotal),
      costTotal: this.formatPrice(costTotal),
      listPriceTotal: this.formatPrice(listPriceTotal)
    };
  }

  // 해당 견적의 기회의 RecordType이 First_Fit인경우, 단가정보 표기 X
  get shouldShowPriceInfo() {
    return (
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.optyRecordTypeName === "First_Fit"
    );
  }

  // 기회의 유형(Type)이 Repair인 경우 Price Type을 Refurbish로 고정
  get isRepairOpportunity() {
    return (
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.optyType === "Repair"
    );
  }

  // Currency__c가 'KRW'인 경우 외화 필드 비활성화 여부
  get isCurrencyKRW() {
    return (
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.currency === "KRW"
    );
  }

  // Currency__c가 'KRW'가 아닌 경우 일반 단가 필드 비활성화 여부
  get isCurrencyNotKRW() {
    return (
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.currency !== "KRW"
    );
  }

  // 외화 단가 helptext 메시지
  get foreignCurrencyHelpText() {
    const currency =
      this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
    if (currency && currency !== "KRW") {
      return `${currency}로 작성해주세요.`;
    }
    return "외화로 작성해주세요.";
  }

  // Last 환율 정보 객체 getter
  get lastExchangeRateInfo() {
    const currency =
      this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
    const lastAppliedExchangeRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastAppliedExchangeRate;
    const lastAppliedCurrencyType =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastAppliedCurrencyType;
    const lastExchangeRateDate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastExchangeRateDate;
    const krwConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.krwConversionRate;

    if (
      currency &&
      currency !== "KRW" &&
      lastAppliedExchangeRate &&
      lastAppliedCurrencyType
    ) {
      const lastRate = parseFloat(lastAppliedExchangeRate) || 0;
      const dateStr = lastExchangeRateDate
        ? new Date(lastExchangeRateDate).toLocaleDateString("ko-KR")
        : "";

      // Last 환율 예시 계산
      let example1 = "";
      let example2 = "";
      if (krwConversionRate && lastRate > 0) {
        const krwRate = parseFloat(krwConversionRate);
        // KRW 1,000 = Last Currency (1000 * lastRate / krwRate)
        const convertedAmount1 = (1000 * lastRate) / krwRate;
        example1 = `KRW 1,000 = ${lastAppliedCurrencyType} ${convertedAmount1.toFixed(2).replace(/\B(?=(\d{3})+(?!\d))/g, ",")}`;
        // KRW xxx = Last Currency 1
        const krwAmount = (1 * krwRate) / lastRate;
        example2 = `KRW ${krwAmount.toFixed(2).replace(/\B(?=(\d{3})+(?!\d))/g, ",")} = ${lastAppliedCurrencyType} 1`;
      }

      // 현재 적용된 환율인지 확인
      // appliedExchangeRate가 lastAppliedExchangeRate와 정확히 일치하고, 현재 환율과는 다를 때만 true
      // (최종 적용 환율과 현재 환율이 같으면 현재 환율 섹션에 "현재 적용됨" 표시)
      // 문자열과 숫자 모두 비교 가능하도록 처리
      const appliedRate = this.appliedExchangeRate
        ? String(this.appliedExchangeRate).trim()
        : null;
      const lastRateStr = lastAppliedExchangeRate
        ? String(lastAppliedExchangeRate).trim()
        : null;
      const targetConversionRateStr =
        this.accountOpportunityInfo &&
        this.accountOpportunityInfo.targetConversionRate
          ? String(this.accountOpportunityInfo.targetConversionRate).trim()
          : null;
      const isApplied =
        appliedRate &&
        lastRateStr &&
        appliedRate === lastRateStr &&
        appliedRate !== targetConversionRateStr;

      return {
        currency: lastAppliedCurrencyType,
        rate: lastAppliedExchangeRate,
        date: dateStr,
        example1: example1,
        example2: example2,
        isApplied: isApplied
      };
    }
    return null;
  }

  // 현재 환율 정보 객체 getter
  get currentExchangeRateInfo() {
    const currency =
      this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
    const targetConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.targetConversionRate;
    const krwConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.krwConversionRate;
    const lastAppliedExchangeRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastAppliedExchangeRate;

    if (currency && currency !== "KRW" && targetConversionRate) {
      const currentRate = parseFloat(targetConversionRate) || 0;
      const dateStr = new Date().toLocaleDateString("ko-KR");

      // Last 환율과 비교
      let rateComparison = null;
      if (lastAppliedExchangeRate) {
        const lastRate = parseFloat(lastAppliedExchangeRate) || 0;
        if (lastRate > 0 && currentRate !== lastRate) {
          const diff = Math.abs(currentRate - lastRate);
          const isHigher = currentRate > lastRate;
          rateComparison = {
            arrow: isHigher ? "↑" : "↓",
            diff: diff.toFixed(4),
            isHigher: isHigher
          };
        }
      }

      // 현재 환율 예시 계산
      let example1 = "";
      let example2 = "";
      if (krwConversionRate && currentRate > 0) {
        const krwRate = parseFloat(krwConversionRate);
        // KRW 1,000 = Current Currency (1000 * currentRate / krwRate)
        const convertedAmount1 = (1000 * currentRate) / krwRate;
        example1 = `KRW 1,000 = ${currency} ${convertedAmount1.toFixed(2).replace(/\B(?=(\d{3})+(?!\d))/g, ",")}`;
        // KRW xxx = Current Currency 1
        const krwAmount = (1 * krwRate) / currentRate;
        example2 = `KRW ${krwAmount.toFixed(2).replace(/\B(?=(\d{3})+(?!\d))/g, ",")} = ${currency} 1`;
      }

      // 현재 적용된 환율인지 확인
      // appliedExchangeRate가 targetConversionRate와 정확히 일치하는 경우에만 true
      // 최종 적용 환율과 현재 환율이 같으면 현재 환율 섹션에 "현재 적용됨" 표시
      // 문자열과 숫자 모두 비교 가능하도록 처리
      const appliedRate = this.appliedExchangeRate
        ? String(this.appliedExchangeRate).trim()
        : null;
      const targetRateStr = targetConversionRate
        ? String(targetConversionRate).trim()
        : null;
      // appliedRate가 targetRateStr과 같으면 true (최종 적용 환율과 현재 환율이 같아도 현재 환율 섹션에 표시)
      const isApplied =
        appliedRate && targetRateStr && appliedRate === targetRateStr;

      return {
        currency: currency,
        rate: targetConversionRate,
        date: dateStr,
        rateComparison: rateComparison,
        rateComparisonClass: rateComparison
          ? rateComparison.isHigher
            ? "arrow-up"
            : "arrow-down"
          : "",
        example1: example1,
        example2: example2,
        isApplied: isApplied
      };
    }
    return null;
  }

  // 환율 비교 정보 표시 여부
  get showExchangeRateComparison() {
    const currency =
      this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
    return currency && currency !== "KRW";
  }

  // 현재 적용된 환율 (기본값: lastAppliedExchangeRate 또는 targetConversionRate)
  appliedExchangeRate = null;
  appliedCurrencyType = null;
  appliedExchangeRateDate = null;

  // 품목코드 유효성 검사 결과의 반대값을 반환하는 getter
  get productCodeIsNotValid() {
    return (
      !this.selectedProductCode || this.productCodeSearchResult.length === 0
    );
  }

  // 조회된 건수 반환
  get productCodeSearchCount() {
    return this.productCodeSearchResult
      ? this.productCodeSearchResult.length
      : 0;
  }

  // 조회 결과가 있는지 확인
  get hasProductCodeSearchResult() {
    return (
      this.productCodeSearchResult && this.productCodeSearchResult.length > 0
    );
  }

  // 도면번호 조회 결과가 있는지 확인
  get hasDrawingNoSearchResult() {
    return this.drawingNoSearchResult && this.drawingNoSearchResult.length > 0;
  }

  // 도면번호 조회된 건수 반환
  get drawingNoSearchCount() {
    return this.drawingNoSearchResult ? this.drawingNoSearchResult.length : 0;
  }

  // 도면번호 유효성 검사 결과의 반대값을 반환하는 getter
  get drawingNoIsNotValid() {
    return !this.selectedDrawingNo || this.drawingNoSearchResult.length === 0;
  }

  // REPAIR NO 조회 결과가 있는지 확인
  get hasRepairNoSearchResult() {
    return this.repairNoSearchResult && this.repairNoSearchResult.length > 0;
  }

  // REPAIR NO 조회된 건수 반환
  get repairNoSearchCount() {
    return this.repairNoSearchResult ? this.repairNoSearchResult.length : 0;
  }

  // REPAIR NO 조회 결과가 유효한지 확인 (조회 결과가 있으면 유효)
  get repairNoSearchIsValid() {
    return this.repairNoSearchResult && this.repairNoSearchResult.length > 0;
  }

  // REPAIR NO 유효성 검사 결과의 반대값을 반환하는 getter (적용 버튼용)
  // 항상 false를 반환하여 적용 버튼을 항상 활성화
  get repairNoIsNotValid() {
    return false;
  }

  // REPAIR NO 데이터테이블 컬럼 정의
  get repairNoTableColumns() {
    return [
      { label: "품목코드", fieldName: "ItemCd", type: "text" },
      { label: "품목명", fieldName: "ItemNm", type: "text" },
      { label: "수량", fieldName: "ItemQty", type: "text" },
      { label: "단위", fieldName: "ItemUnit", type: "text" }
    ];
  }

  // 데이터테이블 컬럼 정의
  get productCodeTableColumns() {
    return [
      { label: "거래처명", fieldName: "custCd", type: "text" },
      { label: "품목명", fieldName: "productName", type: "text" },
      { label: "품목코드", fieldName: "productCode", type: "text" },
      { label: "도면번호", fieldName: "drawNo", type: "text" },
      { label: "도면 Sheet No", fieldName: "drawSheetNo", type: "text" },
      { label: "도면 Rev", fieldName: "drawRev", type: "text" },
      { label: "Equip Item No", fieldName: "equipItemCd", type: "text" }
    ];
  }

  // 삭제된 행아이템 ID들을 추적하는 배열
  deletedItemIds = [];

  // 삭제된 행아이템 상세 ID들을 추적하는 배열 (행아이템별로 관리)
  deletedDetailIds = {};

  // 로딩 상태 플래그
  isLoading = false;

  // 저장 중 플래그 (중복 저장 방지)
  isSaving = false;

  // 단위 선택 옵션 (동적으로 로드됨)
  unitOptions = [];

  // 품목분류 선택 옵션 (활성화된 품목 이름들로 동적 로드)
  productCategoryOptions = [];
  // 품목분류 전체 옵션 (기존 품목 매칭용 - isBasic/isBasicAM 구분 없이 모든 옵션)
  productCategoryOptionsAll = [];

  // 품목코드 조회 모달 관련 변수
  showProductCodeModal = false;
  currentRowId = null;
  modalProductCode = "";
  productCodeSearchResult = []; // 배열로 변경
  selectedProductCode = null; // 선택된 품목코드
  selectedProductCodeRows = []; // 데이터테이블에서 선택된 행 ID 배열
  productCodeIsValid = false;
  searchFlag = "I"; // 품목코드 조회: 'I', 도면번호 조회: 'D'

  // 도면번호 조회 모달 관련 변수
  showDrawingNoModal = false;
  modalDrawingNo = "";
  drawingNoSearchResult = [];
  selectedDrawingNo = null;
  selectedDrawingNoRows = [];
  drawingNoIsValid = false;

  // REPAIR NO 조회 모달 관련 변수
  showRepairNoModal = false;
  modalRepairNo = "";
  repairNoSearchResult = [];
  hasAttemptedRepairNoSearch = false; // 조회 시도 여부
  repairNoErrorMessage = ""; // 서버에서 내려오는 에러 메시지
  selectedRepairNoItems = []; // 다중 선택 가능
  selectedRepairNoRows = [];
  repairNoIsValid = false;

  // REPAIR NO 고객불만(Case) 조회 결과
  repairNoCaseFound = false;
  repairNoCaseId = null;
  repairNoCaseNumber = "";
  repairNoCaseAccountName = "";
  repairNoCaseUseCustName = "";
  repairNoCaseOwnerName = "";
  repairNoCaseDeptNm = "";
  repairNoCaseSaleStatus = "";
  repairNoCaseRepairStatus = "";

  // 고객불만(Case) 레코드 링크 URL (모달용)
  get repairNoCaseUrl() {
    return this.repairNoCaseId
      ? `/lightning/r/Case/${this.repairNoCaseId}/view`
      : null;
  }

  /**
   * Est_Unit__c 필드의 Picklist 값들 가져오기
   */
  @wire(getPicklistValues, {
    recordTypeId: "012000000000000AAA",
    fieldApiName: UNIT_FIELD
  })
  wiredUnitPicklist({ error, data }) {
    if (data) {
      // Picklist 값들을 Combobox 옵션 형태로 변환
      this.unitOptions = [
        { label: "선택하세요", value: "" }, // 기본 옵션 추가
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("단위 Picklist 값 로드 실패:", error);
      this.showToast(
        "오류",
        "관리자에게 문의하세요. " + JSON.stringify(error),
        "error"
      );
    } else {
      this.showToast(
        "오류",
        "관리자에게 문의하세요. " + JSON.stringify(error),
        "error"
      );
    }
  }

  /**
   * 활성화된 PricebookEntry 목록 가져오기 (imperative call)
   * cacheable=false이므로 @wire 사용 불가
   */
  async loadActivePricebookEntries() {
    try {
      const data = await getActivePricebookEntries();

      if (data) {
        // 전체 옵션 저장 (기존 품목 매칭용 - isBasic/isBasicAM 구분 없이 모든 옵션)
        this.productCategoryOptionsAll = [
          { label: "품목을 선택하세요", value: "" },
          ...data.map((item) => ({
            label: item.label,
            value: item.value,
            productId: item.productId,
            productCode: item.productCode,
            productCodeCustom: item.productCodeCustom || "", // Product_Code__c 커스텀 필드 (key)
            unitPrice: item.unitPrice
          }))
        ];

        // 필터링된 옵션 저장 (새 품목 선택용 - shouldShowPriceInfo에 따라 isBasic 또는 isBasicAM만)
        const filtered = data.filter((item) => {
          const isBasic = item.isBasic === true || item.isBasic === "true";
          const isBasicAM =
            item.isBasicAM === true || item.isBasicAM === "true";
          return this.shouldShowPriceInfo ? isBasic : isBasicAM;
        });

        this.productCategoryOptions = [
          { label: "품목을 선택하세요", value: "" },
          ...filtered.map((item) => ({
            label: item.label,
            value: item.value,
            productId: item.productId,
            productCode: item.productCode,
            productCodeCustom: item.productCodeCustom || "", // Product_Code__c 커스텀 필드 (key)
            unitPrice: item.unitPrice
          }))
        ];

        // 모든 행의 옵션 업데이트 (기존 품목은 전체 옵션, 신규 품목은 필터링된 옵션)
        if (this.data && this.data.length > 0) {
          this.data = this.data.map((row) => ({
            ...row,
            productCategoryOptionsForRow: row.salesforceId
              ? this.productCategoryOptionsAll
              : this.productCategoryOptions
          }));
        }
      }
    } catch (error) {
      console.error("활성 PricebookEntry 목록 로드 실패:", error);
      this.showToast(
        "오류",
        "품목 분류를 불러오는 중 오류가 발생했습니다: " + JSON.stringify(error),
        "error"
      );
    }
  }

  /**
   * URL에서 recordId를 받아오는 wire 메서드
   * 견적 사용자 버튼을 통한 접근 시 사용
   */
  @wire(CurrentPageReference)
  getStateParameters(currentPageReference) {
    if (currentPageReference) {
      const recordId = currentPageReference.state?.c__recordId;
      if (recordId) {
        this.urlRecordId = recordId;
        this.determineUsageMode();

        // recordId가 있으면 무조건 데이터를 다시 불러오기 (변경 여부와 관계없이)
        if (this.actualQuoteId) {
          this.loadExistingData();
        }
      }
    }
  }

  /**
   * 컴포넌트가 DOM에 연결될 때 호출되는 생명주기 메서드
   * 초기 데이터 설정 및 CSS 스타일 로딩을 담당
   */
  connectedCallback() {
    // 사용 모드 결정
    this.determineUsageMode();

    // 기본 데이터 초기화 - 순서 1번의 빈 행 추가
    this.initializeData();

    // 견적 사용자 버튼에서 접근한 경우에만 데이터 로드
    // (createQuote에서 접근한 경우는 getStateParameters에서 처리)
    if (this.actualQuoteId && this.isFromQuoteButton) {
      this.loadExistingData();
    }
  }

  /**
   * select 요소들과 라디오 버튼들의 값을 설정하는 헬퍼 메서드
   * 초기 데이터 로드 시에만 사용됨
   */
  setSelectValues() {
    // select 요소들의 값 설정
    const selectElements = this.template.querySelectorAll(
      ".price-select-field"
    );
    selectElements.forEach((select) => {
      const rowId = select.dataset.rowId;
      const field = select.dataset.field;

      if (rowId && field) {
        const row = this.data.find((r) => r.Id === rowId);
        if (row && row[field] !== undefined) {
          select.value = row[field];
        }
      }
    });

    // 라디오 버튼들의 값 설정
    this.data.forEach((row) => {
      // Price Type 라디오 버튼 설정
      const priceTypeRadios = this.template.querySelectorAll(
        `input[data-field="priceType"][data-row-id="${row.Id}"]`
      );
      priceTypeRadios.forEach((radio) => {
        // 각 행별로 고유한 name 속성 설정
        radio.name = `priceType_${row.Id}`;
        radio.checked = row.priceType === radio.value;
      });

      // Reference Flag 라디오 버튼 설정
      const referenceFlagRadios = this.template.querySelectorAll(
        `input[data-field="referenceFlag"][data-row-id="${row.Id}"]`
      );
      referenceFlagRadios.forEach((radio) => {
        // 각 행별로 고유한 name 속성 설정
        radio.name = `referenceFlag_${row.Id}`;
        radio.checked = row.referenceFlag === radio.value;
      });
    });
  }

  /**
   * 사용 모드를 결정하는 메서드
   * createQuote에서 사용되는지, 견적 사용자 버튼에서 사용되는지 구분
   */
  determineUsageMode() {
    if (this.quoteId) {
      // createQuote에서 props로 quoteId를 받은 경우
      this.actualQuoteId = this.quoteId;
      this.isFromCreateQuote = true;
      this.isFromQuoteButton = false;
    } else if (this.urlRecordId) {
      // URL에서 recordId를 받은 경우
      this.actualQuoteId = this.urlRecordId;
      this.isFromCreateQuote = false;
      this.isFromQuoteButton = true;
    } else {
      console.warn("견적 ID를 받지 못했습니다.");
    }
  }

  /**
   * 견적의 Account 정보 로드
   */
  async loadAccountOpportunityInfo() {
    if (!this.actualQuoteId) {
      console.log("actualQuoteId가 없어서 Account 정보 로드 건너뜀");
      return;
    }

    try {
      const accountOpportunityInfo = await getQuoteAccountOpportunityInfo({
        quoteId: this.actualQuoteId
      });

      this.accountOpportunityInfo = accountOpportunityInfo;

      // 적용된 환율 초기화 (기존 적용 환율이 있으면 사용, 없으면 null로 유지)
      // "현재 환율 적용" 버튼을 누르지 않으면 기존 값으로 저장되어야 하므로
      // 기존 적용 환율이 없을 때는 현재 환율로 자동 설정하지 않음
      const currency =
        this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
      if (currency && currency !== "KRW") {
        const lastAppliedExchangeRate =
          this.accountOpportunityInfo &&
          this.accountOpportunityInfo.lastAppliedExchangeRate;
        const lastAppliedCurrencyType =
          this.accountOpportunityInfo &&
          this.accountOpportunityInfo.lastAppliedCurrencyType;
        const lastExchangeRateDate =
          this.accountOpportunityInfo &&
          this.accountOpportunityInfo.lastExchangeRateDate;

        // 기존 적용 환율이 있으면 사용, 없으면 null로 유지 (현재 환율로 자동 설정하지 않음)
        this.appliedExchangeRate = lastAppliedExchangeRate || null;
        this.appliedCurrencyType = lastAppliedCurrencyType || null;
        this.appliedExchangeRateDate = lastExchangeRateDate || null;
      }

      // Account 정보 로드 후 PricebookEntry 목록 로드 (shouldShowPriceInfo 결정 후)
      await this.loadActivePricebookEntries();
    } catch (error) {
      console.error("Account Opportunity 정보 로드 중 오류:", error);
      // 기본값 유지
    }
  }

  /**
   * 기존 견적 행아이템 데이터 로드
   * 견적 사용자 버튼을 통한 접근 시 기존 데이터를 불러옴
   * @param {Object} rowToSelect - 재로드 후 선택할 행 정보 (salesforceId 또는 order 포함)
   */
  async loadExistingData(rowToSelect = null) {
    if (!this.actualQuoteId) {
      return;
    }

    try {
      this.isLoading = true;

      // Account 정보 먼저 로드
      await this.loadAccountOpportunityInfo();

      // 기존 데이터 초기화
      this.data = [];
      this.deletedItemIds = [];
      this.deletedDetailIds = {};

      const existingData = await getExistingQuoteLineItems({
        quoteId: this.actualQuoteId
      });

      if (existingData && existingData.length > 0) {
        // 기존 데이터가 있으면 해당 데이터로 초기화
        // 순서를 강제로 재설정 (서버 데이터의 order 필드가 잘못될 수 있음)
        this.data = existingData.map((row, index) => {
          const updatedRow = {
            ...row,
            order: index + 1, // 순서 강제 재설정
            // 새로운 입력 필드들 초기화 (기존 데이터에 없을 수 있음)
            discountRate: row.discountRate || "",
            refurbishLevel: row.refurbishLevel || "",
            priceType: this.isRepairOpportunity
              ? "Refurbish"
              : row.priceType || "",
            referenceFlag: row.referenceFlag || "",
            surchargeOring: row.surchargeOring || "0",
            surchargeFace: row.surchargeFace || "0",
            surchargeMatl: row.surchargeMatl || "0",
            // 가격 관련 필드들 초기화
            listPrice: row.listPrice || "",
            listPriceTotal: row.listPriceTotal || "0",
            directPrice: row.directPrice || "",
            directTotalPrice: row.directTotalPrice || "0",
            cost2: "",
            costTotalPrice: row.costTotalPrice || "0",
            // Equipment Item No Text 필드 초기화
            equipmentItemNoText: row.equipmentItemNoText || "",
            // 매칭되지 않은 Equip Item No 초기화
            equipmentItemNoNotFound: row.equipmentItemNoNotFound || "",
            // 참조 BOM 필드 초기화
            refBOM: row.refBOM || row.Ref_BOM__c || "",
            surchargeOringDisabled: false,
            surchargeFaceDisabled: false,
            surchargeMatlDisabled: false,
            // 라디오 그룹명이 동일 행 내에서만 묶이도록 행별 고유 name 설정
            priceTypeGroupName: `priceType_${row.Id}`,
            referenceFlagGroupName: `referenceFlag_${row.Id}`,
            // 기존 품목이므로 전체 옵션 사용 (isBasic/isBasicAM 구분 없이)
            productCategoryOptionsForRow: this.productCategoryOptionsAll || []
          };

          // Surcharge 필드 상태 업데이트
          return this.updateSurchargeFieldStates(updatedRow);
        });

        // 각 견적 행아이템의 상세 정보 로드
        await this.loadQuoteLineDetails();

        // 상세 정보 로드 후 모든 행의 totalPrice를 다시 계산하고 단가 필드 활성화 상태 설정
        this.data = this.data.map((row) => {
          if (row.details && row.details.length > 0) {
            // 상세 데이터가 있지만 단가가 직접 입력되어 있으면 수량 × 단가로 계산
            let finalTotalPrice = row.totalPrice;

            // 단가가 직접 입력되어 있는 경우 수량 × 단가로 계산
            if (row.unitPrice && row.unitPrice.toString().trim() !== "") {
              const quantity = parseFloat(row.quantity) || 0;
              const unitPrice = parseFloat(row.unitPrice) || 0;
              finalTotalPrice = (quantity * unitPrice).toFixed(2);
            } else {
              // 단가가 입력되지 않은 경우 상세 항목들의 합계 사용
              const calculatedTotalPrice = this.calculateRowTotalPrice(
                row.details
              );
              finalTotalPrice = calculatedTotalPrice;
            }

            // 외화 금액 계산 (상세 데이터가 있으면 상세 합계 사용)
            let finalTotalPriceForeign = row.totalPriceForeign;
            if (row.details && row.details.length > 0) {
              // 외화 단가가 직접 입력되어 있으면 수량 × 외화 단가로 계산, 아니면 상세 항목들의 합계 사용
              if (
                row.unitPriceForeign &&
                row.unitPriceForeign.toString().trim() !== ""
              ) {
                const quantity = parseFloat(row.quantity) || 0;
                const unitPriceForeign = parseFloat(row.unitPriceForeign) || 0;
                finalTotalPriceForeign = (quantity * unitPriceForeign).toFixed(
                  2
                );
              } else {
                // 외화 단가가 입력되지 않은 경우 상세 항목들의 합계 사용
                const calculatedTotalPriceForeign =
                  this.calculateRowTotalPriceForeign(row.details);
                finalTotalPriceForeign = calculatedTotalPriceForeign;
              }
            }

            let updatedRow = {
              ...row,
              totalPrice: finalTotalPrice,
              totalPriceForeign: finalTotalPriceForeign,
              unitPriceEnabled: true,
              unitPriceDisabled: false
            };

            // KRW일 때 외화 단가/금액 초기화
            const isCurrencyKRW =
              this.accountOpportunityInfo &&
              this.accountOpportunityInfo.currency === "KRW";
            if (isCurrencyKRW) {
              updatedRow.unitPriceForeign = "";
              updatedRow.totalPriceForeign = "";
            }

            // 외화일 때 환율 재계산하지 않고 기존 값 유지
            // (환율 적용 버튼을 누르면 그때 재계산됨)

            // 할인률 계산 (shouldShowPriceInfo가 false일 때)
            if (!this.shouldShowPriceInfo) {
              const unitPrice = parseFloat(updatedRow.unitPrice) || 0;
              const listPrice = parseFloat(updatedRow.listPrice) || 0;
              if (listPrice > 0) {
                const discountRate = 100 - (unitPrice / listPrice) * 100;
                updatedRow.discountRate = discountRate.toFixed(2);
                // console.log(`행 ${row.Id}의 할인률 계산: 100 - (${unitPrice} / ${listPrice}) × 100 = ${updatedRow.discountRate}%`);
              }

              // List Price 합계 계산
              const quantity = parseFloat(updatedRow.quantity) || 0;
              const listPriceTotal = (quantity * listPrice).toFixed(2);
              updatedRow.listPriceTotal = listPriceTotal;
              // console.log(`행 ${row.Id}의 List Price 합계 계산: ${quantity} × ${listPrice} = ${updatedRow.listPriceTotal}`);
            }

            // 원가 계산 (shouldShowPriceInfo가 true일 때)
            if (this.shouldShowPriceInfo) {
              const directPrice = parseFloat(updatedRow.directPrice) || 0;
              const productCategoryValue = updatedRow.productCategory || "";

              const productCategoryOption = this.productCategoryOptionsAll.find(
                (option) => option.value === productCategoryValue
              );
              const productCategoryLabel = productCategoryOption
                ? productCategoryOption.label
                : "";

              let cost = 0;
              if (
                productCategoryLabel.includes("Seal") ||
                productCategoryLabel.includes("Spare") ||
                productCategoryLabel.includes("Cartridge Seal") ||
                productCategoryLabel.includes("Non Cartridge Seal") ||
                productCategoryLabel.includes("Part")
              ) {
                cost = directPrice * 1.35;
              } else {
                cost = directPrice * 1.05;
              }

              updatedRow.cost2 = cost.toFixed(2);
              // console.log(`행 ${row.Id}의 원가 계산: ${cost}`);

              // 직접비 합계 계산
              const quantity = parseFloat(updatedRow.quantity) || 0;
              const directTotalPrice = (quantity * directPrice).toFixed(2);
              updatedRow.directTotalPrice = directTotalPrice;

              // List Price 합계 계산
              const listPrice = parseFloat(updatedRow.listPrice) || 0;
              const listPriceTotal = (quantity * listPrice).toFixed(2);
              updatedRow.listPriceTotal = listPriceTotal;
            }

            return updatedRow;
          }
          // 상세 데이터가 없으면 단가 필드 활성화 및 totalPrice 계산
          let finalTotalPrice = row.totalPrice; // 기존 totalPrice 값 유지

          // 기존 totalPrice가 없거나 0인 경우에만 quantity * unitPrice로 계산
          if (
            !finalTotalPrice ||
            finalTotalPrice === "0" ||
            finalTotalPrice === "0.00"
          ) {
            const quantity = parseFloat(row.quantity) || 0;
            const unitPrice = parseFloat(row.unitPrice) || 0;
            const calculatedTotalPrice = quantity * unitPrice;
            finalTotalPrice = calculatedTotalPrice.toFixed(2);
            // console.log(`상세 데이터 없는 행 ${row.Id}의 totalPrice 계산: ${quantity} × ${unitPrice} = ${finalTotalPrice}`);
          }

          // 외화 금액 계산 (상세 데이터가 없는 경우)
          let finalTotalPriceForeign = row.totalPriceForeign; // 기존 totalPriceForeign 값 유지
          if (
            !finalTotalPriceForeign ||
            finalTotalPriceForeign === "0" ||
            finalTotalPriceForeign === "0.00"
          ) {
            const quantity = parseFloat(row.quantity) || 0;
            const unitPriceForeign = parseFloat(row.unitPriceForeign) || 0;
            const calculatedTotalPriceForeign = quantity * unitPriceForeign;
            finalTotalPriceForeign = calculatedTotalPriceForeign.toFixed(2);
            // console.log(`상세 데이터 없는 행 ${row.Id}의 totalPriceForeign 계산: ${quantity} × ${unitPriceForeign} = ${finalTotalPriceForeign}`);
          }

          let updatedRow = {
            ...row,
            totalPrice: finalTotalPrice,
            totalPriceForeign: finalTotalPriceForeign,
            unitPriceEnabled: true,
            unitPriceDisabled: false
          };

          // KRW일 때 외화 단가/금액 초기화
          const isCurrencyKRW =
            this.accountOpportunityInfo &&
            this.accountOpportunityInfo.currency === "KRW";
          if (isCurrencyKRW) {
            updatedRow.unitPriceForeign = "";
            updatedRow.totalPriceForeign = "";
            // console.log(`KRW일 때 행 ${row.Id}의 외화 단가/금액 초기화`);
          }

          // 외화일 때 환율 재계산하지 않고 기존 값 유지
          // (환율 적용 버튼을 누르면 그때 재계산됨)

          // 할인률 계산 (shouldShowPriceInfo가 false일 때)
          if (!this.shouldShowPriceInfo) {
            const unitPrice = parseFloat(updatedRow.unitPrice) || 0;
            const listPrice = parseFloat(updatedRow.listPrice) || 0;
            if (listPrice > 0) {
              const discountRate = 100 - (unitPrice / listPrice) * 100;
              updatedRow.discountRate = discountRate.toFixed(2);
              // console.log(`행 ${row.Id}의 할인률 계산: 100 - (${unitPrice} / ${listPrice}) × 100 = ${updatedRow.discountRate}%`);
            }

            // List Price 합계 계산
            const quantity = parseFloat(updatedRow.quantity) || 0;
            const listPriceTotal = (quantity * listPrice).toFixed(2);
            updatedRow.listPriceTotal = listPriceTotal;
            // console.log(`행 ${row.Id}의 List Price 합계 계산: ${quantity} × ${listPrice} = ${updatedRow.listPriceTotal}`);
          }

          // 원가 계산 (shouldShowPriceInfo가 true일 때)
          if (this.shouldShowPriceInfo) {
            const directPrice = parseFloat(updatedRow.directPrice) || 0;
            const productCategoryValue = updatedRow.productCategory || "";

            const productCategoryOption = this.productCategoryOptions.find(
              (option) => option.value === productCategoryValue
            );
            const productCategoryLabel = productCategoryOption
              ? productCategoryOption.label
              : "";

            let cost = 0;
            if (
              productCategoryLabel.includes("Seal") ||
              productCategoryLabel.includes("Spare") ||
              productCategoryLabel.includes("Cartridge Seal") ||
              productCategoryLabel.includes("Non Cartridge Seal") ||
              productCategoryLabel.includes("Part")
            ) {
              cost = directPrice * 1.35;
            } else {
              cost = directPrice * 1.05;
            }

            updatedRow.cost2 = cost.toFixed(2);
            // console.log(`행 ${row.Id}의 원가 계산: ${cost}`);

            // 직접비 합계 계산
            const quantity = parseFloat(updatedRow.quantity) || 0;
            const directTotalPrice = (quantity * directPrice).toFixed(2);
            updatedRow.directTotalPrice = directTotalPrice;

            // List Price 합계 계산
            const listPrice = parseFloat(updatedRow.listPrice) || 0;
            const listPriceTotal = (quantity * listPrice).toFixed(2);
            updatedRow.listPriceTotal = listPriceTotal;

            // 원가 합계 계산
            const cost2 = parseFloat(updatedRow.cost2) || 0;
            const costTotalPrice = (quantity * cost2).toFixed(2);
            updatedRow.costTotalPrice = costTotalPrice;
          }

          return updatedRow;
        });

        // 저장 전에 선택된 행이 있으면 해당 행을 선택, 없으면 첫 번째 행 선택
        if (this.data.length > 0) {
          let foundRow = null;

          if (rowToSelect) {
            // salesforceId로 먼저 찾기
            if (rowToSelect.salesforceId) {
              foundRow = this.data.find(
                (row) => row.salesforceId === rowToSelect.salesforceId
              );
            }

            // salesforceId로 찾지 못했으면 order로 찾기
            if (!foundRow && rowToSelect.order) {
              foundRow = this.data.find(
                (row) => row.order === rowToSelect.order
              );
            }
          }

          // 찾은 행이 있으면 선택, 없으면 첫 번째 행 선택
          this.selectedRow = foundRow ? { ...foundRow } : { ...this.data[0] };
        }

        // DOM이 업데이트된 후 select와 radio 값들을 설정
        // 초기 데이터 로드 시에만 실행되므로 Promise.resolve().then() 사용
        Promise.resolve().then(() => {
          this.setSelectValues();
        });
      } else {
        // 기존 데이터가 없으면 빈 행으로 초기화
        this.initializeData();
      }
    } catch (error) {
      console.error("기존 데이터 로드 중 오류:", error);
      // 오류 발생 시 빈 행으로 초기화
      this.initializeData();
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 견적 행아이템 상세 정보 로드
   * 각 견적 행아이템의 상세 정보를 조회하여 details 배열에 저장
   */
  async loadQuoteLineDetails() {
    try {
      // Salesforce ID가 있는 행들만 필터링
      const rowsWithSalesforceId = this.data.filter((row) => row.salesforceId);

      if (rowsWithSalesforceId.length === 0) {
        console.log("로드할 견적 행아이템 상세가 없습니다.");
        return;
      }

      // 각 견적 행아이템의 상세 정보를 병렬로 로드
      const detailPromises = rowsWithSalesforceId.map(async (row) => {
        try {
          const details = await getQuoteLineDetails({
            quoteLineItemId: row.salesforceId
          });
          return { rowId: row.Id, details: details };
        } catch (error) {
          console.error(
            `견적 행아이템 상세 로드 실패 (${row.salesforceId}):`,
            error
          );
          return { rowId: row.Id, details: [] };
        }
      });

      const detailResults = await Promise.all(detailPromises);

      // 로드된 상세 정보를 해당 행의 details 배열에 저장
      this.data = this.data.map((row) => {
        const detailResult = detailResults.find(
          (result) => result.rowId === row.Id
        );
        if (detailResult) {
          // 상세 항목들의 totalPrice를 다시 계산 (기존 데이터에서 totalPrice가 없거나 잘못된 경우 대비)
          const isCurrencyKRW =
            this.accountOpportunityInfo &&
            this.accountOpportunityInfo.currency === "KRW";
          const updatedDetails = detailResult.details.map((detail) => {
            const quantity = parseFloat(detail.quantity) || 0;

            // KRW일 때 외화 단가/금액 초기화
            if (isCurrencyKRW) {
              detail.unitPriceForeign = "";
              detail.totalPriceForeign = "";
            }

            // 외화일 때 환율 재계산하지 않고 기존 값 유지
            // (환율 적용 버튼을 누르면 그때 재계산됨)
            // 단가나 금액이 없으면 기본 계산만 수행
            if (
              !detail.totalPrice ||
              detail.totalPrice === "0" ||
              detail.totalPrice === "0.00"
            ) {
              const unitPrice = parseFloat(detail.unitPrice) || 0;
              const calculatedTotalPrice = quantity * unitPrice;
              detail.totalPrice = calculatedTotalPrice.toFixed(2);
            }

            return detail;
          });

          const updatedRow = { ...row, details: updatedDetails };

          // 단가가 직접 입력되어 있으면 수량 × 단가로 계산, 아니면 상세 항목들의 합계 사용
          if (row.unitPrice && row.unitPrice.toString().trim() !== "") {
            const quantity = parseFloat(row.quantity) || 0;
            const unitPrice = parseFloat(row.unitPrice) || 0;
            updatedRow.totalPrice = (quantity * unitPrice).toFixed(2);
          } else {
            // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
            updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);

            // 상세 항목들의 totalPriceForeign 합산하여 상위 행의 totalPriceForeign 업데이트
            updatedRow.totalPriceForeign =
              this.calculateRowTotalPriceForeign(updatedDetails);
          }

          // 단가 필드는 항상 활성화 (상세 데이터 유무와 관계없이)
          updatedRow.unitPriceEnabled = true;
          updatedRow.unitPriceDisabled = false;

          return updatedRow;
        }
        return row;
      });
    } catch (error) {
      console.error("견적 행아이템 상세 로드 중 오류:", error);
    }
  }

  /**
   * 초기 데이터 설정 메서드
   * 컴포넌트 로드 시 기본적으로 1개의 빈 견적 행을 생성
   * 각 행은 견적상세 데이터를 저장할 details 배열을 포함
   */
  initializeData() {
    this.data = [
      {
        Id: `temp_${Date.now()}_1`, // 임시 고유 식별자
        salesforceId: null, // 새로 생성한 행은 Salesforce ID 없음
        priceRowId: "1_price", // 단가정보 행용 고유 ID
        detailRowId: "1_detail", // 견적상세 섹션용 고유 ID
        order: 1, // 순서 (자동 생성)
        productCategory: "", // 품목분류
        productCode: "", // 품목코드오
        refBOM: "", // 참조 BOM (Ref_BOM__c)
        productName: "", // 품목명
        drawingNo: "", // 도면번호
        dwgRev: "", // 도면 Rev (DWG_Rev__c)
        dwgSheetNo: "", // 도면 Sheet No (DWG_Sheet_No__c)
        equipmentItemNoId: null, // Equip Item No (Equipment_Item_No__c) - 조회 필드 ID
        equipmentItemNo: "", // Equip Item No 표시명
        equipmentItemNoText: "", // Equip Item No Text (Equipment_Item_No_Text__c) - 텍스트 필드
        equipmentItemNoNotFound: "", // 매칭되지 않은 Equip Item No (Record Picker 하단에 표시용)
        custItemNo: "", // 고객자재번호 (Cust_Item_No__c)
        unit: "", // 단위
        quantity: "", // 수량 (기본값 1)
        unitPrice: "", // 단가(기본값 0)
        unitPriceForeign: "", // 외화 단가
        totalPrice: "", // 금액
        totalPriceForeign: "", // 외화 금액
        repairNo: "", // 수리번호
        repairNoLookupId: null, // 고객불만(Case) 조회 필드 ID (Case__c)
        note: "", // 비고
        discountRate: "", // 할인률
        // shouldShowPriceInfo가 true일 때 추가되는 필드들
        deNde: "", // DE/NDE
        equipmentType: "", // 장비타입
        equipmentQuantity: "", // 장비수량
        service: "", // 장비명
        product: "", // 유체명
        apiPlan: "", // API Plan
        listPrice: "", // List Price 단가
        directPrice: "", // Direct Price 단가
        directTotalPrice: "0", // Direct Total Price 합계
        cost2: "0", // 원가 (Cost__c)
        costTotalPrice: "0", // 원가 합계
        details: [], // 견적상세 데이터를 저장할 배열
        showPriceInfo: true, // 단가정보 인라인 표시 상태 (항상 표시)
        unitPriceEnabled: true, // 단가 필드 활성화 상태 (항상 활성화)
        unitPriceDisabled: false, // 단가 필드 비활성화 상태 (HTML에서 사용)
        priceInfo: {
          // 단가정보 객체
          Previous_Price__c: "", // 종전가격
          Base_Cost__c: "", // 기본비용
          Sales_Price__c: "", // 판매가격
          List_Price_API__c: "", // API에서 조회된 리스트가격
          Price_Ku__c: "", // 가격구분
          Base_Date__c: "", // 기준일
          EXP_Delivery__c: "", // 예상납기
          Lead_Time__c: "", // LeadTime
          Ref_Level__c: "", // Refurbish Level
          Reference_Flag__c: "", // Reference 유무
          Reference_Level__c: "", // 종전Level
          Std_Dir_Cost__c: "", // 표준직접비 (REQ-SAL-002)
          Std_Product_Cost__c: "", // 표준제조원가
          Std_Cost_Date__c: "" // 표준원가 기준일
        },
        // 새로운 입력 필드들
        refurbishLevel: "", // Refurbish Level 입력
        priceType: this.isRepairOpportunity ? "Refurbish" : "", // Price Type (New/Refurbish) — Repair 기회는 Refurbish 고정
        referenceFlag: "", // Reference Flag (Y/N)
        surchargeOring: "0", // Surcharge Oring
        surchargeFace: "0", // Surcharge Face
        surchargeMatl: "0", // Surcharge Matl
        surchargeOringDisabled: false, // Surcharge Oring 비활성화 상태
        surchargeFaceDisabled: false, // Surcharge Face 비활성화 상태
        surchargeMatlDisabled: false, // Surcharge Matl 비활성화 상태
        // 라디오 그룹명이 동일 행 내에서만 묶이도록 행별 고유 name 설정
        priceTypeGroupName: `priceType_1_${Date.now()}`,
        referenceFlagGroupName: `referenceFlag_1_${Date.now()}`,
        // 신규 품목이므로 필터링된 옵션 사용
        productCategoryOptionsForRow: this.productCategoryOptions || []
      }
    ];

    // 첫 번째 행을 자동으로 선택
    if (this.data.length > 0) {
      this.selectedRow = { ...this.data[0] };
    }
  }

  /**
   * 행 선택 처리
   * 사용자가 행을 클릭하거나 라디오 버튼을 선택할 때 호출
   * 견적제품정보 행과 단가정보 행 모두 같은 그룹으로 처리
   * 버튼, 셀렉트박스, 콤보박스 등 모든 요소 클릭 시에도 행 선택 기능 작동
   * @param {Event} event - 클릭 이벤트 객체
   */
  selectRow(event) {
    const rowId = event.currentTarget.dataset.rowId;
    const row = this.data.find((r) => r.Id === rowId);

    if (row) {
      this.selectedRow = { ...row };

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];
    }
  }

  /**
   * 라디오 버튼 선택 처리
   * @param {Event} event - 라디오 버튼 변경 이벤트 객체
   */
  handleRowSelection(event) {
    const rowId = event.target.value;
    const row = this.data.find((r) => r.Id === rowId);

    if (row) {
      this.selectedRow = { ...row };
    }
  }

  /**
   * 상위 견적 테이블에 새로운 행 추가
   * 기존 행 개수 + 1을 순서로 하여 새로운 빈 행을 생성
   * 모든 필드는 빈 문자열로 초기화
   */
  addRow() {
    const newOrder = this.data.length + 1; // 새로운 순서 계산
    const newRow = {
      Id: `temp_${Date.now()}_${newOrder}`, // 새로 생성한 행은 임시 ID 사용
      salesforceId: null, // 새로 생성한 행은 Salesforce ID 없음
      priceRowId: newOrder.toString() + "_price", // 단가정보 행용 고유 ID
      detailRowId: newOrder.toString() + "_detail", // 견적상세 섹션용 고유 ID
      order: newOrder, // 순서
      productCategory: "", // 품목분류
      productCode: "", // 품목코드
      refBOM: "", // 참조 BOM (Ref_BOM__c)
      productName: "", // 품목명
      drawingNo: "", // 도면번호
      dwgRev: "", // 도면 Rev (DWG_Rev__c)
      dwgSheetNo: "", // 도면 Sheet No (DWG_Sheet_No__c)
      equipmentItemNoId: null, // Equip Item No (Equipment_Item_No__c) - 조회 필드 ID
      equipmentItemNo: "", // Equip Item No 표시명
      equipmentItemNoText: "", // Equip Item No Text (Equipment_Item_No_Text__c) - 텍스트 필드
      equipmentItemNoNotFound: "", // 매칭되지 않은 Equip Item No (Record Picker 하단에 표시용)
      custItemNo: "", // 고객자재번호 (Cust_Item_No__c)
      unit: "", // 단위
      quantity: "", // 수량
      unitPrice: "", // 단가
      unitPriceForeign: "", // 외화 단가
      totalPrice: "", // 금액
      totalPriceForeign: "", // 외화 금액
      repairNo: "", // 수리번호
      repairNoLookupId: null, // 고객불만(Case) 조회 필드 ID (Case__c)
      note: "", // 비고
      discountRate: "", // 할인률
      // shouldShowPriceInfo가 true일 때 추가되는 필드들
      deNde: "", // DE/NDE
      equipmentType: "", // 장비타입
      equipmentQuantity: "", // 장비수량
      service: "", // 장비명
      product: "", // 유체명
      apiPlan: "", // API Plan
      productNameDetail: "", // 품목명(상세)
      listPrice: "", // List Price 단가
      listPriceTotal: "0", // List Price 합계
      directPrice: "", // Direct Price 단가
      directTotalPrice: "0", // Direct Total Price 합계
      cost2: "", // 원가
      costTotalPrice: "0", // 원가 합계
      details: [], // 견적상세 데이터를 저장할 배열
      showPriceInfo: true, // 단가정보 인라인 표시 상태 (항상 표시)
      unitPriceEnabled: true, // 단가 필드 활성화 상태 (항상 활성화)
      unitPriceDisabled: false, // 단가 필드 비활성화 상태 (HTML에서 사용)
      priceInfo: {
        // 단가정보 객체
        Previous_Price__c: "", // 종전가격
        Base_Cost__c: "", // 기본비용
        Sales_Price__c: "", // 판매가격
        List_Price_API__c: "", // API에서 조회된 리스트가격
        Price_Ku__c: "", // 가격구분
        Base_Date__c: "", // 기준일
        EXP_Delivery__c: "", // 예상납기
        Lead_Time__c: "", // LeadTime
        Ref_Level__c: "", // Refurbish Level
        Reference_Flag__c: "", // Reference 유무
        Reference_Level__c: "", // 종전Level
        Std_Dir_Cost__c: "", // 표준직접비 (REQ-SAL-002)
        Std_Product_Cost__c: "", // 표준제조원가
        Std_Cost_Date__c: "" // 표준원가 기준일
      },
      // 새로운 입력 필드들
      refurbishLevel: "", // Refurbish Level 입력
      priceType: this.isRepairOpportunity ? "Refurbish" : "", // Price Type (New/Refurbish) — Repair 기회는 Refurbish 고정
      referenceFlag: "", // Reference Flag (Y/N)
      surchargeOring: "0", // Surcharge Oring
      surchargeFace: "0", // Surcharge Face
      surchargeMatl: "0", // Surcharge Matl
      surchargeOringDisabled: false, // Surcharge Oring 비활성화 상태
      surchargeFaceDisabled: false, // Surcharge Face 비활성화 상태
      surchargeMatlDisabled: false, // Surcharge Matl 비활성화 상태
      // 라디오 그룹명이 동일 행 내에서만 묶이도록 행별 고유 name 설정
      priceTypeGroupName: `priceType_${newOrder}_${Date.now()}`,
      referenceFlagGroupName: `referenceFlag_${newOrder}_${Date.now()}`,
      // 신규 품목이므로 필터링된 옵션 사용
      productCategoryOptionsForRow: this.productCategoryOptions || []
    };

    // 기존 데이터에 새 행 추가 (불변성을 위해 스프레드 연산자 사용)
    this.data = [...this.data, newRow];

    // 새로 추가된 행을 자동으로 선택
    this.selectedRow = { ...newRow };

    // DOM 업데이트 후 select/radio 값을 설정 (Repair 기회의 경우 priceType 라디오 반영)
    Promise.resolve().then(() => {
      this.setSelectValues();
    });
  }

  /**
   * 상위 견적 테이블 필드 값 변경 이벤트 처리
   * 사용자가 입력 필드를 편집할 때마다 데이터를 실시간으로 업데이트
   * @param {Event} event - 필드 변경 이벤트 객체
   */
  handleFieldChange(event) {
    const fieldName = event.target.dataset.field; // 변경된 필드명
    const rowId = event.target.dataset.rowId; // 해당 행의 ID
    let value = event.target.value; // 새로운 값

    // lightning-record-picker의 경우 detail에서 값을 가져옴
    if (fieldName === "equipmentItemNo" && event.detail !== undefined) {
      value = event.detail.recordId || null;
    }

    // 해당 행을 찾아서 필드 값 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);
    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          let updatedRow = { ...row };

          // 조회 필드의 경우 ID와 표시명을 모두 처리
          if (fieldName === "equipmentItemNo") {
            updatedRow.equipmentItemNoId = value || null;
            updatedRow.equipmentItemNo = value
              ? event.detail?.record?.Name ||
                event.detail?.record?.fields?.Name?.value ||
                ""
              : "";

            // 값이 선택되면 equipmentItemNoNotFound 초기화
            if (value) {
              updatedRow.equipmentItemNoNotFound = "";
            }

            // 값이 삭제되었을 때 clearSelection 호출
            if (!value) {
              event.target?.clearSelection?.();
            }
          } else {
            updatedRow[fieldName] = value;
          }

          // 디버깅: refBOM 필드 업데이트 확인

          // 수량이나 단가가 변경되면 금액 계산
          if (fieldName === "quantity" || fieldName === "unitPrice") {
            const quantity =
              fieldName === "quantity"
                ? parseFloat(value) || 0
                : parseFloat(row.quantity) || 0;
            const unitPrice =
              fieldName === "unitPrice"
                ? parseFloat(value) || 0
                : parseFloat(row.unitPrice) || 0;

            // 단가가 입력되어 있으면 수량 × 단가로 계산, 비어있으면 상세 항목들의 합계 사용
            if (
              fieldName === "unitPrice" &&
              (!value || value.toString().trim() === "")
            ) {
              // 단가가 비어있고 상세 데이터가 있으면 상세 합계 사용
              if (row.details && row.details.length > 0) {
                updatedRow.totalPrice = this.calculateRowTotalPrice(
                  row.details
                );

                // 외화 금액도 상세 합계로 계산
                updatedRow.totalPriceForeign =
                  this.calculateRowTotalPriceForeign(row.details);
              } else {
                // 상세 데이터가 없으면 0
                updatedRow.totalPrice = "0";
                // 외화 금액도 0으로 설정
                updatedRow.totalPriceForeign = "0";
              }
            } else {
              // 단가가 입력되어 있으면 수량 × 단가로 계산
              const totalPrice = quantity * unitPrice;
              updatedRow.totalPrice = totalPrice.toFixed(2);

              // 한화 단가가 입력되면 적용된 환율 기준으로 외화 단가와 금액 자동 계산 (외화일 때만)
              if (fieldName === "unitPrice" && unitPrice > 0) {
                const isCurrencyNotKRW =
                  this.accountOpportunityInfo &&
                  this.accountOpportunityInfo.currency !== "KRW";
                if (isCurrencyNotKRW && this.appliedExchangeRate) {
                  const krwConversionRate =
                    this.accountOpportunityInfo &&
                    this.accountOpportunityInfo.krwConversionRate;
                  const appliedRate = parseFloat(this.appliedExchangeRate);

                  if (krwConversionRate && appliedRate > 0) {
                    const krwRate = parseFloat(krwConversionRate);

                    // 한화 단가를 외화 단가로 변환: 한화단가 × (적용환율 / KRW환율)
                    const calculatedUnitPriceForeign =
                      (unitPrice * appliedRate) / krwRate;
                    updatedRow.unitPriceForeign =
                      calculatedUnitPriceForeign.toFixed(2);

                    // 외화 금액 계산: 수량 × 외화 단가
                    const calculatedTotalPriceForeign =
                      quantity * calculatedUnitPriceForeign;
                    updatedRow.totalPriceForeign =
                      calculatedTotalPriceForeign.toFixed(2);
                  }
                }
              }
            }
          }

          // 수량이나 외화 단가가 변경되면 외화 금액 계산 및 한화 단가/금액 자동 계산
          if (fieldName === "quantity" || fieldName === "unitPriceForeign") {
            const quantity =
              fieldName === "quantity"
                ? parseFloat(value) || 0
                : parseFloat(row.quantity) || 0;
            const unitPriceForeign =
              fieldName === "unitPriceForeign"
                ? parseFloat(value) || 0
                : parseFloat(row.unitPriceForeign) || 0;
            const totalPriceForeign = quantity * unitPriceForeign;

            updatedRow.totalPriceForeign = totalPriceForeign.toFixed(2);

            // 외화 단가가 변경되면 적용된 환율 기준으로 한화 단가와 금액 자동 계산
            if (fieldName === "unitPriceForeign") {
              // 외화 단가가 0이면 한화 단가와 금액도 0으로 설정
              if (unitPriceForeign === 0) {
                updatedRow.unitPrice = "0";
                updatedRow.totalPrice = "0";
              } else {
                // 외화 단가가 0보다 크면 환율을 적용하여 계산
                const krwConversionRate =
                  this.accountOpportunityInfo &&
                  this.accountOpportunityInfo.krwConversionRate;

                if (krwConversionRate && this.appliedExchangeRate) {
                  const krwRate = parseFloat(krwConversionRate);
                  const appliedRate = parseFloat(this.appliedExchangeRate);

                  // 외화 단가를 한화 단가로 변환: 외화단가 * KRW환율 / 적용환율
                  const calculatedUnitPrice =
                    (unitPriceForeign * krwRate) / appliedRate;
                  updatedRow.unitPrice = calculatedUnitPrice.toFixed(2);

                  // 한화 금액 계산: 수량 × 한화 단가
                  const calculatedTotalPrice = quantity * calculatedUnitPrice;
                  updatedRow.totalPrice = calculatedTotalPrice.toFixed(2);
                }
              }
            }
          }

          // List Price 합계 계산 (항상)
          if (fieldName === "quantity" || fieldName === "listPrice") {
            const quantity =
              fieldName === "quantity"
                ? parseFloat(value) || 0
                : parseFloat(row.quantity) || 0;
            const listPrice =
              fieldName === "listPrice"
                ? parseFloat(value) || 0
                : parseFloat(row.listPrice) || 0;
            const listPriceTotal = quantity * listPrice;

            updatedRow.listPriceTotal = listPriceTotal.toFixed(2);
          }

          // 직접비 합계 계산 (항상)
          if (fieldName === "quantity" || fieldName === "directPrice") {
            const quantity =
              fieldName === "quantity"
                ? parseFloat(value) || 0
                : parseFloat(row.quantity) || 0;
            const directPrice =
              fieldName === "directPrice"
                ? parseFloat(value) || 0
                : parseFloat(row.directPrice) || 0;
            const directTotalPrice = quantity * directPrice;

            updatedRow.directTotalPrice = directTotalPrice.toFixed(2);
          }

          // shouldShowPriceInfo가 false일 때 할인률 계산
          if (!this.shouldShowPriceInfo) {
            // 단가나 List Price가 변경되면 할인률 계산
            if (fieldName === "unitPrice" || fieldName === "listPrice") {
              const unitPrice = parseFloat(updatedRow.unitPrice) || 0;
              const listPrice = parseFloat(updatedRow.listPrice) || 0;

              if (listPrice > 0) {
                // 할인률 = 100 - (판매가 / List Price × 100)
                const discountRate = 100 - (unitPrice / listPrice) * 100;
                updatedRow.discountRate = discountRate.toFixed(2);
              } else {
                updatedRow.discountRate = "";
              }
            }
          }

          // shouldShowPriceInfo가 true일 때 원가 계산
          if (this.shouldShowPriceInfo) {
            // 직접비 단가가 변경되면 원가 자동 계산
            if (
              fieldName === "directPrice" ||
              fieldName === "productCategory"
            ) {
              const directPrice = parseFloat(updatedRow.directPrice) || 0;
              const productCategoryValue = updatedRow.productCategory || "";

              // productCategory의 label 찾기
              const productCategoryOption = this.productCategoryOptionsAll.find(
                (option) => option.value === productCategoryValue
              );
              const productCategoryLabel = productCategoryOption
                ? productCategoryOption.label
                : "";

              // 품목분류에 따라 원가 계산 (label을 기준으로 판별)
              let cost = 0;

              // Seal, Spare 품목: 직접비 × 1.35
              if (
                productCategoryLabel.includes("Seal") ||
                productCategoryLabel.includes("Spare") ||
                productCategoryLabel.includes("Cartridge Seal") ||
                productCategoryLabel.includes("Non Cartridge Seal") ||
                productCategoryLabel.includes("Part")
              ) {
                cost = directPrice * 1.35;
              }
              // Inboard/Outboard/Quench Plan 품목: 직접비 × 1.05
              else {
                cost = directPrice * 1.05;
              }

              updatedRow.cost2 = cost.toFixed(2);

              // 원가 합계 계산 (수량 * 원가)
              const quantity = parseFloat(updatedRow.quantity) || 0;
              const costTotalPrice = (quantity * cost).toFixed(2);
              updatedRow.costTotalPrice = costTotalPrice;
            }

            // 수량이 변경되면 원가 합계 재계산
            if (fieldName === "quantity") {
              const quantity = parseFloat(value) || 0;
              const cost2 = parseFloat(updatedRow.cost2) || 0;
              const costTotalPrice = (quantity * cost2).toFixed(2);
              updatedRow.costTotalPrice = costTotalPrice;
            }
          }

          return updatedRow;
        }
        return row;
      });

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];

      // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
      if (this.selectedRow && this.selectedRow.Id === rowId) {
        const updatedRow = this.data.find((dataRow) => dataRow.Id === rowId);
        if (updatedRow) {
          this.selectedRow = { ...updatedRow };
        }
      }
    }
  }

  /**
   * 단가정보 입력 필드 값 변경 이벤트 처리
   * Price Type, Reference Flag, 재질변경 필드들을 처리
   * @param {Event} event - 필드 변경 이벤트 객체
   */
  handlePriceInputChange(event) {
    const fieldName = event.target.dataset.field; // 변경된 필드명
    const rowId = event.target.dataset.rowId; // 해당 행의 ID
    const value = event.target.value; // 새로운 값

    // 해당 행을 찾아서 필드 값 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);
    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          let updatedRow = { ...row, [fieldName]: value };

          // 필터값 변경 시 단가정보 조회 결과 초기화
          updatedRow.priceInfo = {
            ...updatedRow.priceInfo,
            Price_Ku__c: "",
            List_Price_API__c: "",
            Sales_Price__c: "",
            Previous_Price__c: "",
            Base_Cost__c: "",
            Base_Date__c: "",
            EXP_Delivery__c: "",
            Lead_Time__c: "",
            Reference_Level__c: "",
            Std_Dir_Cost__c: "", // REQ-SAL-002
            Std_Product_Cost__c: "",
            Std_Cost_Date__c: ""
          };

          // PriceType이나 Reference Flag가 변경된 경우 Surcharge 필드 상태 업데이트
          if (fieldName === "priceType" || fieldName === "referenceFlag") {
            updatedRow = this.updateSurchargeFieldStates(updatedRow);
          }

          return updatedRow;
        }
        return row;
      });

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];

      // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
      if (this.selectedRow && this.selectedRow.Id === rowId) {
        const updatedRow = this.data.find((dataRow) => dataRow.Id === rowId);
        if (updatedRow) {
          this.selectedRow = { ...updatedRow };
        }
      }

      // select 요소의 값을 설정 (refurbishLevel의 경우)
      if (fieldName === "refurbishLevel") {
        Promise.resolve().then(() => {
          const selectElement = event.target;
          if (selectElement) {
            selectElement.value = value;
          }
        });
      }
    }
  }

  /**
   * Surcharge 필드들의 비활성화 상태를 업데이트하는 헬퍼 메서드
   * PriceType이 'New'이고 Reference가 'Y'가 아닌 경우 Surcharge 필드들을 비활성화하고 기본값 0으로 설정
   * @param {Object} row - 업데이트할 행 데이터
   * @returns {Object} - 업데이트된 행 데이터
   */
  updateSurchargeFieldStates(row) {
    const isNewPriceType = row.priceType === "New";
    const isReferenceY = row.referenceFlag === "Y";

    // PriceType이 'New'이고 Reference가 'Y'가 아닌 경우 Surcharge 필드들을 비활성화
    const shouldDisableSurcharge = isNewPriceType && !isReferenceY;

    return {
      ...row,
      surchargeOringDisabled: shouldDisableSurcharge,
      surchargeFaceDisabled: shouldDisableSurcharge,
      surchargeMatlDisabled: shouldDisableSurcharge,
      // 비활성화되는 경우 기본값 0으로 설정
      surchargeOring: shouldDisableSurcharge ? "0" : row.surchargeOring || "0",
      surchargeFace: shouldDisableSurcharge ? "0" : row.surchargeFace || "0",
      surchargeMatl: shouldDisableSurcharge ? "0" : row.surchargeMatl || "0"
    };
  }

  /**
   * 견적상세 테이블 필드 값 변경 이벤트 처리
   * 하위 테이블의 필드가 변경될 때 해당 상위 행의 details 배열을 업데이트
   * quantity나 unitPrice가 변경되면 totalPrice를 자동으로 계산
   * @param {Event} event - 필드 변경 이벤트 객체
   */
  handleDetailFieldChange(event) {
    const fieldName = event.target.dataset.field; // 변경된 필드명
    const detailId = event.target.dataset.rowId; // 견적상세 행의 ID
    const value = event.target.value; // 새로운 값

    // 모든 행을 순회하면서 해당 detailId를 가진 상세 항목을 찾기
    let found = false;
    this.data = this.data.map((row) => {
      if (found) return row; // 이미 찾았으면 건너뛰기

      const detailIndex = row.details.findIndex(
        (detail) => detail.Id === detailId
      );
      if (detailIndex !== -1) {
        found = true;

        // details 배열을 새로 생성하여 업데이트
        const updatedDetails = [...row.details];
        const updatedDetail = {
          ...updatedDetails[detailIndex],
          [fieldName]: value
        };

        // quantity나 unitPrice가 변경되면 totalPrice 자동 계산 및 외화 단가/금액 자동 계산
        if (fieldName === "quantity" || fieldName === "unitPrice") {
          const quantity =
            fieldName === "quantity"
              ? parseFloat(value) || 0
              : parseFloat(updatedDetail.quantity) || 0;
          const unitPrice =
            fieldName === "unitPrice"
              ? parseFloat(value) || 0
              : parseFloat(updatedDetail.unitPrice) || 0;
          const totalPrice = quantity * unitPrice;

          updatedDetail.totalPrice = totalPrice.toFixed(2);

          // 한화 단가가 입력되면 적용된 환율 기준으로 외화 단가와 금액 자동 계산 (외화일 때만)
          if (fieldName === "unitPrice" && unitPrice > 0) {
            const isCurrencyNotKRW =
              this.accountOpportunityInfo &&
              this.accountOpportunityInfo.currency !== "KRW";
            if (isCurrencyNotKRW && this.appliedExchangeRate) {
              const krwConversionRate =
                this.accountOpportunityInfo &&
                this.accountOpportunityInfo.krwConversionRate;
              const appliedRate = parseFloat(this.appliedExchangeRate);

              if (krwConversionRate && appliedRate > 0) {
                const krwRate = parseFloat(krwConversionRate);

                // 한화 단가를 외화 단가로 변환: 한화단가 × (적용환율 / KRW환율)
                const calculatedUnitPriceForeign =
                  (unitPrice * appliedRate) / krwRate;
                updatedDetail.unitPriceForeign =
                  calculatedUnitPriceForeign.toFixed(2);

                // 외화 금액 계산: 수량 × 외화 단가
                const calculatedTotalPriceForeign =
                  quantity * calculatedUnitPriceForeign;
                updatedDetail.totalPriceForeign =
                  calculatedTotalPriceForeign.toFixed(2);
              }
            }
          }
        }

        // quantity나 unitPriceForeign가 변경되면 totalPriceForeign 자동 계산 및 한화 단가/금액 자동 계산
        if (fieldName === "quantity" || fieldName === "unitPriceForeign") {
          const quantity =
            fieldName === "quantity"
              ? parseFloat(value) || 0
              : parseFloat(updatedDetail.quantity) || 0;
          const unitPriceForeign =
            fieldName === "unitPriceForeign"
              ? parseFloat(value) || 0
              : parseFloat(updatedDetail.unitPriceForeign) || 0;
          const totalPriceForeign = quantity * unitPriceForeign;

          updatedDetail.totalPriceForeign = totalPriceForeign.toFixed(2);

          // 외화 단가가 변경되면 적용된 환율 기준으로 한화 단가와 금액 자동 계산
          if (fieldName === "unitPriceForeign") {
            // 외화 단가가 0이면 한화 단가와 금액도 0으로 설정
            if (unitPriceForeign === 0) {
              updatedDetail.unitPrice = "0";
              updatedDetail.totalPrice = "0";
            } else {
              // 외화 단가가 0보다 크면 환율을 적용하여 계산
              const krwConversionRate =
                this.accountOpportunityInfo &&
                this.accountOpportunityInfo.krwConversionRate;

              if (krwConversionRate && this.appliedExchangeRate) {
                const krwRate = parseFloat(krwConversionRate);
                const appliedRate = parseFloat(this.appliedExchangeRate);

                // 외화 단가를 한화 단가로 변환: 외화단가 * KRW환율 / 적용환율
                const calculatedUnitPrice =
                  (unitPriceForeign * krwRate) / appliedRate;
                updatedDetail.unitPrice = calculatedUnitPrice.toFixed(2);

                // 한화 금액 계산: 수량 × 한화 단가
                const calculatedTotalPrice = quantity * calculatedUnitPrice;
                updatedDetail.totalPrice = calculatedTotalPrice.toFixed(2);
              }
            }
          }
        }

        updatedDetails[detailIndex] = updatedDetail;

        // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
        const updatedRow = { ...row, details: updatedDetails };
        updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);

        // 상세 항목들의 totalPriceForeign 합산하여 상위 행의 totalPriceForeign 업데이트
        updatedRow.totalPriceForeign =
          this.calculateRowTotalPriceForeign(updatedDetails);

        // 상세 항목이 있을 때 평균 단가 자동 계산하여 상위 행의 unitPrice 업데이트
        if (updatedDetails.length > 0) {
          const quantity = parseFloat(updatedRow.quantity) || 0;
          if (quantity > 0) {
            // 상세 항목들의 합계를 수량으로 나눠서 평균 단가 계산
            const totalPriceFromDetails =
              parseFloat(updatedRow.totalPrice) || 0;
            const averageUnitPrice = totalPriceFromDetails / quantity;
            updatedRow.unitPrice = averageUnitPrice.toFixed(2);

            // 상세 항목들의 외화 금액 합계를 수량으로 나눠서 평균 외화 단가 계산
            const totalPriceForeignFromDetails =
              parseFloat(updatedRow.totalPriceForeign) || 0;
            const averageUnitPriceForeign =
              totalPriceForeignFromDetails / quantity;
            updatedRow.unitPriceForeign = averageUnitPriceForeign.toFixed(2);
          }
        }

        return updatedRow;
      }
      return row;
    });

    if (!found) {
      console.error("상세 항목을 찾을 수 없습니다:", { detailId });
    } else {
      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];

      // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
      if (this.selectedRow && found) {
        const updatedRow = this.data.find(
          (row) => row.Id === this.selectedRow.Id
        );
        if (updatedRow) {
          this.selectedRow = { ...updatedRow };
        }
      }
    }
  }

  /**
   * 견적 행아이템 상세들의 totalPrice를 합산하는 헬퍼 메서드
   * @param {Array} details - 견적 행아이템 상세 배열
   * @returns {string} - 합산된 totalPrice (소수점 2자리)
   */
  calculateRowTotalPrice(details) {
    if (!details || details.length === 0) {
      return "0.00";
    }

    const total = details.reduce((sum, detail) => {
      const totalPrice = parseFloat(detail.totalPrice) || 0;
      return sum + totalPrice;
    }, 0);

    return total.toFixed(2);
  }

  /**
   * 견적 행아이템 상세들의 totalPriceForeign를 합산하는 헬퍼 메서드
   * @param {Array} details - 견적 행아이템 상세 배열
   * @returns {string} - 합산된 totalPriceForeign (소수점 2자리)
   */
  calculateRowTotalPriceForeign(details) {
    if (!details || details.length === 0) {
      return "0.00";
    }

    const total = details.reduce((sum, detail) => {
      const totalPriceForeign = parseFloat(detail.totalPriceForeign) || 0;
      return sum + totalPriceForeign;
    }, 0);

    return total.toFixed(2);
  }

  /**
   * 단가정보 입력 필드 리셋
   * @param {Event} event - 리셋 버튼 클릭 이벤트 객체
   */
  resetPriceInputs(event) {
    const rowId = event.target.dataset.rowId;
    const row = this.data.find((r) => r.Id === rowId);

    if (!row) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    // 해당 행을 찾아서 단가정보 입력 필드들을 초기값으로 리셋
    const rowIndex = this.data.findIndex((dataRow) => dataRow.Id === rowId);
    if (rowIndex !== -1) {
      this.data = this.data.map((dataRow, index) => {
        if (index === rowIndex) {
          return {
            ...dataRow,
            priceType: this.isRepairOpportunity ? "Refurbish" : "",
            refurbishLevel: "",
            referenceFlag: "",
            surchargeOring: "0",
            surchargeFace: "0",
            surchargeMatl: "0",
            surchargeOringDisabled: false,
            surchargeFaceDisabled: false,
            surchargeMatlDisabled: false,
            priceInfo: {
              ...dataRow.priceInfo,
              Price_Ku__c: "",
              List_Price_API__c: "",
              Sales_Price__c: "",
              Previous_Price__c: "",
              Base_Cost__c: "",
              Base_Date__c: "",
              EXP_Delivery__c: "",
              Lead_Time__c: "",
              Reference_Level__c: "",
              Std_Dir_Cost__c: "", // REQ-SAL-002
              Std_Product_Cost__c: "",
              Std_Cost_Date__c: ""
            }
          };
        }
        return dataRow;
      });

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];

      // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
      if (this.selectedRow && this.selectedRow.Id === rowId) {
        const updatedRow = this.data.find((dataRow) => dataRow.Id === rowId);
        if (updatedRow) {
          this.selectedRow = { ...updatedRow };
        }
      }

      // DOM이 업데이트된 후 select와 radio 값들을 설정
      Promise.resolve().then(() => {
        this.setSelectValues();
      });

      this.showToast("알림", "단가정보 입력 필드가 초기화 되었습니다.", "info");
    }
  }

  /**
   * 단가조회 버튼 클릭
   * @param {Event} event - 단가조회 버튼 클릭 이벤트 객체
   */
  async searchPrice(event) {
    const rowId = event.target.dataset.rowId;
    const row = this.data.find((r) => r.Id === rowId);

    if (!row) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    // 품목코드, 참조 BOM, 도면번호 중 최소 하나는 필수 입력
    const productCode = (row.productCode || "").trim();
    const refBOM = (row.refBOM || "").trim();
    const drawingNo = (row.drawingNo || "").trim();

    const hasProductCode = productCode !== "" && productCode !== "TBD";
    const hasRefBOM = refBOM !== "";
    const hasDrawingNo = drawingNo !== "" && drawingNo !== "TBD";

    if (!hasProductCode && !hasRefBOM && !hasDrawingNo) {
      console.log(
        "단가조회 실패 - 최소 한 개의 입력값(품목코드/참조 BOM/도면번호)이 필요합니다."
      );
      this.showToast(
        "경고",
        "단가조회에는 품목코드, 참조 BOM, 도면번호 중 최소 한 개가 필요합니다.",
        "warning"
      );
      return;
    }

    // PriceType이 Refurbish일 때 Refurbish Level 필수 선택
    if (row.priceType === "Refurbish") {
      if (
        !row.refurbishLevel ||
        row.refurbishLevel.trim() === "" ||
        !row.refurbishLevel.startsWith("Level")
      ) {
        this.showToast(
          "경고",
          "PriceType이 Refurbish일 경우 Refurbish Level을 선택해주세요.",
          "warning"
        );
        return;
      }
    }

    // 로딩 상태 시작
    this.isLoading = true;

    try {
      // 품목코드가 TBD이거나 비어있으면 참조 BOM 값을 사용, 그렇지 않으면 품목코드 사용
      let itemCdForApi = "";

      if (hasProductCode) {
        // 품목코드가 있으면 품목코드 사용
        itemCdForApi = productCode;
        console.log(`품목코드 사용: ${itemCdForApi}`);
      } else if (hasRefBOM) {
        // 품목코드가 없거나 TBD라면 참조 BOM 사용
        itemCdForApi = refBOM;
        console.log(`품목코드가 없어 참조 BOM 값 사용: ${itemCdForApi}`);
      } else {
        // 도면번호만 존재하는 경우 itemCd는 공란으로 전달
        console.log(
          "품목코드/참조 BOM이 없어 itemCd는 공란으로 전달됩니다. (도면번호 기반 조회)"
        );
      }

      // API 호출을 위한 파라미터 준비
      // assignYn이 'Y'가 아니면 거래처코드를 빈값으로 전달
      const assignYn = this.accountOpportunityInfo.assignYn;
      const custCd =
        assignYn === "Y" ? this.accountOpportunityInfo.custCd || "" : "";

      const apiParams = {
        coCd: this.accountOpportunityInfo.coCd || "1000", // 견적의 Account Co_Cd__c 사용
        custCd: custCd, // assignYn이 'Y'일 때만 거래처코드 사용, 아니면 빈값
        itemCd: itemCdForApi,
        dwgNo: row.drawingNo || "",
        priceType: row.priceType || "",
        repLevel: row.refurbishLevel || "",
        reference: row.referenceFlag || "",
        surchargeOring: row.surchargeOring || "0",
        surchargeFace: row.surchargeFace || "0",
        surchargeMatl: row.surchargeMatl || "0",
        useCustCd: this.accountOpportunityInfo.useCustCustCd || "" // 사용처 거래처코드, assignYn 과 무관 (REQ-INT-001)
      };

      // API 호출
      const response = await getListPrice(apiParams);

      if (response && response.status === "200") {
        console.log(response);

        // API 응답을 priceInfo 객체로 매핑
        const priceInfo = {
          Previous_Price__c: response.PrePrice || "",
          Base_Cost__c: response.BaseCost || "",
          Sales_Price__c: response.SalesPrice || "",
          List_Price_API__c: response.ListPrice || "",
          Price_Ku__c: response.PriceKu || "",
          Base_Date__c: response.BaseDate || "",
          EXP_Delivery__c: response.EXPDelivery || "",
          Lead_Time__c: response.LeadTime || "",
          Reference_Level__c:
            response.RefLevel !== "" || response.RefLevel === undefined
              ? "Level" + response.RefLevel
              : ""
        };

        // REQ-SAL-002: ERP 표준원가 3개 값. 키가 없으면 빈 값, 형식 오류 항목만 빈 값 + 경고 1회
        const stdDirCostValue = this.normalizeStdCost(response.StdDirCost);
        const stdProductCostValue = this.normalizeStdCost(
          response.StdProductCost
        );
        const stdCostDateValue = this.normalizeStdCostDate(
          response.StdCostDate
        );
        priceInfo.Std_Dir_Cost__c = stdDirCostValue.value;
        priceInfo.Std_Product_Cost__c = stdProductCostValue.value;
        priceInfo.Std_Cost_Date__c = stdCostDateValue.value;
        if (
          stdDirCostValue.invalid ||
          stdProductCostValue.invalid ||
          stdCostDateValue.invalid
        ) {
          this.showToast("경고", this.label.stdCostInvalid, "warning");
        }

        // 해당 행의 단가정보 업데이트
        this.data = this.data.map((dataRow) => {
          if (dataRow.Id === rowId) {
            const updatedRow = {
              ...dataRow,
              priceInfo: priceInfo
            };

            // List Price 값을 listPrice 필드에 자동 입력
            if (response.ListPrice && response.ListPrice.trim() !== "") {
              // API에서 받은 List Price를 listPrice 필드에 설정
              updatedRow.listPrice = response.ListPrice;

              // 수량 × List Price로 List Price 합계 계산
              const quantity = parseFloat(updatedRow.quantity) || 0;
              const listPriceValue =
                parseFloat(response.ListPrice.replaceAll(",", "")) || 0;
              const listPriceTotal = quantity * listPriceValue;
              updatedRow.listPriceTotal = listPriceTotal.toFixed(2);

              // shouldShowPriceInfo가 false일 때 할인률 계산
              if (!this.shouldShowPriceInfo) {
                const unitPrice = parseFloat(updatedRow.unitPrice) || 0;
                if (listPriceValue > 0 && unitPrice > 0) {
                  // 할인률 = 100 - (판매가 / List Price × 100)
                  const discountRate = 100 - (unitPrice / listPriceValue) * 100;
                  updatedRow.discountRate = discountRate.toFixed(2);
                }
              }
            }

            return updatedRow;
          }
          return dataRow;
        });

        // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
        this.data = [...this.data];

        // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
        if (this.selectedRow && this.selectedRow.Id === rowId) {
          const updatedRow = this.data.find((dataRow) => dataRow.Id === rowId);
          if (updatedRow) {
            this.selectedRow = { ...updatedRow };
          }
        }

        // 품목 정보 문자열 생성 (품목코드, 참조 BOM, 도면번호 중 입력된 것들만 표시)
        const itemInfo = [];

        if (hasProductCode) {
          // 품목코드가 있고 TBD가 아니면 품목코드 표시
          itemInfo.push(`품목코드: ${productCode}`);
        } else if (hasRefBOM) {
          // 품목코드가 없거나 TBD인데 참조 BOM이 있으면 참조 BOM 표시
          itemInfo.push(`참조 BOM: ${refBOM}`);
        }

        if (hasDrawingNo) {
          itemInfo.push(`도면번호: ${drawingNo}`);
        }
        const itemInfoText =
          itemInfo.length > 0 ? ` (${itemInfo.join(", ")})` : "";

        // PriceKu와 NoReplyReason에 따른 메시지 처리
        if (response.PriceKu === "미등록") {
          // PriceKu가 '미등록'인 경우 List Price 미존재 메시지
          this.showToast(
            "알림",
            `List Price가 존재하지 않습니다${itemInfoText}`,
            "warning"
          );
        } else if (
          response.NoReplyReason &&
          response.NoReplyReason.trim() !== ""
        ) {
          // PriceKu가 '미등록'이 아닌데 NoReplyReason이 있는 경우
          this.showToast(
            "알림",
            `${response.NoReplyReason}${itemInfoText}`,
            "warning"
          );
        } else {
          // 정상적인 경우 성공 메시지
          this.showToast(
            "성공",
            `단가정보가 조회되었습니다${itemInfoText}`,
            "success"
          );
        }
      } else if (response && response.status === "401") {
        //토큰 발급
        await refreshAccessToken();
        this.showToast(
          "오류",
          "인증오류입니다. 다시 한번 시도해주세요.",
          "warning"
        );
      } else if (response && response.status === "400") {
        console.log(response);
        // response에서 message 추출해서 토스트메시지로 띄워주기
        this.showToast("오류", response.message, "error");
      } else {
        this.showToast(
          "오류",
          "단가조회 중 오류가 발생했습니다. : " + JSON.stringify(response),
          "error"
        );
        console.error("단가조회 중 오류가 발생했습니다. : ", response);
      }
    } catch (error) {
      console.error("단가조회 API 호출 중 오류:", error);

      // AuraHandledException 에러 메시지 추출
      let errorMessage = "단가조회 중 오류가 발생했습니다.";

      if (error.body) {
        // AuraHandledException의 경우 error.body.message에 에러 메시지가 있음
        if (error.body.message) {
          errorMessage = error.body.message;
        } else if (
          error.body.output &&
          error.body.output.errors &&
          error.body.output.errors.length > 0
        ) {
          errorMessage = error.body.output.errors[0].message;
        }
      } else if (error.message) {
        errorMessage = error.message;
      }

      this.showToast("오류", errorMessage, "error");
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 견적상세 테이블에 새로운 행 추가
   * 선택된 행의 details 배열에 새로운 상세 항목을 추가
   */
  addDetailRow() {
    // 선택된 행이 없으면 경고 메시지 표시
    if (!this.selectedRow) {
      this.showToast("경고", "먼저 견적행아이템을 선택해주세요.", "warning");
      return;
    }

    const parentRowId = this.selectedRow.Id; // 선택된 행의 ID 사용

    // 해당 상위 행 찾기
    const parentRowIndex = this.data.findIndex((row) => row.Id === parentRowId);
    if (parentRowIndex === -1) return;

    // 새로운 견적상세 행의 순서 계산
    const newDetailOrder = this.data[parentRowIndex].details.length + 1;
    const newDetailRow = {
      Id: `${parentRowId}_${newDetailOrder}`, // 상위행ID_상세순서 형태의 고유 ID
      salesforceId: null, // 새로 생성한 상세 행은 Salesforce ID 없음
      order: newDetailOrder, // 순서
      dwgRef: "", // 도면 참조번호 (Dwg_Ref__c)
      productCode: "", // 품목코드 (Detail_Product_Code__c)
      productName: "", // 품목명 (Detail_Name__c)
      unit: "", // 단위 (Est_Unit__c)
      quantity: "", // 수량 (Quantity__c) - 기본값 1
      unitPrice: "", // 단가 (Unit_Price__c) - 기본값 0
      unitPriceForeign: "", // 외화 단가 (Unit_Price_Foreign__c)
      totalPrice: "", // 금액 (Total_Price__c) - 기본값 0
      totalPriceForeign: "", // 외화 금액 (Total_Price_Foreign__c)
      remarks: "" // 비고 (Description)
    };

    // 불변성을 위해 새로운 배열과 객체 생성
    this.data = this.data.map((row, index) => {
      if (index === parentRowIndex) {
        const updatedDetails = [...row.details, newDetailRow];
        const updatedRow = { ...row, details: updatedDetails };

        // 단가가 직접 입력되어 있으면 수량 × 단가로 계산, 아니면 상세 항목들의 합계 사용
        if (row.unitPrice && row.unitPrice.toString().trim() !== "") {
          const quantity = parseFloat(row.quantity) || 0;
          const unitPrice = parseFloat(row.unitPrice) || 0;
          updatedRow.totalPrice = (quantity * unitPrice).toFixed(2);
        } else {
          // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
          updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);
        }

        // 외화 단가가 직접 입력되어 있으면 수량 × 외화 단가로 계산, 아니면 상세 항목들의 합계 사용
        if (
          row.unitPriceForeign &&
          row.unitPriceForeign.toString().trim() !== ""
        ) {
          const quantity = parseFloat(row.quantity) || 0;
          const unitPriceForeign = parseFloat(row.unitPriceForeign) || 0;
          updatedRow.totalPriceForeign = (quantity * unitPriceForeign).toFixed(
            2
          );
        } else {
          // 상세 항목들의 totalPriceForeign 합산하여 상위 행의 totalPriceForeign 업데이트
          updatedRow.totalPriceForeign =
            this.calculateRowTotalPriceForeign(updatedDetails);
        }

        // 상세 항목이 있을 때 평균 단가 자동 계산하여 상위 행의 unitPrice 업데이트
        if (updatedDetails.length > 0) {
          const quantity = parseFloat(updatedRow.quantity) || 0;
          if (quantity > 0) {
            const totalPriceFromDetails =
              parseFloat(updatedRow.totalPrice) || 0;
            const averageUnitPrice = totalPriceFromDetails / quantity;
            updatedRow.unitPrice = averageUnitPrice.toFixed(2);

            // 상세 항목들의 외화 금액 합계를 수량으로 나눠서 평균 외화 단가 계산
            const totalPriceForeignFromDetails =
              parseFloat(updatedRow.totalPriceForeign) || 0;
            const averageUnitPriceForeign =
              totalPriceForeignFromDetails / quantity;
            updatedRow.unitPriceForeign = averageUnitPriceForeign.toFixed(2);
          }
        }

        // 단가 필드는 항상 활성화 (상세 데이터 유무와 관계없이)
        updatedRow.unitPriceEnabled = true;
        updatedRow.unitPriceDisabled = false;

        return updatedRow;
      }
      return row;
    });

    // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
    if (this.selectedRow && this.selectedRow.Id === parentRowId) {
      this.selectedRow = { ...this.data[parentRowIndex] };
    }
  }

  /**
   * 견적상세 테이블에서 행 삭제
   * detailId를 가진 상세 항목을 찾아서 삭제하고 순서를 재정렬
   * @param {Event} event - 삭제 버튼 클릭 이벤트 객체
   */
  deleteDetailRow(event) {
    const detailId = event.target.dataset.rowId; // 삭제할 상세 행의 ID
    // 모든 행을 순회하면서 해당 detailId를 가진 상세 항목을 찾기
    let found = false;
    let parentRowId = null;
    let detailToDelete = null;

    this.data = this.data.map((row) => {
      if (found) return row; // 이미 찾았으면 건너뛰기

      const detailIndex = row.details.findIndex(
        (detail) => detail.Id === detailId
      );
      if (detailIndex !== -1) {
        found = true;
        parentRowId = row.Id;
        detailToDelete = row.details[detailIndex];

        // 기존 Salesforce ID가 있는 경우 삭제 목록에 추가
        if (detailToDelete && detailToDelete.salesforceId) {
          if (!this.deletedDetailIds[parentRowId]) {
            this.deletedDetailIds[parentRowId] = [];
          }
          this.deletedDetailIds[parentRowId].push(detailToDelete.salesforceId);
        }

        // details 배열에서 해당 행 제거하고 순서 재정렬
        const updatedDetails = row.details
          .filter((detail) => detail.Id !== detailId)
          .map((detail, newDetailIndex) => {
            // 기존 Salesforce ID가 있는 경우 그대로 유지, 없는 경우에만 새로 생성
            if (detail.salesforceId) {
              return {
                ...detail,
                order: newDetailIndex + 1 // 순서만 재정렬
              };
            }
            return {
              ...detail,
              order: newDetailIndex + 1, // 순서 재정렬
              Id: `${parentRowId}_${newDetailIndex + 1}` // ID도 순서에 맞게 재생성
            };
          });

        // 단가가 직접 입력되어 있으면 수량 × 단가로 계산, 아니면 상세 항목들의 합계 사용
        const updatedRow = { ...row, details: updatedDetails };
        const quantity = parseFloat(updatedRow.quantity) || 0;

        // 상세 항목이 있는 경우와 없는 경우를 모두 처리
        if (updatedDetails.length > 0) {
          // 상세 항목이 있으면 상세 합계로 totalPrice 계산
          updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);

          // 상세 항목이 있으면 상세 합계로 totalPriceForeign 계산
          updatedRow.totalPriceForeign =
            this.calculateRowTotalPriceForeign(updatedDetails);

          // 상세 항목이 있을 때 평균 단가 자동 계산하여 상위 행의 unitPrice 업데이트
          if (quantity > 0) {
            const totalPriceFromDetails =
              parseFloat(updatedRow.totalPrice) || 0;
            const averageUnitPrice = totalPriceFromDetails / quantity;
            updatedRow.unitPrice = averageUnitPrice.toFixed(2);

            // 상세 항목들의 외화 금액 합계를 수량으로 나눠서 평균 외화 단가 계산
            const totalPriceForeignFromDetails =
              parseFloat(updatedRow.totalPriceForeign) || 0;
            const averageUnitPriceForeign =
              totalPriceForeignFromDetails / quantity;
            updatedRow.unitPriceForeign = averageUnitPriceForeign.toFixed(2);
          }
        } else {
          // 상세 항목이 없으면 단가가 입력되어 있으면 수량 × 단가로 계산
          const unitPrice = parseFloat(updatedRow.unitPrice) || 0;
          if (unitPrice > 0 && quantity > 0) {
            updatedRow.totalPrice = (quantity * unitPrice).toFixed(2);
          } else {
            // 단가가 없으면 totalPrice를 0으로 설정
            updatedRow.totalPrice = "0";
          }

          // 상세 항목이 없으면 외화 단가가 입력되어 있으면 수량 × 외화 단가로 계산
          const unitPriceForeign = parseFloat(updatedRow.unitPriceForeign) || 0;
          if (unitPriceForeign > 0 && quantity > 0) {
            updatedRow.totalPriceForeign = (
              quantity * unitPriceForeign
            ).toFixed(2);
          } else {
            // 외화 단가가 없으면 totalPriceForeign를 0으로 설정
            updatedRow.totalPriceForeign = "0";
          }
        }

        // List Price 합계 계산 (항상)
        const listPrice = parseFloat(updatedRow.listPrice) || 0;
        const listPriceTotal = quantity * listPrice;
        updatedRow.listPriceTotal = listPriceTotal.toFixed(2);

        // 직접비 합계 계산 (항상)
        const directPrice = parseFloat(updatedRow.directPrice) || 0;
        const directTotalPrice = quantity * directPrice;
        updatedRow.directTotalPrice = directTotalPrice.toFixed(2);

        // shouldShowPriceInfo가 false일 때 할인률 계산
        if (!this.shouldShowPriceInfo) {
          const unitPrice = parseFloat(updatedRow.unitPrice) || 0;
          if (listPrice > 0) {
            // 할인률 = 100 - (판매가 / List Price × 100)
            const discountRate = 100 - (unitPrice / listPrice) * 100;
            updatedRow.discountRate = discountRate.toFixed(2);
          } else {
            updatedRow.discountRate = "";
          }
        }

        // shouldShowPriceInfo가 true일 때 원가 계산
        if (this.shouldShowPriceInfo) {
          const productCategoryValue = updatedRow.productCategory || "";

          // productCategory의 label 찾기
          const productCategoryOption = this.productCategoryOptions.find(
            (option) => option.value === productCategoryValue
          );
          const productCategoryLabel = productCategoryOption
            ? productCategoryOption.label
            : "";

          let cost = 0;
          // 품목분류에 따라 원가 계산 (label을 기준으로 판별)
          if (
            productCategoryLabel.includes("Seal") ||
            productCategoryLabel.includes("Spare") ||
            productCategoryLabel.includes("Cartridge Seal") ||
            productCategoryLabel.includes("Non Cartridge Seal") ||
            productCategoryLabel.includes("Part")
          ) {
            cost = directPrice * 1.35;
          } else {
            cost = directPrice * 1.05;
          }

          updatedRow.cost2 = cost.toFixed(2);

          // 원가 합계 계산 (수량 * 원가)
          const cost2 = parseFloat(updatedRow.cost2) || 0;
          const costTotalPrice = (quantity * cost2).toFixed(2);
          updatedRow.costTotalPrice = costTotalPrice;
        }

        // 단가 필드는 항상 활성화 (상세 데이터 유무와 관계없이)
        updatedRow.unitPriceEnabled = true;
        updatedRow.unitPriceDisabled = false;
        return updatedRow;
      }
      return row;
    });

    if (!found) {
      console.error("삭제할 상세 항목을 찾을 수 없습니다:", { detailId });
    } else {
      console.log("상세 항목 삭제 완료");
    }

    // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
    if (
      this.selectedRow &&
      parentRowId &&
      this.selectedRow.Id === parentRowId
    ) {
      const updatedRow = this.data.find((row) => row.Id === parentRowId);
      if (updatedRow) {
        this.selectedRow = { ...updatedRow };
      }
    }
  }

  /**
   * 상위 견적 테이블에서 행 삭제
   * 최소 1개 행은 유지해야 하므로, 마지막 행 삭제 시 경고 메시지 표시
   * 삭제 후 순서를 재정렬하고, 삭제된 행이 선택된 상태였다면 선택 해제
   * @param {Event} event - 삭제 버튼 클릭 이벤트 객체
   */
  deleteRow(event) {
    // 최소 1개 행은 유지해야 함 (비즈니스 규칙)
    if (this.data.length <= 1) {
      this.showToast("경고", "최소 1개의 품목은 있어야 합니다.", "warning");
      return;
    }

    const rowId = event.target.dataset.rowId; // 삭제할 행의 ID

    // 삭제할 행 찾기
    const rowToDelete = this.data.find((row) => row.Id === rowId);

    // 기존 Salesforce ID가 있는 경우 삭제 목록에 추가
    if (rowToDelete && rowToDelete.salesforceId) {
      this.deletedItemIds.push(rowToDelete.salesforceId);
    }

    // 해당 행을 데이터 배열에서 제거하고 순서 재정렬
    this.data = this.data
      .filter((row) => row.Id !== rowId)
      .map((row, index) => ({
        ...row,
        order: index + 1, // 순서 재정렬
        priceRowId: (index + 1).toString() + "_price", // 단가정보 행 ID 재생성
        detailRowId: (index + 1).toString() + "_detail" // 견적상세 섹션 ID 재생성
      }));

    // 삭제된 행이 선택된 행이었다면 선택 해제
    if (this.selectedRow && this.selectedRow.Id === rowId) {
      this.selectedRow = null;
    }

    // priceRowId 재생성으로 인해 단가정보 <tr>이 재마운트되므로
    // DOM 업데이트 후 select/radio 값을 다시 설정
    Promise.resolve().then(() => {
      this.setSelectValues();
    });
  }

  /**
   * 견적 행아이템 저장 처리
   */
  async handleSave() {
    // 중복 저장 방지
    if (this.isSaving) {
      this.showToast("알림", "저장 중입니다. 잠시만 기다려주세요.", "info");
      return;
    }

    // 저장 전에 현재 선택된 행의 정보 저장 (재로드 후 같은 행을 선택하기 위해)
    let rowToSelectAfterReload = null;
    if (this.selectedRow) {
      // salesforceId가 있으면 그것을 사용, 없으면 order를 사용
      rowToSelectAfterReload = {
        salesforceId: this.selectedRow.salesforceId || null,
        order: this.selectedRow.order || null
      };
    }

    this.isLoading = true;
    this.isSaving = true;

    try {
      // 데이터 유효성 검사
      if (!this.actualQuoteId) {
        this.showToast("오류", "견적 ID가 없습니다.", "error");
        return;
      }

      if (!this.data || this.data.length === 0) {
        this.showToast("경고", "저장할 데이터가 없습니다.", "warning");
        return;
      }

      // 필수 필드 검증
      const invalidRows = [];
      this.data.forEach((row, index) => {
        const missingFields = [];

        //품목분류 productCategory도 필수값
        if (
          !row.productCategory ||
          row.productCategory.toString().trim() === ""
        ) {
          missingFields.push("품목분류");
        }

        // 품목명이 필수
        if (!row.productName || row.productName.trim() === "") {
          missingFields.push("품목명");
        }

        // 단위가 필수
        if (!row.unit || row.unit.toString().trim() === "") {
          missingFields.push("단위");
        }

        if (
          !row.quantity ||
          row.quantity.toString().trim() === "" ||
          parseFloat(row.quantity) <= 0
        ) {
          missingFields.push("수량");
        }

        // 단가가 필수 (상세 데이터 유무와 관계없이)
        if (
          !row.unitPrice ||
          row.unitPrice.toString().trim() === "" ||
          parseFloat(row.unitPrice) < 0
        ) {
          missingFields.push("단가");
        }

        // Repair 기회일 때 Refurbish Lev 필수
        if (this.isRepairOpportunity) {
          if (!row.refurbishLevel || !row.refurbishLevel.startsWith("Level")) {
            missingFields.push("Refurbish Lev");
          }
        }

        // shouldShowPriceInfo에 따라 필수 필드 결정
        if (this.shouldShowPriceInfo) {
          // shouldShowPriceInfo가 true일 때: 직접비 단가가 필수
          if (!row.directPrice || row.directPrice.toString().trim() === "") {
            missingFields.push("직접비 단가");
          }
        } else {
          // shouldShowPriceInfo가 false일 때: List Price 단가가 필수
          if (!row.listPrice || row.listPrice.toString().trim() === "") {
            missingFields.push("List Price 단가");
          }

          // AM Market일 때: Cartridge Seal인 경우 Equip Item No 필수
          if (
            row.productCategory &&
            row.productCategory.toString().trim() !== ""
          ) {
            // productCategoryOptionsAll에서 해당 품목분류 찾기
            const productCategoryOption = this.productCategoryOptionsAll.find(
              (option) => option.value === row.productCategory
            );

            if (
              productCategoryOption &&
              productCategoryOption.productCodeCustom
            ) {
              const productCodeCustom = productCategoryOption.productCodeCustom;
              // Product_Code__c가 "Dummy_Cartridge_Seal"인 경우 Equip Item No 필수
              if (productCodeCustom === "Dummy_Cartridge_Seal") {
                // AM Market에서는 equipmentItemNoId가 필수 (레코드 피커)
                if (
                  !row.equipmentItemNoId ||
                  row.equipmentItemNoId.toString().trim() === ""
                ) {
                  missingFields.push("Equip Item No");
                }
              }
              // "Dummy_Non_Cartridge_Seal"인 경우는 비필수이므로 검증하지 않음
            }
          }
        }

        if (missingFields.length > 0) {
          invalidRows.push({
            rowNumber: index + 1,
            missingFields: missingFields
          });
        }
      });

      if (invalidRows.length > 0) {
        const errorMessage = invalidRows
          .map(
            (row) => `${row.rowNumber}번째 행: ${row.missingFields.join(", ")}`
          )
          .join("\n");

        this.showToast(
          "경고",
          `다음 필수 필드가 입력되지 않았습니다:\n${errorMessage}`,
          "warning"
        );
        return;
      }

      // Equip Item No가 Seal List에 등록되지 않은 행들 체크
      const rowsWithUnregisteredEquipItemNo = [];
      this.data.forEach((row, index) => {
        if (
          row.equipmentItemNoNotFound &&
          row.equipmentItemNoNotFound.toString().trim() !== ""
        ) {
          rowsWithUnregisteredEquipItemNo.push({
            rowNumber: index + 1,
            equipItemNo: row.equipmentItemNoNotFound
          });
        }
      });

      if (rowsWithUnregisteredEquipItemNo.length > 0) {
        const warningMessage = rowsWithUnregisteredEquipItemNo
          .map(
            (item) =>
              `${item.rowNumber}번째 행: Equip Item No (${item.equipItemNo})`
          )
          .join("\n");
        this.showToast(
          "알림",
          `다음 행의 Equip Item No가 Seal List에 등록되지 않았습니다. ${warningMessage}. Seal List에 등록 후 다시 저장하세요. (나머지 정보는 정상적으로 저장되었습니다.)`,
          "warning",
          "sticky"
        );
      }

      // 데이터를 create, update, delete로 분류
      const itemsToCreate = this.data.filter((row) => !row.salesforceId);
      const itemsToUpdate = this.data.filter((row) => row.salesforceId);
      const itemsToDelete = [...this.deletedItemIds];

      // 적용된 환율 정보 준비 (외화일 때만)
      const currency =
        this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
      let appliedExchangeRate = null;
      let appliedCurrencyType = null;
      let appliedExchangeRateDate = null;

      if (currency && currency !== "KRW" && this.appliedExchangeRate) {
        appliedExchangeRate = this.appliedExchangeRate;
        appliedCurrencyType = this.appliedCurrencyType || currency;
        appliedExchangeRateDate = this.appliedExchangeRateDate;
      }

      // Apex 메서드 호출하여 견적 행아이템 저장
      const result = await saveQuoteLineItems({
        quoteId: this.actualQuoteId,
        itemsToCreate: itemsToCreate,
        itemsToUpdate: itemsToUpdate,
        itemsToDelete: itemsToDelete,
        appliedExchangeRate: appliedExchangeRate,
        appliedCurrencyType: appliedCurrencyType,
        appliedExchangeRateDate: appliedExchangeRateDate
      });

      if (result.status === "SUCCESS") {
        // 새로 생성된 견적 행아이템의 ID를 데이터에 업데이트
        if (result.createdItemIds && result.createdItemIds.length > 0) {
          this.updateDataWithNewIds(result.createdItemIds, itemsToCreate);
        }

        // 견적 행아이템 저장 성공 후 상세 정보도 저장
        try {
          await this.saveAllQuoteLineDetails();
          // 저장 성공 후 서버에서 실제 데이터를 다시 불러와서 동기화
          // 저장 전에 선택된 행 정보를 전달하여 같은 행을 다시 선택
          await this.loadExistingData(rowToSelectAfterReload);

          this.showToast(
            "성공",
            "견적제품이 성공적으로 저장되었습니다.",
            "success"
          );
        } catch (detailError) {
          // 상세 테이블 유효성 검사 오류인 경우 이미 경고 토스트가 표시되었으므로 에러를 다시 던지지 않음
          if (
            detailError.message &&
            detailError.message.includes("상세 필수 필드 누락")
          ) {
            console.warn("상세 테이블 유효성 검사 오류:", detailError);
            // 경고만 표시하고 저장 중단 (에러를 다시 던지지 않음)
            return;
          }
          // 다른 오류인 경우에만 다시 던짐
          console.error("상세 테이블 저장 중 오류:", detailError);
          throw detailError;
        }
      } else {
        this.showToast("오류", "견적 행아이템 저장에 실패했습니다.", "error");
      }
    } catch (error) {
      console.error("견적 행아이템 저장 중 오류:", error);
      const errorMessage =
        error.body?.message || error.message || "알 수 없는 오류";
      this.showToast(
        "오류",
        "견적 행아이템 저장 중 오류가 발생했습니다: " + errorMessage,
        "error"
      );
    } finally {
      this.isLoading = false;
      this.isSaving = false;
    }
  }

  /**
   * 새로 생성된 견적 행아이템의 ID를 데이터에 업데이트
   * @param {Array} createdItemIds - 새로 생성된 견적 행아이템 ID 배열
   * @param {Array} itemsToCreate - 생성된 견적 행아이템 데이터 배열
   */
  updateDataWithNewIds(createdItemIds, itemsToCreate) {
    // 생성된 아이템들의 임시 ID와 새로 받은 Salesforce ID를 매핑
    const idMapping = {};
    for (
      let i = 0;
      i < itemsToCreate.length && i < createdItemIds.length;
      i++
    ) {
      const tempId = itemsToCreate[i].Id;
      const salesforceId = createdItemIds[i];
      idMapping[tempId] = salesforceId;
    }

    // console.log("ID 매핑:", idMapping);

    // 데이터 배열에서 해당 임시 ID를 가진 행을 찾아서 salesforceId 업데이트
    this.data = this.data.map((row) => {
      if (idMapping[row.Id]) {
        return { ...row, salesforceId: idMapping[row.Id] };
      }
      return row;
    });

    // 업데이트 후 salesforceId가 있는 행들 확인
    const rowsWithSalesforceId = this.data.filter((row) => row.salesforceId);
    console.log("salesforceId가 있는 행들:", rowsWithSalesforceId.length);
  }

  /**
   * 모든 견적 행아이템 상세 저장
   * 각 견적 행아이템의 상세 정보를 생성, 수정, 삭제로 분류하여 저장
   */
  async saveAllQuoteLineDetails() {
    try {
      // 상세 테이블 유효성 검사
      const invalidDetailRows = [];
      this.data.forEach((row, rowIndex) => {
        if (row.details && row.details.length > 0) {
          row.details.forEach((detail, detailIndex) => {
            const missingFields = [];

            // 품목명이 필수
            if (!detail.productName || detail.productName.trim() === "") {
              missingFields.push("품목명");
            }

            if (
              !detail.quantity ||
              detail.quantity.toString().trim() === "" ||
              parseFloat(detail.quantity) <= 0
            ) {
              missingFields.push("수량");
            }

            if (
              !detail.unitPrice ||
              detail.unitPrice.toString().trim() === "" ||
              parseFloat(detail.unitPrice) < 0
            ) {
              missingFields.push("제품상세 단가");
            }

            if (!detail.unit || detail.unit.toString().trim() === "") {
              missingFields.push("단위");
            }

            if (missingFields.length > 0) {
              invalidDetailRows.push({
                rowNumber: rowIndex + 1,
                detailNumber: detailIndex + 1,
                missingFields: missingFields
              });
            }
          });
        }
      });

      if (invalidDetailRows.length > 0) {
        const errorMessage = invalidDetailRows
          .map(
            (item) =>
              `${item.rowNumber}번째 행의 ${item.detailNumber}번째 상세: ${item.missingFields.join(", ")}`
          )
          .join("\n");

        this.showToast(
          "경고",
          `다음 상세 필수 필드가 입력되지 않았습니다:\n${errorMessage}`,
          "warning"
        );
        // 유효성 검사 오류임을 표시하기 위한 커스텀 에러 객체
        const validationError = new Error(
          `상세 필수 필드 누락: ${errorMessage}`
        );
        validationError.isValidationError = true;
        validationError.message = `상세 필수 필드 누락: ${errorMessage}`;
        throw validationError;
      }

      const allDetailsData = {};

      // 각 견적 행아이템별로 상세 정보 분류
      for (const row of this.data) {
        // salesforceId가 없는 경우 경고 로그만 출력하고 건너뛰기
        if (!row.salesforceId) {
          console.warn(
            `행 ${row.Id}는 salesforceId가 없어서 상세 정보 저장을 건너뜀`
          );
          continue;
        }

        const detailsToCreate = [];
        const detailsToUpdate = [];
        const detailsToDelete = this.deletedDetailIds[row.Id] || [];

        // 각 상세 행을 생성/수정으로 분류
        if (row.details && row.details.length > 0) {
          for (let i = 0; i < row.details.length; i++) {
            const detail = row.details[i];
            console.log(`  상세 ${i + 1}:`, {
              Id: detail.Id,
              salesforceId: detail.salesforceId,
              order: detail.order,
              dwgRef: detail.dwgRef,
              productCode: detail.productCode,
              productName: detail.productName,
              unit: detail.unit,
              quantity: detail.quantity,
              unitPrice: detail.unitPrice,
              unitPriceForeign: detail.unitPriceForeign,
              totalPrice: detail.totalPrice,
              totalPriceForeign: detail.totalPriceForeign,
              remarks: detail.remarks
            });

            if (detail.salesforceId) {
              // 기존 상세 행 - 수정
              detailsToUpdate.push(detail);
              console.log(`    → 수정 대상으로 분류`);
            } else {
              // 새 상세 행 - 생성
              detailsToCreate.push(detail);
              console.log(`    → 생성 대상으로 분류`);
            }
          }
        } else {
          console.log(`견적 행아이템 ${row.salesforceId}에는 상세 정보가 없음`);
        }

        // 변경사항이 있는 경우만 저장
        if (
          detailsToCreate.length > 0 ||
          detailsToUpdate.length > 0 ||
          detailsToDelete.length > 0
        ) {
          allDetailsData[row.salesforceId] = {
            detailsToCreate: detailsToCreate,
            detailsToUpdate: detailsToUpdate,
            detailsToDelete: detailsToDelete
          };
          console.log(`견적 행아이템 ${row.salesforceId}의 상세 저장 데이터:`, {
            create: detailsToCreate.length,
            update: detailsToUpdate.length,
            delete: detailsToDelete.length
          });

          // 생성할 상세 데이터의 내용을 자세히 로깅
          if (detailsToCreate.length > 0) {
            console.log(
              `생성할 상세 데이터 상세 내용:`,
              JSON.stringify(detailsToCreate, null, 2)
            );
          }
        } else {
          console.log(`견적 행아이템 ${row.salesforceId}는 변경사항이 없음`);
        }
      }

      // 변경사항이 있는 경우에만 저장
      if (Object.keys(allDetailsData).length > 0) {
        console.log(
          "견적 행아이템 상세 저장 데이터:",
          JSON.stringify(allDetailsData, null, 2)
        );

        // 각 견적 행아이템별로 상세 정보 저장 (병렬 처리)
        const savePromises = Object.keys(allDetailsData).map(
          async (quoteLineItemId) => {
            const detailData = allDetailsData[quoteLineItemId];
            console.log(`견적 행아이템 ${quoteLineItemId}의 상세 저장 시작`);
            console.log(`저장할 데이터:`, {
              quoteLineItemId: quoteLineItemId,
              detailsToCreate: detailData.detailsToCreate,
              detailsToUpdate: detailData.detailsToUpdate,
              detailsToDelete: detailData.detailsToDelete
            });

            const result = await saveQuoteLineDetails({
              quoteLineItemId: quoteLineItemId,
              detailsToCreate: detailData.detailsToCreate,
              detailsToUpdate: detailData.detailsToUpdate,
              detailsToDelete: detailData.detailsToDelete
            });

            return result;
          }
        );

        // 모든 저장 작업을 병렬로 실행
        await Promise.all(savePromises);
      } else {
        console.log("저장할 상세 정보가 없습니다.");
      }
    } catch (error) {
      // 유효성 검사 오류인 경우 경고로만 출력 (이미 토스트 메시지 표시됨)
      if (
        error.isValidationError ||
        (error.message && error.message.includes("상세 필수 필드 누락"))
      ) {
        console.warn("상세 필수 필드 검증 실패:", error.message);
      } else {
        // 실제 저장 오류인 경우 에러로 출력 (읽기 쉽게 메시지만 출력)
        const errorMessage =
          error.body?.message || error.message || "알 수 없는 오류";
        console.error("견적 행아이템 상세 저장 중 오류:", errorMessage);
        // 에러 객체의 상세 정보가 필요한 경우에만 전체 에러 출력
        if (error.stack) {
          console.error("에러 스택:", error.stack);
        }
      }
      throw error; // 상위 메서드에서 처리하도록 에러 재발생
    }
  }

  /**
   * 견적 상세 페이지로 이동하는 공통 메소드
   */
  navigateToQuotePage() {
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: {
        recordId: this.actualQuoteId,
        objectApiName: "Quote",
        actionName: "view"
      }
    });
  }

  /**
   * 페이지 닫을시, 견적 상세 페이지로 이동
   */
  handleClose() {
    this.navigateToQuotePage();
  }

  /**
   * Toast 메시지 표시 헬퍼 메서드
   * 사용자에게 알림, 경고, 오류 메시지를 표시
   * @param {string} title - Toast 제목
   * @param {string} message - Toast 메시지 내용
   * @param {string} variant - Toast 타입 (success, warning, error, info)
   * @param {string} mode - Toast 모드 (dismissible, pester, sticky)
   */
  showToast(title, message, variant, mode) {
    const eventConfig = {
      title: title,
      message: message,
      variant: variant
    };

    // mode가 제공된 경우에만 추가
    if (mode) {
      eventConfig.mode = mode;
    }

    const event = new ShowToastEvent(eventConfig);
    this.dispatchEvent(event);
  }

  /**
   * 품목코드 조회 모달 열기
   * @param {Event} event - 이벤트 객체
   */
  openProductCodeModal(event) {
    const rowId = event.currentTarget.dataset.rowId;
    const row = this.data.find((r) => r.Id === rowId);

    if (!row) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    // 현재 행 ID와 품목코드 저장
    this.currentRowId = rowId;
    this.modalProductCode = row.productCode || "";
    this.productCodeSearchResult = [];
    this.selectedProductCode = null;
    this.selectedProductCodeRows = [];
    this.productCodeIsValid = false;
    this.searchFlag = "I"; // 품목코드 조회 플래그
    this.showProductCodeModal = true;
  }

  /**
   * 도면번호 조회 모달 열기
   * @param {Event} event - 이벤트 객체
   */
  openDrawingNoModal(event) {
    const rowId = event.currentTarget.dataset.rowId;
    const row = this.data.find((r) => r.Id === rowId);

    if (!row) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    // 현재 행 ID와 도면번호 저장
    this.currentRowId = rowId;
    this.modalDrawingNo = row.drawingNo || "";
    this.drawingNoSearchResult = [];
    this.selectedDrawingNo = null;
    this.selectedDrawingNoRows = [];
    this.drawingNoIsValid = false;
    this.searchFlag = "D"; // 도면번호 조회 플래그
    this.showDrawingNoModal = true;
  }

  /**
   * REPAIR NO 조회 모달 열기
   * @param {Event} event - 이벤트 객체
   */
  openRepairNoModal(event) {
    const rowId = event.currentTarget.dataset.rowId;
    const row = this.data.find((r) => r.Id === rowId);

    if (!row) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    // 현재 행 ID와 REPAIR NO 저장
    this.currentRowId = rowId;
    this.modalRepairNo = row.repairNo || "";
    this.repairNoSearchResult = [];
    this.hasAttemptedRepairNoSearch = false;
    this.repairNoErrorMessage = "";
    this.selectedRepairNoItems = [];
    this.selectedRepairNoRows = [];
    this.repairNoIsValid = false;
    this.repairNoCaseFound = false;
    this.repairNoCaseId = null;
    this.repairNoCaseNumber = "";
    this.repairNoCaseAccountName = "";
    this.repairNoCaseUseCustName = "";
    this.repairNoCaseOwnerName = "";
    this.repairNoCaseDeptNm = "";
    this.repairNoCaseSaleStatus = "";
    this.repairNoCaseRepairStatus = "";
    this.showRepairNoModal = true;
  }

  /**
   * 품목코드 조회 모달 닫기
   */
  closeProductCodeModal() {
    this.showProductCodeModal = false;
    this.currentRowId = null;
    this.modalProductCode = "";
    this.productCodeSearchResult = [];
    this.selectedProductCode = null;
    this.selectedProductCodeRows = [];
    this.productCodeIsValid = false;
  }

  /**
   * 도면번호 조회 모달 닫기
   */
  closeDrawingNoModal() {
    this.showDrawingNoModal = false;
    this.currentRowId = null;
    this.modalDrawingNo = "";
    this.drawingNoSearchResult = [];
    this.selectedDrawingNo = null;
    this.selectedDrawingNoRows = [];
    this.drawingNoIsValid = false;
  }

  /**
   * REPAIR NO 조회 모달 닫기
   */
  closeRepairNoModal() {
    this.showRepairNoModal = false;
    this.currentRowId = null;
    this.modalRepairNo = "";
    this.repairNoSearchResult = [];
    this.hasAttemptedRepairNoSearch = false;
    this.repairNoErrorMessage = "";
    this.selectedRepairNoItems = [];
    this.selectedRepairNoRows = [];
    this.repairNoIsValid = false;
    this.repairNoCaseFound = false;
    this.repairNoCaseId = null;
    this.repairNoCaseNumber = "";
    this.repairNoCaseAccountName = "";
    this.repairNoCaseUseCustName = "";
    this.repairNoCaseOwnerName = "";
    this.repairNoCaseDeptNm = "";
    this.repairNoCaseSaleStatus = "";
    this.repairNoCaseRepairStatus = "";
  }

  /**
   * 모달 내 품목코드 입력값 변경 처리
   * @param {Event} event - 이벤트 객체
   */
  handleModalProductCodeChange(event) {
    this.modalProductCode = event.target.value;
  }

  /**
   * 모달 내 도면번호 입력값 변경 처리
   * @param {Event} event - 이벤트 객체
   */
  handleModalDrawingNoChange(event) {
    this.modalDrawingNo = event.target.value;
  }

  /**
   * 모달 내 REPAIR NO 입력값 변경 처리
   * @param {Event} event - 이벤트 객체
   */
  handleModalRepairNoChange(event) {
    this.modalRepairNo = event.target.value;
  }

  /**
   * 공통 API 호출 메서드 (품목코드/도면번호 조회)
   * @param {string} searchValue - 조회할 값 (품목코드 또는 도면번호)
   * @param {string} flag - 조회 플래그 ('D': 품목코드, 'I': 도면번호)
   */
  async searchItem(searchValue, flag) {
    try {
      this.isLoading = true;

      // 실제 API 호출
      const result = await getItemSearch({
        coCd: "1000",
        searchType: flag, // 'D' 또는 'I'
        itemCd: searchValue.trim()
      });

      if (result && result.status === "401") {
        //토큰 발급
        await refreshAccessToken();
        this.showToast(
          "오류",
          "인증오류입니다. 다시 한번 시도해주세요.",
          "warning"
        );
      } else if (result && result.success === true && result.data) {
        // API 응답은 항상 배열로 반환됨
        const searchResult = result.data.map((item, index) => ({
          id: String(index + 1),
          productCode: item.ItemCd || "",
          productName: item.ItemNm || "",
          drawNo: item.DrawNo || "",
          drawSheetNo: item.DrawSheetNo || "",
          drawRev: item.DrawRev || "",
          custCd: item.CustCd || "",
          equipItemCd: item.EquipItemCd || ""
        }));

        // flag에 따라 결과를 적절한 변수에 저장
        // 'I': 품목코드 조회, 'D': 도면번호 조회
        if (flag === "I") {
          this.productCodeSearchResult = searchResult;
          this.productCodeIsValid = this.productCodeSearchResult.length > 0;
        } else if (flag === "D") {
          this.drawingNoSearchResult = searchResult;
          this.drawingNoIsValid = this.drawingNoSearchResult.length > 0;
        }
      } else {
        // 실패 응답 처리 (success가 false이거나 data가 없는 경우)
        if (flag === "I") {
          this.productCodeSearchResult = [];
          this.productCodeIsValid = false;
        } else if (flag === "D") {
          this.drawingNoSearchResult = [];
          this.drawingNoIsValid = false;
        }

        // 에러 메시지가 있으면 표시
        if (result && result.message) {
          this.showToast("오류", result.message, "error");
        }
      }
    } catch (error) {
      console.error("조회 중 오류:", error);

      // AuraHandledException 에러 메시지 추출
      let errorMessage =
        flag === "I"
          ? "품목코드 조회 중 오류가 발생했습니다."
          : "도면번호 조회 중 오류가 발생했습니다.";

      if (error.body) {
        if (error.body.message) {
          errorMessage = error.body.message;
        } else if (
          error.body.output &&
          error.body.output.errors &&
          error.body.output.errors.length > 0
        ) {
          errorMessage = error.body.output.errors[0].message;
        }
      } else if (error.message) {
        errorMessage = error.message;
      }

      this.showToast("오류", errorMessage, "error");

      // 에러 발생 시 초기화
      if (flag === "D") {
        this.productCodeSearchResult = [];
        this.productCodeIsValid = false;
      } else if (flag === "I") {
        this.drawingNoSearchResult = [];
        this.drawingNoIsValid = false;
      }
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * API로 품목코드 유효성 조회
   */
  async searchProductCode() {
    if (!this.modalProductCode || this.modalProductCode.trim() === "") {
      this.showToast("경고", "품목코드를 입력해주세요.", "warning");
      return;
    }

    // 선택 초기화
    this.selectedProductCode = null;
    this.selectedProductCodeRows = [];

    // 공통 API 호출 메서드 사용
    await this.searchItem(this.modalProductCode, "I");
  }

  /**
   * 데이터테이블에서 행 선택 처리
   */
  handleProductCodeRowSelection(event) {
    const selectedRows = event.detail.selectedRows;
    const selectedRowIds = event.detail.selectedRows.map((row) => row.id);

    if (selectedRows && selectedRows.length > 0) {
      this.selectedProductCode = selectedRows[0];
      this.selectedProductCodeRows = selectedRowIds;
      this.productCodeIsValid = true;
    } else {
      this.selectedProductCode = null;
      this.selectedProductCodeRows = [];
      this.productCodeIsValid = false;
    }
  }

  /**
   * 도면번호 조회 데이터테이블에서 행 선택 처리
   */
  handleDrawingNoRowSelection(event) {
    const selectedRows = event.detail.selectedRows;
    const selectedRowIds = event.detail.selectedRows.map((row) => row.id);

    if (selectedRows && selectedRows.length > 0) {
      this.selectedDrawingNo = selectedRows[0];
      this.selectedDrawingNoRows = selectedRowIds;
      this.drawingNoIsValid = true;
    } else {
      this.selectedDrawingNo = null;
      this.selectedDrawingNoRows = [];
      this.drawingNoIsValid = false;
    }
  }

  /**
   * API로 도면번호 유효성 조회
   */
  async searchDrawingNo() {
    if (!this.modalDrawingNo || this.modalDrawingNo.trim() === "") {
      this.showToast("경고", "도면번호를 입력해주세요.", "warning");
      return;
    }

    // 선택 초기화
    this.selectedDrawingNo = null;
    this.selectedDrawingNoRows = [];

    // 공통 API 호출 메서드 사용
    await this.searchItem(this.modalDrawingNo, "D");
  }

  /**
   * 고객불만(Case) + API 부품목록 병렬 조회
   */
  async searchRepairNo() {
    if (!this.modalRepairNo || this.modalRepairNo.trim() === "") {
      this.showToast("경고", "REPAIR NO를 입력해주세요.", "warning");
      return;
    }

    try {
      this.isLoading = true;
      this.selectedRepairNoItems = [];
      this.selectedRepairNoRows = [];
      this.hasAttemptedRepairNoSearch = false;
      this.repairNoCaseFound = false;

      const repairReqNo = this.modalRepairNo.trim();

      // 고객불만(Case) 조회 + API 부품목록 조회 동시 실행
      const [caseSettled, apiSettled] = await Promise.allSettled([
        searchCaseByRepairReqNo({ repairReqNo }),
        getRepairSearch({ coCd: "1000", repairReqNo })
      ]);

      // ── 고객불만(Case) 결과 처리 ──
      if (
        caseSettled.status === "fulfilled" &&
        caseSettled.value &&
        caseSettled.value.found
      ) {
        this.repairNoCaseFound = true;
        this.repairNoCaseId = caseSettled.value.caseId;
        this.repairNoCaseNumber = caseSettled.value.caseNumber || "";
        this.repairNoCaseAccountName = caseSettled.value.accountName || "";
        this.repairNoCaseUseCustName = caseSettled.value.useCustName || "";
        this.repairNoCaseOwnerName = caseSettled.value.ownerName || "";
        this.repairNoCaseDeptNm = caseSettled.value.deptNm || "";
        this.repairNoCaseSaleStatus = caseSettled.value.saleStatus || "";
        this.repairNoCaseRepairStatus = caseSettled.value.repairStatus || "";
      } else {
        this.repairNoCaseFound = false;
        this.repairNoCaseId = null;
        this.repairNoCaseNumber = "";
        this.repairNoCaseAccountName = "";
        this.repairNoCaseUseCustName = "";
        this.repairNoCaseOwnerName = "";
        this.repairNoCaseDeptNm = "";
        this.repairNoCaseSaleStatus = "";
        this.repairNoCaseRepairStatus = "";
      }

      // ── API 부품목록 결과 처리 ──
      if (apiSettled.status === "fulfilled") {
        const result = apiSettled.value;
        if (result && result.status === "401") {
          await refreshAccessToken();
          this.showToast(
            "오류",
            "인증오류입니다. 다시 한번 시도해주세요.",
            "warning"
          );
          this.repairNoSearchResult = [];
          this.repairNoIsValid = false;
          this.repairNoErrorMessage = "";
        } else if (result && result.success === true && result.data) {
          this.repairNoSearchResult = result.data.map((item, index) => {
            let qtyValue = "";
            if (item.Qty) {
              const parsedQty = parseFloat(item.Qty);
              if (!isNaN(parsedQty)) {
                qtyValue = Math.floor(parsedQty).toString();
              }
            }
            return {
              id: String(index + 1),
              ItemCd: item.ItemCd || "",
              ItemNm: item.ItemNm || "",
              ItemQty: qtyValue,
              ItemUnit: item.ItemUnit || ""
            };
          });
          this.repairNoIsValid = this.repairNoSearchResult.length > 0;
          this.repairNoErrorMessage = "";
        } else {
          this.repairNoSearchResult = [];
          this.repairNoIsValid = false;
          this.repairNoErrorMessage =
            result && result.message
              ? result.message
              : "유효하지 않은 REPAIR NO입니다";
        }
      } else {
        this.repairNoSearchResult = [];
        this.repairNoIsValid = false;
        const err = apiSettled.reason;
        this.repairNoErrorMessage =
          err && err.body && err.body.message
            ? err.body.message
            : err && err.message
              ? err.message
              : "부품목록 조회 중 오류가 발생했습니다.";
      }

      this.hasAttemptedRepairNoSearch = true;
    } catch (error) {
      console.error("REPAIR NO 조회 중 오류:", error);
      this.hasAttemptedRepairNoSearch = true;
      this.repairNoSearchResult = [];
      this.repairNoIsValid = false;
      this.repairNoErrorMessage = "REPAIR NO 조회 중 오류가 발생했습니다.";
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * REPAIR NO 데이터테이블에서 행 선택 처리 (다중 선택)
   */
  handleRepairNoRowSelection(event) {
    const selectedRows = event.detail.selectedRows;
    const selectedRowIds = event.detail.selectedRows.map((row) => row.id);

    this.selectedRepairNoItems = selectedRows || [];
    this.selectedRepairNoRows = selectedRowIds;
    // repairNoIsValid는 조회 결과가 있을 때만 true 유지 (선택 여부와 무관)
    // 선택 여부는 repairNoIsNotValid getter로 확인
  }

  /**
   * REPAIR NO 전체 선택
   */
  selectAllRepairNoItems() {
    if (this.repairNoSearchResult && this.repairNoSearchResult.length > 0) {
      this.selectedRepairNoItems = [...this.repairNoSearchResult];
      this.selectedRepairNoRows = this.repairNoSearchResult.map(
        (item) => item.id
      );
      this.repairNoIsValid = true;
    }
  }

  /**
   * REPAIR NO 전체 해제
   */
  deselectAllRepairNoItems() {
    this.selectedRepairNoItems = [];
    this.selectedRepairNoRows = [];
    this.repairNoIsValid = false;
  }

  /**
   * 선택한 REPAIR NO 항목들 적용
   * 선택된 항목들을 현재 행의 견적제품상세에 추가
   * 선택된 항목이 없어도 REPAIR NO 텍스트만 반영 가능
   */
  applyRepairNo() {
    if (!this.currentRowId) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    // 현재 행 찾기
    const currentRowIndex = this.data.findIndex(
      (row) => row.Id === this.currentRowId
    );
    if (currentRowIndex === -1) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    const currentRow = this.data[currentRowIndex];
    const newDetailRows = [];
    const isCurrencyNotKRW =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.currency !== "KRW";

    // 선택된 항목이 있는 경우에만 견적상세 항목 생성
    if (this.selectedRepairNoItems && this.selectedRepairNoItems.length > 0) {
      // 선택된 각 항목에 대해 견적상세 항목 생성
      this.selectedRepairNoItems.forEach((item, index) => {
        const newDetailOrder = (currentRow.details?.length || 0) + index + 1;

        // 견적상세 항목 생성
        const newDetailRow = {
          Id: `${this.currentRowId}_${newDetailOrder}`, // 상위행ID_상세순서 형태의 고유 ID
          salesforceId: null,
          order: newDetailOrder, // 순서
          dwgRef: "", // 도면 참조번호
          productCode: item.ItemCd || "", // 품목코드
          productName: item.ItemNm || "", // 품목명
          unit: item.ItemUnit || "", // 단위
          quantity: item.ItemQty || "", // 수량
          unitPrice: "", // 단가
          unitPriceForeign: "", // 외화 단가
          totalPrice: "", // 금액
          totalPriceForeign: "", // 외화 금액
          remarks: "" // 비고
        };

        newDetailRows.push(newDetailRow);
      });
    }

    // 현재 행의 details 배열에 새로운 견적상세 항목들 추가 및 REPAIR NO 반영
    this.data = this.data.map((row, index) => {
      if (index === currentRowIndex) {
        const updatedDetails =
          newDetailRows.length > 0
            ? [...(row.details || []), ...newDetailRows]
            : row.details || [];
        const updatedRow = {
          ...row,
          details: updatedDetails,
          repairNo: this.modalRepairNo || row.repairNo,
          repairNoLookupId: this.repairNoCaseFound ? this.repairNoCaseId : null
        };

        // 상세 항목이 추가된 경우에만 금액 재계산
        if (newDetailRows.length > 0) {
          // 단가가 직접 입력되어 있으면 수량 × 단가로 계산, 아니면 상세 항목들의 합계 사용
          if (row.unitPrice && row.unitPrice.toString().trim() !== "") {
            const quantity = parseFloat(row.quantity) || 0;
            const unitPrice = parseFloat(row.unitPrice) || 0;
            updatedRow.totalPrice = (quantity * unitPrice).toString();
          } else {
            // 상세 항목들의 합계 계산
            const totalPriceFromDetails =
              this.calculateRowTotalPrice(updatedDetails);
            updatedRow.totalPrice = totalPriceFromDetails;
          }

          // 외화 단가가 직접 입력되어 있으면 수량 × 외화 단가로 계산, 아니면 상세 항목들의 합계 사용
          if (
            isCurrencyNotKRW &&
            row.unitPriceForeign &&
            row.unitPriceForeign.toString().trim() !== ""
          ) {
            const quantity = parseFloat(row.quantity) || 0;
            const unitPriceForeign = parseFloat(row.unitPriceForeign) || 0;
            updatedRow.totalPriceForeign = (
              quantity * unitPriceForeign
            ).toString();
          } else if (isCurrencyNotKRW) {
            // 상세 항목들의 외화 합계 계산
            const totalPriceForeignFromDetails =
              this.calculateRowTotalPriceForeign(updatedDetails);
            updatedRow.totalPriceForeign = totalPriceForeignFromDetails;
          }
        }

        // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
        if (this.selectedRow && this.selectedRow.Id === this.currentRowId) {
          this.selectedRow = { ...updatedRow };
        }

        return updatedRow;
      }
      return row;
    });

    // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
    this.data = [...this.data];

    // 모달 닫기
    this.closeRepairNoModal();

    // 선택된 항목이 있으면 성공 메시지, 없으면 정보 메시지
    if (newDetailRows.length > 0) {
      this.showToast(
        "성공",
        `${newDetailRows.length}개의 항목이 견적제품상세에 추가되었습니다.`,
        "success"
      );
    } else {
      this.showToast("알림", "REPAIR NO가 반영되었습니다.", "info");
    }
  }

  /**
   * 선택한 도면번호 적용
   */
  async applyDrawingNo() {
    if (!this.selectedDrawingNo || !this.currentRowId) {
      this.showToast("경고", "도면번호를 선택해주세요.", "warning");
      return;
    }

    // 해당 행을 찾아서 도면번호 및 관련 정보 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === this.currentRowId);
    if (rowIndex === -1) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    const currentRow = this.data[rowIndex];
    const equipItemCd = this.selectedDrawingNo.equipItemCd || "";
    const isFirstFit = this.shouldShowPriceInfo; // true면 FIRST FIT, false면 AFTER MARKET

    let equipmentItemNoId = currentRow.equipmentItemNoId;
    let equipmentItemNoText = currentRow.equipmentItemNoText;
    let equipmentItemNoNotFound = ""; // 매칭되지 않은 Equip Item No

    // Equip Item No 처리
    if (equipItemCd) {
      if (isFirstFit) {
        // FIRST FIT: 텍스트 필드에 직접 입력
        equipmentItemNoText = equipItemCd;
        equipmentItemNoId = null; // 텍스트 필드 사용 시 레코드 피커는 비움
        equipmentItemNoNotFound = ""; // FIRST FIT에서는 사용하지 않음
      } else {
        // AFTER MARKET: Asset에서 Item_No__c로 검색
        try {
          const useCustRepCustCd =
            this.accountOpportunityInfo?.useCustRepCustCd;
          const useCustCustCd = this.accountOpportunityInfo?.useCustCustCd;
          if (useCustRepCustCd || useCustCustCd) {
            const assetId = await searchAssetByItemNo({
              itemNo: equipItemCd,
              useCustId: this.accountOpportunityInfo?.useCustId,
              useCustRepCustCd: useCustRepCustCd || null,
              useCustCustCd: useCustCustCd || null
            });
            if (assetId) {
              equipmentItemNoId = assetId;
              equipmentItemNoText = ""; // 레코드 피커 사용 시 텍스트 필드는 비움
              equipmentItemNoNotFound = ""; // 매칭되었으므로 초기화
            } else {
              // 매칭되지 않은 경우 equipmentItemNoNotFound에 값 설정 (Record Picker 하단에 표시용)
              equipmentItemNoNotFound = equipItemCd;
              this.showToast(
                "알림",
                `현재 사용처 Seal List에 등록된 Equip Item No(${equipItemCd})가 없습니다. 등록 후 진행하세요`,
                "info"
              );
            }
          } else {
            this.showToast(
              "알림",
              "현재 지정된 사용처가 없어 Equip Item No는 적용되지 않습니다.",
              "info"
            );
          }
        } catch (error) {
          console.error("Asset 조회 중 오류:", error);
          this.showToast(
            "오류",
            "Seal List 조회 중 오류가 발생했습니다.",
            "error"
          );
        }
      }
    }

    this.data = this.data.map((row, index) => {
      if (index === rowIndex) {
        return {
          ...row,
          productCode: this.selectedDrawingNo.productCode || row.productCode,
          productName: this.selectedDrawingNo.productName || row.productName,
          drawingNo: this.selectedDrawingNo.drawNo || this.modalDrawingNo,
          dwgSheetNo: this.selectedDrawingNo.drawSheetNo || row.dwgSheetNo,
          dwgRev: this.selectedDrawingNo.drawRev || row.dwgRev,
          equipmentItemNoId: equipmentItemNoId,
          equipmentItemNoText: equipmentItemNoText,
          equipmentItemNoNotFound: equipmentItemNoNotFound
        };
      }
      return row;
    });

    // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
    this.data = [...this.data];

    // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
    if (this.selectedRow && this.selectedRow.Id === this.currentRowId) {
      const updatedRow = this.data.find((row) => row.Id === this.currentRowId);
      if (updatedRow) {
        this.selectedRow = { ...updatedRow };
      }
    }

    // 모달 닫기
    this.closeDrawingNoModal();

    this.showToast("성공", "도면번호가 적용되었습니다.", "success");
  }

  /**
   * 선택한 품목코드 적용
   */
  async applyProductCode() {
    if (!this.selectedProductCode || !this.currentRowId) {
      this.showToast("경고", "품목코드를 선택해주세요.", "warning");
      return;
    }

    // 해당 행을 찾아서 품목코드 및 관련 정보 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === this.currentRowId);
    if (rowIndex === -1) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    const currentRow = this.data[rowIndex];
    const equipItemCd = this.selectedProductCode.equipItemCd || "";
    const isFirstFit = this.shouldShowPriceInfo; // true면 FIRST FIT, false면 AFTER MARKET

    let equipmentItemNoId = currentRow.equipmentItemNoId;
    let equipmentItemNoText = currentRow.equipmentItemNoText;
    let equipmentItemNoNotFound = ""; // 매칭되지 않은 Equip Item No

    // Equip Item No 처리
    if (equipItemCd) {
      if (isFirstFit) {
        // FIRST FIT: 텍스트 필드에 직접 입력
        equipmentItemNoText = equipItemCd;
        equipmentItemNoId = null; // 텍스트 필드 사용 시 레코드 피커는 비움
        equipmentItemNoNotFound = ""; // FIRST FIT에서는 사용하지 않음
      } else {
        // AFTER MARKET: Asset에서 Item_No__c로 검색
        try {
          const useCustRepCustCd =
            this.accountOpportunityInfo?.useCustRepCustCd;
          const useCustCustCd = this.accountOpportunityInfo?.useCustCustCd;
          if (useCustRepCustCd || useCustCustCd) {
            const assetId = await searchAssetByItemNo({
              itemNo: equipItemCd,
              useCustId: this.accountOpportunityInfo?.useCustId,
              useCustRepCustCd: useCustRepCustCd || null,
              useCustCustCd: useCustCustCd || null
            });
            if (assetId) {
              equipmentItemNoId = assetId;
              equipmentItemNoText = ""; // 레코드 피커 사용 시 텍스트 필드는 비움
              equipmentItemNoNotFound = ""; // 매칭되었으므로 초기화
            } else {
              // 매칭되지 않은 경우 equipmentItemNoNotFound에 값 설정 (Record Picker 하단에 표시용)
              equipmentItemNoNotFound = equipItemCd;
              this.showToast(
                "알림",
                `현재 사용처 Seal List에 등록된 Equip Item No(${equipItemCd})가 없습니다. 등록 후 진행하세요`,
                "info"
              );
            }
          } else {
            this.showToast(
              "알림",
              "현재 지정된 사용처가 없어 Equip Item No는 적용되지 않습니다.",
              "info"
            );
          }
        } catch (error) {
          console.error("Seal List 조회 중 오류:", error);
          this.showToast(
            "오류",
            "Seal List 조회 중 오류가 발생했습니다.",
            "error"
          );
        }
      }
    }

    this.data = this.data.map((row, index) => {
      if (index === rowIndex) {
        return {
          ...row,
          productCode:
            this.selectedProductCode.productCode || this.modalProductCode,
          productName: this.selectedProductCode.productName || row.productName,
          drawingNo: this.selectedProductCode.drawNo || row.drawingNo,
          dwgSheetNo: this.selectedProductCode.drawSheetNo || row.dwgSheetNo,
          dwgRev: this.selectedProductCode.drawRev || row.dwgRev,
          equipmentItemNoId: equipmentItemNoId,
          equipmentItemNoText: equipmentItemNoText,
          equipmentItemNoNotFound: equipmentItemNoNotFound
        };
      }
      return row;
    });

    // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
    this.data = [...this.data];

    // 선택된 행이 업데이트된 행이라면 selectedRow도 업데이트
    if (this.selectedRow && this.selectedRow.Id === this.currentRowId) {
      const updatedRow = this.data.find((row) => row.Id === this.currentRowId);
      if (updatedRow) {
        this.selectedRow = { ...updatedRow };
      }
    }

    // 모달 닫기
    this.closeProductCodeModal();

    this.showToast("성공", "품목코드가 적용되었습니다.", "success");
  }

  /**
   * 현재 환율 적용 버튼 클릭 핸들러
   * 모든 행과 상세 항목의 금액을 현재 환율 기준으로 재계산
   */
  applyCurrentExchangeRate() {
    const currency =
      this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
    const targetConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.targetConversionRate;
    const krwConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.krwConversionRate;

    if (
      !currency ||
      currency === "KRW" ||
      !targetConversionRate ||
      !krwConversionRate
    ) {
      this.showToast("경고", "환율 정보가 없습니다.", "warning");
      return;
    }

    const targetRate = parseFloat(targetConversionRate);
    const krwRate = parseFloat(krwConversionRate);

    if (targetRate <= 0 || krwRate <= 0) {
      this.showToast("경고", "유효하지 않은 환율입니다.", "warning");
      return;
    }

    // 적용된 환율을 현재 환율로 업데이트
    this.appliedExchangeRate = targetConversionRate;
    this.appliedCurrencyType = currency;
    this.appliedExchangeRateDate = new Date().toISOString().split("T")[0]; // YYYY-MM-DD 형식

    // 모든 행과 상세 항목을 현재 환율 기준으로 재계산
    // 무조건 외화 단가 기준으로 계산 (외화 단가가 있는 경우에만)
    this.data = this.data.map((row) => {
      const updatedRow = { ...row };
      const quantity = parseFloat(updatedRow.quantity) || 0;

      // 외화 단가가 있으면 외화 단가 기준으로 한화 단가 재계산
      if (
        updatedRow.unitPriceForeign &&
        updatedRow.unitPriceForeign.toString().trim() !== ""
      ) {
        const unitPriceForeign = parseFloat(updatedRow.unitPriceForeign) || 0;

        // 외화 단가를 현재 환율 기준 한화 단가로 재계산
        const recalculatedUnitPrice = (unitPriceForeign * krwRate) / targetRate;
        updatedRow.unitPrice = recalculatedUnitPrice.toFixed(2);

        // 한화 금액 재계산
        const recalculatedTotalPrice = quantity * recalculatedUnitPrice;
        updatedRow.totalPrice = recalculatedTotalPrice.toFixed(2);

        // 외화 금액 재계산
        const recalculatedTotalPriceForeign = quantity * unitPriceForeign;
        updatedRow.totalPriceForeign = recalculatedTotalPriceForeign.toFixed(2);
      }

      // 상세 항목들도 재계산
      if (updatedRow.details && updatedRow.details.length > 0) {
        updatedRow.details = updatedRow.details.map((detail) => {
          const updatedDetail = { ...detail };
          const detailQuantity = parseFloat(updatedDetail.quantity) || 0;

          // 외화 단가가 있으면 외화 단가 기준으로 한화 단가 재계산
          if (
            updatedDetail.unitPriceForeign &&
            updatedDetail.unitPriceForeign.toString().trim() !== ""
          ) {
            const detailUnitPriceForeign =
              parseFloat(updatedDetail.unitPriceForeign) || 0;

            // 외화 단가를 현재 환율 기준 한화 단가로 재계산
            const recalculatedDetailUnitPrice =
              (detailUnitPriceForeign * krwRate) / targetRate;
            updatedDetail.unitPrice = recalculatedDetailUnitPrice.toFixed(2);

            // 한화 금액 재계산
            const recalculatedDetailTotalPrice =
              detailQuantity * recalculatedDetailUnitPrice;
            updatedDetail.totalPrice = recalculatedDetailTotalPrice.toFixed(2);

            // 외화 금액 재계산
            const recalculatedDetailTotalPriceForeign =
              detailQuantity * detailUnitPriceForeign;
            updatedDetail.totalPriceForeign =
              recalculatedDetailTotalPriceForeign.toFixed(2);

            console.log(
              `상세 항목 ${detail.Id}의 금액 재계산 (현재 환율 적용): 외화단가 ${detailUnitPriceForeign} × (KRW환율 ${krwRate} / 현재환율 ${targetRate}) = 한화단가 ${updatedDetail.unitPrice}, 한화금액 ${updatedDetail.totalPrice}`
            );
          }

          return updatedDetail;
        });

        // 상세 항목 재계산 후 상위 행의 총합 다시 계산
        updatedRow.totalPrice = this.calculateRowTotalPrice(updatedRow.details);
        updatedRow.totalPriceForeign = this.calculateRowTotalPriceForeign(
          updatedRow.details
        );

        // 평균 단가 재계산
        if (quantity > 0) {
          const totalPriceFromDetails = parseFloat(updatedRow.totalPrice) || 0;
          const averageUnitPrice = totalPriceFromDetails / quantity;
          updatedRow.unitPrice = averageUnitPrice.toFixed(2);

          const totalPriceForeignFromDetails =
            parseFloat(updatedRow.totalPriceForeign) || 0;
          const averageUnitPriceForeign =
            totalPriceForeignFromDetails / quantity;
          updatedRow.unitPriceForeign = averageUnitPriceForeign.toFixed(2);
        }
      }

      return updatedRow;
    });

    // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
    this.data = [...this.data];

    // 선택된 행이 있으면 업데이트
    if (this.selectedRow) {
      const updatedRow = this.data.find(
        (row) => row.Id === this.selectedRow.Id
      );
      if (updatedRow) {
        this.selectedRow = { ...updatedRow };
      }
    }

    // 최종 적용 환율과 현재 환율이 같으면 info 토스트만 표시, 다르면 success 토스트 표시
    const lastAppliedExchangeRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastAppliedExchangeRate;
    if (lastAppliedExchangeRate && targetConversionRate) {
      const lastRateStr = String(lastAppliedExchangeRate).trim();
      const targetRateStr = String(targetConversionRate).trim();
      if (lastRateStr === targetRateStr) {
        // 두 환율이 같으면 info 토스트만 표시
        this.showToast(
          "알림",
          "최종 적용 환율과 현재 환율이 동일합니다. 현재 환율이 적용되어 있습니다.",
          "info"
        );
      } else {
        // 두 환율이 다르면 success 토스트 표시
        this.showToast(
          "성공",
          "현재 환율이 적용되었습니다. 적용 후에는 반드시 하단 저장 버튼을 눌러주세요.",
          "success"
        );
      }
    } else {
      // 최종 적용 환율 정보가 없으면 success 토스트 표시
      this.showToast(
        "성공",
        "현재 환율이 적용되었습니다. 적용 후에는 반드시 하단 저장 버튼을 눌러주세요.",
        "success"
      );
    }
  }

  /**
   * 이전 환율 적용 버튼 클릭 핸들러
   * 모든 행과 상세 항목의 금액을 이전 환율(최종 적용 환율) 기준으로 재계산
   */
  applyLastExchangeRate() {
    const currency =
      this.accountOpportunityInfo && this.accountOpportunityInfo.currency;
    const lastAppliedExchangeRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastAppliedExchangeRate;
    const lastAppliedCurrencyType =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastAppliedCurrencyType;
    const lastExchangeRateDate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.lastExchangeRateDate;
    const krwConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.krwConversionRate;

    if (
      !currency ||
      currency === "KRW" ||
      !lastAppliedExchangeRate ||
      !krwConversionRate
    ) {
      this.showToast("경고", "이전 환율 정보가 없습니다.", "warning");
      return;
    }

    const lastRate = parseFloat(lastAppliedExchangeRate);
    const krwRate = parseFloat(krwConversionRate);

    if (lastRate <= 0 || krwRate <= 0) {
      this.showToast("경고", "유효하지 않은 환율입니다.", "warning");
      return;
    }

    // 적용된 환율을 이전 환율로 업데이트
    this.appliedExchangeRate = lastAppliedExchangeRate;
    this.appliedCurrencyType = lastAppliedCurrencyType || currency;
    this.appliedExchangeRateDate = lastExchangeRateDate || null;

    // 모든 행과 상세 항목을 이전 환율 기준으로 재계산
    // 무조건 외화 단가 기준으로 계산 (외화 단가가 있는 경우에만)
    this.data = this.data.map((row) => {
      const updatedRow = { ...row };
      const quantity = parseFloat(updatedRow.quantity) || 0;

      // 외화 단가가 있으면 외화 단가 기준으로 한화 단가 재계산
      if (
        updatedRow.unitPriceForeign &&
        updatedRow.unitPriceForeign.toString().trim() !== ""
      ) {
        const unitPriceForeign = parseFloat(updatedRow.unitPriceForeign) || 0;

        // 외화 단가를 이전 환율 기준 한화 단가로 재계산
        const recalculatedUnitPrice = (unitPriceForeign * krwRate) / lastRate;
        updatedRow.unitPrice = recalculatedUnitPrice.toFixed(2);

        // 한화 금액 재계산
        const recalculatedTotalPrice = quantity * recalculatedUnitPrice;
        updatedRow.totalPrice = recalculatedTotalPrice.toFixed(2);

        // 외화 금액 재계산
        const recalculatedTotalPriceForeign = quantity * unitPriceForeign;
        updatedRow.totalPriceForeign = recalculatedTotalPriceForeign.toFixed(2);

        console.log(
          `행 ${row.Id}의 금액 재계산 (이전 환율 적용): 외화단가 ${unitPriceForeign} × (KRW환율 ${krwRate} / 이전환율 ${lastRate}) = 한화단가 ${updatedRow.unitPrice}, 한화금액 ${updatedRow.totalPrice}`
        );
      }

      // 상세 항목들도 재계산
      if (updatedRow.details && updatedRow.details.length > 0) {
        updatedRow.details = updatedRow.details.map((detail) => {
          const updatedDetail = { ...detail };
          const detailQuantity = parseFloat(updatedDetail.quantity) || 0;

          // 외화 단가가 있으면 외화 단가 기준으로 한화 단가 재계산
          if (
            updatedDetail.unitPriceForeign &&
            updatedDetail.unitPriceForeign.toString().trim() !== ""
          ) {
            const detailUnitPriceForeign =
              parseFloat(updatedDetail.unitPriceForeign) || 0;

            // 외화 단가를 이전 환율 기준 한화 단가로 재계산
            const recalculatedDetailUnitPrice =
              (detailUnitPriceForeign * krwRate) / lastRate;
            updatedDetail.unitPrice = recalculatedDetailUnitPrice.toFixed(2);

            // 한화 금액 재계산
            const recalculatedDetailTotalPrice =
              detailQuantity * recalculatedDetailUnitPrice;
            updatedDetail.totalPrice = recalculatedDetailTotalPrice.toFixed(2);

            // 외화 금액 재계산
            const recalculatedDetailTotalPriceForeign =
              detailQuantity * detailUnitPriceForeign;
            updatedDetail.totalPriceForeign =
              recalculatedDetailTotalPriceForeign.toFixed(2);

            console.log(
              `상세 항목 ${detail.Id}의 금액 재계산 (이전 환율 적용): 외화단가 ${detailUnitPriceForeign} × (KRW환율 ${krwRate} / 이전환율 ${lastRate}) = 한화단가 ${updatedDetail.unitPrice}, 한화금액 ${updatedDetail.totalPrice}`
            );
          }

          return updatedDetail;
        });

        // 상세 항목 재계산 후 상위 행의 총합 다시 계산
        updatedRow.totalPrice = this.calculateRowTotalPrice(updatedRow.details);
        updatedRow.totalPriceForeign = this.calculateRowTotalPriceForeign(
          updatedRow.details
        );

        // 평균 단가 재계산
        if (quantity > 0) {
          const totalPriceFromDetails = parseFloat(updatedRow.totalPrice) || 0;
          const averageUnitPrice = totalPriceFromDetails / quantity;
          updatedRow.unitPrice = averageUnitPrice.toFixed(2);

          const totalPriceForeignFromDetails =
            parseFloat(updatedRow.totalPriceForeign) || 0;
          const averageUnitPriceForeign =
            totalPriceForeignFromDetails / quantity;
          updatedRow.unitPriceForeign = averageUnitPriceForeign.toFixed(2);
        }
      }

      return updatedRow;
    });

    // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
    this.data = [...this.data];

    // 선택된 행이 있으면 업데이트
    if (this.selectedRow) {
      const updatedRow = this.data.find(
        (row) => row.Id === this.selectedRow.Id
      );
      if (updatedRow) {
        this.selectedRow = { ...updatedRow };
      }
    }

    // 최종 적용 환율과 현재 환율이 같으면 info 토스트만 표시, 다르면 success 토스트 표시
    const targetConversionRate =
      this.accountOpportunityInfo &&
      this.accountOpportunityInfo.targetConversionRate;
    if (lastAppliedExchangeRate && targetConversionRate) {
      const lastRateStr = String(lastAppliedExchangeRate).trim();
      const targetRateStr = String(targetConversionRate).trim();
      if (lastRateStr === targetRateStr) {
        // 두 환율이 같으면 info 토스트만 표시
        this.showToast(
          "알림",
          "최종 적용 환율과 현재 환율이 동일합니다. 현재 환율이 적용되어 있습니다.",
          "info"
        );
      } else {
        // 두 환율이 다르면 success 토스트 표시
        this.showToast(
          "성공",
          "이전 환율이 적용되었습니다. 적용 후에는 반드시 하단 저장 버튼을 눌러주세요.",
          "success"
        );
      }
    } else {
      // 현재 환율 정보가 없으면 success 토스트 표시
      this.showToast(
        "성공",
        "이전 환율이 적용되었습니다. 적용 후에는 반드시 하단 저장 버튼을 눌러주세요.",
        "success"
      );
    }
  }
}
