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
*파일명: create_Order
*작성자: hsshin
*생성일자: 2025-09-23
*파일설명: 수주등록 생성화면
*주요기능: 기회에서 기회제품으로 ERP로 수주등록을 하는 컴포넌트

*수정일자 : 2026-05-21
*수정자 : hsshin
*수정사항: 리팩토링
            - async/await + try/catch/finally 패턴 적용
            - isLoading finally 블록으로 일원화
            - 불필요한 @track(primitive) 제거
            - console.log 제거
***********************************************************************/

import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { getPicklistValuesByRecordType } from 'lightning/uiObjectInfoApi';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { getRecord } from 'lightning/uiRecordApi';
import { loadStyle } from 'lightning/platformResourceLoader';
import Toast from 'lightning/toast';

import getOpportunity from '@salesforce/apex/Ctr_CreateOrder.getOpportunity';
import createRecord from '@salesforce/apex/Ctr_CreateOrder.createRecord';
import requestAPI from '@salesforce/apex/Ctr_CreateOrder.requestAPI';
import getCaseAnalysisDept from '@salesforce/apex/Ctr_CreateOrder.getCaseAnalysisDept';

/* 개체 및 필드 */
// 거래처 개체
import CUSTCD_FIELD from '@salesforce/schema/Account.Cust_Cd__c';
import ACCOUNTQRCDIVISION_FIELD from '@salesforce/schema/Account.Use_Cust_Qrc_Div__c';
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';

// 수주 개체
import ORDER_OBJECT from '@salesforce/schema/Order';
import OPPORTUNITY_FIELD from '@salesforce/schema/Order.OpportunityId';
import ACCOUNT_FIELD from '@salesforce/schema/Order.AccountId';
import USECUST_FIELD from '@salesforce/schema/Order.Use_Cust__c';
import MIDCUST_FIELD from '@salesforce/schema/Order.Mid_Cust__c';
import PROJECT_FIELD from '@salesforce/schema/Order.Project__c';
import SALEDIV_FIELD from '@salesforce/schema/Order.Sale_Div__c';
import ENTCD_FIELD from '@salesforce/schema/Order.Ent_Cd__c';
import QRCDIVISION_FIELD from '@salesforce/schema/Order.QRC_Division__c';
import SOTYPE_FIELD from '@salesforce/schema/Order.So_Type__c';
import OWNER_FIELD from '@salesforce/schema/Order.OwnerId';
import DELIVERYDT_FIELD from '@salesforce/schema/Order.Delivery_Dt__c';
import STATUS_FIELD from '@salesforce/schema/Order.Status';
import CURRENCY_FIELD from '@salesforce/schema/Order.Currency__c';
import CURRENCYRATE_FIELD from '@salesforce/schema/Order.Exch_Rate__c';

// 케이스 개체
import CASE_OBJECT from '@salesforce/schema/Case';
import ANALYSYS_DEPT_CD_FIELD from '@salesforce/schema/Case.Analysys_Dept_Cd2__c';

// 수주 항목 개체
import ORDERPRODUCT_OBJECT from '@salesforce/schema/OrderProduct__c';
import ORDERPRODUCTACCOUNT_FIELD from '@salesforce/schema/OrderProduct__c.Account__c';
import ORDERPRODUCTOPPOURTUNITY_FIELD from '@salesforce/schema/OrderProduct__c.Opportunity__c';
import ORDERPRODUCTQRCDIVISION_FIELD from '@salesforce/schema/OrderProduct__c.QRC_Division__c';
import QRC_MAKE_YN_FIELD from '@salesforce/schema/OrderProduct__c.QRC_Make_Yn__c';

// 사용자 개체
import USER_OBJECT from '@salesforce/schema/User';
import USER_NAME_FIELD from '@salesforce/schema/User.Name';
import SALEDEPARTMENT_FIELD from '@salesforce/schema/User.Department__c';
import SALENO_FIELD from '@salesforce/schema/User.Emp_No__c';

/* CSS */
import FileUpload from '@salesforce/resourceUrl/FileUpload';

