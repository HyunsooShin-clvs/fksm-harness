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
*파일명: create_Opportunity
*작성자: hsshin
*생성일자: 2025-09-19
*파일설명: 기회 생성화면
*주요기능: 프로젝트 및 패키지에서 기회 레코드 생성화면 개발


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/

import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { getPicklistValuesByRecordType } from 'lightning/uiObjectInfoApi';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { getRecord } from 'lightning/uiRecordApi';
import { createRecord } from 'lightning/uiRecordApi';
import { CloseActionScreenEvent } from 'lightning/actions';
import { refreshApex } from '@salesforce/apex';
import Toast from 'lightning/toast';

/* 프로젝트 개체 및 필드 */
import PROJECT_OBJECT from '@salesforce/schema/Project__c';
import PROJECT_USECUST_FIELD from '@salesforce/schema/Project__c.Use_Cust__c';
import PROJECT_EPC_FIELD from '@salesforce/schema/Project__c.EPC__c';
import PROJECT_STAGE_FIELD from '@salesforce/schema/Project__c.Stage__c';
import PROJECTTYPE_FIELD from '@salesforce/schema/Project__c.Project_Type__c';

/* 패키지 개체 및 필드 */
import PACKAGE_OBJECT from '@salesforce/schema/Package__c';
import PACKAGE_USECUST_FIELD from '@salesforce/schema/Package__c.Use_Cust__c';
import PACKAGE_EPC_FIELD from '@salesforce/schema/Package__c.EPC__c';
import PACKAGE_PROJECT_FIELD from '@salesforce/schema/Package__c.Project__c';
import PACKAGE_PROJECT_STAGE_FIELD from '@salesforce/schema/Package__c.F_Project_Stage__c';
import PACKAGE_EQUIPTMENT_TYPE_FIELD from '@salesforce/schema/Package__c.Equipment_Type_Package__c';
import PACKAGE_PROEJCT_TYPE_FIELD from '@salesforce/schema/Package__c.F_Project_Type__c';

/* 거래처 개체 및 필드 */
import ACCOUNT_OBJECT from '@salesforce/schema/Account';
import ACCOUNT_ID_FIELD from '@salesforce/schema/Account.Id';

/* 기회 개체 및 필드 */
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';
import NAME_FIELD from '@salesforce/schema/Opportunity.Name';
import ACCOUNT_FIELD from '@salesforce/schema/Opportunity.AccountId';
import ENDUSER_FIELD from '@salesforce/schema/Opportunity.Use_Cust__c';
import EPC_FIELD from '@salesforce/schema/Opportunity.EPC__c';
import PACKAGE_FIELD from '@salesforce/schema/Opportunity.Package__c';
import PROJECT_FIELD from '@salesforce/schema/Opportunity.Project__c';
import STAGE_FIELD from '@salesforce/schema/Opportunity.StageName';
import RECORDTYPE_FIELD from '@salesforce/schema/Opportunity.RecordTypeId';
import CURRENCY_FIELD from '@salesforce/schema/Opportunity.CurrencyIsoCode';
import CLOSEDATE_FIELD from '@salesforce/schema/Opportunity.CloseDate';
import TYPE_FIELD from '@salesforce/schema/Opportunity.Type';
import EQUIPMENTTYPE_FIELD from '@salesforce/schema/Opportunity.Equipment_Type__c';
import EXPECTEDCLOSEDATE_FIELD from '@salesforce/schema/Opportunity.Expected_CloseDate__c';
import FORECASTSTATUS_FIELD from '@salesforce/schema/Opportunity.Forecast_Status__c';
import DESCRIPTION_FIELD from '@salesforce/schema/Opportunity.Description';
import AMOUNT_FIELD from '@salesforce/schema/Opportunity.Amount';
import PROJECTSTAGE_FIELD from '@salesforce/schema/Opportunity.Project_Stage__c';
import OEM_FIELD from '@salesforce/schema/Opportunity.OEM__c';

