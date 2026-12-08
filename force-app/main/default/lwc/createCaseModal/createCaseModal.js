import LightningModal from 'lightning/modal';
import { api } from 'lwc';
import getCaseData from '@salesforce/apex/Lwc_Case.getCaseData';

export default class CreateCaseModal extends LightningModal {
  @api sourceRecordId;

  isLoading = false;
  prefillData = null;

  async connectedCallback() {
    if (!this.sourceRecordId) return;
    this.isLoading = true;
    
    try {
      this.prefillData = await getCaseData({ caseId: this.sourceRecordId });
    } catch (e) {
      console.error('케이스 데이터 로드 실패:', e);
    } finally {
      this.isLoading = false;
    }
  }

  handleClose(event) {
    this.close(event.detail?.recordId ?? null);
  }
}