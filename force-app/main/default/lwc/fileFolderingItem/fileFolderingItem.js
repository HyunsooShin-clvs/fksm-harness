import { LightningElement, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import deleteFile from '@salesforce/apex/Ctr_FileManager.deleteFile';

const ICON_MAP = {
    pdf:  'doctype:pdf',
    doc:  'doctype:word',  docx: 'doctype:word',
    xls:  'doctype:excel', xlsx: 'doctype:excel',
    ppt:  'doctype:ppt',   pptx: 'doctype:ppt',
    jpg:  'doctype:image', jpeg: 'doctype:image',
    png:  'doctype:image', gif:  'doctype:image',
    svg:  'doctype:image', webp: 'doctype:image',
    mp4:  'doctype:mp4',   mov:  'doctype:mp4',
    zip:  'doctype:zip',   txt:  'doctype:txt',
    csv:  'doctype:csv',   dwg:  'doctype:unknown'
};

const PREVIEWABLE = new Set([
    'pdf', 'jpg', 'jpeg', 'png', 'gif', 'bmp', 'svg', 'webp',
    'mp4', 'mov', 'txt', 'csv',
    'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx'
]);

export default class FileFolderingItem extends NavigationMixin(LightningElement) {
    @api file;
    @track isDeleting = false;

    get fileIcon() {
        return ICON_MAP[(this.file?.fileExtension || '').toLowerCase()] || 'doctype:unknown';
    }

    get viewUrl() {
        return `/lightning/r/ContentDocument/${this.file?.contentDocumentId}/view`;
    }

    get downloadUrl() {
        return `/sfc/servlet.shepherd/document/download/${this.file?.contentDocumentId}`;
    }

    get isPreviewable() {
        return PREVIEWABLE.has((this.file?.fileExtension || '').toLowerCase());
    }

    get formattedSize() {
        const bytes = this.file?.fileSize;
        if (bytes == null || bytes === 0) return '-';
        if (bytes < 1024)             return `${bytes} B`;
        if (bytes < 1024 * 1024)      return `${(bytes / 1024).toFixed(1)} KB`;
        return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
    }

    handlePreview() {
        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: { pageName: 'filePreview' },
            state: { selectedRecordId: this.file.contentDocumentId }
        });
    }

    async handleDelete() {
        const confirmed = await LightningConfirm.open({
            message: `"${this.file.fileName}"을(를) 삭제하시겠습니까?`,
            variant: 'header',
            label:   '파일 삭제',
        });
        if (!confirmed) return;

        this.isDeleting = true;
        try {
            await deleteFile({
                fileUploadId:      this.file.fileUploadId,
                contentDocumentId: this.file.contentDocumentId
            });
            this.showToast('성공', '파일이 삭제되었습니다.', 'success');
            this.dispatchEvent(new CustomEvent('deleted', { bubbles: true, composed: true }));
        } catch (e) {
            this.showToast('오류', e?.body?.message || '파일 삭제 중 오류가 발생했습니다.', 'error');
        } finally {
            this.isDeleting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}