/* 사용자 정의 라벨 */
import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonClose from '@salesforce/label/c.Button_Close';
import buttonSave from '@salesforce/label/c.Button_Save';
import buttonNext from '@salesforce/label/c.Button_Next';
import buttonPrevious from '@salesforce/label/c.Button_Previous';
import labelDefaultOption from '@salesforce/label/c.Label_DefaultOption';
import labelPlaceholder from '@salesforce/label/c.Label_Placeholder';

const FIRSTFIT = 'First Fit';
const AFTERMARKET = 'After Market';
const UNITPRICECONTRACT = '단가계약';

export default class Create_Opportunity extends NavigationMixin(LightningElement) {

    /* 사용자 정의 라벨 변수 */
    label = {
        buttonCancel,
        buttonClose,
        buttonSave,
        buttonNext,
        buttonPrevious,
        labelDefaultOption,
        labelPlaceholder
    };

    /* 화면 처리 관련 변수 */
    @track isRecordTypePage = true;
    @track isTypePage = false;
    @track isCreatePage_Firstfit = false;
    @track isCreatePage_AfterMarket = false;
    @track isPackageDisabled = false;
    @track isProjectDisabled = true;
    @track isLoading = true;
    @track isFirstFit;
    @track isAfterMarket;
    @track isRequiredEPC = false;

    /* 개체 관련 변수 */
    @api recordId;
    @api objectApiName;

    /* 기회 레코드 변수 */
    @track opportunityInput = {};
    @track projectId;
    @track packageId;
    @track accountId;
    @track useCustId;
    @track oemId;
    @track epcId;
    @track type;
    @track projectStageName;
    @track equipmentType;
    @track forecastStatus;
    @track stageName = '검토';
    @track currency = 'KRW';
    @track selectedRecordTypeLabel;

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

    /* 조회 필드 Attribute */
    // 프로젝트
    get projectFilter() {
        console.log('projectFilter getter start');
        if (!this.accountId) return null;
        
        if (this.objectApiName === ACCOUNT_OBJECT.objectApiName) {
            console.log('프로젝트_구매용 필터적용');
            console.log('this.accountId === ', this.accountId);
            return {
                criteria: [
                    {
                        fieldPath: 'Use_Cust__c',
                        operator: 'eq',
                        value: this.accountId
                    }
                ]
            }
        }
    }

    // 패키지
    get packageFilter() {
        console.log('packageFilter getter start');
        console.log('this.projectId === ', this.projectId);
        if (!this.projectId) return null;

        if (this.type === '프로젝트_구매용') {
            console.log('프로젝트_구매용 필터적용');
            return {
                criteria: [
                    {
                        fieldPath: 'Project__c',
                        operator: 'eq',
                        value: this.projectId
                    },
                    {
                        fieldPath: 'Type__c',
                        operator: 'eq',
                        value: 'OEM Bidding'
                    }
                ]
            }

        } else if (this.type === '프로젝트_예산용') {
            console.log('프로젝트_예산용 필터적용');
            return {
                criteria: [
                    {
                        fieldPath: 'Project__c',
                        operator: 'eq',
                        value: this.projectId
                    },
                    {
                        fieldPath: 'Type__c',
                        operator: 'eq',
                        value: 'EPC Bidding'
                    }
                ]
            }
        }
    }
    packageDisplayInfo = {primaryField: 'Name',additionalFields: ['F_ProjectName__c']};

    get fields() {
        switch (this.objectApiName) {
            case PROJECT_OBJECT.objectApiName:
                return [PROJECT_USECUST_FIELD, PROJECT_EPC_FIELD, PROJECT_STAGE_FIELD, PROJECTTYPE_FIELD];
            case PACKAGE_OBJECT.objectApiName:
                return [PACKAGE_USECUST_FIELD, PACKAGE_EPC_FIELD, PACKAGE_PROJECT_FIELD, PACKAGE_PROJECT_STAGE_FIELD, PACKAGE_PROEJCT_TYPE_FIELD];
            case ACCOUNT_OBJECT.objectApiName:
                return [ACCOUNT_ID_FIELD];
            default:
                return [];
        }
    }

