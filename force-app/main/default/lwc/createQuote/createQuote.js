import { LightningElement, wire } from "lwc";
import { CurrentPageReference } from "lightning/navigation";
import { NavigationMixin } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import getOpportunityData from "@salesforce/apex/Ctr_CreateQuote.getOpportunityData";
import getApplicationTeamUsers from "@salesforce/apex/Ctr_CreateQuote.getApplicationTeamUsers";
import createQuote from "@salesforce/apex/Ctr_CreateQuote.createQuote";
import { getPicklistValues } from "lightning/uiObjectInfoApi"; // Picklist 값들 가져오기
import { getObjectInfo } from "lightning/uiObjectInfoApi"; // 객체 정보
import { getRecord } from "lightning/uiRecordApi"; // 레코드 조회
import OPPORTUNITY_OBJECT from "@salesforce/schema/Opportunity"; // 기회
import QUOTE_OBJECT from "@salesforce/schema/Quote"; // 견적
import ACCOUNT_OBJECT from "@salesforce/schema/Account"; // 거래처
import EQUIPMENT_TYPE_FIELD from "@salesforce/schema/Opportunity.Equipment_Type__c"; // 장치구분
import LANGUAGE_FIELD from "@salesforce/schema/Quote.Lang__c"; // 언어
import BASE_CURRENCY_UNIT_FIELD from "@salesforce/schema/Quote.Currency__c"; // 화폐단위
import REQUEST_TYPE_FIELD from "@salesforce/schema/Quote.Est_Type__c"; // 의뢰구분
import END_USER_REGION_FIELD from "@salesforce/schema/Account.Use_Cust_Qrc_Div__c"; // 사용처 관할지
import DELIV_STATUS_FIELD from "@salesforce/schema/Quote.Deliv_Status__c"; // 납품조건_1
import DELIV_TERM_UNIT_FIELD from "@salesforce/schema/Quote.Deliv_Term_Unit__c"; // 납품조건_3
import EXPIRE_TERM_UNIT_FIELD from "@salesforce/schema/Quote.Expire_Term_Unit__c"; // 만료일자_2
import PAY_CONDITION_FIELD from "@salesforce/schema/Quote.Pay_Con__c"; // 결제조건
// import END_USER_ACCOUNT_REGION_FIELD from "@salesforce/schema/Account.Use_Cust_Qrc_Div__c"; // END USER 사용처 관할지
/* 사용자 정의 라벨 */
import buttonCancel from "@salesforce/label/c.Button_Cancel";
import buttonClose from "@salesforce/label/c.Button_Close";
import buttonSave from "@salesforce/label/c.Button_Save";
import buttonNext from "@salesforce/label/c.Button_Next";
import buttonPrevious from "@salesforce/label/c.Button_Previous";
import labelDefaultOption from "@salesforce/label/c.Label_DefaultOption";

export default class CreateQuote extends NavigationMixin(LightningElement) {
  /* 사용자 정의 라벨 변수 */
  label = {
    buttonCancel,
    buttonClose,
    buttonSave,
    buttonNext,
    buttonPrevious,
    defaultOption: labelDefaultOption
  };

  styleEl; // CSS 스타일 요소 참조 (컴포넌트 해제 시 정리용)
  isLoading = false; // 로딩상태 (스피너 표시)
  recordId; // 기회 ID

  // 화면 전환 상태 관리
  showQuoteForm = true; // 견적 생성 폼 표시 여부
  showLineItemForm = false; // 견적 행아이템 폼 표시 여부
  createdQuoteId; // 생성된 견적 ID

  // 고객담당자 생성 모달 참조
  contactModalRef;

  // Application 의뢰 여부 체크박스
  appReqYn = false;

  // 기회로부터 불러온 디폴트 변수
  endUser = ""; // END USER ID
  epc = ""; // EPC ID
  project = ""; // 프로젝트 ID
  package = ""; // 패키지 ID
  equipmentType = ""; // 장치구분
  accountId = ""; // 거래처 ID
  accountName = ""; // 거래처 이름 (견적 이름 생성용)
  recordTypeName = ""; // 기회 레코드 유형
  appManId = ""; // 어플리케이션 담당자 ID
  projectAppOwnerNames = []; // 프로젝트에 매핑된 어플리케이션 담당자 이름 목록
  allApplicationTeamOptions = []; // 전체 Application 팀 사용자 옵션 (필터 전)

  //날짜 변수
  today = new Date().toISOString().split("T")[0]; // 오늘 날짜 (YYYY-MM-DD 형식)
  tomorrow = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString().split("T")[0]; // 내일 날짜 (오늘 + 1일, YYYY-MM-DD 형식)

