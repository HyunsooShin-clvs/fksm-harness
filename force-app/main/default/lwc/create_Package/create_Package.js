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
*파일명: create_Package
*작성자: hsshin
*생성일자: 2025-09-17
*파일설명: 패키지 생성화면
*주요기능: 프로젝트에서 패키지 레코드 생성화면 개발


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
import Toast from 'lightning/toast';

import getPackageNo from '@salesforce/apex/Ctr_CreateRecord.getPackageNo';

/* 기회 개체 */
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';

/* 프로젝트 필드 */
import ENDUSER from '@salesforce/schema/Project__c.Use_Cust__c';
import EPC from '@salesforce/schema/Project__c.EPC__c';
import PROJECT from '@salesforce/schema/Project__c.Id';
import PROJECTTYPE from '@salesforce/schema/Project__c.Project_Type__c';

/* 패키지 개체 및 필드 */
import PACKAGE_OBJECT from '@salesforce/schema/Package__c';
import ENDUSER_FIELD from '@salesforce/schema/Package__c.Use_Cust__c';
import EPC_FIELD from '@salesforce/schema/Package__c.EPC__c';
import EQUIPMNETQUANTITY_FIELD from '@salesforce/schema/Package__c.Quantity_Equipment__c';
import GTECQUOTEREQ_FIELD from '@salesforce/schema/Package__c.GTEC_Quote_Ref__c';
import ITEMQUANTITY_FIELD from '@salesforce/schema/Package__c.Quantity_Item__c';
import MRNO_FIELD from '@salesforce/schema/Package__c.MR_No__c';
import SPAREDTAIL_FIELD from '@salesforce/schema/Package__c.Spare_Detail__c';
import HASSPARE_FIELD from '@salesforce/schema/Package__c.Has_Spare__c';
import CATEGORYDETAILDESCRIPTION_FIELD from '@salesforce/schema/Package__c.Category_Detail_Description__c';
import STAGE_FIELD from '@salesforce/schema/Package__c.Stage__c';
import DESCRIPTION_FIELD from '@salesforce/schema/Package__c.Description__c';
import TYPE_FIELD from '@salesforce/schema/Package__c.Type__c';
import NAME_FIELD from '@salesforce/schema/Package__c.Name';
import PROJECT_FIELD from '@salesforce/schema/Package__c.Project__c';
import SEQ_FIELD from '@salesforce/schema/Package__c.Seq__c';
import PACKAGENO_FIELD from '@salesforce/schema/Package__c.Package_No__c';
import EQUIPMENTTYPEPACKAGE_FIELD from '@salesforce/schema/Package__c.Equipment_Type_Package__c';

/* 사용자 정의 라벨 */
import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonClose from '@salesforce/label/c.Button_Close';
import buttonSave from '@salesforce/label/c.Button_Save';
import buttonNext from '@salesforce/label/c.Button_Next';
import buttonPrevious from '@salesforce/label/c.Button_Previous';
import labelPlaceholder from '@salesforce/label/c.Label_Placeholder';

const FIELDS = [PROJECT, ENDUSER, EPC, PROJECTTYPE];

export default class Create_Package extends NavigationMixin(LightningElement) {

    /* 사용자 정의 라벨 변수 */
    label = {
        buttonCancel,
        buttonClose,
        buttonSave,
        buttonNext,
        buttonPrevious,
        labelPlaceholder
    };

    @api recordId;
    @api objectApiName;

    /* 화면 처리 관련 변수 */
    @track isTypePage = true;
    @track isCreatePage = false;
    @track isLoading = false;
    @track isRequiredEPC = false;
    @track isRequiredHasSpare = false;

    /* 패키지 레코드 변수 */
    @track packageInput = {};
    @track type;
    @track useCust;
    @track epc;
    @track projectId;
    @track stageName = '검토';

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

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredRecord({ error, data }) {
        console.log('wiredRecord Start');

        if (data) {
            console.log('wiredRecord data === ', JSON.stringify(data));
            this.projectId = data.id;
            this.useCust = data.fields.Use_Cust__c.value;
            this.epc = data.fields.EPC__c.value;
            this.projectType = data.fields.Project_Type__c.value;
            this.packageInput[PROJECT_FIELD.fieldApiName] = data.id;
            this.packageInput[ENDUSER_FIELD.fieldApiName] = data.fields.Use_Cust__c.value;
            this.packageInput[EPC_FIELD.fieldApiName] = data.fields.EPC__c.value;
            this.packageInput[STAGE_FIELD.fieldApiName] = this.stageName;

            if (this.projectType === 'Major') {
                this.isRequiredEPC = true;
                this.isRequiredHasSpare = true;
            }
        }
    }

    /* 패키지 필드 정보 */
    @track nameLabel;
    @track projectLabel;
    @track endUserLabel;
    @track epcLabel;
    @track typeLabel;
    @track stageLabel;
    @track equipmentTypeLabel;
    @track mrNoLabel;
    @track gtecLabel;
    @track descriptionLabel;
    @track detailDescriptionLabel;
    @track equipQuantityLabel;
    @track itemQuantityLabel;
    @track hasSpareLabel;
    @track spareDetailLabel;

