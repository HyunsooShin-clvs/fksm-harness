import { LightningElement, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getRecord, getFieldDisplayValue } from 'lightning/uiRecordApi';
import getItemSearch from '@salesforce/apex/Ctr_ItemVerify.getItemSearch';
import refreshAccessToken from '@salesforce/apex/Ctr_GetAccessToken.refreshAccessTokenViaLwc';
import ACCOUNT_QRC_FIELD from '@salesforce/schema/Account.Use_Cust_Qrc_Div__c';

const BOM_FIELD_MAPPINGS = [
    { dataField: 'BoM__c',     sourceKey: 'productCode' },
    { dataField: 'Dwg_No__c',  sourceKey: 'drawNo' },
    { dataField: 'Dwg_Rev__c', sourceKey: 'drawRev' },
    { dataField: 'Name',       sourceKey: 'equipItemCd' }
];

export default class SealNewRecord extends LightningElement {
    isLoading = false;
    saveMode = 'save';
    showForm = true;
    _shouldScrollTop = false;

    nameValue = '';
    bomCode = '';
    searchResult = [];
    selectedRow = null;
    selectedRowIds = [];
    isResultValid = false;
    searchAttempted = false;
    selectedAccountId = null;

    @wire(getRecord, { recordId: '$selectedAccountId', fields: [ACCOUNT_QRC_FIELD] })
    _accountRecord;

    get useCustQrcDivValue() {
        if (!this.selectedAccountId) return '';
        if (!this._accountRecord?.data) return '';
        return getFieldDisplayValue(this._accountRecord.data, ACCOUNT_QRC_FIELD) || '';
    }

    get tableColumns() {
        return [
            { label: '거래처명',       fieldName: 'custCd',       type: 'text' },
            { label: '품목코드',       fieldName: 'productCode',  type: 'text' },
            { label: '도면번호',       fieldName: 'drawNo',       type: 'text' },
            { label: '도면 Sheet No', fieldName: 'drawSheetNo',  type: 'text' },
            { label: '도면 Rev',      fieldName: 'drawRev',      type: 'text' },
            { label: 'Equip Item No', fieldName: 'equipItemCd',  type: 'text' }
        ];
    }

    get searchResultCount() {
        return this.searchResult.length;
    }

    get isApplyDisabled() {
        return !this.selectedRow;
    }

    // TriggerHandler_Seal.cls afterInsert 로직과 동일:
    // Name.replaceAll('[-/.,;]', ' ').deleteWhitespace()
    get itemNoPreview() {
        if (!this.nameValue) return '';
        return this.nameValue.replace(/[-/.,;]/g, ' ').replace(/\s/g, '');
    }

    handleAccountChange(event) {
        const val = event.detail.value;
        this.selectedAccountId = Array.isArray(val) ? (val[0] || null) : (val || null);
    }

    handleBomCodeChange(event) {
        this.bomCode = event.target.value;
    }

    handleNameChange(event) {
        this.nameValue = event.detail.value || '';
    }

