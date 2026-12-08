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
*파일명: button_DuplicateQuote
*작성자: hsshin
*생성일자: 2025-10-16
*파일설명: 견적 복제 버튼
*주요기능: 견적 레코드에서 버튼을 클릭하면 아래의 자동화가 진행된다
            1. 견적 복제
            2. 견적제품 복제
            3. 견적제품상세 복제


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import Toast from 'lightning/toast';

import duplicateQuote from '@salesforce/apex/Ctr_DuplicateRecord.duplicateQuote';
import getOpportunity from '@salesforce/apex/Ctr_DuplicateRecord.getOpportunity';

import QUOTE_OBJECT from '@salesforce/schema/Quote';
import NAME_FIELD from '@salesforce/schema/Quote.Name';
import QUOTE_RECEIVED_DATE_FIELD from '@salesforce/schema/Quote.Quote_Received_Date__c';
import ADJ_DELIV_DT_FIELD from '@salesforce/schema/Quote.Adj_Deliv_Dt__c';
import REQ_DELIV_DT_FIELD from '@salesforce/schema/Quote.Req_Deliv_Dt__c';

import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonSave from '@salesforce/label/c.Button_Save';
import buttonClose from '@salesforce/label/c.Button_Close';

export default class Button_DuplicateQuote extends NavigationMixin(LightningElement) {

    /* 사용자 정의 라벨 변수 */
    label = {
        buttonCancel,
        buttonSave,
        buttonClose
    };

    @api recordId;
    @track inputData = {};
    @track newId;
    @track newName;
    @track isMain = true;
    @track isSuccess = false;
    @track isLoading = true;

    /* 견적 필드 정보 */
    @track nameLabel;
    @track quoteReceivedDateLabel;
    @track adjDelivDtLabel;
    @track reqDelivDtLabel;

    @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
    wiredQuoteObject({ error, data }) {
        if (data) {
            this.nameLabel = data.fields[NAME_FIELD.fieldApiName].label;
            this.quoteReceivedDateLabel = data.fields[QUOTE_RECEIVED_DATE_FIELD.fieldApiName].label;
            this.adjDelivDtLabel = data.fields[ADJ_DELIV_DT_FIELD.fieldApiName].label;
            this.reqDelivDtLabel = data.fields[REQ_DELIV_DT_FIELD.fieldApiName].label;
        }
    }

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

    @track quoteName;
    @track quoteReceivedDate;
    @track adjDelivDt;
    @track reqDelivDt;

    @wire(getOpportunity, { recordId: '$recordId' })
    wireGetOpportunity({ error, data }) {
        if (data) {
            this.quoteName = data.QuoteName;
            this.inputData[NAME_FIELD.fieldApiName] = data.QuoteName;
            this.quoteReceivedDate = data.Quote_Received_Date__c;
            this.inputData[QUOTE_RECEIVED_DATE_FIELD.fieldApiName] = data.Quote_Received_Date__c;
            this.adjDelivDt = data.Adj_Deliv_Dt__c;
            this.inputData[ADJ_DELIV_DT_FIELD.fieldApiName] = data.Adj_Deliv_Dt__c;
            this.reqDelivDt = data.Req_Deliv_Dt__c;
            this.inputData[REQ_DELIV_DT_FIELD.fieldApiName] = data.Req_Deliv_Dt__c;
            this.isLoading = false;
        } else if (error) {
            Toast.show({
                label: '오류',
                message: '오류가 발생했습니다. 다시 시작해주세요.',
                mode: 'dismissible',
                variant: 'error'
            });
            this.isLoading = false;
            return;
        }
    }

    handleChange(event) {
        const field = event.target.name;
        if (event.target.type === 'checkbox') {
            // Checkbox → Boolean
            this.inputData[field] = event.target.checked;
        } else if (event.detail && event.detail.recordId) {
            // Record Picker → recordId
            this.inputData[field] = event.detail.recordId;
        } else {
            // 일반 input
            this.inputData[field] = event.target.value;
        }
    }

    handleClose() {
        this.inputData = {};
        this.isSuccess = false;
        this.isMain = false;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                objectApiName: QUOTE_OBJECT.objectApiName,
                actionName: 'view'
            }
        }, 500);
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleSave() {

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
        this.inputData['Id'] = this.recordId;
        const recordInput = { ...this.inputData };
        
        this.isLoading = true;

        duplicateQuote({ data: recordInput })
            .then(result => {
                this.newId = result.Id;
                this.newName = result.Name;
                this.isLoading = false;
                this.isSuccess = true;
                this.isMain = false;
            })
            .catch(error => {
                this.isLoading = false;
                Toast.show({
                    label: '오류',
                    message: error.body.message,
                    mode: 'dismissible',
                    variant: 'error'
                });
            })
    }

    navigateToRecord(event) {
        let targetRecordId;
        targetRecordId = this.newId;

        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: targetRecordId,
                objectApiName: QUOTE_OBJECT.objectApiName,
                actionName: 'view'
            }
        }, 500);
        this.isSuccess = false;
        this.isMain = false;
        this.inputData = {};
    }
}