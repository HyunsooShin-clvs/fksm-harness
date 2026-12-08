import { LightningElement, api, wire } from "lwc";
import { NavigationMixin, CurrentPageReference } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";

import { getRecord, getFieldValue } from "lightning/uiRecordApi";
import { getPicklistValues, getObjectInfo } from "lightning/uiObjectInfoApi";

import getItemSearch from '@salesforce/apex/Ctr_ItemVerify.getItemSearch';
import refreshAccessToken from '@salesforce/apex/Ctr_GetAccessToken.refreshAccessTokenViaLwc';
import createRecord from "@salesforce/apex/Lwc_Case.createRecord";
import createTempFileUploadRecord from '@salesforce/apex/Ctr_FileManager.createTempFileUploadRecord';
import updateFileName       from '@salesforce/apex/Ctr_FileManager.updateFileName';
import linkFileUploadRecord        from '@salesforce/apex/Ctr_FileManager.linkFileUploadRecord';
import deleteTempFileUploadRecord  from '@salesforce/apex/Ctr_FileManager.deleteTempFileUploadRecord';

import userId from "@salesforce/user/Id";
import USER_NAME_FIELD from "@salesforce/schema/User.Name";
import USER_DEPARTMENT_FIELD from "@salesforce/schema/User.Department__c";

import OP_SEQ_NO_FIELD from "@salesforce/schema/OrderProduct__c.So_Seq__c";
import OP_NO_FIELD from "@salesforce/schema/OrderProduct__c.So_No__c";
import OP_DN_DT_FIELD from "@salesforce/schema/OrderProduct__c.Dn_Dt__c";
import OP_USE_CUST_FIELD    from "@salesforce/schema/OrderProduct__c.Use_Cust__c";
import OP_ACCOUNT_FIELD     from "@salesforce/schema/OrderProduct__c.Account__c";
import OP_SALES_DUTY_FIELD  from "@salesforce/schema/OrderProduct__c.Sale_Duty__c";
import OP_ITEM_CD_FIELD     from "@salesforce/schema/OrderProduct__c.Item_Cd__c";
import OP_ER_JOB_NO_FIELD   from "@salesforce/schema/OrderProduct__c.Er_Job_No__c";
import OP_EQUIP_CD_FIELD     from "@salesforce/schema/OrderProduct__c.EquipItem_Cd__c";
import OP_SALE_ITEM_GROUP_FIELD from "@salesforce/schema/OrderProduct__c.F_Sales_Item_Group__c"

import ACCOUNT_OWNER_FIELD from "@salesforce/schema/Account.OwnerId";
import ACCOUNT_USE_CUST_QRC_DIV_FIELD from "@salesforce/schema/Account.Use_Cust_Qrc_Div__c";
import ASSET_ACCOUNT_FIELD from "@salesforce/schema/Asset.AccountId";

import CASE_OBJECT from "@salesforce/schema/Case";
import CASE_REMARK_OBJECT from "@salesforce/schema/Case_Remark__c";

import REQUEST_TYPE_FIELD from "@salesforce/schema/Case.Req_Type__c";
import TOXICITY_FIELD from "@salesforce/schema/Case.Toxidade_Yn__c";
import CUSTOMER_SPARE_SEAL_FIELD from "@salesforce/schema/Case.Inventory_Yn__c";
import REPORT_REISSUE_FIELD from "@salesforce/schema/Case.Report_Yn2__c";
import REPAIR_RETURN_FIELD from "@salesforce/schema/Case.Repair_Return_Yn__c";
import PHOTO_REQUIRED_FIELD from "@salesforce/schema/Case.Photo_Yn__c";
import AS_STATUS_FIELD from "@salesforce/schema/Case.Sale_Status__c";
import USAGE_PERIOD_FIELD from "@salesforce/schema/Case.Use_Dt__c";
import COMPLAINT_CATEGORY_FIELD from "@salesforce/schema/Case.Claim_Type__c";
import COMPLAINT_SOURCE_FIELD from "@salesforce/schema/Case.Claim_Rcpt_From__c";
import COMPLAINT_TIMING_FIELD from "@salesforce/schema/Case.Claim_Issue_Time__c";
import COMPLAINT_SEVERITY_FIELD from "@salesforce/schema/Case.Claim_Serious_Degree__c";
import VISIT_REQUIRED_FIELD from "@salesforce/schema/Case.Cust_Visit_Req__c";
import PERSONNEL_TYPE_FIELD from "@salesforce/schema/Case.Office_Job_Yn__c";
import TRIP_TYPE_FIELD from "@salesforce/schema/Case.Trip_Type__c";
import COST_SETTLEMENT_FIELD from "@salesforce/schema/Case.Charge_Yn__c";
import REQUALIFICATION_TEST_FIELD from "@salesforce/schema/Case.Requalification_Test_Yn__c";
import WARRANTY_ELIGIBLE_FIELD from "@salesforce/schema/Case.Warranty_Flag__c";
import INDUSTRY_ITEM_FIELD from "@salesforce/schema/Case.Sale_Item_Group__c";
import ANALYSIS_DEPT_CD_FIELD from "@salesforce/schema/Case.Analysys_Dept_Cd2__c";
import ITEM_FIELD from "@salesforce/schema/Case.Item__c";
import ANALYSISREQUIREDYN_FIELD from "@salesforce/schema/Case.AnalysisRequiredYn__c";