    /* 현재 페이지의 개체 정보 확인 - Project || Package || Account */
    @wire(getRecord, { recordId: '$recordId', fields: '$fields' })
    wiredRecord({ error, data }) {
        console.log('wiredRecord Start');
        
        if (data) {
            console.log('wiredRecord data === ', JSON.stringify(data));
            console.log('this.objectApiName === ', this.objectApiName);
            this.opportunityInput[STAGE_FIELD.fieldApiName] = this.stageName;            
            this.opportunityInput[CURRENCY_FIELD.fieldApiName] = this.currency;            

            switch (this.objectApiName) {
                case PROJECT_OBJECT.objectApiName:
                    this.projectId = data.id;
                    this.useCustId = data.fields.Use_Cust__c.value;  
                    this.epcId = data.fields.EPC__c.value;
                    this.projectStageName = data.fields.Stage__c.value;
                    if (data.fields.Project_Type__c.value === 'Major') this.isRequiredEPC = true;
                    this.opportunityInput[PROJECT_FIELD.fieldApiName] = data.id;
                    this.opportunityInput[ENDUSER_FIELD.fieldApiName] = data.fields.Use_Cust__c.value;
                    this.opportunityInput[EPC_FIELD.fieldApiName] = data.fields.EPC__c.value;
                    this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = data.fields.Stage__c.value;
                    this.isLoading = false;
                    break;

                case PACKAGE_OBJECT.objectApiName:
                    if (data.fields.F_Project_Type__c.value === 'Major') this.isRequiredEPC = true;
                    this.packageId = data.id;
                    this.useCustId = data.fields.Use_Cust__c.value;  
                    this.epcId = data.fields.EPC__c.value;  
                    this.projectId = data.fields.Project__c.value;
                    this.projectStageName = data.fields.F_Project_Stage__c.value;
                    this.opportunityInput[PACKAGE_FIELD.fieldApiName] = data.id;
                    this.opportunityInput[ENDUSER_FIELD.fieldApiName] = data.fields.Use_Cust__c.value;
                    this.opportunityInput[EPC_FIELD.fieldApiName] = data.fields.EPC__c.value;
                    this.opportunityInput[PROJECT_FIELD.fieldApiName] = data.fields.Project__c.value;
                    this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = data.fields.F_Project_Stage__c.value;
                    this.isPackageDisabled = true;
                    this.isLoading = false;
                    break;
                    
                case ACCOUNT_OBJECT.objectApiName:
                    this.accountId = data.id;
                    this.opportunityInput[ACCOUNT_FIELD.fieldApiName] = data.id;
                    this.isProjectDisabled = false;
                    this.isLoading = false;
                    break;
            } 
            
        } else if (error) {
            console.error(JSON.stringify(error));
            Toast.show({
                label: '오류',
                message: '오류가 발생했습니다. 다시 시도해주세요.',
                mode: 'dismissible',
                variant: 'error'
            });
            this.handleClose(this.objectApiName, this.recordId);
            return;
        }
    }

    /* 레코드 유형 Label 확인 메서드 */
    getSelectedLabel(recordTypeId) {
        const selectedOption = this.optionRecordType.find(opt => opt.value === recordTypeId);
        this.selectedRecordTypeLabel = selectedOption.label;
        return selectedOption ? selectedOption.label : null
    }

    /* 거래처 정보 수정 이벤트 */
    handleChangeAccount(event) {
        console.log('handleChangeAccount Start');
        const selectedLabel = this.getSelectedLabel(this.selectedRecordTypeId);
        const recordId = event.detail.recordId || null;
        const field = event.target.name;
        this.opportunityInput[field] = recordId;
        this.accountId = recordId;
        if (selectedLabel === FIRSTFIT) {
            this.opportunityInput[OEM_FIELD.fieldApiName] = recordId;
            this.oemId = recordId;
        } 
        if (!recordId) {
            this.accountId = null;
            this.oemId = null;
            this.opportunityInput[field] = null;
            this.opportunityInput[OEM_FIELD.fieldApiName] = null;
        }
    }

