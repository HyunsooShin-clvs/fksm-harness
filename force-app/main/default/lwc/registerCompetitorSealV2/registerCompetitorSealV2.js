import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import getOppItems from '@salesforce/apex/Ctr_RegisterCompetitorSealV2.getOppItems';
import saveCompetitorSeal from '@salesforce/apex/Ctr_RegisterCompetitorSealV2.saveCompetitorSeal';
import buttonCancel from '@salesforce/label/c.Button_Cancel';
import buttonSave from '@salesforce/label/c.Button_Save';
import { CurrentPageReference } from 'lightning/navigation';

export default class RegisterCompetitorSealV2 extends LightningElement {

    label = {
        buttonCancel,
        buttonSave,
    };

    @api recordId;
    bodyMessage = '';
    wireRecordId;

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    connectedCallback() {
        this.getOppStatus();
    }

    async getOppStatus() {
        try {
            await getOppItems({ opportunityId: this.wireRecordId });
            this.bodyMessage = '해당 기회의 품목을 경쟁사 Seal로 등록하시겠습니까?';
            
        } catch (error) {
            this.showToast('Error', error.body.message, 'error');
            this.dispatchEvent(new CloseActionScreenEvent());
        }
    }

    async saveRecords() {
        try {
            const isSaved = await saveCompetitorSeal({ opportunityId: this.recordId });
            if (isSaved) {
                this.showToast('Success', '경쟁사 Seal 등록이 완료되었습니다.', 'success');
            } else {
                this.showToast('Success', '등록된 경쟁사 Seal이 없습니다.', 'warning');
            }
        } catch (error) {
            this.showToast('Error', error.body.message, 'error');
        } finally {
            this.dispatchEvent(new CloseActionScreenEvent());
        }
    }

    cancelRegistration() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            }));
    }
}