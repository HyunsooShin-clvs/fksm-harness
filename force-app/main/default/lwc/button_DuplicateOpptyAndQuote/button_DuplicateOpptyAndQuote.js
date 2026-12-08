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
*파일명: button_DuplicateOpptyAndQuote
*작성자: hsshin
*생성일자: 2025-10-15
*파일설명: 기회 & 견적 복제 버튼
*주요기능: 견적 레코드에서 버튼을 클릭하면 아래의 자동화가 진행된다
            1. 기회/견적 복제
            2. 기회제품/견적제품 복제
            3. 기회제품상세/견적제품상세 복제


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { getPicklistValuesByRecordType } from 'lightning/uiObjectInfoApi';
import Toast from 'lightning/toast';

import duplicateOpportunityAndQuote from '@salesforce/apex/Ctr_DuplicateRecord.duplicateOpportunityAndQuote';
import getOpportunity from '@salesforce/apex/Ctr_DuplicateRecord.getOpportunity';

import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';
import NAME_FIELD from '@salesforce/schema/Opportunity.Name';
import ACCOUNT_FIELD from '@salesforce/schema/Opportunity.AccountId';
import STAGE_FIELD from '@salesforce/schema/Opportunity.StageName';
import CLOSEDATE_FIELD from '@salesforce/schema/Opportunity.CloseDate';

import QUOTE_OBJECT from '@salesforce/schema/Quote';
import QUOTENAME_FIELD from '@salesforce/schema/Quote.Name';
import OPPORTUNITYID_FIELD from '@salesforce/schema/Quote.OpportunityId';
import QUOTE_RECEIVED_DATE_FIELD from '@salesforce/schema/Quote.Quote_Received_Date__c';
import ADJ_DELIV_DT_FIELD from '@salesforce/schema/Quote.Adj_Deliv_Dt__c';
import REQ_DELIV_DT_FIELD from '@salesforce/schema/Quote.Req_Deliv_Dt__c';

import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonSave from '@salesforce/label/c.Button_Save';
import buttonClose from '@salesforce/label/c.Button_Close';

export default class Button_DuplicateOpptyAndQuote extends NavigationMixin(LightningElement) {


    /* 사용자 정의 라벨 변수 */
    label = {
        buttonCancel,
        buttonSave,
        buttonClose
    };

    /* 조회 필드 Attribute */
    // 거래처
    accountDisplayInfo = {primaryField: 'Name',additionalFields: ['Cust_Cd__c']};
    accountMatchingInfo = {primaryField: { fieldPath: 'Name' },additionalFields: [{ fieldPath: 'Cust_Cd__c' }]};

    @api recordId;
    @track newOpptyId;
    @track newQuoteId;
    @track newOpptyName;
    @track newQuoteName;
    @track isMain = true;
    @track isSuccess = false;
    @track isLoading = true;

    @track inputData = {};

    /* 기회 필드 정보 */
    @track nameLabel;
    @track accountLabel;
    @track stageLabel;
    @track closeDateLabel;

    /* 견적 필드 정보 */
    @track quoteNameLabel;
    @track quoteReceivedDateLabel;
    @track adjDelivDtLabel;
    @track reqDelivDtLabel;

    /* 선택목록 값 정의 */
    @track selectedRecordTypeId;
    @track optionStage = [];

    @wire(getObjectInfo, { objectApiName: OPPORTUNITY_OBJECT })
    wiredOpportunityObject({ error, data }) {
        if (data) {
            this.nameLabel = data.fields[NAME_FIELD.fieldApiName].label;
            this.accountLabel = data.fields[ACCOUNT_FIELD.fieldApiName].label;
            this.stageLabel = data.fields[STAGE_FIELD.fieldApiName].label;
            this.closeDateLabel = data.fields[CLOSEDATE_FIELD.fieldApiName].label;

            this.selectedRecordTypeId = data.defaultRecordTypeId;
        }
    }

    @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
    wiredQuoteObject({ error, data }) {
        if (data) {
            this.quoteNameLabel = data.fields[QUOTENAME_FIELD.fieldApiName].label;
            this.quoteReceivedDateLabel = data.fields[QUOTE_RECEIVED_DATE_FIELD.fieldApiName].label;
            this.adjDelivDtLabel = data.fields[ADJ_DELIV_DT_FIELD.fieldApiName].label;
            this.reqDelivDtLabel = data.fields[REQ_DELIV_DT_FIELD.fieldApiName].label;
        }
    }

    @wire(getPicklistValuesByRecordType, { objectApiName: OPPORTUNITY_OBJECT, recordTypeId: '$selectedRecordTypeId' })
    wiredOpportunityPicklist({ error, data }) {
        if (data) {
            this.optionStage = data.picklistFieldValues[STAGE_FIELD.fieldApiName].values;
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

    @track opptyName;
    @track opptyStage;
    @track opptyCloseDate;
    @track quoteName;
    @track opptyAccount;
    @track quoteReceivedDate;
    @track adjDelivDt;
    @track reqDelivDt;

    @wire(getOpportunity, { recordId: '$recordId' })
    wireGetOpportunity({ error, data}) {
        if (data) {
            this.opptyName = data.Name;
            this.inputData[NAME_FIELD.fieldApiName] = data.Name;
            this.opptyAccount = data.AccountId;
            this.inputData[ACCOUNT_FIELD.fieldApiName] = data.AccountId;
            this.opptyStage = data.StageName;
            this.inputData[STAGE_FIELD.fieldApiName] = data.StageName;
            this.opptyCloseDate = data.CloseDate;
            this.inputData[CLOSEDATE_FIELD.fieldApiName] = data.CloseDate;
            this.quoteName = data.QuoteName;
            this.inputData['QuoteName'] = data.QuoteName;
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

        duplicateOpportunityAndQuote({ data: recordInput })
            .then(result => {
                this.newOpptyId = result.OpportunityId;
                this.newQuoteId = result.QuoteId;
                this.newOpptyName = result.OpportunityName;
                this.newQuoteName = result.QuoteName;
                this.isSuccess = true;
                this.isMain = false;
                this.isLoading = false;
            })
            .catch(error => {
                Toast.show({
                    label: '오류',
                    message: error.body.message,
                    mode: 'dismissible',
                    variant: 'error'
                });
                this.isLoading = false;
            });
    }

    navigateToRecord(event) {
        const targetName = event.target.name;
        let targetRecordId;
        
        if (targetName === OPPORTUNITY_OBJECT.objectApiName) {
            targetRecordId = this.newOpptyId;
        } else if (targetName === QUOTE_OBJECT.objectApiName) {
            targetRecordId = this.newQuoteId;
        }
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: targetRecordId,
                objectApiName: targetName,
                actionName: 'view'
            }
        }, 500);
        this.isSuccess = false;
        this.isMain = false;
        this.inputData = {};
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}