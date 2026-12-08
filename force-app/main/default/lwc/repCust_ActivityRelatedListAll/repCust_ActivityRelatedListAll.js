import { LightningElement, wire, track } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { deleteRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import getActivityRecords from '@salesforce/apex/Lwc_RepCustActivityRelatedList.getActivityRecords';

const PAGE_SIZE    = 50;
const MAX_COMBINED = 1000; // FETCH_LIMIT(500) × 2 — Apex 수집 상한

const ROW_ACTIONS = [
    { label: '편집', name: 'edit' },
    { label: '삭제', name: 'delete' }
];

export default class RepCust_ActivityRelatedListAll extends NavigationMixin(LightningElement) {
    // ─── 내부 상태 ───────────────────────────────────────────────────────────────
    @track records          = [];
    @track columns          = [];
    @track totalCount       = 0;
    @track isInitialLoading = false;
    @track isLoadingMore    = false;
    @track error;
    @track sortedBy        = '';
    @track sortedDirection = 'asc';

    _currentOrderBy  = '';
    _sortFieldMap    = {};

    // URL state에서 수신하는 설정값
    _recordId        = null;
    _fields          = '';
    _labels          = '';
    _title           = '활동 관련 목록';
    _iconName        = 'standard:task';
    _orderByField    = 'ActivityDate DESC';
    _activityTypes   = 'Task,Event';
    _showNewButton   = false;
    _showRowActions  = false;
    _currentPage     = 1;

    // ─── URL state 수신 ───────────────────────────────────────────────────────────
    @wire(CurrentPageReference)
    wiredPageRef(pageRef) {
        if (!pageRef?.state) return;
        const s = pageRef.state;

        this._recordId       = s.c__recordId;
        this._fields         = s.c__fields         ?? '';
        this._labels         = s.c__labels         ?? '';
        this._title          = s.c__title          ?? '활동 관련 목록';
        this._iconName       = s.c__iconName       ?? 'standard:task';
        this._orderByField   = s.c__orderByField   ?? 'ActivityDate DESC';
        this._activityTypes  = s.c__activityTypes  ?? 'Task,Event';
        this._showNewButton  = s.c__showNewButton  === 'true';
        this._showRowActions = s.c__showRowActions === 'true';
        this._currentOrderBy = this._orderByField;

        if (this._recordId) {
            this._currentPage = 1;
            this.records      = [];
            this.loadRecords(false);
        }
    }

    // ─── 데이터 로드 ──────────────────────────────────────────────────────────────
    async loadRecords(isLoadMore) {
        if (isLoadMore) {
            this.isLoadingMore = true;
        } else {
            this.isInitialLoading = true;
            this.error            = undefined;
        }

        try {
            const result = await getActivityRecords({
                accountId:     this._recordId,
                fieldsCSV:     this._fields,
                activityTypes: this._activityTypes,
                orderByField:  this._currentOrderBy,
                pageSize:      PAGE_SIZE,
                pageNumber:    this._currentPage
            });

            this.totalCount = result.totalCount;

            if (isLoadMore) {
                this.records = [...this.records, ...(result.records ?? [])];
            } else {
                this.records = result.records ?? [];
                this.buildColumns(result.columns ?? []);
            }
        } catch (err) {
            this.error = err?.body?.message ?? err?.message ?? '데이터를 불러올 수 없습니다.';
            if (!isLoadMore) this.records = [];
        } finally {
            this.isInitialLoading = false;
            this.isLoadingMore    = false;
        }
    }

    // ─── 컬럼 구성 ───────────────────────────────────────────────────────────────
    buildColumns(apexColumns) {
        const sortFieldMap = {};
        const customLabels = (this._labels || '')
            .split(',')
            .map(l => l.trim())
            .filter(Boolean);

        const mapped = apexColumns.map((col, idx) => {
            const label = customLabels[idx] || col.label;

            if (col.isNameField) {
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

        if (this._showRowActions) {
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

    get hasRecords() {
        return !this.isInitialLoading && !this.error && this.records.length > 0;
    }

    get hasNoRecords() {
        return !this.isInitialLoading && !this.error && this.records.length === 0
            && Boolean(this._recordId);
    }

    get hasError() {
        return Boolean(this.error);
    }

    get hasMore() {
        return !this.isLoadingMore
            && this.records.length < this.totalCount
            && this.records.length < MAX_COMBINED;
    }

    get hasReachedLimit() {
        return this.records.length >= MAX_COMBINED && this.records.length < this.totalCount;
    }

    get loadMoreLabel() {
        const remaining = Math.min(this.totalCount - this.records.length, PAGE_SIZE);
        return `더 보기 (${remaining}건 추가)`;
    }

    get headerMeta() {
        if (this.isInitialLoading) return '불러오는 중...';
        return `총 ${this.totalCount}건`;
    }

    // ─── 이벤트 핸들러 ───────────────────────────────────────────────────────────

    async handleLoadMore() {
        if (!this.hasMore) return;
        this._currentPage++;
        await this.loadRecords(true);
    }

    handleRefresh() {
        this._currentPage = 1;
        this.records      = [];
        this.loadRecords(false);
    }

    handleSort(event) {
        const { fieldName, sortDirection } = event.detail;
        this.sortedBy        = fieldName;
        this.sortedDirection = sortDirection;
        const soqlField      = this._sortFieldMap[fieldName] || fieldName;
        this._currentOrderBy = `${soqlField} ${sortDirection.toUpperCase()}`;
        this._currentPage    = 1;
        this.records         = [];
        this.loadRecords(false);
    }

    handleNewRecord(event) {
        const type = event.detail.value; // 'Task' or 'Event'
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: { objectApiName: type, actionName: 'new' }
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
                this.records    = this.records.filter(r => r.Id !== row.Id);
                this.totalCount = Math.max(this.totalCount - 1, 0);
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