    /* 프로젝트 정보 수정 이벤트 */
    @wire(getRecord, { recordId: '$projectId', fields: [PROJECT_USECUST_FIELD, PROJECT_STAGE_FIELD] })
    wiredProject({ data, error }) {
        console.log('wiredProject start');
        if (data) {
            this.useCustId = data.fields.Use_Cust__c.value;
            this.projectStageName = data.fields.Stage__c.value;
            this.opportunityInput[ENDUSER_FIELD.fieldApiName] = data.fields.Use_Cust__c.value;
            this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = data.fields.Stage__c.value;
        } else if (error) {
            this.useCustId = null;
            this.projectStageName = null;
            this.opportunityInput[ENDUSER_FIELD.fieldApiName] = null;
            this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = null;
        }
    }
    handleChangeProejct(event) {
        console.log('handleChangeProejct Start');
        const recordId = event.detail.recordId || null;
        const field = event.target.name;
        this.opportunityInput[field] = recordId;
        this.projectId = recordId;
        this.packageId = null;
        if (!recordId) {
            this.opportunityInput[field] = null;
            this.projectId = null;
        }
    }    

    /* 패키지 정보 수정 이벤트 */
    @wire(getRecord, { recordId: '$packageId', fields: [PACKAGE_EQUIPTMENT_TYPE_FIELD, PACKAGE_EPC_FIELD] })
    wiredPackage({ data, error }) {
        console.log('wiredPackage start');
        if (data) {
            this.epcId = data.fields.EPC__c.value;
            this.equipmentType = data.fields.Equipment_Type_Package__c.value;
            this.opportunityInput[EPC_FIELD.fieldApiName] = data.fields.EPC__c.value;
            this.opportunityInput[EQUIPMENTTYPE_FIELD.fieldApiName] = data.fields.Equipment_Type_Package__c.value;
        } else if (error) {
            this.epcId = null;
            this.equipmentType = null;
            this.opportunityInput[EPC_FIELD.fieldApiName] = null;
            this.opportunityInput[EQUIPMENTTYPE_FIELD.fieldApiName] = null;
        }
    }
    handleChangePackage(event) {
        console.log('handleChangePackage Start');
        const recordId = event.detail.recordId || null;
        const field = event.target.name;
        this.opportunityInput[field] = recordId;
        this.packageId = recordId;
        if (!recordId) {
            this.opportunityInput[field] = null;
            this.packageId = null;
        }
    }

    /* 기회 필드 정보 */
    @track nameLabel;
    @track accountLabel = '거래처';
    @track endUserLabel;
    @track epcLabel;
    @track packageLabel;
    @track projectlabel;
    @track stageLabel;
    @track recordTypeLabel;
    @track currencyLabel;
    @track equipmentTypeLabel;
    @track typeLabel;
    @track expectedCloseDateLabel;
    @track forecastStatusLabel;
    @track descriptionLabel;
    @track amountLabel;
    @track projectStageLabel;
    @track oemLabel;

    /* 선택목록 값 정의 */
    @track selectedRecordTypeId;
    @track optionRecordType = [];
    @track optionStage = [];
    @track optionType = [];
    @track optionCurrency = [];
    @track optionEquipmentType = [];
    @track optionForecastStatus = [];
    @track optionProjectStage = [];

