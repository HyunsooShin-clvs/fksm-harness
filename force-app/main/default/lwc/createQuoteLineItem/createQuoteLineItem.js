import { LightningElement, api, wire } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { CurrentPageReference } from "lightning/navigation";
import saveQuoteLineItems from "@salesforce/apex/Ctr_CreateQuote.saveQuoteLineItems";
import getExistingQuoteLineItems from "@salesforce/apex/Ctr_CreateQuote.getExistingQuoteLineItems";
import getActivePricebookEntries from "@salesforce/apex/Ctr_CreateQuote.getActivePricebookEntries";
import getQuoteLineDetails from "@salesforce/apex/Ctr_QuoteLineDetail.getQuoteLineDetails";
import saveQuoteLineDetails from "@salesforce/apex/Ctr_QuoteLineDetail.saveQuoteLineDetails";
import { getPicklistValues } from "lightning/uiObjectInfoApi"; // Picklist 값들 가져오기
import UNIT_FIELD from "@salesforce/schema/QuoteLineItem.Est_Unit__c"; // 단위 필드
/* 사용자 정의 라벨 */
import buttonCancel from "@salesforce/label/c.Button_Cancel";
import buttonClose from "@salesforce/label/c.Button_Close";
import buttonSave from "@salesforce/label/c.Button_Save";
import buttonNext from "@salesforce/label/c.Button_Next";
import buttonPrevious from "@salesforce/label/c.Button_Previous";

/**
 * 상위 견적 테이블의 컬럼 정의
 */
const columns = [
  { label: "순서", fieldName: "order", editable: false },
  { label: "참조번호", fieldName: "referenceNo", editable: true },
  { label: "품목분류", fieldName: "productCategory", editable: true },
  { label: "품목코드", fieldName: "productCode", editable: true },
  { label: "품목명", fieldName: "productName", editable: true },
  { label: "도면번호", fieldName: "drawingNo", editable: true },
  { label: "고객자재번호(Item No).", fieldName: "custItemNo", editable: true },
  { label: "수량", fieldName: "quantity", editable: true },
  { label: "단위", fieldName: "unit", editable: true },
  { label: "단가(외화)", fieldName: "unitPrice", editable: true },
  { label: "금액(외화)", fieldName: "totalPrice", editable: false },
  { label: "Repair No", fieldName: "repairNo", editable: true },
  { label: "비고", fieldName: "note", editable: true }
];

/**
 * 견적상세 테이블의 컬럼 정의
 * 상위 견적 행을 클릭했을 때 표시되는 하위 테이블
 * 상세 품목 정보를 관리하는 테이블
 */
const detailColumns = [
  { label: "순서", fieldName: "order", editable: false }, // 순서는 자동 생성
  { label: "Dwg.ref", fieldName: "dwgRef", editable: true }, // 도면 참조번호
  { label: "품목코드", fieldName: "productCode", editable: true },
  { label: "품목명", fieldName: "productName", editable: true },
  { label: "수량", fieldName: "quantity", editable: true },
  { label: "단위", fieldName: "unit", editable: true },
  { label: "단가(외화)", fieldName: "unitPrice", editable: true }, // 단가
  { label: "금액(외화)", fieldName: "totalPrice", editable: false } // 총 금액
];

/**
 * 견적 행아이템 생성 컴포넌트
 * 상위 견적 테이블과 하위 견적상세 테이블을 관리하는 2단계 테이블 구조
 * 각 상위 행을 클릭하면 해당 행의 상세 정보를 하위 테이블에서 관리할 수 있음
 */