    async handleSearch() {
        if (!this.bomCode || this.bomCode.trim() === '') {
            this.showToast('경고', 'BoM을 입력해주세요.', 'warning');
            return;
        }

        this.selectedRow = null;
        this.selectedRowIds = [];

        try {
            this.isLoading = true;

            const result = await getItemSearch({
                coCd: '1000',
                searchType: 'I',
                itemCd: this.bomCode.trim()
            });

            if (result && result.status === '401') {
                await refreshAccessToken();
                this.showToast('오류', '인증오류입니다. 다시 한번 시도해주세요.', 'warning');
                this.searchResult = [];
                this.isResultValid = false;
                this.searchAttempted = true;
                return;
            }

            if (result && result.success === true && result.data) {
                this.searchResult = result.data.map((item, index) => ({
                    id: String(index + 1),
                    productCode:  item.ItemCd        || '',
                    drawNo:       item.DrawNo        || '',
                    drawSheetNo:  item.DrawSheetNo   || '',
                    drawRev:      item.DrawRev        || '',
                    custCd:       item.CustCd        || '',
                    equipItemCd:  item.EquipItemCd   || ''
                }));
                this.isResultValid = this.searchResult.length > 0;
            } else {
                this.searchResult = [];
                this.isResultValid = false;
                if (result && result.message) {
                    this.showToast('오류', result.message, 'error');
                }
            }
            this.searchAttempted = true;
        } catch (error) {
            this.searchResult = [];
            this.isResultValid = false;
            this.searchAttempted = true;
            const msg = error?.body?.message || error?.message || '품목코드 조회 중 오류가 발생했습니다.';
            this.showToast('오류', msg, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        if (selectedRows && selectedRows.length > 0) {
            this.selectedRow = selectedRows[0];
            this.selectedRowIds = selectedRows.map((row) => row.id);
        } else {
            this.selectedRow = null;
            this.selectedRowIds = [];
        }
    }

    handleApply() {
        if (!this.selectedRow) {
            this.showToast('경고', '품목을 선택해주세요.', 'warning');
            return;
        }

        BOM_FIELD_MAPPINGS.forEach(({ dataField, sourceKey }) => {
            const el = this.template.querySelector(`[data-field="${dataField}"]`);
            if (el) {
                el.value = this.selectedRow[sourceKey] || '';
                if (dataField === 'Name') {
                    this.nameValue = this.selectedRow[sourceKey] || '';
                }
            }
        });

        this.showToast('성공', 'BOM 정보가 적용되었습니다.', 'success');

        this.searchAttempted = false;
        this.searchResult = [];
        this.isResultValid = false;
        this.selectedRow = null;
        this.selectedRowIds = [];
    }

    handleSave() {
        if (!this.validateForm()) {
            this.showToast('오류', '필수 항목을 모두 입력해주세요.', 'error');
            return;
        }
        this.saveMode = 'save';
        this.template.querySelector('lightning-record-edit-form').submit();
    }

    handleSaveAndNew() {
        if (!this.validateForm()) {
            this.showToast('오류', '필수 항목을 모두 입력해주세요.', 'error');
            return;
        }
        this.saveMode = 'saveAndNew';
        this.isLoading = true;
        this.template.querySelector('lightning-record-edit-form').submit();
    }

    validateForm() {
        return [...this.template.querySelectorAll('lightning-input-field')]
            .reduce((valid, field) => field.reportValidity() && valid, true);
    }

    handleSuccess(event) {
        const recordId = event.detail.id;
        this.showToast('성공', 'Seal List가 생성되었습니다.', 'success');

        if (this.saveMode === 'saveAndNew') {
            this.resetForm();
        } else {
            this.dispatchEvent(new CloseActionScreenEvent());
            this.dispatchEvent(new CustomEvent('closemodal', {
                bubbles: true,
                composed: true,
                detail: { recordId }
            }));
        }
    }

    handleError(event) {
        this.isLoading = false;
        const detail = event.detail;
        let msg = '저장 중 오류가 발생했습니다.';

        const errors = detail?.output?.errors;
        if (errors?.length > 0) {
            const msgs = errors.map(e => e.message).filter(Boolean);
            if (msgs.length > 0) msg = msgs.join('\n');
        } else {
            const fieldErrors = detail?.output?.fieldErrors;
            if (fieldErrors) {
                const msgs = Object.values(fieldErrors).flat().map(e => e.message).filter(Boolean);
                if (msgs.length > 0) msg = msgs.join('\n');
            }
            if (msg === '저장 중 오류가 발생했습니다.' && detail?.message) {
                msg = detail.message;
            }
        }

        this.dispatchEvent(new ShowToastEvent({ title: '저장 실패', message: msg, variant: 'error', mode: 'sticky' }));
    }

    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.dispatchEvent(new CustomEvent('closemodal', { bubbles: true, composed: true }));
    }

    renderedCallback() {
        if (this._shouldScrollTop) {
            this._shouldScrollTop = false;
            this.isLoading = false;
            const anchor = this.template.querySelector('[data-scroll-anchor]');
            if (anchor) {
                anchor.scrollIntoView({ block: 'start', behavior: 'smooth' });
            }
        }
    }

    resetForm() {
        // lwc:if로 폼을 언마운트했다가 리마운트 → reset() 없이 완전 초기화
        this.showForm = false;
        this.nameValue = '';
        this.bomCode = '';
        this.searchResult = [];
        this.selectedRow = null;
        this.selectedRowIds = [];
        this.isResultValid = false;
        this.searchAttempted = false;
        this.selectedAccountId = null;
        Promise.resolve().then(() => {
            this._shouldScrollTop = true;
            this.showForm = true;
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}