    @wire(getObjectInfo, { objectApiName: OPPORTUNITY_OBJECT })
    wiredOpportunityObject({ error, data }) {
        if (data) {
            
            /* 필드 이름 정의 */
            this.nameLabel = data.fields[NAME_FIELD.fieldApiName].label;
            this.endUserLabel = data.fields[ENDUSER_FIELD.fieldApiName].label;
            this.epcLabel = data.fields[EPC_FIELD.fieldApiName].label;
            this.packageLabel = data.fields[PACKAGE_FIELD.fieldApiName].label;
            this.projectLabel = data.fields[PROJECT_FIELD.fieldApiName].label;
            this.stageLabel = data.fields[STAGE_FIELD.fieldApiName].label;
            this.recordTypeLabel = data.fields[RECORDTYPE_FIELD.fieldApiName].label;
            this.equipmentTypeLabel = data.fields[EQUIPMENTTYPE_FIELD.fieldApiName].label;
            this.currencyLabel = data.fields[CURRENCY_FIELD.fieldApiName].label;
            this.typeLabel = data.fields[TYPE_FIELD.fieldApiName].label;
            this.expectedCloseDateLabel = data.fields[EXPECTEDCLOSEDATE_FIELD.fieldApiName].label;
            this.forecastStatusLabel = data.fields[FORECASTSTATUS_FIELD.fieldApiName].label;
            this.descriptionLabel = data.fields[DESCRIPTION_FIELD.fieldApiName].label;
            this.amountLabel = data.fields[AMOUNT_FIELD.fieldApiName].label;
            this.projectStageLabel = data.fields[PROJECTSTAGE_FIELD.fieldApiName].label;
            this.oemLabel = data.fields[OEM_FIELD.fieldApiName].label;
        
            // RecordType 옵션 구성
            this.optionRecordType = Object.values(data.recordTypeInfos)
                .filter(rti => rti.available && !rti.master)
                .map(rti => ({
                    label: rti.name,
                    value: rti.recordTypeId
                }));

            // 기본 RecordType 세팅
            this.selectedRecordTypeId = data.defaultRecordTypeId;
            const selectedLabel = this.getSelectedLabel(this.selectedRecordTypeId);
            if (selectedLabel === AFTERMARKET) {
                this.isFirstFit = false;
                this.isAfterMarket = true;
            } else  {
                this.isFirstFit = true;
                this.isAfterMarket = false;
            }
        }
    }

    /* 선택목록 wired 값 */
    picklistValueWireResult;

    @wire(getPicklistValuesByRecordType, { objectApiName: OPPORTUNITY_OBJECT, recordTypeId: '$selectedRecordTypeId' })
    wiredOpportunityPicklist({ error, data }) {
        if (data) {
            this.picklistValueWireResult = data;
            const nonePicklist = { "attributes":null,"label": labelDefaultOption, "validFor":[], "value":"" };
            this.optionStage = data.picklistFieldValues[STAGE_FIELD.fieldApiName].values;
            this.optionType = data.picklistFieldValues[TYPE_FIELD.fieldApiName].values;
            this.optionCurrency = data.picklistFieldValues[CURRENCY_FIELD.fieldApiName].values;
            this.optionEquipmentType = data.picklistFieldValues[EQUIPMENTTYPE_FIELD.fieldApiName].values;
            this.optionForecastStatus = [ nonePicklist, ...data.picklistFieldValues[FORECASTSTATUS_FIELD.fieldApiName].values];
            this.optionProjectStage = data.picklistFieldValues[PROJECTSTAGE_FIELD.fieldApiName].values;
        }
    }