/* 사용자 정의 라벨 */
import buttonClose from '@salesforce/label/c.Button_Close';
import buttonSave from '@salesforce/label/c.Button_Save';
import labelPlaceholder from '@salesforce/label/c.Label_Placeholder';

export default class Create_Order extends NavigationMixin(LightningElement) {

    /* 사용자 정의 라벨 변수 */
    label = {
        buttonClose,
        buttonSave,
        labelPlaceholder
    };

    /* 화면 처리 관련 변수 */
    isOrderPage = false;
    isLoading = true;
    isForeignCurrency = false;

    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        if (this._recordId) {
            this.isOrderPage = true;
            this.loadLatestData();
        }
    }

    /* 조회 필드 Attribute */
    // 거래처
    accountDisplayInfo = { primaryField: 'Name', additionalFields: ['Cust_Cd__c'] };
    accountMatchingInfo = { primaryField: { fieldPath: 'Name' }, additionalFields: [{ fieldPath: 'Cust_Cd__c' }] };

    // 사용자
    userDisplayInfo = { primaryField: 'Name', additionalFields: ['Emp_No__c', 'Department__c'] };
    userMatchingInfo = { primaryField: { fieldPath: 'Name' }, additionalFields: [{ fieldPath: 'Emp_No__c' }] };

    // 프로젝트
    projectDisplayInfo = { primaryField: 'Name', additionalFields: ['Project_No__c', 'Project_Type__c'] };
    get projectFilter() {
        if (!this.useCustId) return null;
        return {
            criteria: [
                {
                    fieldPath: 'Use_Cust__c',
                    operator: 'eq',
                    value: this.useCustId
                }
            ]
        };
    }

    /* 수주 데이터 변수 */
    @track orderInput = [];
    @track orderProductInput = [];
    projectId;
    projectCode;
    projectUse;
    custCode;
    useCustCode;
    quoteId;
    soAdmin;
    soAdminName;
    soAdminNo;
    soAdminDepartmentCode;
    soAdminDepartment;
    midCustCode;
    currency;
    @track opportunityLineItems = [];
    @track columns = [];

    selectedRows = [];

    /* Case 맵핑 관련 변수 */
    // quoteId: SyncedQuote__c Id — 기존 선언(144번 라인) 사용
    quoteCoCd;  // Case record-picker 필터(Co_Cd__c 기준)에 사용

    // Case record-picker 표시/검색 설정 (Repair_Req_No__c 기준 검색)
    caseDisplayInfo = { primaryField: 'Repair_Req_No__c', additionalFields: ['Account.Name'] };
    caseMatchingInfo = {
        primaryField: { fieldPath: 'Repair_Req_No__c' },
        additionalFields: [{ fieldPath: 'Account.Name' }]
    };

    @wire(CurrentPageReference)
    setCurrentPageReference(currentPageReference) {
        if (currentPageReference) {
            const state = currentPageReference.state;
            const newRecordId = state.c__recordId;
            if (newRecordId !== this.recordId) {
                this.recordId = newRecordId;
            }
        }
    }

    /* 선택목록 값 */
    @track optionSaleDiv = [];
    @track optionQRCDivision = [];
    @track optionEntCode = [];
    @track optionSoType = [];
    @track optionCurrency = [];
    @track optionQrcMakeYn = []; // QRC_Make_Yn__c 선택목록 (OrderProduct__c 필드값 기준)
    analysisDeptLabelMap = {}; // Analysys_Dept_Cd2__c value → label 맵

    @wire(getPicklistValuesByRecordType, { objectApiName: ORDER_OBJECT, recordTypeId: '012000000000000AAA' })
    wiredOrderPicklist({ data }) {
        if (data) {
            this.optionSaleDiv = data.picklistFieldValues[SALEDIV_FIELD.fieldApiName].values;
            this.optionQRCDivision = data.picklistFieldValues[QRCDIVISION_FIELD.fieldApiName].values;
            this.optionEntCode = data.picklistFieldValues[ENTCD_FIELD.fieldApiName].values;
            this.optionSoType = data.picklistFieldValues[SOTYPE_FIELD.fieldApiName].values;
            this.optionCurrency = data.picklistFieldValues[CURRENCY_FIELD.fieldApiName].values;
        }
    }

    // OrderProduct__c의 QRC_Make_Yn__c 선택목록 값 조회
    @wire(getPicklistValuesByRecordType, { objectApiName: ORDERPRODUCT_OBJECT, recordTypeId: '012000000000000AAA' })
    wiredOrderProductPicklist({ data }) {
        if (data) {
            this.optionQrcMakeYn = data.picklistFieldValues[QRC_MAKE_YN_FIELD.fieldApiName]?.values || [];
        }
    }

    // Case.Analysys_Dept_Cd2__c 선택목록 — value→label 맵 빌드
    @wire(getPicklistValuesByRecordType, { objectApiName: CASE_OBJECT, recordTypeId: '012000000000000AAA' })
    wiredCasePicklist({ data }) {
        if (data) {
            const values = data.picklistFieldValues[ANALYSYS_DEPT_CD_FIELD.fieldApiName]?.values || [];
            this.analysisDeptLabelMap = values.reduce((map, entry) => {
                map[entry.value] = entry.label;
                return map;
            }, {});
            // loadLatestData보다 늦게 도착한 경우 기존 목록에 라벨 재적용
            if (this.opportunityLineItems.length > 0) {
                this.opportunityLineItems = this.opportunityLineItems.map(item => ({
                    ...item,
                    CaseAnalysisDeptLabel: this.getAnalysisDeptLabel(item.CaseAnalysisDeptCd)
                }));
            }
        }
    }

    /* 필드 라벨 */
    accountLabel;
    accountCodeLabel = '거래처 코드';
    useCustLabel;
    useCustCodeLabel = '사용처 코드';
    midCustLabel;
    midCustCodeLabel = '중간거래처 코드';
    projectLabel;
    projectCodeLabel = '프로젝트 코드';
    qrcDivisionLabel;
    saleDivLabel;
    entCodeLabel;
    soTypeLabel;
    soAdminLabel = '수주관리담당';
    deliveryDtLabel;
    soDtLabel = '수주일자';
    currencyLabel;
    currencyRateLabel;

    @wire(getObjectInfo, { objectApiName: ORDER_OBJECT })
    wiredOrderObject({ data }) {
        if (data) {
            this.accountLabel = data.fields[ACCOUNT_FIELD.fieldApiName].label;
            this.useCustLabel = data.fields[USECUST_FIELD.fieldApiName].label;
            this.midCustLabel = data.fields[MIDCUST_FIELD.fieldApiName].label;
            this.projectLabel = data.fields[PROJECT_FIELD.fieldApiName].label;
            this.qrcDivisionLabel = data.fields[QRCDIVISION_FIELD.fieldApiName].label;
            this.saleDivLabel = data.fields[SALEDIV_FIELD.fieldApiName].label;
            this.entCodeLabel = data.fields[ENTCD_FIELD.fieldApiName].label;
            this.soTypeLabel = data.fields[SOTYPE_FIELD.fieldApiName].label;
            this.deliveryDtLabel = data.fields[DELIVERYDT_FIELD.fieldApiName].label;
            this.currencyLabel = data.fields[CURRENCY_FIELD.fieldApiName].label;
            this.currencyRateLabel = data.fields[CURRENCYRATE_FIELD.fieldApiName].label;
        }
    }

    // 사용자 개체 필드 라벨
    soAdminNoLabel;
    soAdminDepartmentLabel;
    soAdminDepartmentCodeLabel = '부서코드';

    @wire(getObjectInfo, { objectApiName: USER_OBJECT })
    wiredUserObject({ data }) {
        if (data) {
            this.soAdminDepartmentLabel = data.fields[SALEDEPARTMENT_FIELD.fieldApiName].label;
            this.soAdminNoLabel = data.fields[SALENO_FIELD.fieldApiName].label;
        }
    }

    async loadLatestData() {
        try {
            const data = await getOpportunity({ recordId: this.recordId });
            if (data) {
                const project = data.Project;

                /* Validation - 거래처 */
                if (data.AccountUse !== 'Y') {
                    Toast.show({
                        label: '오류',
                        message: '등록된 거래처가 승인되지 않았습니다. 사업지원팀에 문의하세요. / 거래처명: ' + data.AccountName,
                        mode: 'dismissible',
                        variant: 'error'
                    });
                    this.handleClose();
                    return;
                }

                /* Validation - 프로젝트 */
                if (project !== undefined) {
                    if (data.ProjectType === 'Major') {
                        if (data.ProjectUse !== 'Y' || data.ProjectIsErpCode !== 'Y') {
                            Toast.show({
                                label: '오류',
                                message: 'Major 유형의 프로젝트는 프로젝트 등록대상이고 사용여부가 Y일 때 수주등록을 할 수 있습니다. / 프로젝트명: ' + data.ProjectName,
                                mode: 'dismissible',
                                variant: 'error'
                            });
                            this.handleClose();
                            return;
                        }
                    } else if (data.ProjectType === 'Minor') {
                        if (data.ProjectIsErpCode === 'Y') {
                            if (data.ProjectUse !== 'Y') {
                                Toast.show({
                                    label: '오류',
                                    message: 'Minor 유형의 프로젝트는 프로젝트 등록대상일 경우, 사용여부가 Y일 때 수주등록을 할 수 있습니다. / 프로젝트명: ' + data.ProjectName,
                                    mode: 'dismissible',
                                    variant: 'error'
                                });
                                this.handleClose();
                                return;
                            }
                        }
                    }
                }

                // 화면에 표시할 레코드 필드값 할당
                this.isOrderPage = true;
                this.projectId = data.Project;
                this.projectCode = data.ProjectCode;
                this.projectUse = data.ProjectUse;
                this.accountId = data.AccountId;
                this.custCode = data.CustCode;
                this.useCustId = data.UseCust;
                this.useCustCode = data.UseCustCode;
                this.soAdmin = data.OwnerId;
                this.soAdminName = data.OwnerName;
                this.soAdminNo = data.OwnerEmpNo;
                this.soAdminDepartmentCode = data.OwnerDepartmentCode;
                this.soAdminDepartment = data.OwnerDepartmentCode;
                this.QRCDivision = data.QRCDivision;
                this.currency = data.Currency;
                this.currencyRate = data.CurrencyRate;
                this.quoteId = data.QuoteId;       // SyncedQuote__c Id
                this.quoteCoCd = data.QuoteCoCd;   // Case record-picker Co_Cd__c 필터값

                // 생성할 수주에 기회 기본값 적용
                this.orderInput[OPPORTUNITY_FIELD.fieldApiName] = data.OpportunityId;
                this.orderInput[PROJECT_FIELD.fieldApiName] = data.Project;
                this.orderInput[ACCOUNT_FIELD.fieldApiName] = data.AccountId;
                this.orderInput[USECUST_FIELD.fieldApiName] = data.UseCust;
                this.orderInput[OWNER_FIELD.fieldApiName] = data.OwnerId;
                this.orderInput[STATUS_FIELD.fieldApiName] = 'Draft';
                this.orderInput[QRCDIVISION_FIELD.fieldApiName] = data.QRCDivision;
                this.orderInput[CURRENCY_FIELD.fieldApiName] = data.Currency;
                this.orderInput[CURRENCYRATE_FIELD.fieldApiName] = data.CurrencyRate;
                this.orderProductInput[ORDERPRODUCTOPPOURTUNITY_FIELD.fieldApiName] = data.OpportunityId;
                this.orderProductInput[PROJECT_FIELD.fieldApiName] = data.Project;
                this.orderProductInput[ORDERPRODUCTACCOUNT_FIELD.fieldApiName] = data.AccountId;
                this.orderProductInput[USECUST_FIELD.fieldApiName] = data.UseCust;
                this.orderProductInput[ORDERPRODUCTQRCDIVISION_FIELD.fieldApiName] = data.QRCDivision;
                this.orderProductInput[CURRENCY_FIELD.fieldApiName] = data.Currency;
                this.orderProductInput[CURRENCYRATE_FIELD.fieldApiName] = data.CurrencyRate;

                // 기회 제품 목록 데이터 — Case 맵핑 결과 처리, QRC_Make_Yn__c 자동 계산, 행 선택 초기화
                this.opportunityLineItems = data.OpportunityLineItems.map(item => ({
                    ...item,
                    QRC_Make_Yn__c: this.getQrcMakeYn(item.CaseAnalysisDeptCd),
                    CaseAnalysisDeptLabel: this.getAnalysisDeptLabel(item.CaseAnalysisDeptCd),
                    isSelected: false   // 커스텀 테이블 행 선택 초기값
                }));

                if (data.Currency !== 'KRW') {
                    this.isForeignCurrency = true;
                }

                this.isLoading = false;
            }
        } catch (error) {
            Toast.show({
                label: '오류',
                message: '시스템 오류가 발생했습니다. 잠시 후 다시 시도하세요. / Error === ' + JSON.stringify(error),
                mode: 'dismissible',
                variant: 'error'
            });
        }
    }

    // Case record-picker 필터: SyncedQuote__c의 Co_Cd__c와 일치하는 Case만 검색
    get caseFilter() {
        if (!this.quoteCoCd) return null;
        return { criteria: [{ fieldPath: 'Co_Cd__c', operator: 'eq', value: this.quoteCoCd }] };
    }

    // 환종에 따른 단가/금액 컬럼 헤더 라벨
    get priceLabel() { return this.isForeignCurrency ? '단가(외화)' : '단가'; }
    get amtLabel()   { return this.isForeignCurrency ? '금액(외화)' : '금액'; }

    async connectedCallback() {
        try {
            await loadStyle(this, FileUpload);
        } catch (error) {
            Toast.show({
                label: '오류',
                message: '관리자에게 문의하세요. ' + JSON.stringify(error),
                mode: 'dismissible',
                variant: 'error'
            });
        }
    }

    /* 데이터 변경 이벤트 */
    handleChange(event) {
        const field = event.target.name;
        if (event.target.type === 'checkbox') {
            this.orderInput[field] = event.target.checked;
            this.orderProductInput[field] = event.target.checked;
        } else if (event.detail && event.detail.recordId) {
            this.orderInput[field] = event.detail.recordId;
            this.orderProductInput[field] = event.detail.recordId;
        } else {
            this.orderInput[field] = event.target.value;
            this.orderProductInput[field] = event.target.value;
        }
    }

    /* User 정보 수정 이벤트 */
    @wire(getRecord, { recordId: '$soAdmin', fields: [USER_NAME_FIELD, SALEDEPARTMENT_FIELD, SALENO_FIELD] })
    wiredUser({ data, error }) {
        if (data) {
            this.soAdminName = data.fields.Name.value || '';
            this.soAdminNo = data.fields.Emp_No__c.value || '';
            this.soAdminDepartmentCode = data.fields.Department__c.value || '';
            this.soAdminDepartment = data.fields.Department__c.value || '';
        } else if (error) {
            this.soAdminName = null;
            this.soAdminNo = null;
            this.soAdminDepartmentCode = null;
            this.soAdminDepartment = null;
        }
    }
    handleChangeUser(event) {
        const recordId = event.detail.recordId || null;
        const field = event.target.name;
        this.orderInput[field] = recordId;
        this.orderProductInput[field] = recordId;
        this.soAdmin = recordId;
        if (!recordId) {
            this.soAdminName = null;
            this.soAdminNo = null;
            this.soAdminDepartmentCode = null;
            this.soAdminDepartment = null;
        }
    }

    /* Account 정보 수정 이벤트 */
    custCd;
    useCustId;
    midCustId;
    accountId;

    @wire(getRecord, { recordId: '$useCustId', fields: [CUSTCD_FIELD, ACCOUNTQRCDIVISION_FIELD] })
    wiredUseCust({ data, error }) {
        if (data) {
            this.useCustCode = data.fields.Cust_Cd__c?.value || '';
            const displayValue = data.fields.Use_Cust_Qrc_Div__c?.displayValue || '';
            if (displayValue !== '') {
                const matched = this.optionQRCDivision.find(option =>
                    option.label === displayValue
                );
                this.QRCDivision = matched?.value || null;
                if (this.QRCDivision !== null) {
                    this.orderProductInput[ORDERPRODUCTQRCDIVISION_FIELD.fieldApiName] = this.QRCDivision;
                    this.orderInput[QRCDIVISION_FIELD.fieldApiName] = this.QRCDivision;
                }
            } else {
                Toast.show({
                    label: '필수값 누락',
                    message: '사용처에 사용처관할지가 입력되어있지 않습니다. 사용처관할지를 입력해주세요.',
                    mode: 'dismissible',
                    variant: 'error'
                });
            }
        } else if (error) {
            this.useCustCode = '';
        }
    }
    @wire(getRecord, { recordId: '$midCustId', fields: [CUSTCD_FIELD] })
    wiredMidCust({ data, error }) {
        if (data) {
            this.midCustCode = data.fields.Cust_Cd__c?.value || '';
        } else if (error) {
            this.midCustCode = '';
        }
    }
    @wire(getRecord, { recordId: '$accountId', fields: [CUSTCD_FIELD] })
    wiredAccount({ data, error }) {
        if (data) {
            this.custCode = data.fields.Cust_Cd__c?.value || '';
        } else if (error) {
            this.custCode = '';
        }
    }
    handleChangeAccount(event) {
        const field = event.target.name;
        const recordId = event.detail.recordId || null;
        this.orderInput[field] = recordId;
        this.orderProductInput[field] = recordId;

        switch (field) {
            case USECUST_FIELD.fieldApiName:
                this.useCustId = recordId;
                if (!recordId) this.useCustCode = null;
                break;
            case MIDCUST_FIELD.fieldApiName:
                this.midCustId = recordId;
                if (!recordId) this.midCustCode = null;
                break;
            case ACCOUNT_FIELD.fieldApiName:
                this.accountId = recordId;
                if (!recordId) this.custCode = null;
                break;
            default:
                break;
        }
    }

    /* 커스텀 테이블 행 선택 이벤트 — 개별 행 체크박스 */
    handleRowCheckbox(event) {
        const rowKey = event.target.dataset.id;
        const isChecked = event.target.checked;
        this.opportunityLineItems = this.opportunityLineItems.map(item => {
            if (item.OpportunityLineItem__c === rowKey) {
                return { ...item, isSelected: isChecked };
            }
            return item;
        });
        this.selectedRows = this.opportunityLineItems.filter(item => item.isSelected);
    }

    /* 커스텀 테이블 행 선택 이벤트 — 전체 선택/해제 */
    handleSelectAll(event) {
        const isChecked = event.target.checked;
        this.opportunityLineItems = this.opportunityLineItems.map(item => ({ ...item, isSelected: isChecked }));
        this.selectedRows = isChecked ? [...this.opportunityLineItems] : [];
    }

    /**
     * Case record-picker 변경 이벤트 핸들러
     * - 선택된 Case Id로 Analysys_Dept_Cd2__c 조회 → QRC_Make_Yn__c 자동 계산
     * - Case 선택 해제 시 Case__c·QRC_Make_Yn__c 초기화
     */
    async handleCaseChange(event) {
        const rowKey = event.target.dataset.id;
        const caseId = event.detail.recordId || null;

        const updatedItems = [...this.opportunityLineItems];
        const rowIndex = updatedItems.findIndex(item => item.OpportunityLineItem__c === rowKey);
        if (rowIndex === -1) return;

        const updatedItem = { ...updatedItems[rowIndex], Case__c: caseId, CaseMappingError: false };

        if (caseId) {
            // Case 선택: Analysys_Dept_Cd2__c 조회 → 분석처 표시 + QRC_Make_Yn__c 자동 계산
            this.isLoading = true;
            try {
                const analysisDeptCd = await getCaseAnalysisDept({ caseId });
                updatedItem.CaseAnalysisDeptCd = analysisDeptCd;
                updatedItem.CaseAnalysisDeptLabel = this.getAnalysisDeptLabel(analysisDeptCd);
                updatedItem.QRC_Make_Yn__c = this.getQrcMakeYn(analysisDeptCd);
            } catch (error) {
                Toast.show({
                    label: '오류',
                    message: 'Repair No 데이터 조회 중 오류가 발생했습니다. / Error = ' + error.body?.message,
                    mode: 'dismissible',
                    variant: 'error'
                });
            } finally {
                this.isLoading = false;
            }
        } else {
            // Case 선택 해제: 분석처 초기화, QRC 제작여부는 기본값 'N' 복원
            updatedItem.CaseAnalysisDeptCd = null;
            updatedItem.CaseAnalysisDeptLabel = null;
            updatedItem.QRC_Make_Yn__c = this.getQrcMakeYn(null);
        }

        updatedItems[rowIndex] = updatedItem;
        this.opportunityLineItems = updatedItems;
        // 선택 상태 동기화
        this.selectedRows = this.opportunityLineItems.filter(item => item.isSelected);
    }

    /* QRC_Make_Yn__c 선택목록 직접 변경 이벤트 핸들러 (사용자 수동 수정) */
    handleQrcMakeYnChange(event) {
        const rowKey = event.target.dataset.id;
        const value = event.detail.value;
        this.opportunityLineItems = this.opportunityLineItems.map(item => {
            if (item.OpportunityLineItem__c === rowKey) {
                return { ...item, QRC_Make_Yn__c: value };
            }
            return item;
        });
        this.selectedRows = this.opportunityLineItems.filter(item => item.isSelected);
    }

    /**
     * Case.Analysys_Dept_Cd2__c 값 기준으로 QRC_Make_Yn__c 계산
     * - 대산QRC·영남QRC·여수QRC → 'Y'
     * - 분석처 없음·고객지원팀·김포QRC·기타 → 'N' (기본값)
     */
    getQrcMakeYn(analysisDeptCd) {
        if (['150503', '150501', '150502'].includes(analysisDeptCd)) return 'Y';
        return 'N';
    }

    getAnalysisDeptLabel(value) {
        if (!value) return null;
        return this.analysisDeptLabelMap[value] || value;
    }

    handleClose() {
        this.isOrderPage = false;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                objectApiName: 'Opportunity',
                actionName: 'view'
            }
        }, true);
    }

    async handleSave() {
        // 필수값 검사
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-record-picker, lightning-combobox')]
            .reduce((validSoFar, inputCmp) => {
                inputCmp.reportValidity();
                return validSoFar && inputCmp.checkValidity();
            }, true);
        if (!allValid) {
            Toast.show({
                label: '오류',
                message: '입력 값을 확인해주세요.',
                mode: 'dismissible',
                variant: 'error'
            });
            return;
        }

        // isSelected 플래그 기준으로 선택된 행의 최신 데이터 조회
        // (Case record-picker 변경 후 Case__c·QRC_Make_Yn__c 최신 값 포함)
        const latestSelectedRows = this.opportunityLineItems.filter(item => item.isSelected);

        let orderItems = [];
        if (latestSelectedRows.length > 0) orderItems = latestSelectedRows.map(item => ({ ...item, ...this.orderProductInput }));

        // 생성할 레코드 데이터 생성
        const fields = { ...this.orderInput };
        const opptyItems = latestSelectedRows;
        let createData = [];
        if (orderItems.length === 0) {
            createData = [{ apiName: ORDER_OBJECT.objectApiName, fields }];
        } else {
            createData = [
                { apiName: ORDER_OBJECT.objectApiName, fields },
                { apiName: ORDERPRODUCT_OBJECT.objectApiName, orderItems },
                { apiName: OPPORTUNITY_OBJECT.objectApiName, opptyItems }
            ];
        }

        this.isLoading = true;
        try {
            const data = await createRecord({ liDatas: createData });
            if (data) {
                const result = await requestAPI({ mData: data });
                Toast.show({
                    label: result.label,
                    message: result.message,
                    mode: 'dismissible',
                    variant: result.status
                });
                if (result.statusCode === 200) {
                    this[NavigationMixin.Navigate]({
                        type: 'standard__recordPage',
                        attributes: {
                            recordId: this.recordId,
                            objectApiName: OPPORTUNITY_OBJECT.objectApiName,
                            actionName: 'view'
                        }
                    }, 500);
                }
            }
        } catch (error) {
            Toast.show({
                label: '오류',
                message: '수주등록을 실패하였습니다. / Error = ' + error.body.message,
                mode: 'dismissible',
                variant: 'error'
            });
        } finally {
            this.isLoading = false;
        }
    }
}