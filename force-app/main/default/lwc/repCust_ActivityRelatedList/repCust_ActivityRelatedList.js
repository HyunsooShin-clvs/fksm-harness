import { LightningElement, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { deleteRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import LightningConfirm from 'lightning/confirm';
import getActivityRecords from '@salesforce/apex/Lwc_RepCustActivityRelatedList.getActivityRecords';

const ROW_ACTIONS = [
    { label: '편집', name: 'edit' },
    { label: '삭제', name: 'delete' }
];

export default class RepCust_ActivityRelatedList extends NavigationMixin(LightningElement) {
    // ─── App Builder 설정 프로퍼티 ────────────────────────────────────────────────
    @api recordId;
    @api componentTitle    = '활동 관련 목록';
    @api iconName          = 'standard:task';
    @api fieldsToDisplay   = '';
    @api columnLabelsCSV   = '';
    @api activityTypes     = 'Task,Event';
    @api maxPreviewRecords = 5;
    @api orderByField      = 'ActivityDate DESC';
    @api showNewButton     = false;
    @api showRowActions    = false;
    @api viewAllTabApiName = '';

    // ─── 내부 상태 ───────────────────────────────────────────────────────────────
    @track records        = [];
    @track columns        = [];
    @track totalCount     = 0;
    @track isLoading      = false;
    @track error;
    @track sortedBy        = '';
    @track sortedDirection = 'asc';

    _currentOrderBy = '';
    _sortFieldMap   = {};

    connectedCallback() {
        this._currentOrderBy = this.orderByField || 'ActivityDate DESC';
        this.loadRecords();
    }

    // ─── 데이터 로드 ──────────────────────────────────────────────────────────────
    async loadRecords() {
        this.isLoading = true;
        this.error     = undefined;

        try {
            const result = await getActivityRecords({
                accountId:     this.recordId,
                fieldsCSV:     this.fieldsToDisplay,
                activityTypes: this.activityTypes,
                orderByField:  this._currentOrderBy,
                pageSize:      Number(this.maxPreviewRecords),
                pageNumber:    1
            });

            this.totalCount = result.totalCount;
            this.records    = result.records ?? [];
            this.buildColumns(result.columns ?? []);
        } catch (err) {
            this.error      = err?.body?.message ?? err?.message ?? '데이터를 불러올 수 없습니다.';
            this.records    = [];
            this.totalCount = 0;
        } finally {
            this.isLoading = false;
        }
    }

    // ─── 컬럼 구성 ───────────────────────────────────────────────────────────────
    buildColumns(apexColumns) {
        const sortFieldMap = {};
        const customLabels = (this.columnLabelsCSV || '')
            .split(',')
            .map(l => l.trim())
            .filter(Boolean);

        const mapped = apexColumns.map((col, idx) => {
            const label = customLabels[idx] || col.label;

            if (col.isNameField) {
                // Subject → recordUrl (URL 링크), 정렬은 Subject 필드로
                sortFieldMap.recordUrl = col.fieldName;
                return {
                    label,
                    fieldName: 'recordUrl',
                    type: 'url',
                    sortable: col.sortable !== false,
                    typeAttributes: { label: { fieldName: col.fieldName }, target: '_self' }
                };
            }

            if (col.isLookup && col.lookupUrlKey && col.lookupLabelKey) {
                return {
                    label,
                    fieldName: col.lookupUrlKey,
                    type: 'url',
                    typeAttributes: { label: { fieldName: col.lookupLabelKey }, target: '_self' }
                };
            }

            // 일반 필드
            if (col.sortable !== false) {
                sortFieldMap[col.fieldName] = col.fieldName;
            }
            const column = {
                label,
                fieldName: col.fieldName,
                type: col.type || 'text',
                sortable: col.sortable !== false
            };

            if (col.type === 'date') {
                column.typeAttributes = { year: 'numeric', month: '2-digit', day: '2-digit' };
            } else if (col.type === 'currency') {
                column.typeAttributes = { currencyCode: 'KRW', minimumFractionDigits: 0 };
            } else if (col.type === 'percent') {
                column.typeAttributes = { minimumFractionDigits: 1 };
            }

            return column;
        });

        if (this.showRowActions) {
            mapped.push({ type: 'action', typeAttributes: { rowActions: ROW_ACTIONS } });
        }

        this._sortFieldMap = sortFieldMap;
        this.columns = mapped;
        this._initSortState();
    }

    _initSortState() {
        if (!this._currentOrderBy) return;
        const parts     = this._currentOrderBy.trim().split(/\s+/);
        const soqlField = parts[0];
        const dir       = (parts[1] || 'DESC').toUpperCase() === 'ASC' ? 'asc' : 'desc';

        const colFieldName = Object.keys(this._sortFieldMap).find(
            k => this._sortFieldMap[k].toLowerCase() === soqlField.toLowerCase()
        );
        this.sortedBy        = colFieldName || '';
        this.sortedDirection = dir;
    }

    // ─── Computed Properties ──────────────────────────────────────────────────────

    get cardTitle() {
        return this.isLoading
            ? this.componentTitle
            : `${this.componentTitle} (${this.totalCount})`;
    }

    get hasRecords() {
        return !this.isLoading && !this.error && this.records.length > 0;
    }

    get hasNoRecords() {
        return !this.isLoading && !this.error && this.records.length === 0;
    }

    get hasError() {
        return Boolean(this.error);
    }

    get showViewAll() {
        return !this.isLoading && !!this.viewAllTabApiName;
    }

    get viewAllLabel() {
        return `모두 보기 (${this.totalCount})`;
    }

    // ─── 이벤트 핸들러 ───────────────────────────────────────────────────────────

    handleRefresh() {
        this.loadRecords();
    }

    handleSort(event) {
        const { fieldName, sortDirection } = event.detail;
        this.sortedBy        = fieldName;
        this.sortedDirection = sortDirection;
        const soqlField      = this._sortFieldMap[fieldName] || fieldName;
        this._currentOrderBy = `${soqlField} ${sortDirection.toUpperCase()}`;
        this.loadRecords();
    }

    handleViewAll() {
        this[NavigationMixin.Navigate]({
            type: 'standard__navItemPage',
            attributes: { apiName: this.viewAllTabApiName },
            state: {
                c__recordId:       this.recordId,
                c__fields:         this.fieldsToDisplay,
                c__labels:         this.columnLabelsCSV,
                c__title:          this.componentTitle,
                c__iconName:       this.iconName,
                c__orderByField:   this._currentOrderBy,
                c__activityTypes:  this.activityTypes,
                c__showNewButton:  String(this.showNewButton),
                c__showRowActions: String(this.showRowActions)
            }
        });
    }

    handleNewRecord(event) {
        const type = event.detail.value; // 'Task' or 'Event'
        const defaultValues = encodeDefaultFieldValues({
            WhatId: this.recordId,
        });
        
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: { objectApiName: type, actionName: 'new' },
            state: { defaultFieldValues: defaultValues }
        });
    }

    async handleRowAction(event) {
        const { action, row } = event.detail;

        if (action.name === 'edit') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId:      row.Id,
                    objectApiName: row.activityTypeRaw,
                    actionName:    'edit'
                }
            });
            return;
        }

        if (action.name === 'delete') {
            const confirmed = await LightningConfirm.open({
                message: '이 레코드를 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.',
                variant: 'destructive',
                label:   '레코드 삭제'
            });
            if (!confirmed) return;

            try {
                await deleteRecord(row.Id);
                this.dispatchEvent(new ShowToastEvent({
                    title:   '삭제 완료',
                    message: '레코드가 삭제되었습니다.',
                    variant: 'success'
                }));
                await this.loadRecords();
            } catch (err) {
                this.dispatchEvent(new ShowToastEvent({
                    title:   '삭제 실패',
                    message: err?.body?.message ?? err?.message ?? '삭제 중 오류가 발생했습니다.',
                    variant: 'error'
                }));
            }
        }
    }
}