    /* 다음 버튼 */
    handleNext(event) {
        console.log('handleNext start');
        const eventName = event.target.name;
        const selectedLabel = this.getSelectedLabel(this.selectedRecordTypeId);
        
        /* 레코드 유형 페이지의 Next 버튼 */
        if (eventName === 'nextRecordType') {
            console.log('handleNext start in nextRecordType');
            if (!this.selectedRecordTypeId) {
                Toast.show({
                    label: '오류',
                    message: '레코드 유형을 선택해 주세요',
                    mode: 'dismissible',
                    variant: 'error'
                });
                return;
            }

            this.isRecordTypePage = false;
            this.isTypePage = true;
            this.forecastStatus = '포함';

            /* 프로젝트, 패키지 기회생성 페이지 */
            if (this.objectApiName === PROJECT_OBJECT.objectApiName || this.objectApiName === PACKAGE_OBJECT.objectApiName) {
                if (selectedLabel === FIRSTFIT) {
                    this.accountId = null;
                } else if (selectedLabel === AFTERMARKET) {
                    this.accountId = this.useCustId;
                } else if (selectedLabel === UNITPRICECONTRACT) {
                    this.accountId = null;
                }
                this.oemId = null;
                return;
            }

            /* 거래처 기회생성 페이지 */
            if (this.objectApiName === ACCOUNT_OBJECT.objectApiName) {
                if (selectedLabel === FIRSTFIT) {
                    this.oemId = this.accountId;
                    this.opportunityInput[OEM_FIELD.fieldApiName] = this.oemId;
                    
                    this.projectId = null;
                    this.packageId = null;
                    this.useCustId = null;
                    this.epcId = null;
                    this.equipmentType = null;
                    this.projectStageName = null;
                    this.opportunityInput[PROJECT_FIELD.fieldApiName] = null;
                    this.opportunityInput[PACKAGE_FIELD.fieldApiName] = null;
                    this.opportunityInput[ENDUSER_FIELD.fieldApiName] = null;
                    this.opportunityInput[EPC_FIELD.fieldApiName] = null;
                    this.opportunityInput[EQUIPMENTTYPE_FIELD.fieldApiName] = null;
                    this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = null;
                } else if (selectedLabel === AFTERMARKET) {
                    this.useCustId = this.accountId;
                    this.opportunityInput[ENDUSER_FIELD.fieldApiName] = this.accountId;
                    
                    this.oemId = null;
                    this.opportunityInput[OEM_FIELD.fieldApiName] = null;
                } else if (selectedLabel === UNITPRICECONTRACT) {
    
                    this.projectId = null;
                    this.packageId = null;
                    this.useCustId = null;
                    this.epcId = null;
                    this.equipmentType = null;
                    this.projectStageName = null;
                    this.opportunityInput[PROJECT_FIELD.fieldApiName] = null;
                    this.opportunityInput[PACKAGE_FIELD.fieldApiName] = null;
                    this.opportunityInput[ENDUSER_FIELD.fieldApiName] = null;
                    this.opportunityInput[EPC_FIELD.fieldApiName] = null;
                    this.opportunityInput[EQUIPMENTTYPE_FIELD.fieldApiName] = null;
                    this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = null;
                }
                return;
            }
        } 
        
        /* 기회 유형 페이지의 Next 버튼 */
        if (eventName === 'nextType') {
            console.log('handleNext start in nextType');
            if (!this.type) {
                Toast.show({
                    label: '오류',
                    message: '유형을 선택해 주세요',
                    mode: 'dismissible',
                    variant: 'error'
                });
                return;
            }

            this.isRecordTypePage = false;
            this.isTypePage = false;

            if (selectedLabel === FIRSTFIT) {
                if (this.type === '프로젝트_예산용') {
                    this.forecastStatus = '미포함';
                    this.opportunityInput[FORECASTSTATUS_FIELD.fieldApiName] = '미포함';
                } else {
                    this.forecastStatus = '포함';
                    this.opportunityInput[FORECASTSTATUS_FIELD.fieldApiName] = '포함';
                }
            } else if (selectedLabel === UNITPRICECONTRACT) {
                this.forecastStatus = '미포함';
                this.opportunityInput[FORECASTSTATUS_FIELD.fieldApiName] = '미포함';
            }

            if (this.isFirstFit) {
                this.isCreatePage_Firstfit = true;
                this.isCreatePage_AfterMarket = false;
                return;
            }
            if (this.isAfterMarket) {
                this.isCreatePage_Firstfit = false;
                this.isCreatePage_AfterMarket = true;    
                return;
            }
            return;
        }
    }

    /* 이전 버튼 */
    handlePrevious(event) {
        console.log('handlePrevious start');
        const eventName = event.target.name;

        /* 유형 선택 이전 버튼 */
        if (eventName === 'previousType') {
            console.log('handlePrevious start in previousType');
            this.isRecordTypePage = true;
            this.isTypePage = false;
            this.isCreatePage_Firstfit = false;
            this.isCreatePage_AfterMarket = false;
            return;
        }
        
        /* 레코드 생성 이전 버튼 */
        if (eventName === 'previousCreate') {
            console.log('handlePrevious start in previousCreate');
            this.isRecordTypePage = false;
            this.isTypePage = true;
            this.isCreatePage_Firstfit = false;
            this.isCreatePage_AfterMarket = false;
            return;
        }
    }

