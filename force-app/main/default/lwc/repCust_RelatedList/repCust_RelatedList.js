import { LightningElement, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { deleteRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import LightningConfirm from 'lightning/confirm';
import getRelatedRecords from '@salesforce/apex/Lwc_RepCustRelatedList.getRelatedRecords';

const ROW_ACTIONS = [
    { label: '편집', name: 'edit' },
    { label: '삭제', name: 'delete' }
];

export default class RepCust_RelatedList extends NavigationMixin(LightningElement) {
    // ─── App Builder 설정 프로퍼티 ────────────────────────────────────────────────
    @api recordId;
    @api targetObjectApiName  = '';
    @api accountLookupField   = 'AccountId';
    @api fieldsToDisplay      = '';
    @api columnLabelsCSV      = '';
    @api maxPreviewRecords    = 5;                // 카드에 표시할 최대 레코드 수
    @api componentTitle       = '관련 목록';
    @api iconName             = 'standard:account';
    @api orderByField         = 'CreatedDate DESC';
    @api showNewButton        = false;
    @api showRowActions       = false;
    @api viewAllTabApiName    = '';               // 모두 보기로 이동할 Custom Tab API 이름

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
        this._currentOrderBy = this.orderByField || 'CreatedDate DESC';
        this.loadRecords();
    }

    // ─── 데이터 로드 ──────────────────────────────────────────────────────────────
    async loadRecords() {
        this.isLoading = true;
        this.error     = undefined;

        try {
            const result = await getRelatedRecords({
                accountId:           this.recordId,
                targetObjectApiName: this.targetObjectApiName,
                accountLookupField:  this.accountLookupField,
                fieldsCSV:           this.fieldsToDisplay,
                orderByField:        this._currentOrderBy,
                pageSize:            Number(this.maxPreviewRecords),
                pageNumber:          1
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
                // Name 필드: recordUrl로 렌더링, 정렬은 실제 필드명으로
                sortFieldMap.recordUrl = col.fieldName;
                return {
                    label,
                    fieldName: 'recordUrl',
                    type: 'url',
                    sortable: true,
                    typeAttributes: { label: { fieldName: col.fieldName }, target: '_self' }
                };
            }

            if (col.isLookup && col.lookupUrlKey && col.lookupLabelKey) {
                // Lookup URL 컬럼: Apex ORDER BY가 직접 필드명만 지원하므로 정렬 제외
                return {
                    label,
                    fieldName: col.lookupUrlKey,
                    type: 'url',
                    typeAttributes: { label: { fieldName: col.lookupLabelKey }, target: '_self' }
                };
            }

            // 일반 필드: 정렬 가능
            sortFieldMap[col.fieldName] = col.fieldName;
            const column = {
                label,
                fieldName: col.fieldName,
                type: col.type || 'text',
                sortable: true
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
            mapped.push({
                type: 'action',
                typeAttributes: { rowActions: ROW_ACTIONS }
            });
        }

        this._sortFieldMap = sortFieldMap;
        this.columns = mapped;
        this._initSortState();
    }

    // _currentOrderBy를 파싱해 datatable 정렬 표시기를 초기화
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

    // viewAllTabApiName이 설정된 경우에만 "모두 보기" 표시
    get showViewAll() {
        return !this.isLoading
            // && this.totalCount > Number(this.maxPreviewRecords)
            && !!this.viewAllTabApiName;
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

    // 모두 보기: Custom Tab으로 이동하며 설정값을 URL state로 전달
    handleViewAll() {
        this[NavigationMixin.Navigate]({
            type: 'standard__navItemPage',
            attributes: {
                apiName: this.viewAllTabApiName
            },
            state: {
                c__recordId:       this.recordId,
                c__objectApiName:  this.targetObjectApiName,
                c__lookupField:    this.accountLookupField,
                c__fields:         this.fieldsToDisplay,
                c__labels:         this.columnLabelsCSV,
                c__title:          this.componentTitle,
                c__iconName:       this.iconName,
                c__orderByField:   this._currentOrderBy,
                c__showNewButton:  String(this.showNewButton),
                c__showRowActions: String(this.showRowActions)
            }
        });
    }

    handleNewRecord() {
        
        let defaultValues;
        if (this.targetObjectApiName === 'Account' ||
            this.targetObjectApiName === 'Asset' ||
            this.targetObjectApiName === 'Case'
        ) {
            defaultValues = encodeDefaultFieldValues({
                AccountId: this.recordId
            });
        }

        if (this.targetObjectApiName === 'Project__c') {
            defaultValues = encodeDefaultFieldValues({
                Use_Cust__c: this.recordId
            });
        }
        
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: this.targetObjectApiName,
                actionName: 'new'
            },
            state: {
                defaultFieldValues: defaultValues
            }
        });
    }

    async handleRowAction(event) {
        const { action, row } = event.detail;

        if (action.name === 'edit') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, actionName: 'edit' }
            });
            return;
        }

        if (action.name === 'delete') {
            const confirmed = await LightningConfirm.open({
                message: '이 레코드를 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.',
                variant: 'destructive',
                label: '레코드 삭제'
            });
            if (!confirmed) return;

            try {
                await deleteRecord(row.Id);
                this.dispatchEvent(new ShowToastEvent({
                    title: '삭제 완료',
                    message: '레코드가 삭제되었습니다.',
                    variant: 'success'
                }));
                await this.loadRecords();
            } catch (err) {
                this.dispatchEvent(new ShowToastEvent({
                    title: '삭제 실패',
                    message: err?.body?.message ?? err?.message ?? '삭제 중 오류가 발생했습니다.',
                    variant: 'error'
                }));
            }
        }
    }
}