export default class CreateCase extends NavigationMixin(LightningElement) {

  @api recordId;
  myRecordId;
  _isCreatingFileRecord = false;
  uploadedFiles = [];
  _allTempFileUploadIds = [];

  acceptedFormats = [
      '.pdf',
      '.doc', '.docx',
      '.xls', '.xlsx',
      '.ppt', '.pptx',
      '.jpg', '.jpeg', '.png', '.gif', '.svg', '.webp',
      '.mp4', '.mov',
      '.zip', '.txt', '.csv', '.dwg'
  ];


  _prefillData;

  @api
  set prefillData(data) {
    if (!data) return;
    this._prefillData = data;
    const raw = data.caseRecord ?? {};
    const { Id, Repair_Req_No__c, attributes, ...caseFields } = raw; // eslint-disable-line no-unused-vars
    this.formData = {
      ...this.formData,
      ...caseFields,
      CopyCRMCustClaimId__c: Id ?? null,
      Repair_Req_No__c: null,
      Item_Cd__c: '',
      Item_Name__c: '',
      Sale_Item_Group__c: '',
    };
    this.itemReqPickerValue = raw.OwnerId ?? null;
    this.salesMgrPickerValue = raw.Sales_Mgr__c ?? null;
    if (raw.SalesManager__c) this.salesManagerId = raw.SalesManager__c;
    if (raw.Use_Cust__c) this._selectedUseCustId = raw.Use_Cust__c;
    const remarks = data.remarks ?? [];
    this.remarkData = remarks.map((r, i) => ({
      ...r,
      id: `remark-prefill-${i}`,
      sfId: null,
    }));
  }

  get prefillData() {
    return this._prefillData;
  }

  isLoading = false;
  currentUserId = userId;
  currentUserDept = "";
  currentUserDeptLabel = "";
  departmentLabel = "";
  existingOrderProductId;
  salesManagerId;
  _selectedAccountId;
  _selectedAssetId;
  itemReqPickerValue = null;
  salesMgrPickerValue = null;
  _remarkOwnerId;
  _pendingRemarkId;
  _selectedUseCustId;
  _useCustQrcDivLabel = '';

  // 품목 조회
  itemSearchCode = '';
  itemSearchResult = [];
  selectedRow = null;
  selectedItemRowIds = [];
  isItemResultValid = false;
  itemSearchAttempted = false;


  // ─────────────────────────────────────────────
  // Wire
  // ─────────────────────────────────────────────
  @wire(CurrentPageReference)
  wiredPageRef(pageRef) {
    if (!pageRef) return;
    const raw = pageRef.state?.inContextOfRef;
    if (!raw) return;
    try {
      const base64 = raw.startsWith('1.') ? raw.slice(2) : raw;
      const decoded = JSON.parse(atob(base64));
      const objectApiName = decoded?.attributes?.objectApiName ?? null;
      const recordId = decoded?.attributes?.recordId ?? null;
      console.log('[createCase] inContextOfRef decoded:', decoded);
      console.log('[createCase] objectApiName:', objectApiName, '/ recordId:', recordId);

      if (objectApiName === 'Account' && recordId) {
        this._selectedAccountId = recordId;
        this.formData = { ...this.formData, AccountId: recordId };
      } else if (objectApiName === 'Asset' && recordId) {
        this._selectedAssetId = recordId;
        this.formData = { ...this.formData, AssetId: recordId };
      }
    } catch (e) {
      console.warn('[createCase] inContextOfRef 디코딩 실패:', e);
    }
  }

  @wire(getRecord, { recordId: "$currentUserId", fields: [USER_NAME_FIELD, USER_DEPARTMENT_FIELD] })
  wiredCurrentUser({ data, error }) {
    if (data) {
      this.currentUserDept = getFieldValue(data, USER_DEPARTMENT_FIELD) ?? "";
      this.currentUserDeptLabel = data.fields?.Department__c?.displayValue ?? this.currentUserDept;
      
      if (!this.recordId && !this._prefillData) {
        this._initialUserDefaultsSet = true;
        this.itemReqPickerValue = this.currentUserId; // 접수자, 소유자
        this.salesMgrPickerValue = this.currentUserId; // 의견 등록자
        this.formData = {
          ...this.formData,
          Item_Req__c: this.currentUserId,
          OwnerId: this.currentUserId,
          Sales_Mgr__c: this.currentUserId,
        };
      }
    }
    if (error) {
      console.error("현재 사용자 정보 조회 실패:", error);
    }
  }

  @wire(getRecord, { recordId: "$salesManagerId", fields: [USER_NAME_FIELD, USER_DEPARTMENT_FIELD] })
  wiredSalesManager({ data, error }) {
    if (data) {
      const deptCode = getFieldValue(data, USER_DEPARTMENT_FIELD) ?? "";
      const deptLabel = data.fields?.Department__c?.displayValue ?? deptCode;
      this.departmentLabel = deptLabel;
      this.formData = { ...this.formData, Dept_Cd__c: deptCode };
    }
    if (error) {
      console.error("영업담당자 조회 실패:", error);
    }
  }

