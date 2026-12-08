public with sharing class Lwc_QuoteLineItemList {

    private static final Integer MAX_RECORDS = 200;
    private static final Set<String> VALID_DIR = new Set<String>{ 'ASC', 'DESC' };
    private static final Set<String> APPROVAL_PAGE_OBJECTS = new Set<String>{
        'processinstanceworkitem', 'processinstancestep'
    };

    @AuraEnabled
    public static LineItemResult getLineItems(
        Id      recordId,
        String  objectApiName,
        String  fieldsCSV,
        String  orderByField,
        Integer maxRecords
    ) {
        try {
            // 1. maxRecords 정규화
            maxRecords = Math.min(Math.max(maxRecords == null ? 200 : maxRecords, 1), MAX_RECORDS);

            // 2. Quote ID 결정
            //    ProcessInstanceWorkItem / ProcessInstanceStep 페이지에서는
            //    ProcessInstance.TargetObjectId 를 통해 Quote ID를 찾는다.
            Id quoteId;
            if (String.isNotBlank(objectApiName)
                    && APPROVAL_PAGE_OBJECTS.contains(objectApiName.toLowerCase())) {
                String q = 'SELECT ProcessInstance.TargetObjectId FROM ' + objectApiName
                         + ' WHERE Id = :recordId WITH USER_MODE LIMIT 1';
                List<SObject> recs = Database.query(q);
                if (recs.isEmpty()) {
                    throw new AuraHandledException('승인 프로세스 레코드를 찾을 수 없습니다.');
                }
                quoteId = (Id) recs[0].getSObject('ProcessInstance').get('TargetObjectId');
            } else {
                quoteId = recordId;
            }

            if (quoteId == null) {
                throw new AuraHandledException('Quote ID를 확인할 수 없습니다.');
            }

            // 3. QuoteLineItem 개체 필드맵
            Map<String, Schema.SObjectType> gd = Schema.getGlobalDescribe();
            Map<String, Schema.SObjectField> fieldMap =
                gd.get('quotelineitem').getDescribe().fields.getMap();

            // 4. 표시 필드 유효성 검증 + FLS 확인 + 컬럼 메타데이터 생성
            List<String>     selectFields    = new List<String>{ 'Id' };
            List<String>     traversalFields = new List<String>();
            List<ColumnInfo> columns         = new List<ColumnInfo>();

            if (!String.isBlank(fieldsCSV)) {
                for (String raw : fieldsCSV.split(',')) {
                    String fn = raw.trim();
                    if (String.isBlank(fn) || fn.equalsIgnoreCase('Id')) continue;
                    if (!fieldMap.containsKey(fn.toLowerCase())) {
                        throw new AuraHandledException('유효하지 않은 필드입니다: ' + fn);
                    }
                    Schema.DescribeFieldResult dfr = fieldMap.get(fn.toLowerCase()).getDescribe();
                    if (!dfr.isAccessible()) continue;
                    selectFields.add(fn);
                    ColumnInfo col = buildColumnInfo(fn, dfr);
                    if (col.isLookup == true && String.isNotBlank(col.relationshipName)) {
                        traversalFields.add(col.relationshipName + '.' + col.lookupNameField);
                    }
                    columns.add(col);
                }
            }
            // fieldsCSV가 없거나 접근 가능 필드가 없으면 기본 필드(LineNumber) 추가
            if (columns.isEmpty() && fieldMap.containsKey('linenumber')) {
                Schema.DescribeFieldResult dfr = fieldMap.get('linenumber').getDescribe();
                if (dfr.isAccessible()) {
                    selectFields.add('LineNumber');
                    columns.add(buildColumnInfo('LineNumber', dfr));
                }
            }

            // 5. 정렬 기준 유효성 검증 (SOQL 인젝션 방지)
            String orderBy = 'LineNumber ASC';
            if (!String.isBlank(orderByField)) {
                String[] parts = orderByField.trim().split('\\s+');
                String oField  = parts[0];
                String oDir    = parts.size() > 1 ? parts[1].toUpperCase() : 'ASC';
                if (!VALID_DIR.contains(oDir)) oDir = 'ASC';
                Schema.SObjectField sof = fieldMap.get(oField.toLowerCase());
                if (sof != null && sof.getDescribe().isSortable()) {
                    orderBy = oField + ' ' + oDir;
                }
            }

            // 6. 동적 SOQL
            List<String> allSelectFields = new List<String>(selectFields);
            allSelectFields.addAll(traversalFields);

            Integer totalCount = Database.countQuery(
                'SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quoteId WITH USER_MODE'
            );

            String baseQuery = 'SELECT ' + String.join(allSelectFields, ', ')
                + ' FROM QuoteLineItem WHERE QuoteId = :quoteId WITH USER_MODE';

            List<SObject> rawRecords;
            try {
                rawRecords = Database.query(baseQuery + ' ORDER BY ' + orderBy + ' LIMIT :maxRecords');
            } catch (System.QueryException qe) {
                if (qe.getMessage().containsIgnoreCase('can not be sorted')) {
                    rawRecords = Database.query(baseQuery + ' ORDER BY LineNumber ASC LIMIT :maxRecords');
                } else {
                    throw qe;
                }
            }

            // 7. LWC datatable용 평탄화 + Lookup URL/Label 추가
            List<Map<String, Object>> flatRecords = new List<Map<String, Object>>();
            for (SObject rec : rawRecords) {
                Map<String, Object> row = new Map<String, Object>();
                for (String fn : selectFields) {
                    row.put(fn, rec.get(fn));
                }
                row.put('recordUrl', '/lightning/r/QuoteLineItem/' + rec.Id + '/view');
                for (ColumnInfo col : columns) {
                    if (col.isLookup != true || String.isBlank(col.relationshipName)) continue;
                    Id      refId  = (Id) rec.get(col.fieldName);
                    SObject relObj = refId != null ? rec.getSObject(col.relationshipName) : null;
                    row.put(col.lookupLabelKey, relObj != null ? relObj.get(col.lookupNameField) : null);
                    row.put(col.lookupUrlKey,   refId  != null
                        ? '/lightning/r/' + col.lookupObjectType + '/' + refId + '/view' : null);
                }
                flatRecords.add(row);
            }

            // 8. 결과 반환
            LineItemResult result = new LineItemResult();
            result.records    = flatRecords;
            result.totalCount = totalCount;
            result.columns    = columns;
            return result;

        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException('데이터 조회 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }

    private static ColumnInfo buildColumnInfo(String fn, Schema.DescribeFieldResult dfr) {
        ColumnInfo col  = new ColumnInfo();
        col.fieldName   = fn;
        col.label       = dfr.getLabel();
        col.isNameField = dfr.isNameField();

        Schema.DisplayType dt = dfr.getType();
        if      (dt == Schema.DisplayType.EMAIL)    col.type = 'email';
        else if (dt == Schema.DisplayType.PHONE)    col.type = 'phone';
        else if (dt == Schema.DisplayType.DATE)     col.type = 'date';
        else if (dt == Schema.DisplayType.DATETIME) col.type = 'date';
        else if (dt == Schema.DisplayType.CURRENCY) col.type = 'currency';
        else if (dt == Schema.DisplayType.PERCENT)  col.type = 'percent';
        else if (dt == Schema.DisplayType.BOOLEAN)  col.type = 'boolean';
        else if (dt == Schema.DisplayType.DOUBLE
              || dt == Schema.DisplayType.INTEGER
              || dt == Schema.DisplayType.LONG)     col.type = 'number';
        else if (dt == Schema.DisplayType.URL)      col.type = 'url';
        else if (dt == Schema.DisplayType.REFERENCE) {
            col.type     = 'reference';
            col.isLookup = true;
            String relName = dfr.getRelationshipName();
            col.relationshipName = relName;
            if (String.isNotBlank(relName) && !dfr.getReferenceTo().isEmpty()) {
                col.lookupObjectType = dfr.getReferenceTo()[0].getDescribe().getName();
                col.lookupNameField  = 'Name';
                for (Schema.SObjectField rf : dfr.getReferenceTo()[0].getDescribe().fields.getMap().values()) {
                    if (rf.getDescribe().isNameField()) {
                        col.lookupNameField = rf.getDescribe().getName();
                        break;
                    }
                }
                col.lookupUrlKey   = fn + '_url';
                col.lookupLabelKey = fn + '_name';
            }
        }
        else col.type = 'text';

        col.isSortable = dfr.isSortable();
        return col;
    }

    public class LineItemResult {
        @AuraEnabled public List<Map<String, Object>> records;
        @AuraEnabled public Integer                   totalCount;
        @AuraEnabled public List<ColumnInfo>          columns;
    }

    public class ColumnInfo {
        @AuraEnabled public String  fieldName;
        @AuraEnabled public String  label;
        @AuraEnabled public String  type;
        @AuraEnabled public Boolean isNameField;
        @AuraEnabled public Boolean isLookup;
        @AuraEnabled public String  relationshipName;
        @AuraEnabled public String  lookupObjectType;
        @AuraEnabled public String  lookupNameField;
        @AuraEnabled public String  lookupUrlKey;
        @AuraEnabled public String  lookupLabelKey;
        @AuraEnabled public Boolean isSortable;
    }
}