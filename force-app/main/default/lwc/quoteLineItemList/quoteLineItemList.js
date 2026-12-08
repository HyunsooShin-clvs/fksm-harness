import { LightningElement, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getLineItems from '@salesforce/apex/Lwc_QuoteLineItemList.getLineItems';

const DEFAULT_COL_WIDTH = 120;
// 특정 필드에 대한 기본 너비(px)
const FIELD_WIDTHS = {
    'Product2Id': 90,
    'Product_Name__c': 220,
};

export default class QuoteLineItemList extends NavigationMixin(LightningElement) {

    // ─── App Builder 설정 프로퍼티 ────────────────────────────────────────────────
    @api recordId;
    @api objectApiName;
    @api componentTitle   = '견적 제품';
    @api fieldsToDisplay  = '';
    @api columnLabelsCSV  = '';
    @api columnGroupsCSV  = '';
    @api iconName         = 'standard:product';
    @api maxRecords       = 200;
    @api orderByField     = 'LineNumber ASC';

    // ─── 내부 상태 ───────────────────────────────────────────────────────────────
    @track _flatColumns   = [];
    @track _headerRow1    = [];
    @track _headerRow2    = [];
    @track _renderRows    = [];
    @track totalCount     = 0;
    @track isLoading      = false;
    @track error;

    _currentOrderBy   = '';
    _sortedBy         = '';
    _sortedDirection  = 'asc';
    _resizeColKey     = null;
    _resizeStartX     = 0;
    _resizeStartWidth = 0;
    _boundResizeMove  = null;
    _boundResizeEnd   = null;

    connectedCallback() {
        this._currentOrderBy = this.orderByField || 'LineNumber ASC';
        const parts = this._currentOrderBy.trim().split(/\s+/);
        this._sortedBy        = parts[0] || '';
        this._sortedDirection = (parts[1] || 'ASC').toLowerCase() === 'desc' ? 'desc' : 'asc';
        this.loadLineItems();
    }

    disconnectedCallback() {
        this._cleanupResize();
    }

    // ─── 데이터 로드 ──────────────────────────────────────────────────────────────
    async loadLineItems() {
        this.isLoading = true;
        this.error     = undefined;
        try {
            const result = await getLineItems({
                recordId:      this.recordId,
                objectApiName: this.objectApiName,
                fieldsCSV:     this.fieldsToDisplay,
                orderByField:  this._currentOrderBy,
                maxRecords:    Number(this.maxRecords)
            });
            this.totalCount  = result.totalCount;
            this._buildColumns(result.columns ?? []);
            this._renderRows = this._buildRenderRows(result.records ?? []);
        } catch (err) {
            this.error        = err?.body?.message ?? err?.message ?? '데이터를 불러올 수 없습니다.';
            this._flatColumns = [];
            this._headerRow1  = [];
            this._headerRow2  = [];
            this._renderRows  = [];
            this.totalCount   = 0;
        } finally {
            this.isLoading = false;
        }
    }

    // ─── 컬럼 구성 ───────────────────────────────────────────────────────────────
    _buildColumns(apexColumns) {
        const customLabels = (this.columnLabelsCSV || '')
            .split(',').map(l => l.trim()).filter(Boolean);

        // columnGroupsCSV 파싱: "그룹명:field1|field2,..."
        const fieldToGroup = {};
        if (this.columnGroupsCSV) {
            this.columnGroupsCSV.split(',').forEach(part => {
                const ci = part.indexOf(':');
                if (ci < 0) return;
                const grpLabel = part.substring(0, ci).trim();
                part.substring(ci + 1).split('|').map(f => f.trim()).filter(Boolean)
                    .forEach(f => { fieldToGroup[f] = grpLabel; });
            });
        }
        const hasGroups = Object.keys(fieldToGroup).length > 0;

        this._flatColumns = apexColumns.map((col, idx) => {
            const label      = customLabels[idx] || col.label;
            const isCellLink = !!(col.isNameField || col.isLookup);
            const urlKey     = col.isNameField ? 'recordUrl' : (col.lookupUrlKey  || '');
            const labelKey   = col.isNameField ? col.fieldName : (col.lookupLabelKey || '');
            const t          = col.type || 'text';
            const width      = FIELD_WIDTHS[col.fieldName] ?? DEFAULT_COL_WIDTH;
            const isSortable = true; // 클라이언트 사이드 정렬이므로 모든 컬럼 정렬 가능
            return {
                key:        col.fieldName,
                fieldName:  col.fieldName,
                label,
                type:       t,
                isCellLink,
                urlKey,
                labelKey,
                isCurrency: t === 'currency',
                isDate:     t === 'date',
                isNumber:   t === 'number' || t === 'percent',
                isBoolean:  t === 'boolean',
                isSortable,
                groupLabel: fieldToGroup[col.fieldName] || null,
                colStyle:   `width: ${width}px;`
            };
        });

        this._buildHeaderRows(hasGroups);
    }

    _buildHeaderRows(hasGroups) {
        const row1 = [];
        const row2 = [];

        if (!hasGroups) {
            this._flatColumns.forEach(col => {
                row1.push(this._makeColHeader(col.key, col.fieldName, col.label, 1, 1, col.isSortable));
            });
        } else {
            const addedGroups = new Set();
            this._flatColumns.forEach(col => {
                const grpLabel = col.groupLabel;
                if (grpLabel) {
                    if (!addedGroups.has(grpLabel)) {
                        addedGroups.add(grpLabel);
                        const colspan = this._flatColumns.filter(c => c.groupLabel === grpLabel).length;
                        row1.push({
                            key:          `__grp__${grpLabel}`,
                            fieldName:    '',
                            label:        grpLabel,
                            colspan,
                            rowspan:      1,
                            isGroup:      true,
                            hasSortIcon:  false,
                            showResize:   false,
                            isSortedAsc:  false,
                            isSortedDesc: false,
                            sortIconName:  'utility:arrowup',
                            sortIconClass: 'sort-icon',
                            thClass:      'th-col-header grp-header',
                            contentClass: 'slds-th__action slds-text-link_reset grp-header-action'
                        });
                    }
                    row2.push(this._makeColHeader(col.key, col.fieldName, col.label, 1, 1, col.isSortable));
                } else {
                    row1.push(this._makeColHeader(col.key, col.fieldName, col.label, 2, 1, col.isSortable));
                }
            });
        }

        this._headerRow1 = row1;
        this._headerRow2 = row2;
    }

    _makeColHeader(key, fieldName, label, rowspan, colspan, isSortable = true) {
        const isSortedAsc  = isSortable && this._sortedBy === fieldName && this._sortedDirection === 'asc';
        const isSortedDesc = isSortable && this._sortedBy === fieldName && this._sortedDirection === 'desc';
        return {
            key,
            fieldName,
            label,
            colspan,
            rowspan,
            isGroup:       false,
            hasSortIcon:   isSortable,
            showResize:    true,
            isSortedAsc,
            isSortedDesc,
            sortIconName:  isSortedDesc ? 'utility:arrowdown' : 'utility:arrowup',
            sortIconClass: (isSortedAsc || isSortedDesc) ? 'sort-icon sort-icon--active' : 'sort-icon',
            thClass:       isSortable ? 'th-col-header slds-is-sortable' : 'th-col-header',
            contentClass:  'slds-th__action slds-text-link_reset'
        };
    }

    _updateSortIcons() {
        const upd = h => {
            if (h.isGroup) return h;
            const isSortedAsc  = this._sortedBy === h.fieldName && this._sortedDirection === 'asc';
            const isSortedDesc = this._sortedBy === h.fieldName && this._sortedDirection === 'desc';
            return {
                ...h,
                isSortedAsc,
                isSortedDesc,
                sortIconName:  isSortedDesc ? 'utility:arrowdown' : 'utility:arrowup',
                sortIconClass: (isSortedAsc || isSortedDesc) ? 'sort-icon sort-icon--active' : 'sort-icon'
            };
        };
        this._headerRow1 = this._headerRow1.map(upd);
        this._headerRow2 = this._headerRow2.map(upd);
    }

    // ─── 렌더 행 구성 ────────────────────────────────────────────────────────────
    _buildRenderRows(records) {
        return records.map((rec, idx) => {
            const cells = this._flatColumns.map(col => {
                if (col.isCellLink) {
                    return {
                        key:          col.key,
                        isCellLink:   true,
                        urlLabel:     rec[col.labelKey] ?? rec[col.fieldName] ?? '',
                        linkRecordId: rec['Id'] || null,
                        isCurrency: false, isDate: false, isNumber: false, isBoolean: false,
                        value: null
                    };
                }
                return {
                    key:        col.key,
                    isCellLink: false,
                    isCurrency: col.isCurrency,
                    isDate:     col.isDate,
                    isNumber:   col.isNumber,
                    isBoolean:  col.isBoolean,
                    value:      rec[col.fieldName] ?? null,
                    urlLabel:   null, linkRecordId: null
                };
            });
            return { Id: rec['Id'] || `_r${idx}`, _rowNum: idx + 1, _cells: cells };
        });
    }

    // ─── Computed Properties ──────────────────────────────────────────────────────
    get cardTitle() {
        return this.isLoading
            ? this.componentTitle
            : `${this.componentTitle} (${this.totalCount})`;
    }

    get hasRecords()    { return !this.isLoading && !this.error && this._renderRows.length > 0; }
    get hasNoRecords()  { return !this.isLoading && !this.error && this._renderRows.length === 0; }
    get hasError()      { return Boolean(this.error); }
    get hasGroups()     { return this._headerRow2.length > 0; }
    get headerRowspan() { return this.hasGroups ? 2 : 1; }

    // ─── 이벤트 핸들러 ───────────────────────────────────────────────────────────
    handleRefresh() {
        this.loadLineItems();
    }

    handleSort(event) {
        const fieldName = event.currentTarget.dataset.sortfield;
        if (!fieldName) return;
        this._sortedDirection = this._sortedBy === fieldName && this._sortedDirection === 'asc'
            ? 'desc' : 'asc';
        this._sortedBy       = fieldName;
        this._currentOrderBy = `${fieldName} ${this._sortedDirection.toUpperCase()}`;
        this._updateSortIcons();
        this._sortRenderRows();
    }

    _sortRenderRows() {
        const dir   = this._sortedDirection === 'asc' ? 1 : -1;
        const field = this._sortedBy;
        if (!field || !this._renderRows.length) return;
        this._renderRows = [...this._renderRows].sort((a, b) => {
            const cellA = a._cells.find(c => c.key === field);
            const cellB = b._cells.find(c => c.key === field);
            const valA  = cellA?.isCellLink ? (cellA.urlLabel ?? '') : (cellA?.value ?? null);
            const valB  = cellB?.isCellLink ? (cellB.urlLabel ?? '') : (cellB?.value ?? null);
            if (valA === valB) return 0;
            if (valA === null || valA === undefined || valA === '') return dir;
            if (valB === null || valB === undefined || valB === '') return -dir;
            if (typeof valA === 'string' && typeof valB === 'string') {
                return valA.localeCompare(valB, 'ko') * dir;
            }
            return (valA < valB ? -1 : 1) * dir;
        });
    }

    handleLinkClick(event) {
        event.stopPropagation();
        const recordId = event.currentTarget.dataset.recordid;
        if (!recordId) return;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId, actionName: 'view' }
        });
    }

    // ─── 컬럼 너비 조절 ──────────────────────────────────────────────────────────
    handleResizeStart(event) {
        const colKey = event.currentTarget.dataset.colkey;
        const col    = this._flatColumns.find(c => c.key === colKey);
        if (!col) return;
        this._resizeColKey     = colKey;
        this._resizeStartX     = event.clientX;
        this._resizeStartWidth = parseInt(col.colStyle, 10) || DEFAULT_COL_WIDTH;
        this._boundResizeMove  = this._onResizeMove.bind(this);
        this._boundResizeEnd   = this._onResizeEnd.bind(this);
        window.addEventListener('mousemove', this._boundResizeMove);
        window.addEventListener('mouseup',   this._boundResizeEnd);
        event.preventDefault();
        event.stopPropagation();
    }

    _onResizeMove(event) {
        const delta    = event.clientX - this._resizeStartX;
        const newWidth = Math.max(40, this._resizeStartWidth + delta);
        this._flatColumns = this._flatColumns.map(c =>
            c.key === this._resizeColKey
                ? { ...c, colStyle: `width: ${newWidth}px;` }
                : c
        );
    }

    _onResizeEnd() {
        this._cleanupResize();
    }

    _cleanupResize() {
        if (this._boundResizeMove) {
            window.removeEventListener('mousemove', this._boundResizeMove);
            this._boundResizeMove = null;
        }
        if (this._boundResizeEnd) {
            window.removeEventListener('mouseup', this._boundResizeEnd);
            this._boundResizeEnd = null;
        }
        this._resizeColKey = null;
    }
}