  @wire(getRecord, { recordId: "$_remarkOwnerId", fields: [USER_NAME_FIELD, USER_DEPARTMENT_FIELD] })
  wiredRemarkOwner({ data, error }) {
    if (data && this._pendingRemarkId) {
      const deptCode = getFieldValue(data, USER_DEPARTMENT_FIELD) ?? "";
      const deptLabel = data.fields?.Department__c?.displayValue ?? deptCode;
      this.remarkData = this.remarkData.map((row) =>
        (row.id === this._pendingRemarkId ? { ...row, In_Dept_Cd__c: deptCode, _deptLabel: deptLabel } : row)
      );
    }
    if (error) {
      console.error("입력자 부서 조회 실패:", error);
    }
  }

  @wire(getRecord, { recordId: "$_selectedAssetId", fields: [ASSET_ACCOUNT_FIELD] })
  wiredAsset({ data, error }) {
    if (data) {
      const accountId = getFieldValue(data, ASSET_ACCOUNT_FIELD);
      if (accountId) {
        this._selectedAccountId = accountId;
        this.formData = { ...this.formData, AccountId: accountId };
      }
    }
    if (error) {
      console.error('SealList 거래처 조회 실패:', error);
    }
  }

  @wire(getRecord, { recordId: "$_selectedAccountId", fields: [ACCOUNT_OWNER_FIELD] })
  wiredAccount({ data, error }) {
    if (data) {
      const ownerId = getFieldValue(data, ACCOUNT_OWNER_FIELD);
      if (ownerId) {
        this.salesManagerId = ownerId;
        this.formData = { ...this.formData, SalesManager__c: ownerId };
      }
    }
    if (error) {
      console.error("거래처 담당자 조회 실패:", error);
    }
  }

  @wire(getRecord, { recordId: "$_selectedUseCustId", fields: [ACCOUNT_USE_CUST_QRC_DIV_FIELD] })
  wiredUseCustAccount({ data, error }) {
    if (data) {
      const qrcVal = getFieldValue(data, ACCOUNT_USE_CUST_QRC_DIV_FIELD);
      this._useCustQrcDivLabel = data.fields?.Use_Cust_Qrc_Div__c?.displayValue ?? qrcVal ?? '';
      this.formData = { ...this.formData, Use_Cust_Qrc_Div__c: qrcVal ?? '' };
    }
    if (error) {
      console.error('사용처 관할지 조회 실패:', error);
    }
  }

  @wire(getRecord, {
  recordId: "$existingOrderProductId",
  fields: [
    OP_SEQ_NO_FIELD,
    OP_NO_FIELD,
    OP_DN_DT_FIELD,
    OP_USE_CUST_FIELD,
    OP_ACCOUNT_FIELD,
    OP_SALES_DUTY_FIELD,
    OP_ITEM_CD_FIELD,
    OP_ER_JOB_NO_FIELD,
    OP_EQUIP_CD_FIELD,
    OP_SALE_ITEM_GROUP_FIELD,
  ],
})
wiredOrderProduct({ data, error }) {
  if (data) {
    const seqNo    = getFieldValue(data, OP_SEQ_NO_FIELD);
    const opNo     = getFieldValue(data, OP_NO_FIELD);
    const dnDtRaw  = getFieldValue(data, OP_DN_DT_FIELD);
    const shipDate = dnDtRaw ? String(dnDtRaw).slice(0, 10) : "";

    // 추가 매핑 필드
    const useCust       = getFieldValue(data, OP_USE_CUST_FIELD)        ?? null;
    const accountId     = getFieldValue(data, OP_ACCOUNT_FIELD)         ?? null;
    const salesDuty     = getFieldValue(data, OP_SALES_DUTY_FIELD)      ?? null;
    this._selectedUseCustId = useCust ?? undefined;
    if (!useCust) this._useCustQrcDivLabel = '';
    const itemCd     = getFieldValue(data, OP_ITEM_CD_FIELD)         ?? null;
    const erJobNo       = getFieldValue(data, OP_ER_JOB_NO_FIELD)       ?? "";
    const equipItemCd   = getFieldValue(data, OP_EQUIP_CD_FIELD)        ?? "";
    const saleItemGroupRaw = getFieldValue(data, OP_SALE_ITEM_GROUP_FIELD) ?? "";
    const saleItemGroupOpt = this.itemGroupOptions.find(o => o.value === saleItemGroupRaw || o.label === saleItemGroupRaw);
    const saleItemGroup = saleItemGroupOpt?.value ?? saleItemGroupRaw;
    
    this.formData = {
      ...this.formData,
      Pre_So_Seq__c:      seqNo     ?? null,
      Pre_So_No__c:       opNo      ?? null,
      Pre_Dn_Dt__c:       shipDate  || null,
      Warranty_Flag__c:   this._computeWarrantyEligible(shipDate, this.formData.Use_Dt__c),

      Use_Cust__c:        useCust,
      AccountId:          accountId,
      SalesManager__c:    salesDuty,
      Item_Cd__c:         itemCd,
      Pre_Job_No__c:      erJobNo,
      Equip_Item_No__c:   equipItemCd,
      Sale_Item_Group__c: saleItemGroup,
    };

    if (salesDuty) {
      this.salesManagerId = salesDuty;
    }
  }
  if (error) {
    console.error("기수주 정보 조회 실패:", error);
  }
}

  @wire(getObjectInfo, { objectApiName: CASE_OBJECT })
  caseObjectInfo;

  get _defaultRecordTypeId() {
    return this.caseObjectInfo?.data?.defaultRecordTypeId;
  }