  // 견적 입력값들
  quoteReceivedDate = this.today; // 견적접수일자
  requestedDueDate = this.tomorrow; // 요청납기일자
  adjustedDueDate = this.tomorrow; // 조정납기일자
  specificationSubmissionDate = this.today; // 명세제출일자
  accountContactOwner = ""; // 고객담당자
  baseCurrencyUnit = "KRW"; // 화폐단위 - 디폴트: 원(KRW)
  expireTerm = ""; // 만료일자_1 (숫자)
  expireTermUnit = "MM"; // 만료일자_2 (선택 목록) - 디폴트: 월(Month)
  delivStatus = "1"; // 납품조건_1 (선택 목록) - 디폴트: 발주후
  delivTerm = ""; // 납품조건_2 (숫자)
  delivTermUnit = "MM"; // 납품조건_3 (선택 목록) - 디폴트: 월(Month)
  deliveryAddress = "귀사지정장소"; // 납품장소
  endUserRegion = ""; // 사용처 관할지
  language = "KOR"; // 언어 - 디폴트: 한국어(KOR)
  internalRemarks = ""; // 비고(내부)
  externalRemarks = ""; // 비고(출력)
  requestType = ""; // 의뢰구분
  payCondition = ""; // 결제조건
  title = ""; // 견적 요약약 (Title__c)
  accountObjectInfo = {}; // 거래처 객체 정보

  equipmentTypeOptions = []; // 장치구분 선택목록 옵션
  languageOptions = []; // 언어 선택목록 옵션
  currencyOptions = []; // 화폐단위 선택목록 옵션
  requestTypeOptions = []; // 의뢰구분 선택목록 옵션
  delivStatusOptions = []; // 납품조건_1 선택목록 옵션
  delivTermUnitOptions = []; // 납품조건_3 선택목록 옵션
  expireTermUnitOptions = []; // 만료일자_2 선택목록 옵션
  applicationTeamOptions = []; // Application 팀 사용자 선택목록 옵션
  payConditionOptions = []; // 결제조건 선택목록 옵션
  endUserRegionOptions = []; // 사용처 관할지 옵션 (라벨 매핑용)

  opportunityObjectInfo; // Opportunity 객체 정보
  quoteObjectInfo; // Quote 객체 정보

  // 패키지 필터 게터 (프로젝트 선택 시 필터링)
  get packageFilter() {
    console.log("packageFilter", this.project);
    if (!this.project) return null;
    return {
      criteria: [
        {
          fieldPath: "Project__c",
          operator: "eq",
          value: this.project
        }
      ]
    };
  }

  // 고객담당자 필터 게터 (거래처 선택 시 필터링)
  get contactFilter() {
    console.log("contactFilter", this.accountId);
    if (!this.accountId) return null;
    return {
      criteria: [
        {
          fieldPath: "AccountId",
          operator: "eq",
          value: this.accountId
        }
      ]
    };
  }

  /**
   * 사용처 관할지 라벨 게터
   */
  get endUserRegionLabel() {
    if (!this.endUserRegion) {
      return "";
    }
    const matched = this.endUserRegionOptions.find((option) => option.value === this.endUserRegion);
    return matched ? matched.label : this.endUserRegion;
  }
  /**
   * recordId 가져오기 - 매번 새로운 recordId를 받아오도록 수정
   */
  @wire(CurrentPageReference)
  getStateParameters(currentPageReference) {
    if (currentPageReference) {
      const newRecordId = currentPageReference.state?.c__recordId;

      // recordId가 변경된 경우에만 새로고침
      if (newRecordId && newRecordId !== this.recordId) {
        console.log("새로운 recordId 감지, 전체 데이터 새로고침:", newRecordId);
        this.recordId = newRecordId; // 먼저 recordId를 설정한 다음 refreshAllData 호출
        this.refreshAllData(); // refreshAllData 내부에서 loadOpportunityData 호출됨

        console.log("받은 recordId:", this.recordId);
        console.log("currentPageReference.state === ", currentPageReference.state);
        console.log("currentPageReference.state.c__recordId === ", currentPageReference.state.c__recordId);
      }
    }
  }

  /**
   * Opportunity 객체 정보 가져오기 (Picklist 값 가져오기 위해 필요)
   */
  @wire(getObjectInfo, { objectApiName: OPPORTUNITY_OBJECT })
  wiredOpportunityObjectInfo({ error, data }) {
    if (data) {
      this.opportunityObjectInfo = data;
      console.log("Opportunity 객체 정보 로드 성공:", data);
    } else if (error) {
      console.error("Opportunity 객체 정보 로드 실패:", error);
    }
  }

