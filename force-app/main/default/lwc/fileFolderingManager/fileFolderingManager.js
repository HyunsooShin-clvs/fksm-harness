import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import FILE_UPLOAD_OBJECT from '@salesforce/schema/FileUpload__c';
import TYPE_FIELD        from '@salesforce/schema/FileUpload__c.Type__c';
import getFilesByRecord  from '@salesforce/apex/Ctr_FileManager.getFilesByRecord';

export default class FileFolderingManager extends LightningElement {
    @api recordId;
    @api objectApiName = 'Quote';

    @track _rawFiles       = [];
    @track _isLoadingFiles = false;
    @track hasError        = false;
    @track errorMessage    = '';

    @wire(getObjectInfo, { objectApiName: FILE_UPLOAD_OBJECT })
    _objectInfo;

    @wire(getPicklistValues, {
        recordTypeId: '$_objectInfo.data.defaultRecordTypeId',
        fieldApiName: TYPE_FIELD
    })
    _typePicklist;

    get isLoading() {
        return this._isLoadingFiles || !this._typePicklist?.data;
    }

    // objectApiName에 해당하는 폴더 목록 (종속성 기반 필터링)
    get _folderTypes() {
        const info = this._typePicklist?.data;
        if (!info || !this.objectApiName) return [];
        const ctrlIdx = info.controllerValues[this.objectApiName];
        if (ctrlIdx == null) return [];
        return info.values
            .filter(v => v.validFor.includes(ctrlIdx))
            .map(v => v.value);
    }

    get sections() {
        return this._folderTypes.map(type => ({
            type,
            files: this._rawFiles
                .filter(f => f.type === type)
                .sort((a, b) => new Date(b.uploadedDate) - new Date(a.uploadedDate))
        }));
    }

    get allSectionNames() {
        return this._folderTypes;
    }

    connectedCallback() {
        this.loadFiles();
    }

    async loadFiles() {
        this._isLoadingFiles = true;
        this.hasError        = false;
        try {
            this._rawFiles = await getFilesByRecord({
                recordId:      this.recordId,
                objectApiName: this.objectApiName
            });
        } catch (e) {
            this.hasError     = true;
            this.errorMessage = e?.body?.message || '파일 목록을 불러오지 못했습니다.';
            this.showToast('오류', this.errorMessage, 'error');
        } finally {
            this._isLoadingFiles = false;
        }
    }

    handleRefreshFiles() {
        this.loadFiles();
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}