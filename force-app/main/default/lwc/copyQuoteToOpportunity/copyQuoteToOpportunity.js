import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonCheck from '@salesforce/label/c.Button_Check';
import checkSyncing from '@salesforce/apex/Ctr_CopyQuoteToOpportunity.checkSyncing';
import copyToOpp from '@salesforce/apex/Ctr_CopyQuoteToOpportunity.copyToOpp';
import { CurrentPageReference } from 'lightning/navigation';

export default class CopyQuoteToOpportunity extends LightningElement {

    noSyncing = true;
    syncing = false;

    existingQuoteId;
    existingQuoteName;

    get quoteLink() {
        return `/lightning/r/Quote/${this.existingQuoteId}/view`;
    }

    @api recordId;

    wireRecordId;
    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            console.log('currentPageReference ', currentPageReference);
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    // 사용자 정의 라벨 변수
    label = {
        buttonCancel,
        buttonCheck
    };

    isCopying = false;    // 확인 버튼 눌렀는 지 여부

    connectedCallback() {
        this.loadSyncingStatus();
    }

    async loadSyncingStatus() {
        console.log('----wireRecordId=' + this.wireRecordId);
        try {
            const data = await checkSyncing({ quoteId: this.wireRecordId });
            console.log('----data=' + JSON.stringify(data));
            if (data) {
                this.noSyncing = false;
                this.syncing = true;
                this.existingQuoteId = data.id;
                this.existingQuoteName = data.name;
                console.log('----existingQuoteId=' + this.existingQuoteId);
                console.log('----existingQuoteName=' + this.existingQuoteName);
            }
        } catch (error) {
            console.error('----error=' + JSON.stringify(error));
        }
    }

    cancelCopy() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    async doCopy() {
        this.isCopying = true;
        try {
            const isCopied = await copyToOpp({ quoteId : this.recordId });
            if (isCopied) {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: '',
                        variant: 'success'
                    })
                );  
                this.dispatchEvent(new CloseActionScreenEvent());
            } else {
                this.dispatchEvent(new CloseActionScreenEvent());
            }

        } catch (error) {
            console.error('----error = ', JSON.stringify(error));
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: error.body.message,
                    variant: 'error'
                })
            );
        }
    }
}