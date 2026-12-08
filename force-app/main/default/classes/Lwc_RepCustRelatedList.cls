public with sharing class Lwc_RepCustRelatedList {

    private static final Integer MAX_PAGE_SIZE = 50;
    private static final Integer MAX_OFFSET    = 2000;
    private static final Set<String> VALID_DIR = new Set<String>{ 'ASC', 'DESC' };

    // ─── 관련 레코드 조회 ────────────────────────────────────────────────────────
    // 현재 Account의 Rep_Cust_Cd__c 기준으로 동일 코드를 가진 모든 거래처의
    // 하위 개체 레코드를 페이지네이션하여 반환합니다.
    @AuraEnabled
    public static RelatedListResult getRelatedRecords(
        Id      accountId,
        String  targetObjectApiName,
        String  accountLookupField,
        String  fieldsCSV,
        String  orderByField,
        Integer pageSize,
        Integer pageNumber
    ) {

        System.debug('[getRelatedRecords] START!!!');
        System.debug('accountId === ' + accountId);
        System.debug('targetObjectApiName === ' + targetObjectApiName);
        System.debug('accountLookupField === ' + accountLookupField);
        System.debug('fieldsCSV === ' + fieldsCSV);
        System.debug('orderByField === ' + orderByField);
        System.debug('pageSize === ' + pageSize);
        System.debug('pageNumber === ' + pageNumber);

        try {
            // 1. 페이지네이션 파라미터 정규화
            pageSize   = Math.min(Math.max(pageSize   == null ? 10 : pageSize,   1), MAX_PAGE_SIZE);
            pageNumber = Math.max(pageNumber == null ? 1 : pageNumber, 1);
            Integer offsetVal = (pageNumber - 1) * pageSize;
            if (offsetVal > MAX_OFFSET) {
                throw new AuraHandledException('최대 2,000건까지 페이지 이동이 가능합니다.');
            }

            // 2. 개체 유효성 검증
            Map<String, Schema.SObjectType> gd = Schema.getGlobalDescribe();

            System.debug('gd === ' + gd);
            
            String objKey = targetObjectApiName.toLowerCase();
            if (!gd.containsKey(objKey)) {
                throw new AuraHandledException('유효하지 않은 개체입니다: ' + targetObjectApiName);
            }
            Map<String, Schema.SObjectField> fieldMap =
                gd.get(objKey).getDescribe().fields.getMap();

            System.debug('fieldMap === ' + fieldMap);

            // 3. 거래처 조회 필드 유효성 검증
            String lookupField = String.isBlank(accountLookupField) ? 'AccountId' : accountLookupField.trim();
            if (!fieldMap.containsKey(lookupField.toLowerCase())) {
                throw new AuraHandledException('유효하지 않은 조회 필드입니다: ' + lookupField);
            }

            // 4. 표시 필드 유효성 검증 + FLS 확인 + 컬럼 메타데이터 생성
            List<String>     selectFields    = new List<String>{ 'Id' };
            List<String>     traversalFields = new List<String>(); // Lookup 관계 탐색 필드 (e.g. Account.Name)
            List<ColumnInfo> columns         = new List<ColumnInfo>();

            if (!String.isBlank(fieldsCSV)) {
                for (String raw : fieldsCSV.split(',')) {
                    String fn = raw.trim();
                    if (String.isBlank(fn) || fn.equalsIgnoreCase('Id')) continue;
                    if (!fieldMap.containsKey(fn.toLowerCase())) {
                        throw new AuraHandledException('유효하지 않은 필드입니다: ' + fn);
                    }
                    Schema.DescribeFieldResult dfr = fieldMap.get(fn.toLowerCase()).getDescribe();
                    if (!dfr.isAccessible()) continue; // FLS 미접근 필드 제외
                    selectFields.add(fn);
                    ColumnInfo col = buildColumnInfo(fn, dfr);
                    // Lookup 필드면 관계 탐색 필드도 SELECT에 추가 (e.g. Account.Name)
                    if (col.isLookup == true && String.isNotBlank(col.relationshipName)) {
                        traversalFields.add(col.relationshipName + '.' + col.lookupNameField);
                    }
                    columns.add(col);
                }
            }
            // fieldsCSV가 없거나 접근 가능 필드가 없으면 Name 필드 기본 추가
            if (columns.isEmpty() && fieldMap.containsKey('name')) {
                Schema.DescribeFieldResult dfr = fieldMap.get('name').getDescribe();
                if (dfr.isAccessible()) {
                    selectFields.add('Name');
                    columns.add(buildColumnInfo('Name', dfr));
                }
            }

            // 5. 정렬 기준 유효성 검증 (SOQL 인젝션 방지)
            String orderBy = 'CreatedDate DESC';
            if (!String.isBlank(orderByField)) {
                String[] parts  = orderByField.trim().split('\\s+');
                String   oField = parts[0];
                String   oDir   = parts.size() > 1 ? parts[1].toUpperCase() : 'DESC';
                if (!VALID_DIR.contains(oDir)) oDir = 'DESC';
                if (fieldMap.containsKey(oField.toLowerCase())) {
                    orderBy = oField + ' ' + oDir;
                }
            }

            // 6. 현재 Account의 대표거래처코드 조회
            Account acc       = [SELECT Rep_Cust_Cd__c FROM Account WHERE Id = :accountId WITH USER_MODE];
            String  repCustCd = acc.Rep_Cust_Cd__c;

            // 7. 동일 Rep_Cust_Cd__c를 가진 거래처 ID 수집
            //    Rep_Cust_Cd__c가 없으면 현재 거래처만 대상으로 처리
            Set<Id> accountIds;
            if (String.isBlank(repCustCd)) {
                accountIds = new Set<Id>{ accountId };
            } else {
                accountIds = new Map<Id, Account>(
                    [SELECT Id FROM Account WHERE Rep_Cust_Cd__c = :repCustCd WITH USER_MODE]
                ).keySet();
            }

            // 8. 동적 SOQL: 건수 조회 + 데이터 조회 (페이지네이션)
            String whereClause = lookupField + ' IN :accountIds WITH USER_MODE';

            // 직접 필드 + Lookup 관계 탐색 필드를 합쳐서 SELECT
            List<String> allSelectFields = new List<String>(selectFields);
            allSelectFields.addAll(traversalFields);

            Integer totalCount = Database.countQuery(
                'SELECT COUNT() FROM ' + targetObjectApiName + ' WHERE ' + whereClause
            );

            List<SObject> rawRecords = Database.query(
                'SELECT ' + String.join(allSelectFields, ', ') +
                ' FROM '  + targetObjectApiName +
                ' WHERE ' + whereClause   +
                ' ORDER BY ' + orderBy    +
                ' LIMIT :pageSize OFFSET :offsetVal'
            );

            // 9. LWC datatable용 평탄화 + 레코드 URL + Lookup 관계 데이터
            Map<String, ColumnInfo> colByField = new Map<String, ColumnInfo>();
            for (ColumnInfo col : columns) {
                colByField.put(col.fieldName, col);
            }

            List<Map<String, Object>> flatRecords = new List<Map<String, Object>>();
            for (SObject rec : rawRecords) {
                Map<String, Object> row = new Map<String, Object>();

                // 직접 필드 값 (picklist: API 값 → label 치환)
                for (String fn : selectFields) {
                    Object    rawVal  = rec.get(fn);
                    ColumnInfo colInfo = colByField.get(fn);
                    if (colInfo != null && colInfo.isPicklist == true && rawVal != null) {
                        String strVal = (String) rawVal;
                        if (strVal.contains(';')) {
                            // MULTIPICKLIST: 세미콜론 구분 값들을 각각 label로 치환
                            List<String> labels = new List<String>();
                            for (String v : strVal.split(';')) {
                                String lbl = colInfo.picklistValueMap.get(v.trim());
                                labels.add(lbl != null ? lbl : v.trim());
                            }
                            row.put(fn, String.join(labels, '; '));
                        } else {
                            String lbl = colInfo.picklistValueMap.get(strVal);
                            row.put(fn, lbl != null ? lbl : strVal);
                        }
                    } else {
                        row.put(fn, rawVal);
                    }
                }

                // 현재 개체 레코드 URL
                row.put('recordUrl', '/lightning/r/' + targetObjectApiName + '/' + rec.Id + '/view');

                // Lookup 필드: 참조 레코드 이름 및 URL 추가
                for (ColumnInfo col : columns) {
                    if (col.isLookup != true || String.isBlank(col.relationshipName)) continue;
                    Id      refId  = (Id) rec.get(col.fieldName);
                    SObject relObj = refId != null ? rec.getSObject(col.relationshipName) : null;
                    row.put(col.lookupLabelKey, relObj != null ? relObj.get(col.lookupNameField) : null);
                    row.put(col.lookupUrlKey,   refId  != null ? '/lightning/r/' + col.lookupObjectType + '/' + refId + '/view' : null);
                }

                flatRecords.add(row);
            }

            // 10. 결과 반환
            RelatedListResult result = new RelatedListResult();
            result.records       = flatRecords;
            result.totalCount    = totalCount;
            result.pageSize      = pageSize;
            result.pageNumber    = pageNumber;
            result.columns       = columns;
            result.targetObjectApiName = targetObjectApiName;
            return result;

        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException('데이터 조회 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }

    // ─── 컬럼 메타데이터 생성 ────────────────────────────────────────────────────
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
        else if (dt == Schema.DisplayType.PICKLIST || dt == Schema.DisplayType.MULTIPICKLIST) {
            col.type      = 'text';
            col.isPicklist = true;
            Map<String, String> valueMap = new Map<String, String>();
            for (Schema.PicklistEntry entry : dfr.getPicklistValues()) {
                valueMap.put(entry.getValue(), entry.getLabel());
            }
            col.picklistValueMap = valueMap;
        }
        else if (dt == Schema.DisplayType.REFERENCE) {
            col.type     = 'reference';
            col.isLookup = true;
            String relName = dfr.getRelationshipName();
            col.relationshipName = relName;
            if (String.isNotBlank(relName) && !dfr.getReferenceTo().isEmpty()) {
                col.lookupObjectType = dfr.getReferenceTo()[0].getDescribe().getName();
                // 참조 개체의 이름 필드 탐색 (대부분 'Name', PersonAccount 등 예외 대응)
                col.lookupNameField  = 'Name';
                for (Schema.SObjectField rf : dfr.getReferenceTo()[0].getDescribe().fields.getMap().values()) {
                    if (rf.getDescribe().isNameField()) {
                        col.lookupNameField = rf.getDescribe().getName();
                        break;
                    }
                }
                col.lookupUrlKey   = fn + '_url';   // flat record URL 키 (e.g. 'AccountId_url')
                col.lookupLabelKey = fn + '_name';  // flat record 이름 키 (e.g. 'AccountId_name')
            }
        }
        else                                        col.type = 'text';

        return col;
    }

    // ─── 내부 클래스 ─────────────────────────────────────────────────────────────

    public class RelatedListResult {
        @AuraEnabled public List<Map<String, Object>> records;
        @AuraEnabled public Integer                   totalCount;
        @AuraEnabled public Integer                   pageSize;
        @AuraEnabled public Integer                   pageNumber;
        @AuraEnabled public List<ColumnInfo>          columns;
        @AuraEnabled public String                    targetObjectApiName;
    }

    public class ColumnInfo {
        @AuraEnabled public String  fieldName;
        @AuraEnabled public String  label;
        @AuraEnabled public String  type;
        @AuraEnabled public Boolean isNameField;
        @AuraEnabled public Boolean isLookup;          // true: REFERENCE(Lookup/M-D) 타입
        @AuraEnabled public String  relationshipName;  // 관계 이름 (e.g. 'Account')
        @AuraEnabled public String  lookupObjectType;  // 참조 개체 API 이름 (e.g. 'Account')
        @AuraEnabled public String  lookupNameField;   // 참조 개체의 이름 필드 (e.g. 'Name')
        @AuraEnabled public String  lookupUrlKey;      // flat record URL 키 (e.g. 'AccountId_url')
        @AuraEnabled public String  lookupLabelKey;    // flat record 이름 키 (e.g. 'AccountId_name')
        // picklist 처리용 (Apex 전용 — LWC로 전송 안 함)
        public Boolean             isPicklist;
        public Map<String, String> picklistValueMap;
    }
}