  @wire(getObjectInfo, { objectApiName: CASE_REMARK_OBJECT })
  caseRemarkObjectInfo;

  get _remarkDefaultRecordTypeId() {
    return this.caseRemarkObjectInfo?.data?.defaultRecordTypeId;
  }

  // ─────────────────────────────────────────────
  // Picklist 옵션
  // ─────────────────────────────────────────────
  requestTypeOptions = [];
  toxicityOptions = [];
  customerSpareSealOptions = [];
  reportReissueOptions = [];
  repairReturnOptions = [];
  photoRequiredOptions = [];
  statusOptions = [];
  usagePeriodOptions = [];
  complaintCategoryOptions = [];
  complaintSourceOptions = [];
  complaintTimingOptions = [];
  complaintSeverityOptions = [];
  visitRequiredOptions = [];
  personnelTypeOptions = [];
  tripTypeOptions = [];
  costSettlementOptions = [];
  requalificationTestOptions = [];
  warrantyEligibleOptions = [];
  itemGroupOptions = [];
  analysisCenterOptions = [];
  itemOptions = [];
  analysisRequiredYnOptions = [];
  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: REQUEST_TYPE_FIELD })
  wiredRequestTypeOptions({ data }) { if (data) this.requestTypeOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: TOXICITY_FIELD })
  wiredToxicityOptions({ data }) { if (data) this.toxicityOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: CUSTOMER_SPARE_SEAL_FIELD })
  wiredCustomerSpareSealOptions({ data }) { if (data) this.customerSpareSealOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: REPORT_REISSUE_FIELD })
  wiredReportReissueOptions({ data }) { if (data) this.reportReissueOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: REPAIR_RETURN_FIELD })
  wiredRepairReturnOptions({ data }) { if (data) this.repairReturnOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: PHOTO_REQUIRED_FIELD })
  wiredPhotoRequiredOptions({ data }) { if (data) this.photoRequiredOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: AS_STATUS_FIELD })
  wiredStatusOptions({ data }) { if (data) this.statusOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: USAGE_PERIOD_FIELD })
  wiredUsagePeriodOptions({ data }) { if (data) this.usagePeriodOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: COMPLAINT_CATEGORY_FIELD })
  wiredComplaintCategoryOptions({ data }) { if (data) this.complaintCategoryOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: COMPLAINT_SOURCE_FIELD })
  wiredComplaintSourceOptions({ data }) { if (data) this.complaintSourceOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: COMPLAINT_TIMING_FIELD })
  wiredComplaintTimingOptions({ data }) { if (data) this.complaintTimingOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: COMPLAINT_SEVERITY_FIELD })
  wiredComplaintSeverityOptions({ data }) { if (data) this.complaintSeverityOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: VISIT_REQUIRED_FIELD })
  wiredVisitRequiredOptions({ data }) { if (data) this.visitRequiredOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: PERSONNEL_TYPE_FIELD })
  wiredPersonnelTypeOptions({ data }) { if (data) this.personnelTypeOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: TRIP_TYPE_FIELD })
  wiredTripTypeOptions({ data }) { if (data) this.tripTypeOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: COST_SETTLEMENT_FIELD })
  wiredCostSettlementOptions({ data }) { if (data) this.costSettlementOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: REQUALIFICATION_TEST_FIELD })
  wiredRequalificationTestOptions({ data }) { if (data) this.requalificationTestOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: WARRANTY_ELIGIBLE_FIELD })
  wiredWarrantyEligibleOptions({ data }) { if (data) this.warrantyEligibleOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: INDUSTRY_ITEM_FIELD })
  wireditemGroupOptions({ data }) { if (data) this.itemGroupOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: ANALYSIS_DEPT_CD_FIELD })
  wiredAnalysisCenterOptions({ data }) { if (data) this.analysisCenterOptions = data.values; }

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: ITEM_FIELD })
  wiredItemOptions({ data }) { if (data) this.itemOptions = data.values; } 

  @wire(getPicklistValues, { recordTypeId: "$_defaultRecordTypeId", fieldApiName: ANALYSISREQUIREDYN_FIELD })
  wiredAnalysisRequiredYnOptions({ data }) { if (data) this.analysisRequiredYnOptions = data.values; } 


  // ─────────────────────────────────────────────
  // 라이프사이클
  // ─────────────────────────────────────────────
  connectedCallback() {
    if (!this.recordId && !this._prefillData) {
      this.formData = {
        ...this.formData,
        Req_Dt__c: new Date().toISOString().slice(0, 10),
      };
    }
  }


  // ─────────────────────────────────────────────
  // display & matching info
  // ─────────────────────────────────────────────
  accountDisplayInfo = {
    primaryField: "Name",
    additionalFields: ["Cust_Cd__c"],
  };

  accountMatchingInfo = {
    primaryField: { fieldPath: "Name" },
    additionalFields: [{ fieldPath: "Cust_Cd__c" }],
  };

  preOrderDisplayInfo = {
    primaryField: "Name",
    additionalFields: ["F_SoNo__c"],
  };

  preOrderMatchingInfo = {
    primaryField: { fieldPath: "Name" },
    additionalFields: [{ fieldPath: "So_No__c" }],
  };

  userDisplayInfo = {
    primaryField: "Name",
    additionalFields: ["Department__c"],
  };

  assetDisplayInfo = {
    primaryField: "Name",
    additionalFields: ["Item_No__c"],
  };

  assetMatchingInfo = {
    primaryField: { fieldPath: "Name" },
    additionalFields: [{ fieldPath: "Item_No__c" }],
  };

  // ─────────────────────────────────────────────
  // 품목 조회 API 연동
  // ─────────────────────────────────────────────
  handleItemSearchCodeChange(event) {
    this.itemSearchCode = event.target.value;
  }

  async handleSearch() {
    if (!this.itemSearchCode || this.itemSearchCode.trim() === '') {
      this.showToast('경고', '품목코드를 입력해주세요.', 'warning');
      return;
    }

    this.selectedRow = null;
    this.selectedItemRowIds = [];

    try {
      this.isLoading = true;

      const result = await getItemSearch({
        coCd: '1000',
        searchType: 'I',
        itemCd: this.itemSearchCode.trim()
      });

      if (result && result.status === '401') {
        await refreshAccessToken();
        this.showToast('오류', '인증오류입니다. 다시 한번 시도해주세요.', 'warning');
        this.itemSearchResult = [];
        this.isItemResultValid = false;
        this.itemSearchAttempted = true;
        return;
      }

      if (result && result.success === true && result.data) {
        this.itemSearchResult = result.data.map((item, index) => ({
          id: String(index + 1),
          itemCd: item.ItemCd || '',
          itemNm: item.ItemNm || '',
          saleItemGroup: item.SaleItemGroup || ''
        }));
        this.isItemResultValid = this.itemSearchResult.length > 0;
      } else {
        this.itemSearchResult = [];
        this.isItemResultValid = false;
        if (result && result.message) {
          this.showToast('오류', result.message, 'error');
        }
      }
      this.itemSearchAttempted = true;
    } catch (error) {
      this.itemSearchResult = [];
      this.isItemResultValid = false;
      this.itemSearchAttempted = true;
      const msg = error?.body?.message || error?.message || '품목코드 조회 중 오류가 발생했습니다.';
      this.showToast('오류', msg, 'error');
    } finally {
      this.isLoading = false;
    }
  }

  handleItemRowSelection(event) {
    const rows = event.detail.selectedRows;
    if (rows?.length > 0) {
      this.selectedRow = rows[0];
      this.selectedItemRowIds = rows.map((r) => r.id);
    } else {
      this.selectedRow = null;
      this.selectedItemRowIds = [];
    }
  }

  handleItemApply() {
    if (!this.selectedRow) {
      this.showToast('경고', '품목을 선택해주세요.', 'warning');
      return;
    }
    const saleItemGroupRaw = this.selectedRow.saleItemGroup || '';
    const saleItemGroupOpt = this.itemGroupOptions.find(o => o.value === saleItemGroupRaw || o.label === saleItemGroupRaw);
    const saleItemGroup = saleItemGroupOpt?.value ?? saleItemGroupRaw;

    this.formData = {
      ...this.formData,
      Item_Cd__c: this.selectedRow.itemCd,
      Item_Name__c: this.selectedRow.itemNm,
      Sale_Item_Group__c: saleItemGroup,
    };
    this.showToast('성공', '품목 정보가 적용되었습니다.', 'success');

    this.itemSearchCode = '';
    this.itemSearchResult = [];
    this.selectedRow = null;
    this.selectedItemRowIds = [];
    this.isItemResultValid = false;
    this.itemSearchAttempted = false;
  }

  // ─────────────────────────────────────────────
  // Remark
  // ─────────────────────────────────────────────
  remarkData = [];

  handleAddRemark() {
    const newRow = {
      id: `remark-${Date.now()}`,
      sfId: null,
      Div__c: "S",
      Remark__c: "",
      CreatedById: this.currentUserId,
      In_Dept_Cd__c: this.currentUserDept,
      _deptLabel: this.currentUserDeptLabel,
    };
    this.remarkData = [...this.remarkData, newRow];
  }

  handleRemarkChange(event) {
    const id = event.currentTarget.dataset.id;
    const field = event.target.name;
    const value = event.detail.value;
    this.remarkData = this.remarkData.map((row) =>
      (row.id === id ? { ...row, [field]: value } : row)
    );
  }

  handleRemarkOwnerChange(event) {
    const rowId = event.currentTarget.dataset.id;
    const remarkOwner = event.detail.recordId ?? null;

    if (!remarkOwner) {
      this._remarkOwnerId = undefined;
      this._pendingRemarkId = undefined;
      this.remarkData = this.remarkData.map((row) =>
        (row.id === rowId ? { ...row, CreatedById: null, In_Dept_Cd__c: "", _deptLabel: "" } : row)
      );
      return;
    }

    this._pendingRemarkId = rowId;
    this._remarkOwnerId = remarkOwner;
    this.remarkData = this.remarkData.map((row) =>
      (row.id === rowId ? { ...row, CreatedById: remarkOwner } : row)
    );
  }

  handleDeleteRemark(event) {
    const id = event.currentTarget.dataset.id;
    this.remarkData = this.remarkData.filter((row) => row.id !== id);
  }


  // ─────────────────────────────────────────────
  // 이벤트 핸들러
  // ─────────────────────────────────────────────
  handleFieldChange(event) {
    const field = event.target.name;
    const value = event.target.value;
    let updates = { [field]: value };

    // 요청유형 G(일반) → AS 내역 전체 초기화
    if (field === "Req_Type__c" && value === "G") {
      updates = {
        ...updates,
        Analysys_Dept_Cd2__c: "",
        Claim_Type__c: "",
        Claim_Rcpt_From__c: "",
        Claim_Issue_Time__c: "",
        Claim_Serious_Degree__c: "",
        Claim_Contents__c: "",
        Claim_Remark__c: "",
        Cust_Visit_Req__c: "",
        Trip_Person_Num__c: null,
        Trip_Day__c: null,
        Office_Job_Yn__c: "",
        Trip_Type__c: "",
        Charge_Yn__c: "",
        Cust_Tel__c: "",
        Cust_Dept_Nm__c: "",
        Cust_Duty__c: "",
        Cust_Etc_Remark__c: "",
        Sales_Mgr_Comment__c: "",
        Sales_Mgr_Comment_Dt__c: null,
        Sales_Mgr__c: null,
      };
    }

    // 요청유형 A(AS) → 분석처 기본값(고객지원팀) 세팅
    if (field === "Req_Type__c" && value === "A") {
      const defaultVal = this.analysisCenterOptions.find((opt) => opt.label === "고객지원팀");
      updates = { ...updates, Analysys_Dept_Cd2__c: defaultVal?.value ?? "" };
    }

    // Report 제출 T, F → 사진필요 Y 자동 / N → 사진필요 N 자동
    if (field === "Report_Yn2__c") {
      updates = { ...updates, Photo_Yn__c: ["T", "F"].includes(value) ? "Y" : "N" };
    }

    // Requalification Test Y 아닌 경우 → Cost 0 자동 세팅
    if (field === "Requalification_Test_Yn__c" && value !== "Y") {
      updates = { ...updates, Requalification_Test_Cost__c: 0 };
    }

    // 사용기간 변경 → Warranty 대상여부 재계산
    if (field === "Use_Dt__c") {
      updates = {
        ...updates,
        Warranty_Flag__c: this._computeWarrantyEligible(this.formData.Pre_Dn_Dt__c, value),
      };
    }

    this.formData = { ...this.formData, ...updates };
  }

  handleItemReqChange(event) {
    const id = event.detail.recordId ?? null;
    this.itemReqPickerValue = id;
    this.formData = { ...this.formData, Item_Req__c: id, OwnerId: id };
  }

  handleSalesMgrChange(event) {
    const id = event.detail.recordId ?? null;
    this.salesMgrPickerValue = id;
    this.formData = { ...this.formData, Sales_Mgr__c: id };
  }

  handleAccountChange(event) {
    const id = event.detail.recordId ?? null;
    this._selectedAccountId = id ?? undefined;
    if (!id) {
      this.salesManagerId = undefined;
      this.departmentLabel = "";
      this.formData = { ...this.formData, AccountId: null, SalesManager__c: null, Dept_Cd__c: "" };
      return;
    }
    this.formData = { ...this.formData, AccountId: id };
  }

  handleUseCustChange(event) {
    const id = event.detail.recordId;
    this._selectedUseCustId = id ?? undefined;
    if (!id) {
      this._useCustQrcDivLabel = '';
      this.formData = { ...this.formData, Use_Cust__c: null, Use_Cust_Qrc_Div__c: '' };
      return;
    }
    this.formData = { ...this.formData, Use_Cust__c: id };
  }

  handleAssetChange(event) {
    const id = event.detail.recordId ?? null;
    this.formData = { ...this.formData, AssetId: id };
  }

  handleSalesManagerChange(event) {
    const id = event.detail.recordId;
    if (!id) {
      this.salesManagerId = undefined;
      this.departmentLabel = "";
      this.formData = { ...this.formData, SalesManager__c: null, Dept_Cd__c: "", departmentLabel: "" };
      return;
    }
    this.salesManagerId = id;
    this.formData = { ...this.formData, SalesManager__c: id };
  }

  handleExistingOrderChange(event) {
  const orderProductId = event.detail.recordId;
  if (!orderProductId) {
    this.existingOrderProductId = undefined;
    this.formData = {
      ...this.formData,
      Pre_OrderProduct__c: null,
      Pre_So_Seq__c:       null,
      Pre_So_No__c:        null,
      Pre_Dn_Dt__c:        null,
      Warranty_Flag__c:    "2",
      // 자동 매핑 초기화
      Use_Cust__c:         null,
      AccountId:           null,
      SalesManager__c:     null,
      Pre_Job_No__c:       "",
      Item_Name__c:        "",
      Item_Cd__c:          "",
      Sale_Item_Group__c:  "",
    };
    this.salesManagerId     = undefined;
    this._selectedAccountId = undefined;
    this.departmentLabel    = "";
    this._selectedUseCustId  = undefined;
    this._useCustQrcDivLabel = '';
    return;
  }
  this.existingOrderProductId = orderProductId;
  this.formData = { ...this.formData, Pre_OrderProduct__c: orderProductId };
}

  _computeWarrantyEligible(shipDate, usagePeriod) {
    if (shipDate) {
      const shipDateObj = new Date(shipDate);
      const today = new Date();
      const monthsDiff =
        (today.getFullYear() - shipDateObj.getFullYear()) * 12 +
        (today.getMonth() - shipDateObj.getMonth());
      return monthsDiff < 18 && usagePeriod === "1" ? "2" : "1";
    }
    return "2";
  }

  // ─────────────────────────────────────────────
  /// 파일 처리 
  // ─────────────────────────────────────────────
  
  // 파일 클릭 시 FileUpload__c 임시 레코드 생성 (최초 1회 또는 초기화된 상태에서만)
  async handleFileClick() {
    // 이미 ID가 있거나 생성 중이라면 중복 생성 방지
    if (this.fileUploadRecordId || this._isCreatingFileRecord) return;
    this._isCreatingFileRecord = true;

    try {
        const newRecordId = await createTempFileUploadRecord({
            objectApiName : 'Case',
            type          : 'MSDS'
        });
        
        this.fileUploadRecordId = newRecordId;
        this.myRecordId = newRecordId;
        
        if (!this._allTempFileUploadIds.includes(newRecordId)) {
            this._allTempFileUploadIds = [...this._allTempFileUploadIds, newRecordId];
        }
    } catch (error) {
        this.showToast('파일 업로드 중 오류가 발생했습니다. 시스템 관리자에게 문의 부탁드립니다. ', error.body?.message, 'error');
    } finally {
        this._isCreatingFileRecord = false;
    }
  }

  // 업로드 완료 후 ContentDocumentId → FileUploadId 매핑을 Apex에서 받아 정확히 기록
  async handleUploadFinished(event) {
      const batchFiles = event.detail.files ?? [];
      try {
          // Apex에서 매핑 정보 수신
          const cdToFuMap = await updateFileName({ fileUploadId: this.fileUploadRecordId });
          
          // 새로 생성된 FileUpload__c ID 목록 추적 및 병합
          const newIds = Object.values(cdToFuMap)
              .filter(id => !this._allTempFileUploadIds.includes(id));
          this._allTempFileUploadIds = [...this._allTempFileUploadIds, ...newIds];

          // UI에 표시할 파일 목록 생성
          const mapped = batchFiles.map(f => {
              const ext = f.name.includes('.') ? f.name.split('.').pop().toLowerCase() : '';
              return {
                  contentDocumentId: f.documentId,
                  fileName:          f.name,
                  fileExtension:     ext,
                  fileSize:          f.size,
                  uploadedDate:      new Date().toISOString(),
                  fileUploadId:      cdToFuMap[f.documentId] ?? this.fileUploadRecordId
              };
          });

          this.uploadedFiles = [...this.uploadedFiles, ...mapped];

      } catch (error) {
          this.showToast('파일 업로드 중 오류가 발생했습니다. 관리자에게 문의 부탁드립니다.', error.body?.message, 'error');
      } finally {
          this.fileUploadRecordId = null;
      }
  }

  handleFileDeleted(event) {
      const docId = event.currentTarget.dataset.docId;
      const deletedFile = this.uploadedFiles.find(f => f.contentDocumentId === docId);
      
      if (deletedFile) {
          // 1. 추적 목록에서 삭제된 파일의 ID 제거
          this._allTempFileUploadIds = this._allTempFileUploadIds.filter(id => id !== deletedFile.fileUploadId);
          
          // 2. 현재 대기 중인 레코드 ID가 삭제된 ID와 같다면 초기화
          if (this.fileUploadRecordId === deletedFile.fileUploadId) {
              this.fileUploadRecordId = null;
              this.myRecordId = null;
          }
      }
      
      // 3. UI 파일 목록에서 제외
      this.uploadedFiles = this.uploadedFiles.filter(f => f.contentDocumentId !== docId);
  }
  // ─────────────────────────────────────────────
  // 레코드 저장&취소
  // ─────────────────────────────────────────────
  async handleSave() {

     // [STEP0] Remark 행이 있으면 구분·내용·입력자·부서 모두 필수
    if (this.remarkData.length > 0) {
      const hasInvalidRemark = this.remarkData.some(
        row => !row.Div__c || !row.Remark__c?.trim() || !row.CreatedById || !row.In_Dept_Cd__c
      );
      if (hasInvalidRemark) {
        this.showToast("오류", "Remark의 구분, 비고, 입력자를 모두 입력해주세요.", "error");
        return;
      }
    }
    
    // [STEP1] 필수값 검증
    const allValid = [
      ...this.template.querySelectorAll(
        "lightning-input, lightning-combobox, lightning-record-picker, lightning-textarea"
      ),
    ].reduce((valid, field) => {
      field.reportValidity();
      return field.checkValidity() && valid;
    }, true);

    if (!allValid) {
      this.showToast("오류", "필수 항목을 모두 입력해주세요.", "error");
      return;
    }

    if (!this.formData.Use_Cust_Qrc_Div__c) {
      console.log("사용처 관할지 확인 ");
      this.showToast("오류", "사용처 관할지를 입력해주세요.", "error");
      return;
    }

    console.log("저장 필수값 검증 완료 ");

    this.isLoading = true;

    try {
      // [STEP2] 빈 문자열을 null로 변환(Lwc_Case에서 Case Object로 역직렬화할 때 필요)
      const convertedData = Object.fromEntries(
        Object.entries(this.formData).map(([k, v]) => [k, v === '' ? null : v])
      );

      // [STEP3] Controller Save 메서드 호출
      const savedId = await createRecord({
        dataJson: JSON.stringify(convertedData),
        remarksJson: JSON.stringify(this.remarkData)
      });

      // [STEP3-1] 살아있는 모든 temp FileUpload__c를 실제 Case에 연결
      for (const fuId of this._allTempFileUploadIds) {
        await linkFileUploadRecord({  // eslint-disable-line no-await-in-loop
          fileUploadId  : fuId,
          recordId      : savedId,
          objectApiName : 'Case',
          type          : 'MSDS'
        });
      }

      console.log("saved Case ID = " , savedId);

      // [STEP4] 저장 완료 후, Close modal 이벤트 발행
      this.dispatchEvent(new CustomEvent('closemodal', { bubbles: true, composed: true, detail: { recordId: savedId } }));

    } catch (error) {
          this.showToast("저장 실패", error?.body?.message ?? "저장 중 오류가 발생했습니다.", "error");
    } finally {
      this.isLoading = false;
    }
  }

  async handleCancel() {
    for (const fuId of this._allTempFileUploadIds) {
      try {
        await deleteTempFileUploadRecord({ fileUploadId: fuId }); // eslint-disable-line no-await-in-loop
      } catch (e) {
        console.error('임시 파일 레코드 삭제 실패:', e);
      }
    }
    this.dispatchEvent(new CustomEvent('closemodal', { bubbles: true, composed: true }));
  }

  showToast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }


  // ─────────────────────────────────────────────
  // Getters
  // ─────────────────────────────────────────────
  get itemTableColumns() {
    return [
      { label: '품목코드', fieldName: 'itemCd', type: 'text' },
      { label: '품목명', fieldName: 'itemNm', type: 'text' },
      { label: '영업품목', fieldName: 'saleItemGroup', type: 'text' },
    ];
  }

  get itemSearchResultCount() {
    return this.itemSearchResult.length;
  }

  get isItemApplyDisabled() {
    return !this.selectedRow;
  }

  get isAsType() {
    return this.formData.Req_Type__c === "A";
  }

  get isNormalType() {
    return this.formData.Req_Type__c === "G";
  }

  get isRequalificationCostDisabled() {
    return this.formData.Requalification_Test_Yn__c !== "Y";
  }

  get isReportRequiredField() {
    return this.formData.Report_Yn2__c === "T" || this.formData.Report_Yn2__c === "F";
  }

  get warrantyEligibleLabel() {
    const opt = this.warrantyEligibleOptions.find(o => o.value === this.formData.Warranty_Flag__c);
    return opt ? opt.label : this.formData.Warranty_Flag__c;
  }

  // 해외(400000): 필수 아님 / 해외·미정(400001) 아님 && 품목 != Cartridge: 필수 아님 / 그 외: 필수
  get isAssetRequired() {
      const jurisdiction = this.formData.Use_Cust_Qrc_Div__c;
      const item = this.formData.Item__c;

      if (jurisdiction === '400000') return false;
      if (jurisdiction && jurisdiction !== '400001' && item !== 'Cartridge Seal') return false;

      return true;
  }

  // ─────────────────────────────────────────────
  // 폼 데이터 (Case SF 필드 API명)
  // ─────────────────────────────────────────────
  formData = {
    // 요청 기본 정보
    Req_Type__c: "G",
    Req_Dt__c: "",
    SalesManager__c: null,
    Analysys_Dept_Cd2__c: "",
    Item_Req_Rcpt_Dt__c: "",
    Item_Req__c: "",
    Department__c: "",
    Due_Dt__c: "",
    // 납기 일정
    OrderProduct__c: null,
    Pre_So_Seq__c: null,
    Pre_So_No__c: null,
    Pre_Dn_Dt__c: "",
    Report_Due_Dt__c: "",
    Pre_Job_No__c: "",
    Pre_Job_Seq__c: "",
    Delivery_Dt__c: "",
    Ref_Delivery_Dt__c: "",
    // 거래처 / 사용처 / 품목
    AccountId: null,
    Use_Cust__c: null,
    AssetId: null,
    Item_Cd__c: "",
    Item_Name__c: "",
    Sale_Item_Group__c: "",
    Equip_Item_No__c: "",
    Fluid_Name__c: "",
    Req_Qty__c: null,
    Toxidade_Yn__c: "",
    MSDS__c: "",
    Inventory_Yn__c: "",
    Requalification_Test_Yn__c: "",
    Requalification_Test_Cost__c: 0,
    Use_Cust_Qrc_Div__c: "",
    Item__c: "",
    // 처리 정보
    Report_Yn2__c: "N",
    Repair_Return_Yn__c: "",
    Photo_Yn__c: "N",
    Sale_Status__c: "110",
    Use_Dt__c: "",
    Warranty_Flag__c: "",
    AnalysisRequiredYn__c: "N",
    // AS 내역
    Claim_Type__c: "",
    Claim_Rcpt_From__c: "",
    Claim_Issue_Time__c: "",
    Claim_Serious_Degree__c: "",
    Claim_Contents__c: "",
    Claim_Remark__c: "",
    Cust_Visit_Req__c: "",
    Trip_Person_Num__c: null,
    Trip_Day__c: null,
    Office_Job_Yn__c: "",
    Trip_Type__c: "",
    Charge_Yn__c: "",
    Cust_Tel__c: "",
    Cust_Dept_Nm__c: "",
    Cust_Duty__c: "",
    Cust_Etc_Remark__c: "",
    Sales_Mgr_Comment__c: "",
    Sales_Mgr_Comment_Dt__c: "",
    Sales_Mgr__c: null,
    CopyCRMCustClaimId__c: null,
  };
}