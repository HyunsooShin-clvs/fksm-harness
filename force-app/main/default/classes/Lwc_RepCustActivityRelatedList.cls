public with sharing class Lwc_RepCustActivityRelatedList {

    private static final Integer FETCH_LIMIT   = 500;  // per activity type (Task, Event)
    private static final Integer MAX_PAGE_SIZE = 50;
    private static final Set<String> VALID_DIR = new Set<String>{ 'ASC', 'DESC' };

    // ─── 활동 레코드 조회 ────────────────────────────────────────────────────────
    // 현재 Account의 Rep_Cust_Cd__c 기준으로 동일 코드를 가진 모든 거래처의
    // 관련 개체 WhatId를 수집하여 Task + Event를 합산 조회·정렬·페이지네이션합니다.
    @AuraEnabled
    public static ActivityListResult getActivityRecords(
        Id      accountId,
        String  fieldsCSV,
        String  activityTypes,
        String  orderByField,
        Integer pageSize,
        Integer pageNumber
    ) {
        try {
            // 1. 페이지네이션 정규화
            pageSize   = Math.min(Math.max(pageSize   == null ? 10 : pageSize,   1), MAX_PAGE_SIZE);
            pageNumber = Math.max(pageNumber == null ? 1  : pageNumber, 1);
            Integer offsetVal = (pageNumber - 1) * pageSize;

            Boolean includeTask  = String.isBlank(activityTypes) || activityTypes.containsIgnoreCase('Task');
            Boolean includeEvent = String.isBlank(activityTypes) || activityTypes.containsIgnoreCase('Event');

            // 2. 대표거래처코드 + 유통코드 조회
            Account acc = [SELECT Rep_Cust_Cd__c, Dist_Type__c FROM Account WHERE Id = :accountId WITH USER_MODE];
            String repCustCd = acc.Rep_Cust_Cd__c;
            String distType  = acc.Dist_Type__c;

            // 3. 동일 Rep_Cust_Cd__c를 가진 거래처 ID 수집
            Set<Id> accountIds;
            if (String.isBlank(repCustCd)) {
                accountIds = new Set<Id>{ accountId };
            } else {
                accountIds = new Map<Id, Account>(
                    [SELECT Id FROM Account WHERE Rep_Cust_Cd__c = :repCustCd WITH USER_MODE]
                ).keySet();
            }

            // 4. WhatId 후보 수집 (거래처 + 관련 개체)
            Set<Id> whatIds = new Set<Id>(accountIds);
            collectRelatedIds(whatIds, accountIds, distType);

            // 5. 표시 필드 유효성 검증 + 컬럼 메타데이터 생성
            Map<String, Schema.SObjectField> taskFM  = Schema.SObjectType.Task.fields.getMap();
            Map<String, Schema.SObjectField> eventFM = Schema.SObjectType.Event.fields.getMap();

            List<String>     taskExtras  = new List<String>();
            List<String>     eventExtras = new List<String>();
            List<ColumnInfo> cfgCols     = new List<ColumnInfo>();
            Boolean hasWhatId  = false;
            Boolean hasWhoId   = false;
            Boolean hasOwnerId = false;
            Set<String>      addedFields    = new Set<String>();
            List<ColumnInfo> genLookupCols = new List<ColumnInfo>(); // 일반 Lookup(REFERENCE) 필드

            if (!String.isBlank(fieldsCSV)) {
                for (String raw : fieldsCSV.split(',')) {
                    String fn = raw.trim();
                    if (String.isBlank(fn) || fn.equalsIgnoreCase('Id') || fn.equalsIgnoreCase('Subject')) continue;
                    String fnL = fn.toLowerCase();
                    if (addedFields.contains(fnL)) continue;
                    if (!taskFM.containsKey(fnL)) continue;
                    Schema.DescribeFieldResult dfr = taskFM.get(fnL).getDescribe();
                    if (!dfr.isAccessible()) continue;
                    addedFields.add(fnL);

                    if (fnL == 'whatid') {
                        hasWhatId = true;
                        taskExtras.add('WhatId'); taskExtras.add('What.Name');
                        eventExtras.add('WhatId'); eventExtras.add('What.Name');
                        ColumnInfo c = new ColumnInfo();
                        c.fieldName = 'WhatId'; c.label = dfr.getLabel(); c.type = 'url';
                        c.isLookup = true; c.sortable = false;
                        c.lookupUrlKey = 'WhatId_url'; c.lookupLabelKey = 'WhatId_name';
                        cfgCols.add(c);

                    } else if (fnL == 'whoid') {
                        hasWhoId = true;
                        taskExtras.add('WhoId'); taskExtras.add('Who.Name');
                        eventExtras.add('WhoId'); eventExtras.add('Who.Name');
                        ColumnInfo c = new ColumnInfo();
                        c.fieldName = 'WhoId'; c.label = dfr.getLabel(); c.type = 'url';
                        c.isLookup = true; c.sortable = false;
                        c.lookupUrlKey = 'WhoId_url'; c.lookupLabelKey = 'WhoId_name';
                        cfgCols.add(c);

                    } else if (fnL == 'ownerid') {
                        hasOwnerId = true;
                        taskExtras.add('OwnerId'); taskExtras.add('Owner.Name');
                        eventExtras.add('OwnerId'); eventExtras.add('Owner.Name');
                        ColumnInfo c = new ColumnInfo();
                        c.fieldName = 'OwnerId'; c.label = dfr.getLabel(); c.type = 'url';
                        c.isLookup = true; c.sortable = false;
                        c.lookupUrlKey = 'OwnerId_url'; c.lookupLabelKey = 'OwnerId_name';
                        cfgCols.add(c);

                    } else if (dfr.getType() == Schema.DisplayType.REFERENCE
                            && String.isNotBlank(dfr.getRelationshipName())) {
                        // 일반 Lookup 필드: 관계 탐색 필드를 SELECT에 추가하고 URL/Name 표시
                        String relName = dfr.getRelationshipName();
                        taskExtras.add(fn); taskExtras.add(relName + '.Name');
                        if (eventFM.containsKey(fnL) && eventFM.get(fnL).getDescribe().isAccessible()) {
                            eventExtras.add(fn); eventExtras.add(relName + '.Name');
                        }
                        ColumnInfo c = new ColumnInfo();
                        c.fieldName        = fn;
                        c.label            = dfr.getLabel();
                        c.type             = 'url';
                        c.isLookup         = true;
                        c.sortable         = false;
                        c.lookupUrlKey     = fn + '_url';
                        c.lookupLabelKey   = fn + '_name';
                        c.relationshipName = relName;
                        c.lookupObjectType = dfr.getReferenceTo().isEmpty() ? null
                            : dfr.getReferenceTo()[0].getDescribe().getName();
                        cfgCols.add(c);
                        genLookupCols.add(c);

                    } else {
                        taskExtras.add(fn);
                        // Event에도 동일 필드가 있으면 Event SELECT에도 추가
                        if (eventFM.containsKey(fnL) && eventFM.get(fnL).getDescribe().isAccessible()) {
                            eventExtras.add(fn);
                        }
                        cfgCols.add(buildFieldColInfo(fn, dfr));
                    }
                }
            }

            // fieldsCSV가 없거나 비어있으면 ActivityDate, Type 기본 표시
            if (cfgCols.isEmpty()) {
                if (taskFM.containsKey('activitydate') && taskFM.get('activitydate').getDescribe().isAccessible()) {
                    cfgCols.add(buildFieldColInfo('ActivityDate', taskFM.get('activitydate').getDescribe()));
                }
                if (taskFM.containsKey('type') && taskFM.get('type').getDescribe().isAccessible()) {
                    cfgCols.add(buildFieldColInfo('Type', taskFM.get('type').getDescribe()));
                }
            }

            // 6. ORDER BY 유효성 검증 (SOQL 인젝션 방지)
            String sortField = 'ActivityDate';
            String sortDir   = 'DESC';
            if (!String.isBlank(orderByField)) {
                String[] parts = orderByField.trim().split('\\s+');
                String sf = parts[0];
                String sd = parts.size() > 1 ? parts[1].toUpperCase() : 'DESC';
                if (!VALID_DIR.contains(sd)) sd = 'DESC';
                if (taskFM.containsKey(sf.toLowerCase())) { sortField = sf; sortDir = sd; }
            }
            String orderBy = sortField + ' ' + sortDir + ' NULLS LAST';

            // 7. SELECT 필드 목록 구성
            List<String> taskSel  = buildSelectList(taskExtras);
            List<String> eventSel = buildSelectList(eventExtras);
            Integer fetchLimit = FETCH_LIMIT;

            // 8. Task / Event 조회
            List<Map<String, Object>> taskRecs  = new List<Map<String, Object>>();
            List<Map<String, Object>> eventRecs = new List<Map<String, Object>>();
            Integer taskCnt  = 0;
            Integer eventCnt = 0;

            // WhatId 기반 조건 + Related_Account__c 기반 조건을 OR로 합산
            // Related_Account__c: Activity에 직접 맵핑된 거래처 필드 (Task/Event 공통)
            String actWhere = '(WhatId IN :whatIds OR Related_Account__c IN :accountIds)';

            if (includeTask && !whatIds.isEmpty()) {
                taskCnt = Database.countQuery('SELECT COUNT() FROM Task WHERE ' + actWhere + ' WITH USER_MODE');
                String tq = 'SELECT ' + String.join(taskSel, ', ')
                    + ' FROM Task WHERE ' + actWhere + ' WITH USER_MODE ORDER BY ' + orderBy
                    + ' LIMIT :fetchLimit';
                for (SObject rec : Database.query(tq)) {
                    taskRecs.add(flattenRecord(rec, 'Task', taskSel, hasWhatId, hasWhoId, hasOwnerId, genLookupCols));
                }
            }

            if (includeEvent && !whatIds.isEmpty()) {
                eventCnt = Database.countQuery('SELECT COUNT() FROM Event WHERE ' + actWhere + ' WITH USER_MODE');
                String eq = 'SELECT ' + String.join(eventSel, ', ')
                    + ' FROM Event WHERE ' + actWhere + ' WITH USER_MODE ORDER BY ' + orderBy
                    + ' LIMIT :fetchLimit';
                for (SObject rec : Database.query(eq)) {
                    eventRecs.add(flattenRecord(rec, 'Event', eventSel, hasWhatId, hasWhoId, hasOwnerId, genLookupCols));
                }
            }

            // 9. Merge sort → 페이지네이션
            List<Map<String, Object>> merged = mergeSorted(taskRecs, eventRecs, sortField, sortDir);
            List<Map<String, Object>> paged  = new List<Map<String, Object>>();
            for (Integer i = offsetVal; i < Math.min(offsetVal + pageSize, merged.size()); i++) {
                paged.add(merged[i]);
            }

            // 10. 고정 컬럼(구분, 제목) + 설정 컬럼 조합
            ColumnInfo actTypeCol   = new ColumnInfo();
            actTypeCol.fieldName    = 'activityType';
            actTypeCol.label        = '구분';
            actTypeCol.type         = 'text';
            actTypeCol.sortable     = false;

            ColumnInfo subjectCol   = new ColumnInfo();
            subjectCol.fieldName    = 'Subject';
            subjectCol.label        = '제목';
            subjectCol.type         = 'url';
            subjectCol.isNameField  = true;
            subjectCol.sortable     = true;

            List<ColumnInfo> allCols = new List<ColumnInfo>{ actTypeCol, subjectCol };
            allCols.addAll(cfgCols);

            // 11. 결과 반환
            ActivityListResult result = new ActivityListResult();
            result.records    = paged;
            result.totalCount = taskCnt + eventCnt;
            result.pageSize   = pageSize;
            result.pageNumber = pageNumber;
            result.columns    = allCols;
            return result;

        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException('데이터 조회 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }

    // ─── WhatId 후보 수집 (Dist_Type__c 기준) ──────────────────────────────────
    // Quote는 표준 Opportunity 관계 탐색(Opportunity.XXX)을 통해 사용자정의 필드 조회
    private static void collectRelatedIds(Set<Id> whatIds, Set<Id> accountIds, String distType) {
        Map<String, Schema.SObjectType> gd = Schema.getGlobalDescribe();

        if (distType == 'END') {
            // 기회 / 견적: AccountId OR 사용처(Use_Cust__c)
            for (Opportunity o : [SELECT Id FROM Opportunity
                    WHERE AccountId IN :accountIds OR Use_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(o.Id);
            }
            for (Quote q : [SELECT Id FROM Quote
                    WHERE Opportunity.AccountId IN :accountIds OR Opportunity.Use_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(q.Id);
            }
            // 패키지: 사용처(Use_Cust__c)
            if (gd.containsKey('package__c')) {
                for (SObject r : Database.query('SELECT Id FROM Package__c WHERE Use_Cust__c IN :accountIds WITH USER_MODE LIMIT 5000')) {
                    whatIds.add((Id) r.get('Id'));
                }
            }
            // 프로젝트: 사용처(Use_Cust__c)
            if (gd.containsKey('project__c')) {
                for (SObject r : Database.query('SELECT Id FROM Project__c WHERE Use_Cust__c IN :accountIds WITH USER_MODE LIMIT 5000')) {
                    whatIds.add((Id) r.get('Id'));
                }
            }
            // 고객불만: AccountId OR 사용처(Use_Cust__c)
            for (Case c : [SELECT Id FROM Case
                    WHERE AccountId IN :accountIds OR Use_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(c.Id);
            }
            // Seal List(Asset): AccountId OR 관련 거래처(Related_Cust__c)
            for (Asset a : [SELECT Id FROM Asset
                    WHERE AccountId IN :accountIds OR Related_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(a.Id);
            }

        } else if (distType == 'OEM') {
            // 기회 / 견적: AccountId OR OEM(OEM__c)
            for (Opportunity o : [SELECT Id FROM Opportunity
                    WHERE AccountId IN :accountIds OR OEM__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(o.Id);
            }
            for (Quote q : [SELECT Id FROM Quote
                    WHERE Opportunity.AccountId IN :accountIds OR Opportunity.OEM__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(q.Id);
            }
            // 고객불만: AccountId
            for (Case c : [SELECT Id FROM Case
                    WHERE AccountId IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(c.Id);
            }
            // Seal List(Asset): AccountId OR 관련 거래처(Related_Cust__c)
            for (Asset a : [SELECT Id FROM Asset
                    WHERE AccountId IN :accountIds OR Related_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(a.Id);
            }

        } else if (distType == 'EPC') {
            // 기회 / 견적: AccountId OR EPC(EPC__c)
            for (Opportunity o : [SELECT Id FROM Opportunity
                    WHERE AccountId IN :accountIds OR EPC__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(o.Id);
            }
            for (Quote q : [SELECT Id FROM Quote
                    WHERE Opportunity.AccountId IN :accountIds OR Opportunity.EPC__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(q.Id);
            }
            // 패키지: EPC(EPC__c)
            if (gd.containsKey('package__c')) {
                for (SObject r : Database.query('SELECT Id FROM Package__c WHERE EPC__c IN :accountIds WITH USER_MODE LIMIT 5000')) {
                    whatIds.add((Id) r.get('Id'));
                }
            }
            // 프로젝트: 수주 EPC(EPC__c)
            if (gd.containsKey('project__c')) {
                for (SObject r : Database.query('SELECT Id FROM Project__c WHERE EPC__c IN :accountIds WITH USER_MODE LIMIT 5000')) {
                    whatIds.add((Id) r.get('Id'));
                }
            }
            // 고객불만: AccountId
            for (Case c : [SELECT Id FROM Case
                    WHERE AccountId IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(c.Id);
            }
            // Seal List(Asset): AccountId OR 관련 거래처(Related_Cust__c)
            for (Asset a : [SELECT Id FROM Asset
                    WHERE AccountId IN :accountIds OR Related_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(a.Id);
            }

        } else if (distType == 'BRO') {
            // 기회 / 견적: AccountId
            for (Opportunity o : [SELECT Id FROM Opportunity
                    WHERE AccountId IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(o.Id);
            }
            for (Quote q : [SELECT Id FROM Quote
                    WHERE Opportunity.AccountId IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(q.Id);
            }
            // 고객불만: AccountId
            for (Case c : [SELECT Id FROM Case
                    WHERE AccountId IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(c.Id);
            }
            // Seal List(Asset): AccountId OR 관련 거래처(Related_Cust__c)
            for (Asset a : [SELECT Id FROM Asset
                    WHERE AccountId IN :accountIds OR Related_Cust__c IN :accountIds
                    WITH USER_MODE LIMIT 5000]) {
                whatIds.add(a.Id);
            }

        } else {
            // Dist_Type__c 미설정 시 기본 동작 (AccountId 기준으로 주요 개체 포함)
            for (Opportunity o : [SELECT Id FROM Opportunity WHERE AccountId IN :accountIds WITH USER_MODE LIMIT 5000]) {
                whatIds.add(o.Id);
            }
            for (Case c : [SELECT Id FROM Case WHERE AccountId IN :accountIds WITH USER_MODE LIMIT 5000]) {
                whatIds.add(c.Id);
            }
            for (Asset a : [SELECT Id FROM Asset WHERE AccountId IN :accountIds WITH USER_MODE LIMIT 5000]) {
                whatIds.add(a.Id);
            }
            if (gd.containsKey('project__c')) {
                for (SObject r : Database.query('SELECT Id FROM Project__c WHERE Use_Cust__c IN :accountIds WITH USER_MODE LIMIT 5000')) {
                    whatIds.add((Id) r.get('Id'));
                }
            }
            if (gd.containsKey('package__c')) {
                for (SObject r : Database.query('SELECT Id FROM Package__c WHERE EPC__c IN :accountIds WITH USER_MODE LIMIT 5000')) {
                    whatIds.add((Id) r.get('Id'));
                }
            }
        }
    }

    // ─── SELECT 필드 목록 구성 (Id, Subject, ActivityDate + 추가 필드, 중복 제거) ─
    private static List<String> buildSelectList(List<String> extras) {
        List<String> fields = new List<String>{ 'Id', 'Subject', 'ActivityDate' };
        Set<String>  seen   = new Set<String>{ 'id', 'subject', 'activitydate' };
        for (String f : extras) {
            if (!seen.contains(f.toLowerCase())) {
                fields.add(f);
                seen.add(f.toLowerCase());
            }
        }
        return fields;
    }

    // ─── SObject → LWC datatable용 Map 변환 ─────────────────────────────────────
    private static Map<String, Object> flattenRecord(
        SObject rec, String actType, List<String> selFields,
        Boolean hasWhatId, Boolean hasWhoId, Boolean hasOwnerId,
        List<ColumnInfo> genLookupCols
    ) {
        // 일반 Lookup 필드 이름 집합 (일반 필드 루프에서 제외)
        Set<String> genLookupFieldNames = new Set<String>();
        for (ColumnInfo col : genLookupCols) {
            genLookupFieldNames.add(col.fieldName.toLowerCase());
        }

        Map<String, Object> row = new Map<String, Object>();
        Id recId = (Id) rec.get('Id');

        row.put('Id',              recId);
        row.put('activityType',    actType == 'Task' ? 'Task' : 'Event');
        row.put('activityTypeRaw', actType);
        row.put('recordUrl',       '/lightning/r/' + actType + '/' + recId + '/view');
        row.put('Subject',         rec.get('Subject'));
        row.put('ActivityDate',    rec.get('ActivityDate'));

        // 일반 필드 (Lookup 필드는 아래 별도 처리)
        for (String fn : selFields) {
            String fnL = fn.toLowerCase();
            if (fnL == 'id' || fnL == 'subject' || fnL == 'activitydate') continue;
            if (fn.contains('.') || fnL == 'whatid' || fnL == 'whoid' || fnL == 'ownerid') continue;
            if (genLookupFieldNames.contains(fnL)) continue;
            try { row.put(fn, rec.get(fn)); } catch (System.SObjectException e) { row.put(fn, null); }
        }

        // 다형성 WhatId
        if (hasWhatId) {
            Id wid = null;
            try { wid = (Id) rec.get('WhatId'); } catch (Exception e) {}
            row.put('WhatId_name', null);
            row.put('WhatId_url',  null);
            if (wid != null) {
                try {
                    SObject wo = rec.getSObject('What');
                    row.put('WhatId_name', wo != null ? wo.get('Name') : null);
                    row.put('WhatId_url',  '/lightning/r/' + wid.getSObjectType().getDescribe().getName() + '/' + wid + '/view');
                } catch (Exception e) {}
            }
        }

        // 다형성 WhoId
        if (hasWhoId) {
            Id wid = null;
            try { wid = (Id) rec.get('WhoId'); } catch (Exception e) {}
            row.put('WhoId_name', null);
            row.put('WhoId_url',  null);
            if (wid != null) {
                try {
                    SObject wo = rec.getSObject('Who');
                    row.put('WhoId_name', wo != null ? wo.get('Name') : null);
                    row.put('WhoId_url',  '/lightning/r/' + wid.getSObjectType().getDescribe().getName() + '/' + wid + '/view');
                } catch (Exception e) {}
            }
        }

        // OwnerId
        if (hasOwnerId) {
            Id oid = null;
            try { oid = (Id) rec.get('OwnerId'); } catch (Exception e) {}
            row.put('OwnerId_name', null);
            row.put('OwnerId_url',  null);
            if (oid != null) {
                try {
                    SObject oo = rec.getSObject('Owner');
                    row.put('OwnerId_name', oo != null ? oo.get('Name') : null);
                    row.put('OwnerId_url',  '/lightning/r/User/' + oid + '/view');
                } catch (Exception e) {}
            }
        }

        // 일반 Lookup(REFERENCE) 필드 (e.g. Related_Account__c)
        for (ColumnInfo col : genLookupCols) {
            Id refId = null;
            try { refId = (Id) rec.get(col.fieldName); } catch (Exception e) {}
            row.put(col.lookupLabelKey, null);
            row.put(col.lookupUrlKey,   null);
            if (refId != null) {
                try {
                    SObject relObj = rec.getSObject(col.relationshipName);
                    row.put(col.lookupLabelKey, relObj != null ? relObj.get('Name') : null);
                    String objType = String.isNotBlank(col.lookupObjectType)
                        ? col.lookupObjectType
                        : refId.getSObjectType().getDescribe().getName();
                    row.put(col.lookupUrlKey, '/lightning/r/' + objType + '/' + refId + '/view');
                } catch (Exception e) {}
            }
        }

        return row;
    }

    // ─── 정렬된 두 목록을 Merge Sort로 합산 ─────────────────────────────────────
    // 두 목록은 이미 같은 기준으로 정렬되어 있으므로 O(n) merge 가능
    private static List<Map<String, Object>> mergeSorted(
        List<Map<String, Object>> a,
        List<Map<String, Object>> b,
        String sortField,
        String sortDir
    ) {
        List<Map<String, Object>> res = new List<Map<String, Object>>();
        Integer i = 0, j = 0;
        Boolean isDesc = 'DESC'.equalsIgnoreCase(sortDir);

        while (i < a.size() && j < b.size()) {
            Object va = a[i].get(sortField);
            Object vb = b[j].get(sortField);
            if      (va == null && vb == null) { res.add(a[i++]); }
            else if (va == null)               { res.add(b[j++]); }
            else if (vb == null)               { res.add(a[i++]); }
            else {
                String sa = String.valueOf(va);
                String sb = String.valueOf(vb);
                Boolean aFirst = isDesc ? (sa >= sb) : (sa <= sb);
                if (aFirst) { res.add(a[i++]); } else { res.add(b[j++]); }
            }
        }
        while (i < a.size()) res.add(a[i++]);
        while (j < b.size()) res.add(b[j++]);
        return res;
    }

    // ─── 일반 필드 컬럼 메타데이터 생성 ─────────────────────────────────────────
    private static ColumnInfo buildFieldColInfo(String fn, Schema.DescribeFieldResult dfr) {
        ColumnInfo col = new ColumnInfo();
        col.fieldName  = fn;
        col.label      = dfr.getLabel();
        col.sortable   = true;
        Schema.DisplayType dt = dfr.getType();
        if      (dt == Schema.DisplayType.DATE || dt == Schema.DisplayType.DATETIME) col.type = 'date';
        else if (dt == Schema.DisplayType.CURRENCY)  col.type = 'currency';
        else if (dt == Schema.DisplayType.PERCENT)   col.type = 'percent';
        else if (dt == Schema.DisplayType.BOOLEAN)   col.type = 'boolean';
        else if (dt == Schema.DisplayType.DOUBLE
              || dt == Schema.DisplayType.INTEGER
              || dt == Schema.DisplayType.LONG)      col.type = 'number';
        else if (dt == Schema.DisplayType.EMAIL)     col.type = 'email';
        else if (dt == Schema.DisplayType.PHONE)     col.type = 'phone';
        else                                         col.type = 'text';
        return col;
    }

    // ─── 내부 클래스 ─────────────────────────────────────────────────────────────

    public class ActivityListResult {
        @AuraEnabled public List<Map<String, Object>> records;
        @AuraEnabled public Integer                   totalCount;
        @AuraEnabled public Integer                   pageSize;
        @AuraEnabled public Integer                   pageNumber;
        @AuraEnabled public List<ColumnInfo>          columns;
    }

    public class ColumnInfo {
        @AuraEnabled public String  fieldName;
        @AuraEnabled public String  label;
        @AuraEnabled public String  type;
        @AuraEnabled public Boolean isNameField;
        @AuraEnabled public Boolean isLookup;
        @AuraEnabled public String  lookupUrlKey;
        @AuraEnabled public String  lookupLabelKey;
        @AuraEnabled public String  relationshipName;   // Lookup 관계 이름 (e.g. 'Related_Account__r')
        @AuraEnabled public String  lookupObjectType;   // 참조 개체 API 이름 (e.g. 'Account')
        @AuraEnabled public Boolean sortable;
    }
}