  /**
   * Quote 객체 정보 가져오기 (Picklist 값 가져오기 위해 필요)
   */
  @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
  wiredQuoteObjectInfo({ error, data }) {
    if (data) {
      this.quoteObjectInfo = data;
      console.log("Quote 객체 정보 로드 성공:", data);
    } else if (error) {
      console.error("Quote 객체 정보 로드 실패:", error);
    }
  }

  @wire(getObjectInfo, { objectApiName: ACCOUNT_OBJECT })
  wiredAccountObjectInfo({ error, data }) {
    if (data) {
      this.accountObjectInfo = data;
      console.log("Account 객체 정보 로드 성공:", data);
    } else if (error) {
      console.error("Account 객체 정보 로드 실패:", error);
    }
  }

  /**
   * Equipment_Type__c 필드의 Picklist 값들 가져오기
   */
  @wire(getPicklistValues, {
    recordTypeId: "$opportunityObjectInfo.defaultRecordTypeId",
    fieldApiName: EQUIPMENT_TYPE_FIELD
  })
  wiredEquipmentTypePicklist({ error, data }) {
    if (data) {
      console.log("장치구분 Picklist 값 로드 성공:", data);
      // Picklist 값들을 Combobox 옵션 형태로 변환
      this.equipmentTypeOptions = [
        { label: this.label.defaultOption, value: "" }, // 기본 옵션 추가
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("장치구분 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Langauge__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: LANGUAGE_FIELD
  })
  wiredLanguagePicklist({ error, data }) {
    if (data) {
      console.log("언어 Picklist 값 로드 성공:", data);
      this.languageOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("언어 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Currency__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: BASE_CURRENCY_UNIT_FIELD
  })
  wiredBaseCurrencyUnitPicklist({ error, data }) {
    if (data) {
      console.log("화폐단위 Picklist 값 로드 성공:", data);
      this.currencyOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("화폐단위 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Est_Type__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: REQUEST_TYPE_FIELD
  })
  wiredRequestTypePicklist({ error, data }) {
    if (data) {
      console.log("의뢰구분 Picklist 값 로드 성공:", data);
      this.requestTypeOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("의뢰구분 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Use_Cust_Qrc_Div__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$accountObjectInfo.defaultRecordTypeId",
    fieldApiName: END_USER_REGION_FIELD
  })
  wiredEndUserRegionPicklist({ error, data }) {
    if (data) {
      console.log("사용처 관할지 Picklist 값 로드 성공:", data);
      this.endUserRegionOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("사용처 관할지 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**
   * END USER 레코드 정보 가져오기 (선택 변경 시 사용처 관할지 동기화)
   */
  @wire(getRecord, {
    recordId: "$endUser",
    fields: [END_USER_REGION_FIELD]
  })
  wiredEndUserRecord({ error, data }) {
    if (data) {
      this.endUserRegion = data.fields?.Use_Cust_Qrc_Div__c?.value || "";
      console.log("END USER 사용처관할지 동기화:", this.endUserRegion);
    } else if (error) {
      console.error("END USER 정보 로드 실패:", error);
    }
  }

  /**Deliv_Status__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: DELIV_STATUS_FIELD
  })
  wiredDelivStatusPicklist({ error, data }) {
    if (data) {
      console.log("납품조건_1 Picklist 값 로드 성공:", data);
      this.delivStatusOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("납품조건_1 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Deliv_Term_Unit__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: DELIV_TERM_UNIT_FIELD
  })
  wiredDelivTermUnitPicklist({ error, data }) {
    if (data) {
      console.log("납품조건_3 Picklist 값 로드 성공:", data);
      this.delivTermUnitOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("납품조건_3 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Expire_Term_Unit__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: EXPIRE_TERM_UNIT_FIELD
  })
  wiredExpireTermUnitPicklist({ error, data }) {
    if (data) {
      console.log("만료일자_2 Picklist 값 로드 성공:", data);
      this.expireTermUnitOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("만료일자_2 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**Payment_Condition__c 필드의 Picklist 값들 가져오기 */
  @wire(getPicklistValues, {
    recordTypeId: "$quoteObjectInfo.defaultRecordTypeId",
    fieldApiName: PAY_CONDITION_FIELD
  })
  wiredPayConditionPicklist({ error, data }) {
    if (data) {
      console.log("결제조건 Picklist 값 로드 성공:", data);
      this.payConditionOptions = [
        { label: this.label.defaultOption, value: "" },
        ...data.values.map((item) => ({
          label: item.label,
          value: item.value
        }))
      ];
    } else if (error) {
      console.error("결제조건 Picklist 값 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**
   * 기회 데이터를 imperative 방식으로 로드
   */
  async loadOpportunityData() {
    if (!this.recordId) {
      console.log("recordId가 없어서 기회 데이터를 로드할 수 없습니다.");
      return;
    }

    try {
      console.log("기회 데이터 로드 시작:", this.recordId);
      const data = await getOpportunityData({ opportunityId: this.recordId });

      if (data && data.length > 0) {
        console.log("기회 데이터 로드 성공:", data);
        // 배열의 첫 번째 기회 데이터에서 필요한 필드들 추출
        const opp = data[0];
        this.endUser = opp.Use_Cust__c || ""; // END USER ID (Use_Cust__c 필드 사용)
        this.epc = opp.EPC__c || ""; // EPC ID (EPC__c 필드 사용)
        this.project = opp.Project__c || ""; // 프로젝트 ID
        this.package = opp.Package__c || ""; // 패키지 ID
        this.equipmentType = opp.Equipment_Type__c || ""; // 패키지의 장치구분을 우선으로, 없으면 기회의 장치구분
        this.accountId = opp.AccountId || ""; // 거래처 ID 설정
        this.accountName = opp.Account?.Name || ""; // 거래처 이름 설정 (견적 이름 생성용)
        this.ownerId = opp.OwnerId || ""; // 영업담당자 ID 설정
        this.recordTypeName = opp.RecordType?.Name || ""; // 레코드 유형 설정
        this.endUserRegion = opp.Use_Cust__r?.Use_Cust_Qrc_Div__c || ""; // END USER 사용처관할지(라벨)
        this.setProjectApplicationOwners(opp.Project__r?.Application_Owners__c || "");

        console.log("기회 레코드 유형:", this.recordTypeName);
        console.log("설정된 디폴트값 - 장치구분:", this.equipmentType, "사용처관할지:", this.endUserRegion);
        console.log("프로젝트 설정됨:", this.project);
      }
    } catch (error) {
      console.error("기회 데이터 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  /**
   * Application 팀 사용자 목록 가져오기
   */
  @wire(getApplicationTeamUsers)
  wiredApplicationTeamUsers({ error, data }) {
    if (data) {
      console.log("Application 팀 사용자 목록 로드 성공:", data);
      // 사용자 목록을 Combobox 옵션 형태로 변환
      const options = [
        { label: this.label.defaultOption, value: "" }, // 기본 옵션 추가
        ...data.map((user) => ({
          label: user.Name,
          value: user.Id
        }))
      ];
      this.allApplicationTeamOptions = options;
      this.updateApplicationTeamOptions();
      console.log("Application 팀 사용자 옵션:", this.applicationTeamOptions);
    } else if (error) {
      console.error("Application 팀 사용자 목록 로드 실패:", error);
      this.showToast("오류", "관리자에게 문의하세요. " + JSON.stringify(error), "error");
    }
  }

  connectedCallback() {
    // 컴포넌트가 로드될 때마다 견적 생성 화면만 표시하도록 초기화
    this.showQuoteForm = true;
    this.showLineItemForm = false;
    this.createdQuoteId = null;

    // 모든 입력 필드 초기화
    this.resetFormFields();

    console.log("컴포넌트 연결됨 - 화면 초기화 완료");
  }

  /**
   * 전체 데이터 새로고침 메서드
   * URL 파라미터가 변경될 때 호출되어 모든 데이터를 새로 로드
   */
  refreshAllData() {
    console.log("전체 데이터 새로고침 시작");

    // 화면을 견적 생성 폼으로 초기화
    this.showQuoteForm = true;
    this.showLineItemForm = false;
    this.createdQuoteId = null;

    // 모든 입력 필드 초기화
    this.resetFormFields();

    // 기회 데이터 다시 로드 (recordId가 있을 때만)
    if (this.recordId) {
      console.log("기회 데이터 다시 로드:", this.recordId);
      // imperative 방식으로 기회 데이터 로드
      this.loadOpportunityData();
    }

    console.log("전체 데이터 새로고침 완료");
  }

  disconnectedCallback() {}

  /**
   * 거래처 Record Picker 변경 이벤트 처리
   * @param {Event} event - Record Picker 변경 이벤트
   */
  handleAccountChange(event) {
    this.accountId = event.detail.recordId;
    console.log("거래처 변경:", this.accountId);

    // 거래처가 변경되면 고객담당자 선택 초기화 (필터가 변경되므로)
    this.accountContactOwner = "";
  }

  /**
   * 영업담당자 Record Picker 변경 이벤트 처리
   * @param {Event} event - Record Picker 변경 이벤트
   */
  handleOwnerChange(event) {
    this.ownerId = event.detail.recordId;
    console.log("영업담당자 변경:", this.ownerId);
  }

  /**변경
   * END USER Record Picker 변경 이벤트 처리
   * @param {Event} event - Record Picker 변경 이벤트
   */
  handleEndUserChange(event) {
    this.endUser = event.detail.recordId || "";
    console.log("END USER 변경:", this.endUser);

    if (!this.endUser) {
      this.endUserRegion = "";
      console.log("END USER가 제거되어 사용처 관할지를 초기화했습니다.");
    }
  }

  /**
   * EPC Record Picker 변경 이벤트 처리
   * @param {Event} event - Record Picker 변경 이벤트
   */
  handleEpcChange(event) {
    this.epc = event.detail.recordId;
    console.log("EPC 변경:", this.epc);
  }

  /**
   * 프로젝트 Record Picker 변경 이벤트 처리
   * @param {Event} event - Record Picker 변경 이벤트
   */
  handleProjectChange(event) {
    this.project = event.detail.recordId;
    console.log("프로젝트 변경:", this.project);

    // 패키지 선택 초기화 (게터가 자동으로 필터를 업데이트함)
    this.package = "";
    this.setProjectApplicationOwners("");
  }

  /**
   * 패키지 Record Picker 변경 이벤트 처리
   * @param {Event} event - Record Picker 변경 이벤트
   */
  handlePackageChange(event) {
    this.package = event.detail.recordId;
    console.log("패키지 변경:", this.package);
  }

  /**
   * 어플리케이션 담당자 Combobox 변경 이벤트 처리
   * @param {Event} event - Combobox 변경 이벤트
   */
  handleAppManChange(event) {
    this.appManId = event.detail.value;
    console.log("어플리케이션 담당자 변경:", this.appManId);
  }

  /**
   * 장치구분 Combobox 변경 이벤트 처리
   * @param {Event} event - Combobox 변경 이벤트
   */
  handleEquipmentTypeChange(event) {
    this.equipmentType = event.detail.value;
    console.log("장치구분 변경:", this.equipmentType);
  }

  /**
   * 견적접수일자 변경 이벤트 처리
   */
  handleQuoteReceivedDateChange(event) {
    this.quoteReceivedDate = event.detail.value;
    console.log("견적접수일자 변경:", this.quoteReceivedDate);
  }

  /**
   * 요청납기일자 변경 이벤트 처리
   */
  handleRequestedDueDateChange(event) {
    this.requestedDueDate = event.detail.value;
    console.log("요청납기일자 변경:", this.requestedDueDate);
  }

  /**
   * 조정납기일자 변경 이벤트 처리
   */
  handleAdjustedDueDateChange(event) {
    this.adjustedDueDate = event.detail.value;
    console.log("조정납기일자 변경:", this.adjustedDueDate);
  }

  /**
   * 명세제출일자 변경 이벤트 처리
   */
  handleSpecificationSubmissionDateChange(event) {
    this.specificationSubmissionDate = event.detail.value;
    console.log("명세제출일자 변경:", this.specificationSubmissionDate);
  }

  /**
   * 결제조건 변경 이벤트 처리
   */
  handlePayConditionChange(event) {
    this.payCondition = event.detail.value;
    console.log("결제조건 변경:", this.payCondition);
  }

  /**
   * 고객담당자 변경 이벤트 처리
   */
  handleAccountContactOwnerChange(event) {
    this.accountContactOwner = event.detail.recordId;
    console.log("고객담당자 변경:", this.accountContactOwner);
  }

  /**
   * 화폐단위 변경 이벤트 처리
   */
  handleBaseCurrencyUnitChange(event) {
    this.baseCurrencyUnit = event.detail.value;
    console.log("화폐단위 변경:", this.baseCurrencyUnit);
  }

  /**
   * 만료일자_1 변경 이벤트 처리
   */
  handleExpireTermChange(event) {
    this.expireTerm = event.detail.value;
    console.log("만료일자_1 변경:", this.expireTerm);
  }

  /**
   * 만료일자_2 변경 이벤트 처리
   */
  handleExpireTermUnitChange(event) {
    this.expireTermUnit = event.detail.value;
    console.log("만료일자_2 변경:", this.expireTermUnit);
  }

  /**
   * 납품조건_1 변경 이벤트 처리
   */
  handleDelivStatusChange(event) {
    this.delivStatus = event.detail.value;
    console.log("납품조건_1 변경:", this.delivStatus);
  }

  /**
   * 납품조건_2 변경 이벤트 처리
   */
  handleDelivTermChange(event) {
    this.delivTerm = event.detail.value;
    console.log("납품조건_2 변경:", this.delivTerm);
  }

  /**
   * 납품조건_3 변경 이벤트 처리
   */
  handleDelivTermUnitChange(event) {
    this.delivTermUnit = event.detail.value;
    console.log("납품조건_3 변경:", this.delivTermUnit);
  }

  /**
   * 납품장소 변경 이벤트 처리
   */
  handleDeliveryAddressChange(event) {
    this.deliveryAddress = event.detail.value;
    console.log("납품장소 변경:", this.deliveryAddress);
  }

  /**
   * 언어 변경 이벤트 처리
   */
  handleLanguageChange(event) {
    this.language = event.detail.value;
    console.log("언어 변경:", this.language);
  }

  /**
   * 비고(내부) 변경 이벤트 처리
   */
  handleInternalRemarksChange(event) {
    this.internalRemarks = event.detail.value;
    console.log("비고(내부) 변경:", this.internalRemarks);
  }

  /**
   * 비고(출력) 변경 이벤트 처리
   */
  handleExternalRemarksChange(event) {
    this.externalRemarks = event.detail.value;
    console.log("비고(출력) 변경:", this.externalRemarks);
  }

  /**
   * 견적 요약 변경 이벤트 처리
   */
  handleTitleChange(event) {
    this.title = event.detail.value;
    console.log("견적 요약 변경:", this.title);
  }

  /**
   * Application 의뢰 여부 체크박스 변경 이벤트 처리
   */
  handleAppReqYnChange(event) {
    this.appReqYn = event.detail.checked;
    console.log("Application 의뢰 여부 변경:", this.appReqYn);

    // 체크 해제 시 값 초기화
    if (!this.appReqYn) {
      this.requestType = "";
      this.appManId = "";
      console.log("Application 의뢰 여부 체크 해제 - 값 초기화");
    }
  }

  /**
   * 의뢰구분 변경 이벤트 처리
   */
  handleRequestTypeChange(event) {
    this.requestType = event.detail.value;
    console.log("의뢰구분 변경:", this.requestType);
  }

  /**
   * 고객담당자 생성 모달 열기
   */
  openCreateContactModal() {
    const modal = this.template.querySelector("c-create-contact-modal");
    if (modal) {
      // 현재 선택된 거래처 ID를 모달에 전달
      modal.openModal(this.accountId);
    }
  }

  /**
   * 연락처 생성 완료 이벤트 처리
   */
  handleContactCreated(event) {
    const contactId = event.detail.contactId;
    this.accountContactOwner = contactId;
    console.log("새 연락처 생성 완료:", contactId);
  }

  /**
   * 견적 생성 버튼 클릭 시 견적 레코드 생성
   */
  async handleSave() {
    try {
      this.isLoading = true;

      // 필수 필드 검증
      if (!this.recordId) {
        this.showToast("오류", "기회 ID가 없습니다.", "error");
        this.isLoading = false;
        return;
      }

      if (!this.accountId) {
        this.showToast("오류", "거래처를 선택해주세요.", "error");
        this.isLoading = false;
        return;
      }

      if (!this.ownerId) {
        this.showToast("오류", "영업담당자를 선택해주세요.", "error");
        this.isLoading = false;
        return;
      }

      if (!this.baseCurrencyUnit) {
        this.showToast("오류", "화폐단위를 선택해주세요.", "error");
        this.isLoading = false;
        return;
      }

      // 언어 필수 검증
      if (!this.language) {
        this.showToast("오류", "언어를 선택해주세요.", "error");
        this.isLoading = false;
        return;
      }

      // 견적유효기간 필수 검증 (expireTermUnit은 기본값 "MM"이 있으므로 expireTerm만 확인)
      const expireTermValue = String(this.expireTerm || "").trim();
      if (!expireTermValue || isNaN(expireTermValue) || Number(expireTermValue) <= 0) {
        this.showToast("오류", "견적유효기간을 입력해주세요.", "error");
        this.isLoading = false;
        return;
      }

      // 납품기일 필수 검증 (delivStatus와 delivTermUnit은 기본값이 있으므로 delivTerm만 확인)
      const delivTermValue = String(this.delivTerm || "").trim();
      if (!delivTermValue || isNaN(delivTermValue) || Number(delivTermValue) <= 0) {
        this.showToast("오류", "납품기일을 입력해주세요.", "error");
        this.isLoading = false;
        return;
      }

      // Application 의뢰 여부가 체크되어 있으면 의뢰구분과 어플리케이션 담당자 필수 검증
      if (this.appReqYn) {
        if (!this.requestType) {
          this.showToast("오류", "의뢰구분을 선택해주세요.", "error");
          this.isLoading = false;
          return;
        }
        if (!this.appManId) {
          this.showToast("오류", "어플리케이션 담당자를 선택해주세요.", "error");
          this.isLoading = false;
          return;
        }
      }

      // 견적 데이터 구성
      const quoteData = {};

      // 필수 필드
      quoteData.opportunityId = this.recordId;
      quoteData.ownerId = this.ownerId;

      if (this.quoteReceivedDate) {
        quoteData.quoteReceivedDate = this.quoteReceivedDate;
        console.log("견적접수일자:", this.quoteReceivedDate);
      }
      if (this.requestedDueDate) {
        quoteData.requestedDueDate = this.requestedDueDate;
        console.log("요청납기일자:", this.requestedDueDate);
      }
      if (this.adjustedDueDate) {
        quoteData.adjustedDueDate = this.adjustedDueDate;
        console.log("조정납기일자:", this.adjustedDueDate);
      }
      if (this.specificationSubmissionDate) {
        quoteData.specificationSubmissionDate = this.specificationSubmissionDate;
        console.log("명세제출일자:", this.specificationSubmissionDate);
      }
      if (this.endUser) quoteData.endUser = this.endUser;
      if (this.epc) quoteData.epc = this.epc;
      if (this.project) quoteData.project = this.project;
      if (this.package) quoteData.package = this.package;
      if (this.appManId) quoteData.appManId = this.appManId;

      // 거래처 이름 추가 (견적 이름 생성용)
      if (this.accountName) quoteData.accountName = this.accountName;

      if (this.accountContactOwner) quoteData.accountContactOwner = this.accountContactOwner;
      if (this.equipmentType) quoteData.equipmentType = this.equipmentType;
      if (this.requestType) quoteData.requestType = this.requestType;
      if (this.quoteProgressStatus) quoteData.quoteProgressStatus = this.quoteProgressStatus;
      if (this.baseCurrencyUnit) quoteData.baseCurrencyUnit = this.baseCurrencyUnit;
      if (this.language) quoteData.language = this.language;
      if (this.payCondition) quoteData.payCondition = this.payCondition;
      if (this.expireTerm) quoteData.expireTerm = this.expireTerm;
      if (this.expireTermUnit) quoteData.expireTermUnit = this.expireTermUnit;
      if (this.delivStatus) quoteData.delivStatus = this.delivStatus;
      if (this.delivTerm) quoteData.delivTerm = this.delivTerm;
      if (this.delivTermUnit) quoteData.delivTermUnit = this.delivTermUnit;
      if (this.deliveryAddress) quoteData.deliveryAddress = this.deliveryAddress;
      if (this.internalRemarks) quoteData.internalRemarks = this.internalRemarks;
      if (this.externalRemarks) quoteData.externalRemarks = this.externalRemarks;
      if (this.title) quoteData.title = this.title;
      if (this.appReqYn !== undefined) quoteData.appReqYn = this.appReqYn;

      console.log("Quote Data:", JSON.parse(JSON.stringify(quoteData)));

      // 견적 레코드 생성
      const quoteId = await createQuote({ quoteData: quoteData });

      this.showToast("성공", `견적이 성공적으로 생성되었습니다. (ID: ${quoteId})`, "success");

      // 생성된 견적 ID 저장
      this.createdQuoteId = quoteId;

      // 레코드 유형에 따른 화면 전환 로직
      console.log("기회 레코드 유형:", this.recordTypeName);

      if (this.recordTypeName === "First Fit") {
        // New 레코드 유형: 견적 생성 후 견적 상세 페이지로 이동
        console.log("New 레코드 유형 - 견적 상세 페이지로 이동");
        window.location.href = `/lightning/r/Quote/${quoteId}/view`;
      } else {
        // AM_Market 또는 기타 레코드 유형: 견적 행아이템 화면으로 전환
        console.log("AM_Market 또는 기타 레코드 유형 - 견적 행아이템 화면으로 전환");
        this.showQuoteForm = false;
        this.showLineItemForm = true;
      }
    } catch (error) {
      console.error("견적 생성 중 오류:", error);
      this.showToast("오류", "견적 생성 중 오류가 발생했습니다: " + error.body?.message || error.message, "error");
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 페이지 닫기 처리 - 탭 닫기
   */
  handleClose() {
    // 모든 필드 초기화 (화면에 남아있는 값 제거)
    this.resetFormFields();
    this.accountContactOwner = "";

    // 상태 변경이 반영되도록 강제 업데이트
    // this.showQuoteForm = false;
    // this.showLineItemForm = false;
    // this.createdQuoteId = null;

    // 페이지 이동
    setTimeout(() => {
      if (this.recordId) {
        window.location.href = `/lightning/r/Opportunity/${this.recordId}/view`;
      }
    }, 500);
  }

  /**
   * 견적 행아이템 컴포넌트에서 닫기 이벤트 처리
   * 견적 생성 폼을 다시 표시
   */
  handleLineItemClose() {
    // 견적 생성 폼을 다시 표시하고 견적 행아이템 폼을 숨김
    console.log("handleLineItemClose 호출");
    this.showQuoteForm = true;
    this.showLineItemForm = false;
    this.createdQuoteId = null; // 생성된 견적 ID 초기화
  }

  /**
   * 폼 필드 초기화 메서드
   * 모든 입력 필드를 기본값으로 리셋
   */
  resetFormFields() {
    // 기회로부터 불러온 디폴트 변수 초기화
    this.endUser = "";
    this.epc = "";
    this.project = "";
    this.package = "";
    this.equipmentType = "";
    this.accountId = "";
    this.accountName = "";
    this.ownerId = "";
    this.recordTypeName = "";
    this.appManId = "";
    this.accountContactOwner = "";
    this.projectAppOwnerNames = [];

    // 견적 입력값들 초기화
    this.quoteReceivedDate = this.today;
    this.requestedDueDate = this.tomorrow;
    this.adjustedDueDate = this.tomorrow;
    this.specificationSubmissionDate = this.today;
    this.baseCurrencyUnit = "KRW"; // 디폴트: 원(KRW)
    this.expireTerm = "";
    this.expireTermUnit = "MM"; // 디폴트: 월(Month)
    this.delivStatus = "1"; // 디폴트: 발주후
    this.delivTerm = "";
    this.delivTermUnit = "MM"; // 디폴트: 월(Month)
    this.deliveryAddress = "귀사지정장소";
    this.endUserRegion = "";
    this.language = "KOR";
    this.internalRemarks = "";
    this.externalRemarks = "";
    this.requestType = "";
    this.title = "";
    this.appReqYn = false;

    // Record Picker 컴포넌트들의 clearSelection() 호출
    this.clearRecordPickers();

    console.log("폼 필드 초기화 완료");
    this.updateApplicationTeamOptions();
  }

  /**
   * 모든 Record Picker 컴포넌트의 선택을 초기화
   * lwc:ref를 사용하여 this.refs로 참조
   */
  clearRecordPickers() {
    // DOM이 업데이트된 후 실행
    Promise.resolve().then(() => {
      // Record Picker 컴포넌트들을 lwc:ref로 참조하여 clearSelection() 호출
      const recordPickerRefs = ["accountPicker", "ownerPicker", "endUserPicker", "epcPicker", "accountContactOwnerPicker", "projectPicker", "packagePicker"];

      recordPickerRefs.forEach((refName) => {
        const picker = this.refs[refName];
        if (picker) {
          try {
            picker.clearSelection();
            console.log(`Record Picker 초기화: ${refName}`);
          } catch (error) {
            console.warn(`Record Picker 초기화 실패 (${refName}):`, error);
          }
        } else {
          console.warn(`Record Picker를 찾을 수 없음: ${refName}`);
        }
      });
    });
  }

  /**
   * 프로젝트 Application_Owners__c 값을 파싱하여 이름 배열로 저장
   * @param {string} rawOwners - ;로 구분된 이름 문자열
   */
  setProjectApplicationOwners(rawOwners) {
    this.projectAppOwnerNames = this.parseProjectApplicationOwners(rawOwners);
    this.updateApplicationTeamOptions();
  }

  /**
   * Application_Owners__c 문자열을 배열로 변환
   * @param {string} rawOwners
   * @returns {string[]}
   */
  parseProjectApplicationOwners(rawOwners) {
    if (!rawOwners) return [];
    return rawOwners
      .split(/[,;\n]+/)
      .map((name) => name.trim())
      .filter((name) => !!name);
  }

  /**
   * 프로젝트 매핑 정보를 기반으로 Application 팀 사용자 옵션을 필터링
   * 매핑된 이름이 없거나 일치하는 사용자가 없으면 전체 목록을 반환
   */
  updateApplicationTeamOptions() {
    this.applicationTeamOptions = this.getFilteredApplicationTeamOptions();
  }

  /**
   * 필터링된 Application 팀 사용자 옵션 계산
   * @returns {Array<{label: string, value: string}>}
   */
  getFilteredApplicationTeamOptions() {
    if (!this.allApplicationTeamOptions.length) {
      return [];
    }

    if (!this.projectAppOwnerNames.length) {
      return this.allApplicationTeamOptions;
    }

    const allowedNames = new Set(this.projectAppOwnerNames.map((name) => name.toLowerCase()));
    const [defaultOption, ...restOptions] = this.allApplicationTeamOptions;
    const filtered = [
      defaultOption,
      ...restOptions.filter((option) => {
        if (!option?.label) return false;
        return allowedNames.has(option.label.trim().toLowerCase());
      })
    ];

    if (filtered.length > 1) {
      return filtered;
    }

    return this.allApplicationTeamOptions;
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