    /* 필드 라벨 조회 */
    @wire(getObjectInfo, { objectApiName: PACKAGE_OBJECT })
    wiredPackageObject({ error, data }) {
        if (data ) {
            this.nameLabel = data.fields[NAME_FIELD.fieldApiName].label;
            this.projectLabel = data.fields[PROJECT_FIELD.fieldApiName].label;
            this.endUserLabel = data.fields[ENDUSER_FIELD.fieldApiName].label;
            this.epcLabel = data.fields[EPC_FIELD.fieldApiName].label;
            this.typeLabel = data.fields[TYPE_FIELD.fieldApiName].label;
            this.stageLabel = data.fields[STAGE_FIELD.fieldApiName].label;
            this.equipmentTypeLabel = data.fields[EQUIPMENTTYPEPACKAGE_FIELD.fieldApiName].label;
            this.mrNoLabel = data.fields[MRNO_FIELD.fieldApiName].label;
            this.gtecLabel = data.fields[GTECQUOTEREQ_FIELD.fieldApiName].label;
            this.descriptionLabel = data.fields[DESCRIPTION_FIELD.fieldApiName].label;
            this.detailDescriptionLabel = data.fields[CATEGORYDETAILDESCRIPTION_FIELD.fieldApiName].label;
            this.equipQuantityLabel = data.fields[EQUIPMNETQUANTITY_FIELD.fieldApiName].label;
            this.itemQuantityLabel = data.fields[ITEMQUANTITY_FIELD.fieldApiName].label;
            this.hasSpareLabel = data.fields[HASSPARE_FIELD.fieldApiName].label;
            this.spareDetailLabel = data.fields[SPAREDTAIL_FIELD.fieldApiName].label;
        }
    }

    /* 선택목록 값 정의 */
    @track optionStage = [];
    @track optionType = [];
    @track optionEquipmentType = [];
    @track optionHasSpare = [];

    /* 패키지 개체 선택목록 값 조회 */
    @wire(getPicklistValuesByRecordType, { objectApiName: 'Package__c', recordTypeId: "012000000000000AAA", })
    wiredPackagePicklist({ data, error }) {
        if (data) {
            this.optionStage = data.picklistFieldValues[STAGE_FIELD.fieldApiName].values;
            this.optionType = data.picklistFieldValues[TYPE_FIELD.fieldApiName].values;
            this.optionEquipmentType = data.picklistFieldValues[EQUIPMENTTYPEPACKAGE_FIELD.fieldApiName].values;
            this.optionHasSpare = data.picklistFieldValues[HASSPARE_FIELD.fieldApiName].values;
        }
    }

    /* 다음 버튼 */
    handleNext() {
        if (!this.packageInput[TYPE_FIELD.fieldApiName]) {
            Toast.show({
                label: '오류',
                message: '패키지 유형을 선택해주세요.',
                mode: 'dismissible',
                variant: 'error'
            });
            return;
        } 

        this.isTypePage = false;
        this.isCreatePage = true;
    }

    /* 이전 버튼 */
    handlePrevious() {
        this.isTypePage = true;
        this.isCreatePage = false;
    }

    /* 취소 및 닫기 버튼 */
    handleClose(objectApiName, recordId) {
        this.isTypePage = false;
        this.isCreatePage = false;
        this.isRequiredEPC = false;
        this.isRequiredHasSpare = false;

        if (objectApiName === undefined || recordId === undefined) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.recordId,
                    objectApiName: this.objectApiName,
                    actionName: 'view'
                }
            }, true);

        } else {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: recordId,
                    objectApiName: objectApiName,
                    actionName: 'view'
                }
            }, true);
        }
    }

    /* 데이터 변동 감지 */
    handleChange(event) {
        const field = event.target.name;
        if (event.target.type === 'checkbox') {
            // Checkbox → Boolean
            this.packageInput[field] = event.target.checked;
        } else if (event.detail && event.detail.recordId) {
            // Record Picker → recordId
            this.packageInput[field] = event.detail.recordId;
        } else {
            // 일반 input
            this.packageInput[field] = event.target.value;
        }

        if (field === TYPE_FIELD.fieldApiName) {
            this.type = event.target.value;
        }
    }

    /* 저장 버튼 */
    handleSave(event) {
        event.preventDefault();
        console.log('handle Save Start');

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

        /* 패키지 순번 할당 */
        getPackageNo({ projectId: this.packageInput[PROJECT_FIELD.fieldApiName], packageType : this.packageInput[TYPE_FIELD.fieldApiName], equipmentType : this.packageInput[EQUIPMENTTYPEPACKAGE_FIELD.fieldApiName]})
            .then(data => {
                console.log('index === ', data);
                this.packageInput[SEQ_FIELD.fieldApiName] = data.seq;
                this.packageInput[PACKAGENO_FIELD.fieldApiName] = data.packageNo;
                const fields = { ...this.packageInput};
                const recordInput = { apiName: PACKAGE_OBJECT.objectApiName, fields };

                createRecord(recordInput)
                    .then(data => {
                        console.log('data : ' + JSON.stringify(data));
                        Toast.show({
                            label: '성공',
                            message: '패키지가 생성되었습니다. / ' + data.id,
                            mode: 'dismissible',
                            variant: 'success'
                        });
                        this.handleClose(OPPORTUNITY_OBJECT.objectApiName, data.id);
                    })
                    .catch(error => {
                        Toast.show({
                            label: '오류',
                            message: '패키지 생성중에 오류가 발생했습니다. / ' + + error.body.output.errors[0].message,
                            mode: 'dismissible',
                            variant: 'error'
                        });
                    });
            })
            .catch(error => {
                console.error('error : ' + JSON.stringify(error));
            });
    } 
}