    handleClose(objectApiName, recordId) {
        this.isRecordTypePage = false;
        this.isTypePage = false;
        this.isPackageDisabled = false;
        this.isCreatePage_Firstfit = false;
        this.isCreatePage_AfterMarket = false;

        if (objectApiName === undefined || recordId === undefined) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.recordId,
                    objectApiName: this.objectApiName,
                    actionName: 'view'
                }
            }, 500);
            this.dispatchEvent(new CloseActionScreenEvent());

        } else {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: recordId,
                    objectApiName: objectApiName,
                    actionName: 'view'
                }
            }, 500);
            this.dispatchEvent(new CloseActionScreenEvent());
        }
    }

    handleChange(event) {
        console.log('handleChange Start');
        const field = event.target.name;
        if (event.target.type === 'checkbox') {
            // Checkbox → Boolean
            this.opportunityInput[field] = event.target.checked;
        } else if (event.detail && event.detail.recordId) {
            // Record Picker → recordId
            this.opportunityInput[field] = event.detail.recordId;
        } else {
            // 일반 input
            this.opportunityInput[field] = event.target.value;
        }

        if (field === TYPE_FIELD.fieldApiName) {
            this.type = event.target.value;
        }

        if (field === RECORDTYPE_FIELD.fieldApiName) {
            this.selectedRecordTypeId = event.target.value;
            const selectedLabel = this.getSelectedLabel(this.selectedRecordTypeId);
            this.selectedRecordTypeLabel = selectedLabel;
            if (selectedLabel === AFTERMARKET) {
                this.isFirstFit = false;
                this.isAfterMarket = true;
            } else {
                this.isFirstFit = true;
                this.isAfterMarket = false;
            }
            
            this.optionType = [];
            this.type = undefined;
            refreshApex(this.picklistValueWireResult);
        }
    }

    /* 저장 버튼 */
    handleSave(event) {
        event.preventDefault();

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

        this.opportunityInput[CLOSEDATE_FIELD.fieldApiName] = this.opportunityInput[EXPECTEDCLOSEDATE_FIELD.fieldApiName];
        this.opportunityInput[FORECASTSTATUS_FIELD.fieldApiName] = this.forecastStatus;
        // this.opportunityInput[ACCOUNT_FIELD.fieldApiName] = this.accountId;
        // this.opportunityInput[ENDUSER_FIELD.fieldApiName] = this.useCustId;
        // this.opportunityInput[EPC_FIELD.fieldApiName] = this.epcId;
        // if (this.oemId !== null && this.oemId !== undefined) this.opportunityInput[OEM_FIELD.fieldApiName] = this.oemId;
        // if (this.equipmentType !== null && this.equipmentType !== undefined) this.opportunityInput[EQUIPMENTTYPE_FIELD.fieldApiName] = this.equipmentType;
        // this.opportunityInput[PROJECTSTAGE_FIELD.fieldApiName] = this.projectStageName;

        const fields = { ...this.opportunityInput };
        const recordInput = { apiName: OPPORTUNITY_OBJECT.objectApiName, fields };

        createRecord(recordInput)
            .then(data => {
                console.log('data === ', JSON.stringify(data));
                Toast.show({
                    label: '성공',
                    message: '기회가 생성되었습니다. / ' + data.id,
                    mode: 'dismissible',
                    variant: 'success'
                });
                this.handleClose(OPPORTUNITY_OBJECT.objectApiName, data.id);
            })
            .catch(error => {
                console.error('error === ', JSON.stringify(error));
                console.error('error === ', error.body.output.errors[0].message);
                Toast.show({
                    label: '오류',
                    message: '기회 생성중에 오류가 발생했습니다. / ' + error.body.output.errors[0].message,
                    mode: 'dismissible',
                    variant: 'error'
                });
            })
    }
}