export default class CreateQuoteLineItem extends NavigationMixin(
  LightningElement
) {
  /* 사용자 정의 라벨 변수 */
  label = {
    buttonCancel,
    buttonClose,
    buttonSave,
    buttonNext,
    buttonPrevious
  };
  // 부모 컴포넌트로부터 받은 견적 ID (createQuote에서 사용)
  @api quoteId;

  // URL에서 받은 recordId (견적 사용자 버튼에서 사용)
  urlRecordId;

  // 실제 사용할 견적 ID (quoteId 또는 urlRecordId 중 하나)
  actualQuoteId;

  // 사용 경로 구분 플래그
  isFromCreateQuote = false;
  isFromQuoteButton = false;

  // 상위 견적 테이블 컬럼 정의
  columns = columns;

  // 하위 견적상세 테이블 컬럼 정의
  detailColumns = detailColumns;

  // 상위 견적 테이블 데이터 (각 행은 details 배열을 포함)
  data = [];

  // 데이터 getter - priceFilters 객체가 없는 행들을 자동으로 초기화
  get processedData() {
    return this.data.map((row) => ({
      ...row,
      priceFilters: row.priceFilters || {
        repLevel: ""
      }
    }));
  }

  // 삭제된 행아이템 ID들을 추적하는 배열
  deletedItemIds = [];

  // 삭제된 행아이템 상세 ID들을 추적하는 배열 (행아이템별로 관리)
  deletedDetailIds = {};

  // 로딩 상태 플래그
  isLoading = false;

  // PDF 미리보기 모달 상태
  showPdfPreview = false;

  // 단위 선택 옵션 (동적으로 로드됨)
  unitOptions = [];

  // 품목분류 선택 옵션 (활성화된 품목 이름들로 동적 로드)
  productCategoryOptions = [{ label: "품목을 선택하세요", value: "" }];

  // 단가정보 필터 옵션들
  repLevelOptions = [
    { label: "전체", value: "" },
    { label: "Level 1", value: "1" },
    { label: "Level 2", value: "2" },
    { label: "Level 3", value: "3" },
    { label: "Level 4", value: "4" },
    { label: "Level 5", value: "5" }
  ];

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
   * 활성화된 PricebookEntry 목록 가져오기
   */
  @wire(getActivePricebookEntries)
  wiredActivePricebookEntries({ error, data }) {
    if (data) {
      // 품목분류 선택 옵션을 활성화된 PricebookEntry로 설정
      this.productCategoryOptions = [
        { label: "품목을 선택하세요", value: "" },
        ...data.map((item) => ({
          label: item.label,
          value: item.value,
          productId: item.productId,
          productCode: item.productCode,
          unitPrice: item.unitPrice
        }))
      ];
    } else if (error) {
      console.error("활성 PricebookEntry 목록 로드 실패:", error);
      this.showToast(
        "오류",
        "품목 목록을 불러오는 중 오류가 발생했습니다: " + JSON.stringify(error),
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
        console.log("URL에서 recordId 받음:", recordId);
        this.urlRecordId = recordId;
        this.determineUsageMode();

        // recordId가 있으면 무조건 데이터를 다시 불러오기 (변경 여부와 관계없이)
        if (this.actualQuoteId) {
          console.log("데이터 새로고침 시작 - 견적 ID:", this.actualQuoteId);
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
    console.log("컴포넌트 연결됨 - connectedCallback");

    // 사용 모드 결정
    this.determineUsageMode();

    // 기본 데이터 초기화 - 순서 1번의 빈 행 추가
    this.initializeData();

    // 견적 사용자 버튼에서 접근한 경우에만 데이터 로드
    // (createQuote에서 접근한 경우는 getStateParameters에서 처리)
    if (this.actualQuoteId && this.isFromQuoteButton) {
      console.log("connectedCallback에서 데이터 로드 시작 (견적 사용자 버튼)");
      this.loadExistingData();
    } else {
      console.log(
        "connectedCallback에서 데이터 로드 건너뜀 - isFromQuoteButton:",
        this.isFromQuoteButton
      );
    }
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
      console.log("createQuote에서 사용 - quoteId:", this.quoteId);
    } else if (this.urlRecordId) {
      // URL에서 recordId를 받은 경우
      this.actualQuoteId = this.urlRecordId;
      this.isFromCreateQuote = false;
      this.isFromQuoteButton = true;
      console.log("견적 사용자 버튼에서 사용 - recordId:", this.urlRecordId);
    } else {
      console.warn("견적 ID를 받지 못했습니다.");
    }
  }

  /**
   * 기존 견적 행아이템 데이터 로드
   * 견적 사용자 버튼을 통한 접근 시 기존 데이터를 불러옴
   */
  async loadExistingData() {
    if (!this.actualQuoteId) {
      console.log("actualQuoteId가 없어서 데이터 로드 건너뜀");
      return;
    }

    try {
      console.log("기존 데이터 로드 시작 - 견적 ID:", this.actualQuoteId);
      this.isLoading = true;

      // 기존 데이터 초기화
      this.data = [];
      this.deletedItemIds = [];
      this.deletedDetailIds = {};

      const existingData = await getExistingQuoteLineItems({
        quoteId: this.actualQuoteId
      });
      console.log("서버에서 받은 견적 행아이템 데이터:", existingData);

      if (existingData && existingData.length > 0) {
        // 기존 데이터가 있으면 해당 데이터로 초기화
        this.data = existingData;
        console.log(
          "기존 견적 행아이템 데이터 로드됨:",
          existingData.length,
          "개"
        );

        // 각 견적 행아이템의 상세 정보 로드
        await this.loadQuoteLineDetails();

        // 상세 정보 로드 후 모든 행의 totalPrice를 다시 계산하고 단가 필드 활성화 상태 설정
        this.data = this.data.map((row) => {
          // priceFilters 객체가 없으면 초기화
          if (!row.priceFilters) {
            row.priceFilters = {
              repLevel: ""
            };
          }

          let updatedRow = { ...row };

          if (row.details && row.details.length > 0) {
            const calculatedTotalPrice = this.calculateRowTotalPrice(
              row.details
            );
            console.log(
              `기존 데이터 로드 후 행 ${row.Id}의 totalPrice 재계산: ${row.totalPrice} → ${calculatedTotalPrice}`
            );
            updatedRow = {
              ...updatedRow,
              totalPrice: calculatedTotalPrice,
              unitPriceEnabled: false,
              unitPriceDisabled: true,
              unitPrice: "",
              detailExpanded: true, // 상세 데이터가 있으면 토글 펼침
              priceFilters: {
                repLevel: "",
                ...row.priceFilters
              }
            };
          } else {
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
              console.log(
                `상세 데이터 없는 행 ${row.Id}의 totalPrice 계산: ${quantity} × ${unitPrice} = ${finalTotalPrice}`
              );
            }

            updatedRow = {
              ...updatedRow,
              totalPrice: finalTotalPrice,
              unitPriceEnabled: true,
              unitPriceDisabled: false,
              detailExpanded: false, // 상세 데이터가 없으면 토글 접음
              priceFilters: {
                repLevel: "",
                ...row.priceFilters
              }
            };
          }

          // Surcharge 필드 상태 업데이트
          return this.updateSurchargeFieldsState(updatedRow);
        });

        console.log("최종 로드된 데이터:", this.data);
      } else {
        // 기존 데이터가 없으면 빈 행으로 초기화
        this.initializeData();
        console.log("기존 데이터 없음, 빈 행으로 초기화");
      }
    } catch (error) {
      console.error("기존 데이터 로드 중 오류:", error);
      // 오류 발생 시 빈 행으로 초기화
      this.initializeData();
    } finally {
      this.isLoading = false;
      console.log("데이터 로드 완료");
    }
  }

  /**
   * 견적 행아이템 상세 정보 로드
   * 각 견적 행아이템의 상세 정보를 조회하여 details 배열에 저장
   */
  async loadQuoteLineDetails() {
    try {
      console.log("견적 행아이템 상세 정보 로드 시작");

      // Salesforce ID가 있는 행들만 필터링
      const rowsWithSalesforceId = this.data.filter((row) => row.salesforceId);
      console.log(
        "상세 정보를 로드할 견적 행아이템 수:",
        rowsWithSalesforceId.length
      );

      if (rowsWithSalesforceId.length === 0) {
        console.log("로드할 견적 행아이템 상세가 없습니다.");
        return;
      }

      // 각 견적 행아이템의 상세 정보를 병렬로 로드
      const detailPromises = rowsWithSalesforceId.map(async (row) => {
        try {
          console.log(
            `견적 행아이템 ${row.salesforceId}의 상세 정보 로드 중...`
          );
          const details = await getQuoteLineDetails({
            quoteLineItemId: row.salesforceId
          });
          console.log(
            `견적 행아이템 ${row.salesforceId}의 상세 정보 로드 완료:`,
            details.length,
            "개"
          );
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
      console.log("모든 상세 정보 로드 완료:", detailResults);

      // 로드된 상세 정보를 해당 행의 details 배열에 저장
      this.data = this.data.map((row) => {
        const detailResult = detailResults.find(
          (result) => result.rowId === row.Id
        );
        if (detailResult) {
          console.log(
            `행 ${row.Id}에 상세 정보 ${detailResult.details.length}개 할당`
          );

          // 상세 항목들의 totalPrice를 다시 계산 (기존 데이터에서 totalPrice가 없거나 잘못된 경우 대비)
          const updatedDetails = detailResult.details.map((detail) => {
            const quantity = parseFloat(detail.quantity) || 0;
            const unitPrice = parseFloat(detail.unitPrice) || 0;
            const calculatedTotalPrice = quantity * unitPrice;

            // 기존 totalPrice가 없거나 0인 경우에만 재계산
            if (
              !detail.totalPrice ||
              detail.totalPrice === "0" ||
              detail.totalPrice === "0.00"
            ) {
              detail.totalPrice = calculatedTotalPrice.toFixed(2);
              console.log(
                `상세 항목 ${detail.Id}의 totalPrice 재계산: ${quantity} × ${unitPrice} = ${detail.totalPrice}`
              );
            }

            return detail;
          });

          const updatedRow = { ...row, details: updatedDetails };
          // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
          updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);

          // 상세 데이터가 있으면 단가 필드 비활성화, 없으면 활성화
          if (updatedDetails.length > 0) {
            updatedRow.unitPriceEnabled = false;
            updatedRow.unitPriceDisabled = true;
            updatedRow.unitPrice = "";
            updatedRow.detailExpanded = true; // 상세 데이터가 있으면 토글 펼침
            console.log(
              `기존 데이터 로드 시 상세 데이터 존재로 인해 행 ${row.Id}의 단가 필드 비활성화 및 토글 펼침`
            );
          } else {
            updatedRow.unitPriceEnabled = true;
            updatedRow.unitPriceDisabled = false;
            updatedRow.detailExpanded = false; // 상세 데이터가 없으면 토글 접음
            console.log(
              `기존 데이터 로드 시 상세 데이터 없음으로 인해 행 ${row.Id}의 단가 필드 활성화 및 토글 접음`
            );
          }

          console.log(
            `기존 데이터 로드 시 상위 행 ${row.Id}의 totalPrice 계산: ${updatedRow.totalPrice}`
          );
          return updatedRow;
        }
        return row;
      });

      console.log(
        "견적 행아이템 상세 정보 로드 완료 - 최종 데이터:",
        this.data
      );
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
        referenceNo: "", // 참조번호
        productCategory: "", // 품목분류
        productCode: "", // 품목코드
        productName: "", // 품목명
        drawingNo: "", // 도면번호
        custItemNo: "", // 고객 품목번호
        unit: "", // 단위
        quantity: "", // 수량 (기본값 1)
        unitPrice: "", // 단가(외화) (기본값 0)
        totalPrice: "", // 금액(외화)
        repairNo: "", // 수리번호
        note: "", // 비고
        details: [], // 견적상세 데이터를 저장할 배열
        priceExpanded: true, // 단가정보 펼침/접힘 상태 (기본적으로 펼쳐짐)
        detailExpanded: false, // 견적상세 펼침/접힘 상태
        unitPriceEnabled: true, // 단가 필드 활성화 상태 (상세 데이터가 없을 때만 활성화)
        unitPriceDisabled: false, // 단가 필드 비활성화 상태 (HTML에서 사용)
        priceInfo: {
          // 단가정보 객체
          Previous_Price__c: "", // 종전가격
          Base_Cost__c: "", // 기본비용
          Suggested_Price__c: "", // 추천판매가
          Base_Date__c: "", // 기준일
          Expected_Delivery__c: "", // 예상납기
          Lead_Time__c: "", // LeadTime
          Rep_Level__c: "", // Rep Level
          Reference_Flag__c: "", // Reference 유무
          Material_Change_Oring__c: "", // 재질변경-oring
          Material_Change_Face__c: "", // 재질변경 face
          Material_Change_Metal__c: "", // 재질변경 Metal
          PriceType__c: "", // PriceType
          SurchargeOring__c: "", // Surcharge Oring
          SurchargeFace__c: "", // Surcharge Face
          SurchargeMatl__c: "" // Surcharge Material
        },
        priceFilters: {
          // 단가정보 필터 상태
          repLevel: "" // Rep Level 필터
        },
        surchargeFieldsDisabled: false, // Surcharge 필드 비활성화 상태
        surchargeFieldsReadonly: false // Surcharge 필드 읽기전용 상태
      }
    ];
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
      referenceNo: "", // 참조번호
      productCategory: "", // 품목분류
      productCode: "", // 품목코드
      productName: "", // 품목명
      drawingNo: "", // 도면번호
      custItemNo: "", // 고객 품목번호
      unit: "", // 단위
      quantity: "", // 수량
      unitPrice: "", // 단가(외화)
      totalPrice: "", // 금액(외화)
      repairNo: "", // 수리번호
      note: "", // 비고
      details: [], // 견적상세 데이터를 저장할 배열
      priceExpanded: true, // 단가정보 펼침/접힘 상태 (기본적으로 펼쳐짐)
      detailExpanded: false, // 견적상세 펼침/접힘 상태
      unitPriceEnabled: true, // 단가 필드 활성화 상태 (상세 데이터가 없을 때만 활성화)
      unitPriceDisabled: false, // 단가 필드 비활성화 상태 (HTML에서 사용)
      priceInfo: {
        // 단가정보 객체
        Previous_Price__c: "", // 종전가격
        Base_Cost__c: "", // 기본비용
        Suggested_Price__c: "", // 추천판매가
        Base_Date__c: "", // 기준일
        Expected_Delivery__c: "", // 예상납기
        Lead_Time__c: "", // LeadTime
        Rep_Level__c: "", // Rep Level
        Reference_Flag__c: "", // Reference 유무
        Material_Change_Oring__c: "", // 재질변경-oring
        Material_Change_Face__c: "", // 재질변경 face
        Material_Change_Metal__c: "", // 재질변경 Metal
        PriceType__c: "", // PriceType
        SurchargeOring__c: "", // Surcharge Oring
        SurchargeFace__c: "", // Surcharge Face
        SurchargeMatl__c: "" // Surcharge Material
      },
      priceFilters: {
        // 단가정보 필터 상태
        repLevel: "" // Rep Level 필터
      },
      surchargeFieldsDisabled: false, // Surcharge 필드 비활성화 상태
      surchargeFieldsReadonly: false // Surcharge 필드 읽기전용 상태
    };

    // 기존 데이터에 새 행 추가 (불변성을 위해 스프레드 연산자 사용)
    this.data = [...this.data, newRow];
    console.log(this.data);
  }

  /**
   * 상위 견적 테이블 필드 값 변경 이벤트 처리
   * 사용자가 입력 필드를 편집할 때마다 데이터를 실시간으로 업데이트
   * @param {Event} event - 필드 변경 이벤트 객체
   */
  handleFieldChange(event) {
    const fieldName = event.target.dataset.field; // 변경된 필드명
    const rowId = event.target.dataset.rowId; // 해당 행의 ID
    const value = event.target.value; // 새로운 값

    console.log("handleFieldChange:", { fieldName, rowId, value });

    // 해당 행을 찾아서 필드 값 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);
    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          const updatedRow = { ...row, [fieldName]: value };

          // 상세 데이터가 없고 단가나 수량이 변경되면 금액 계산
          if (
            (!row.details || row.details.length === 0) &&
            (fieldName === "quantity" || fieldName === "unitPrice")
          ) {
            const quantity =
              fieldName === "quantity"
                ? parseFloat(value) || 0
                : parseFloat(row.quantity) || 0;
            const unitPrice =
              fieldName === "unitPrice"
                ? parseFloat(value) || 0
                : parseFloat(row.unitPrice) || 0;
            const totalPrice = quantity * unitPrice;

            updatedRow.totalPrice = totalPrice.toFixed(2);
            console.log(
              `상위 행 ${row.Id}의 totalPrice 계산: ${quantity} × ${unitPrice} = ${updatedRow.totalPrice}`
            );
          }

          return updatedRow;
        }
        return row;
      });

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];
    }
  }

  /**
   * 단가정보 필터 변경 이벤트 처리
   * 각 행의 단가정보 필터 값이 변경될 때 해당 행의 필터 상태를 업데이트
   * @param {Event} event - 필터 변경 이벤트 객체
   */
  handlePriceFilterChange(event) {
    const filterName = event.target.dataset.filter; // 변경된 필터명
    const rowId = event.target.dataset.rowId; // 해당 행의 ID
    const value = event.target.value; // 새로운 값

    console.log("handlePriceFilterChange:", { filterName, rowId, value });

    // 해당 행을 찾아서 필터 값 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);
    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          const updatedRow = {
            ...row,
            priceFilters: {
              repLevel: "", // 기본값으로 초기화
              ...row.priceFilters, // 기존 값이 있으면 덮어쓰기
              [filterName]: value
            }
          };
          return updatedRow;
        }
        return row;
      });

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];
    }
  }

  /**
   * 단가정보 필드 값 변경 이벤트 처리
   * PriceType이나 Reference 값이 변경될 때 Surcharge 필드들의 상태를 업데이트
   * @param {Event} event - 필드 변경 이벤트 객체
   */
  handlePriceInfoFieldChange(event) {
    const fieldName = event.target.dataset.field; // 변경된 필드명
    const rowId = event.target.dataset.rowId; // 해당 행의 ID
    const value = event.target.value; // 새로운 값

    console.log("handlePriceInfoFieldChange:", { fieldName, rowId, value });

    // 해당 행을 찾아서 필드 값 업데이트
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);
    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          const updatedRow = {
            ...row,
            priceInfo: {
              ...row.priceInfo,
              [fieldName]: value
            }
          };

          // PriceType이나 Reference 값이 변경된 경우 Surcharge 필드 상태 업데이트
          if (
            fieldName === "PriceType__c" ||
            fieldName === "Reference_Flag__c"
          ) {
            return this.updateSurchargeFieldsState(updatedRow);
          }

          return updatedRow;
        }
        return row;
      });

      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];
    }
  }

  /**
   * PriceType과 Reference 값에 따라 Surcharge 필드들의 활성화/비활성화 처리
   * @param {Object} row - 처리할 행 데이터
   * @returns {Object} - 업데이트된 행 데이터
   */
  updateSurchargeFieldsState(row) {
    const updatedRow = { ...row };

    // PriceType이 'New'이고 Reference가 'Y'가 아닌 경우 Surcharge 필드들 비활성화 및 기본값 0 설정
    if (
      updatedRow.priceInfo &&
      updatedRow.priceInfo.PriceType__c === "New" &&
      updatedRow.priceInfo.Reference_Flag__c !== "Y"
    ) {
      // Surcharge 필드들을 기본값 0으로 설정
      updatedRow.priceInfo.SurchargeOring__c = "0";
      updatedRow.priceInfo.SurchargeFace__c = "0";
      updatedRow.priceInfo.SurchargeMatl__c = "0";

      // Surcharge 필드들 비활성화 상태 추가
      updatedRow.surchargeFieldsDisabled = true;
      updatedRow.surchargeFieldsReadonly = true;
    } else {
      // Surcharge 필드들 활성화 상태
      updatedRow.surchargeFieldsDisabled = false;
      updatedRow.surchargeFieldsReadonly = false;
    }

    return updatedRow;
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

    console.log("handleDetailFieldChange 호출됨:", {
      fieldName,
      detailId,
      value
    });

    // 모든 행을 순회하면서 해당 detailId를 가진 상세 항목을 찾기
    let found = false;
    this.data = this.data.map((row) => {
      if (found) return row; // 이미 찾았으면 건너뛰기

      const detailIndex = row.details.findIndex(
        (detail) => detail.Id === detailId
      );
      if (detailIndex !== -1) {
        found = true;
        console.log(
          `상세 항목 찾음 - 행: ${row.Id}, 상세 인덱스: ${detailIndex}`
        );

        // details 배열을 새로 생성하여 업데이트
        const updatedDetails = [...row.details];
        const updatedDetail = {
          ...updatedDetails[detailIndex],
          [fieldName]: value
        };

        // quantity나 unitPrice가 변경되면 totalPrice 자동 계산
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
          console.log(
            `totalPrice 자동 계산: ${quantity} × ${unitPrice} = ${updatedDetail.totalPrice}`
          );
        }

        updatedDetails[detailIndex] = updatedDetail;

        console.log("상세 항목 업데이트:", {
          before: row.details[detailIndex],
          after: updatedDetails[detailIndex]
        });

        // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
        const updatedRow = { ...row, details: updatedDetails };
        updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);
        console.log(
          `상위 행 ${row.Id}의 totalPrice 업데이트: ${updatedRow.totalPrice}`
        );

        return updatedRow;
      }
      return row;
    });

    if (!found) {
      console.error("상세 항목을 찾을 수 없습니다:", { detailId });
      console.log(
        "현재 데이터 구조:",
        JSON.stringify(
          this.data.map((row) => ({
            id: row.Id,
            details: row.details.map((d) => ({ id: d.Id }))
          })),
          null,
          2
        )
      );
    } else {
      // Lightning 반응형 시스템을 위해 데이터 강제 업데이트
      this.data = [...this.data];
      console.log("데이터 업데이트 완료");
    }
  }

  /**
   * 견적 행아이템 상세들의 totalPrice를 합산하는 헬퍼 메서드
   * @param {Array} details - 견적 행아이템 상세 배열
   * @returns {string} - 합산된 totalPrice (소수점 2자리)
   */
  calculateRowTotalPrice(details) {
    if (!details || details.length === 0) {
      return "0";
    }

    const total = details.reduce((sum, detail) => {
      const totalPrice = parseFloat(detail.totalPrice) || 0;
      return sum + totalPrice;
    }, 0);

    return total.toFixed(0);
  }

  /**
   * 개별 행의 단가정보 조회
   * 특정 행의 품목코드로 단가정보를 조회하고 해당 행에만 적용
   * @param {Event} event - 단가조회 버튼 클릭 이벤트 객체
   */
  searchPriceForRow(event) {
    const rowId = event.target.dataset.rowId; // 클릭된 버튼의 행 ID
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);

    if (rowIndex === -1) {
      this.showToast("오류", "해당 행을 찾을 수 없습니다.", "error");
      return;
    }

    const row = this.data[rowIndex];

    // 품목코드나 도면번호 중 하나는 필수 입력 확인
    if (
      (!row.productCode || row.productCode.trim() === "") &&
      (!row.drawingNo || row.drawingNo.trim() === "")
    ) {
      this.showToast(
        "경고",
        "품목코드나 도면번호 중 하나는 반드시 입력해주세요.",
        "warning"
      );
      return;
    }

    // PriceType이 refurbish일 경우 Rep Level 필수 선택 확인
    if (row.priceInfo && row.priceInfo.PriceType__c === "refurbish") {
      if (
        !row.priceFilters ||
        !row.priceFilters.repLevel ||
        row.priceFilters.repLevel.trim() === ""
      ) {
        this.showToast(
          "경고",
          "PriceType이 refurbish인 경우 Rep Level을 반드시 선택해주세요.",
          "warning"
        );
        return;
      }
    }

    // 로딩 상태 시작
    this.isLoading = true;

    // TODO: 실제 API 호출로 교체
    // 현재는 시뮬레이션 데이터로 테스트
    // API 응답 시뮬레이션 데이터
    const mockPriceData = {
      Previous_Price__c: "1,500,000",
      Base_Cost__c: "1,200,000",
      Suggested_Price__c: "1,800,000",
      Base_Date__c: "2024-01-15",
      Expected_Delivery__c: "2024-02-15",
      Lead_Time__c: "30일",
      Rep_Level__c: "Level 2",
      Reference_Flag__c: "Y",
      Material_Change_Oring__c: "500,000",
      Material_Change_Face__c: "300,000",
      Material_Change_Metal__c: "800,000",
      PriceType__c: "New",
      SurchargeOring__c: "100,000",
      SurchargeFace__c: "50,000",
      SurchargeMatl__c: "200,000"
    };

    // 해당 행에만 단가정보 업데이트
    this.data = this.data.map((dataRow, index) => {
      if (index === rowIndex) {
        const updatedRow = {
          ...dataRow,
          priceInfo: { ...mockPriceData },
          priceExpanded: true // 단가정보 펼치기
        };

        // Surcharge 필드 상태 업데이트
        return this.updateSurchargeFieldsState(updatedRow);
      }
      return dataRow;
    });

    this.isLoading = false;
    this.showToast(
      "성공",
      `품목코드 ${row.productCode}의 단가정보가 조회되었습니다.`,
      "success"
    );
  }

  /**
   * 단가정보 토글 기능
   * 단가정보 섹션을 접었다 펼쳤다 할 수 있음
   * @param {Event} event - 토글 버튼 클릭 이벤트 객체
   */
  togglePriceInfo(event) {
    const rowId = event.target.dataset.rowId; // 클릭된 버튼의 행 ID
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);

    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          const newPriceExpanded = !row.priceExpanded;

          // 버튼 아이콘과 제목 업데이트
          const button = event.target;
          if (newPriceExpanded) {
            button.iconName = "utility:up";
            button.title = "접기";
          } else {
            button.iconName = "utility:down";
            button.title = "펼치기";
          }

          return { ...row, priceExpanded: newPriceExpanded };
        }
        return row;
      });
    }
  }

  /**
   * 견적상세 토글 기능
   * 견적상세 섹션을 접었다 펼쳤다 할 수 있음
   * @param {Event} event - 토글 버튼 클릭 이벤트 객체
   */
  toggleDetailSection(event) {
    const rowId = event.target.dataset.rowId; // 클릭된 버튼의 행 ID
    const rowIndex = this.data.findIndex((row) => row.Id === rowId);

    if (rowIndex !== -1) {
      // 불변성을 위해 새로운 배열과 객체 생성
      this.data = this.data.map((row, index) => {
        if (index === rowIndex) {
          const newDetailExpanded = !row.detailExpanded;

          // 버튼 아이콘과 제목 업데이트
          const button = event.target;
          if (newDetailExpanded) {
            button.iconName = "utility:up";
            button.title = "접기";
          } else {
            button.iconName = "utility:down";
            button.title = "펼치기";
          }

          return { ...row, detailExpanded: newDetailExpanded };
        }
        return row;
      });
    }
  }

  /**
   * 견적상세 테이블에 새로운 행 추가
   * 클릭된 버튼의 상위 행 ID를 기반으로 해당 행의 details 배열에 새로운 상세 항목을 추가
   * @param {Event} event - 버튼 클릭 이벤트 객체
   */
  addDetailRow(event) {
    const parentRowId = event.target.dataset.rowId; // 클릭된 버튼의 상위 행 ID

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
      totalPrice: "", // 금액 (Total_Price__c) - 기본값 0
      remarks: "" // 비고 (Description)
    };

    // 불변성을 위해 새로운 배열과 객체 생성
    this.data = this.data.map((row, index) => {
      if (index === parentRowIndex) {
        const updatedDetails = [...row.details, newDetailRow];
        const updatedRow = { ...row, details: updatedDetails };
        // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
        updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);

        // 상세 데이터가 있으면 단가 필드 비활성화 및 값 초기화
        if (updatedDetails.length > 0) {
          updatedRow.unitPriceEnabled = false;
          updatedRow.unitPriceDisabled = true;
          updatedRow.unitPrice = "";
          console.log(
            `상세 데이터 추가로 인해 행 ${row.Id}의 단가 필드 비활성화`
          );
        } else {
          updatedRow.unitPriceEnabled = true;
          updatedRow.unitPriceDisabled = false;
          console.log(
            `상세 데이터 없음으로 인해 행 ${row.Id}의 단가 필드 활성화`
          );
        }

        console.log(
          `새 상세 행 추가 후 상위 행 ${row.Id}의 totalPrice 업데이트: ${updatedRow.totalPrice}`
        );
        return updatedRow;
      }
      return row;
    });
  }

  /**
   * 견적상세 테이블에서 행 삭제
   * detailId를 가진 상세 항목을 찾아서 삭제하고 순서를 재정렬
   * @param {Event} event - 삭제 버튼 클릭 이벤트 객체
   */
  deleteDetailRow(event) {
    const detailId = event.target.dataset.rowId; // 삭제할 상세 행의 ID

    console.log("deleteDetailRow 호출됨:", { detailId });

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

        console.log(
          `삭제할 상세 항목 찾음 - 행: ${row.Id}, 상세 인덱스: ${detailIndex}`
        );

        // 기존 Salesforce ID가 있는 경우 삭제 목록에 추가
        if (detailToDelete && detailToDelete.salesforceId) {
          if (!this.deletedDetailIds[parentRowId]) {
            this.deletedDetailIds[parentRowId] = [];
          }
          this.deletedDetailIds[parentRowId].push(detailToDelete.salesforceId);
          console.log("상세 삭제 목록에 추가:", detailToDelete.salesforceId);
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

        // 상세 항목들의 totalPrice 합산하여 상위 행의 totalPrice 업데이트
        const updatedRow = { ...row, details: updatedDetails };
        updatedRow.totalPrice = this.calculateRowTotalPrice(updatedDetails);

        // 상세 데이터가 있으면 단가 필드 비활성화, 없으면 활성화
        if (updatedDetails.length > 0) {
          updatedRow.unitPriceEnabled = false;
          updatedRow.unitPriceDisabled = true;
          updatedRow.unitPrice = "";
          console.log(
            `상세 데이터 존재로 인해 행 ${row.Id}의 단가 필드 비활성화`
          );
        } else {
          updatedRow.unitPriceEnabled = true;
          updatedRow.unitPriceDisabled = false;
          console.log(
            `상세 데이터 없음으로 인해 행 ${row.Id}의 단가 필드 활성화`
          );
        }

        console.log(
          `상세 행 삭제 후 상위 행 ${row.Id}의 totalPrice 업데이트: ${updatedRow.totalPrice}`
        );
        return updatedRow;
      }
      return row;
    });

    if (!found) {
      console.error("삭제할 상세 항목을 찾을 수 없습니다:", { detailId });
      console.log(
        "현재 데이터 구조:",
        JSON.stringify(
          this.data.map((row) => ({
            id: row.Id,
            details: row.details.map((d) => ({ id: d.Id }))
          })),
          null,
          2
        )
      );
    } else {
      console.log("상세 항목 삭제 완료");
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
      console.log("삭제 목록에 추가:", rowToDelete.salesforceId);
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
  }

  /**
   * 견적 행아이템 저장 처리
   */
  async handleSave() {
    this.isLoading = true;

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

      // 필수 필드 검증 (품목코드, 수량, 단가(외화)는 필수)
      const invalidRows = [];
      this.data.forEach((row, index) => {
        const missingFields = [];
        console.log("row:", row);
        console.log("row.productCategory:", row.productCategory);

        //품목분류 productCategory도 필수값
        if (
          !row.productCategory ||
          row.productCategory.toString().trim() === ""
        ) {
          missingFields.push("품목분류");
        }

        if (!row.productCode || row.productCode.trim() === "") {
          missingFields.push("품목코드");
        }
        if (
          !row.quantity ||
          row.quantity.toString().trim() === "" ||
          parseFloat(row.quantity) <= 0
        ) {
          missingFields.push("수량");
        }
        // 단가(외화)는 필수가 아님 - 상세 데이터가 없을 때만 검증
        if (!row.details || row.details.length === 0) {
          if (
            !row.unitPrice ||
            row.unitPrice.toString().trim() === "" ||
            parseFloat(row.unitPrice) < 0
          ) {
            missingFields.push("단가(외화)");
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

      // 데이터를 create, update, delete로 분류
      const itemsToCreate = this.data.filter((row) => !row.salesforceId);
      const itemsToUpdate = this.data.filter((row) => row.salesforceId);
      const itemsToDelete = [...this.deletedItemIds];

      console.log("생성할 항목 수:", itemsToCreate.length);
      console.log("업데이트할 항목 수:", itemsToUpdate.length);
      console.log("삭제할 항목 수:", itemsToDelete.length);
      console.log("생성할 데이터:", JSON.stringify(itemsToCreate, null, 2));
      console.log("업데이트할 데이터:", JSON.stringify(itemsToUpdate, null, 2));
      console.log("삭제할 ID들:", itemsToDelete);

      // 전체 데이터 상태 확인
      console.log(
        "저장 시점의 전체 데이터:",
        JSON.stringify(this.data, null, 2)
      );

      // Apex 메서드 호출하여 견적 행아이템 저장
      const result = await saveQuoteLineItems({
        quoteId: this.actualQuoteId,
        itemsToCreate: itemsToCreate,
        itemsToUpdate: itemsToUpdate,
        itemsToDelete: itemsToDelete
      });

      if (result.status === "SUCCESS") {
        // 새로 생성된 견적 행아이템의 ID를 데이터에 업데이트
        if (result.createdItemIds && result.createdItemIds.length > 0) {
          this.updateDataWithNewIds(result.createdItemIds, itemsToCreate);

          // ID 업데이트 후 상세 정보 저장을 위해 잠시 대기
          // await new Promise((resolve) => setTimeout(resolve, 100));
        }

        // 견적 행아이템 저장 성공 후 상세 정보도 저장
        await this.saveAllQuoteLineDetails();

        this.showToast(
          "성공",
          "견적 행아이템이 성공적으로 저장되었습니다.",
          "success"
        );
        this[NavigationMixin.Navigate](
          {
            type: "standard__recordPage",
            attributes: {
              recordId: this.actualQuoteId,
              objectApiName: "Quote",
              actionName: "view"
            }
          },
          500
        );
        // 저장 성공 후 PDF 미리보기 모달 표시
        this.showPdfPreview = true;
      } else {
        this.showToast("오류", "견적 행아이템 저장에 실패했습니다.", "error");
      }
    } catch (error) {
      console.error("견적 행아이템 저장 중 오류:", error);
      this.showToast(
        "오류",
        "견적 행아이템 저장 중 오류가 발생했습니다: " + error.body?.message ||
          error.message,
        "error"
      );
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * PDF 미리보기 모달 닫기
   */
  handlePdfPreviewClose() {
    this.showPdfPreview = false;
    // 모달 닫은 후 견적 페이지로 이동
    this.navigateToQuote();
  }

  /**
   * 새로 생성된 견적 행아이템의 ID를 데이터에 업데이트
   * @param {Array} createdItemIds - 새로 생성된 견적 행아이템 ID 배열
   * @param {Array} itemsToCreate - 생성된 견적 행아이템 데이터 배열
   */
  updateDataWithNewIds(createdItemIds, itemsToCreate) {
    console.log("새로 생성된 견적 행아이템 ID 업데이트:", createdItemIds);
    console.log("생성된 데이터:", itemsToCreate);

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

    console.log("ID 매핑:", idMapping);

    // 데이터 배열에서 해당 임시 ID를 가진 행을 찾아서 salesforceId 업데이트
    this.data = this.data.map((row) => {
      if (idMapping[row.Id]) {
        console.log(
          `행 ${row.Id}의 salesforceId를 ${idMapping[row.Id]}로 업데이트`
        );
        console.log(
          `행 ${row.Id}의 상세 개수: ${row.details ? row.details.length : 0}`
        );
        return { ...row, salesforceId: idMapping[row.Id] };
      }
      return row;
    });

    console.log("업데이트된 데이터:", this.data);

    // 업데이트 후 salesforceId가 있는 행들 확인
    const rowsWithSalesforceId = this.data.filter((row) => row.salesforceId);
    console.log("salesforceId가 있는 행들:", rowsWithSalesforceId.length);
    rowsWithSalesforceId.forEach((row) => {
      console.log(
        `행 ${row.Id} (salesforceId: ${row.salesforceId})의 상세 개수: ${row.details ? row.details.length : 0}`
      );
    });
  }

  /**
   * 모든 견적 행아이템 상세 저장
   * 각 견적 행아이템의 상세 정보를 생성, 수정, 삭제로 분류하여 저장
   */
  async saveAllQuoteLineDetails() {
    try {
      const allDetailsData = {};

      console.log(
        "견적 행아이템 상세 저장 시작 - 전체 데이터:",
        JSON.stringify(this.data, null, 2)
      );

      // 각 견적 행아이템별로 상세 정보 분류
      for (const row of this.data) {
        // salesforceId가 없는 경우 경고 로그만 출력하고 건너뛰기
        if (!row.salesforceId) {
          console.warn(
            `행 ${row.Id}는 salesforceId가 없어서 상세 정보 저장을 건너뜀`
          );
          continue;
        }

        console.log(`견적 행아이템 ${row.salesforceId}의 상세 정보 처리 중...`);
        console.log(`상세 개수: ${row.details ? row.details.length : 0}`);

        const detailsToCreate = [];
        const detailsToUpdate = [];
        const detailsToDelete = this.deletedDetailIds[row.Id] || [];

        // 각 상세 행을 생성/수정으로 분류
        if (row.details && row.details.length > 0) {
          console.log(
            `견적 행아이템 ${row.salesforceId}의 상세 정보 상세 로그:`
          );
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
              totalPrice: detail.totalPrice,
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

            try {
              const result = await saveQuoteLineDetails({
                quoteLineItemId: quoteLineItemId,
                detailsToCreate: detailData.detailsToCreate,
                detailsToUpdate: detailData.detailsToUpdate,
                detailsToDelete: detailData.detailsToDelete
              });

              console.log(
                `견적 행아이템 ${quoteLineItemId}의 상세 저장 완료:`,
                result
              );
              return result;
            } catch (error) {
              console.error(
                `견적 행아이템 ${quoteLineItemId}의 상세 저장 실패:`,
                error
              );
              throw error;
            }
          }
        );

        // 모든 저장 작업을 병렬로 실행
        await Promise.all(savePromises);

        console.log("모든 견적 행아이템 상세 저장 완료");
      } else {
        console.log("저장할 상세 정보가 없습니다.");
      }
    } catch (error) {
      console.error("견적 행아이템 상세 저장 중 오류:", error);
      throw error; // 상위 메서드에서 처리하도록 에러 재발생
    }
  }

  /**
   * 견적 페이지로 이동하는 메서드
   * 사용 경로에 따라 적절한 방식으로 견적 페이지로 이동
   */
  navigateToQuote() {
    // 견적 사용자 버튼에서 사용된 경우 - 견적 상세 페이지로 이동
    console.log("견적 페이지로 이동:", this.actualQuoteId);
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: {
        recordId: this.actualQuoteId,
        actionName: "view"
      }
    });
  }

  /**
   * 페이지 닫을시, 부모 컴포넌트에게 탭 닫기 이벤트 전달
   */
  handleClose() {
    this.navigateToQuote();
  }

  /**
   * Toast 메시지 표시 헬퍼 메서드
   * 사용자에게 알림, 경고, 오류 메시지를 표시
   * @param {string} title - Toast 제목
   * @param {string} message - Toast 메시지 내용
   * @param {string} variant - Toast 타입 (success, warning, error, info)
   */
  showToast(title, message, variant) {
    const event = new ShowToastEvent({
      title: title,
      message: message,
      variant: variant
    });
    this.dispatchEvent(event);
  }
}
