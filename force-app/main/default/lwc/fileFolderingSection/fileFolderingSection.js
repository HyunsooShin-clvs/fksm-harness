import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createFileUploadRecord from '@salesforce/apex/Ctr_FileManager.createFileUploadRecord';
import updateFileUploadName   from '@salesforce/apex/Ctr_FileManager.updateFileUploadName';

const DEFAULT_WIDTHS = { name: 200, size: 65, date: 85 };

export default class FileFolderingSection extends LightningElement {
    @api sectionType;
    @api files = [];
    @api recordId;
    @api objectApiName;

    @track fileUploadRecordId = null;
    @track isCreatingRecord   = false;
    @track isUploading        = false;
    @track colWidths          = { ...DEFAULT_WIDTHS };

    _resizing    = false;
    _resizingCol = '';
    _startX      = 0;
    _startWidth  = 0;

    get sectionLabel() {
        return `${this.sectionType} (${this.files.length})`;
    }

    get hasFiles() {
        return this.files && this.files.length > 0;
    }

    get showEmptyMessage() {
        return !this.fileUploadRecordId;
    }

    get acceptedFormats() {
        return '.pdf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.jpg,.jpeg,.png,.gif,.zip,.dwg,.hwp,.txt,.msg';
    }

    get containerStyle() {
        const { name, size, date } = this.colWidths;
        return `--col-name-width:${name}px; --col-size-width:${size}px; --col-date-width:${date}px`;
    }

    connectedCallback() {
        this._mouseMoveHandler = this._onMouseMove.bind(this);
        this._mouseUpHandler   = this._onMouseUp.bind(this);
        window.addEventListener('mousemove', this._mouseMoveHandler);
        window.addEventListener('mouseup',   this._mouseUpHandler);
    }

    disconnectedCallback() {
        window.removeEventListener('mousemove', this._mouseMoveHandler);
        window.removeEventListener('mouseup',   this._mouseUpHandler);
    }

    handleResizeStart(event) {
        this._resizing    = true;
        this._resizingCol = event.currentTarget.dataset.col;
        this._startX      = event.clientX;
        this._startWidth  = this.colWidths[this._resizingCol];
        event.preventDefault();
    }

    _onMouseMove(event) {
        if (!this._resizing) return;
        const delta    = event.clientX - this._startX;
        const newWidth = Math.max(50, this._startWidth + delta);
        this.colWidths = { ...this.colWidths, [this._resizingCol]: newWidth };
    }

    _onMouseUp() {
        this._resizing = false;
    }

    async handleUploadClick() {
        this.isCreatingRecord = true;
        try {
            this.fileUploadRecordId = await createFileUploadRecord({
                recordId:      this.recordId,
                objectApiName: this.objectApiName,
                type:          this.sectionType
            });
        } catch (e) {
            this.showToast('오류', e?.body?.message || '파일 레코드 생성 중 오류가 발생했습니다.', 'error');
            this.fileUploadRecordId = null;
        } finally {
            this.isCreatingRecord = false;
        }
    }

    async handleUploadFinished() {
        this.isUploading = true;
        try {
            await updateFileUploadName({ fileUploadId: this.fileUploadRecordId });
            this.showToast('성공', '파일이 업로드되었습니다.', 'success');
            this.fileUploadRecordId = null;
            this.dispatchEvent(new CustomEvent('refreshfiles', { bubbles: true, composed: true }));
        } catch (e) {
            this.showToast('오류', e?.body?.message || '파일명 업데이트 중 오류가 발생했습니다.', 'error');
        } finally {
            this.isUploading = false;
        }
    }

    handleCancelUpload() {
        this.fileUploadRecordId = null;
    }

    handleFileDeleted() {
        this.dispatchEvent(new CustomEvent('refreshfiles', { bubbles: true, composed: true }));
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}