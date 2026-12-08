/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
*파일명: Batch_Performance
*작성자: hsshin
*생성일자: 2025-10-28
*파일설명: 실적 생성 Batch 클래스
*주요기능: 수주품목 데이터로 실적 데이터 생성
            1. 수주품목의 수주결재일자가 있고 맵핑된 실적이 없는 데이터로 실적 생성
            2. 실적의 담당자, 연도, 월 데이터로 목표에 맵핑
            3. [REQ-018] Revision(Rev__c) 수주 - 영업담당자/거래처 변경 시 실적 수정 및 목표 재맵핑
            4. [REQ-019] 거래처 '사용처 기준 실적집계 여부'(Performance_Target__c) TRUE 시 사용처 기준으로 실적 맵핑

*수정일자 : 2026-05-18
*수정자 : hsshin
*수정사항: - 조회 날짜 조건: ConFirm_Dt__c 고정일자 → LastModifiedDate 기준 1일전으로 변경
            - REQ-018: Rev된 수주의 기존 실적 수정 및 목표 재맵핑 로직 추가
            - REQ-019: 거래처 사용처 기준 실적집계 여부 TRUE 시 사용처(Use_Cust__c) 기준 맵핑 로직 추가
***********************************************************************/
global with sharing class Batch_Performance implements Database.Batchable<sObject>, Database.Stateful {

    private DateTime startTime;
    private DateTime endTime;
    private Integer totalCountPerformance;
    private Integer totalCountOrderProduct;
    private Integer successCountPerformance;
    private Integer successCountOrderProduct;
    private Integer failCountPerformance;
    private Integer failCountOrderProduct;
    private List<String> relatedRecordIdPerformance;
    private List<String> relatedRecordIdOrderProduct;
    private String errorMessage = '';

    private static final String RECORDTYPEID = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Automation').getRecordTypeId();
    private static final String CLASSNAME = 'Batch_Performance';
    private static final String LOGTYPE = 'Batch';
    private static final String RELATEDOBJECT = 'Performance__c';

    global database.querylocator start(Database.BatchableContext bc) {

        this.startTime = Datetime.now();
        this.totalCountPerformance = 0;
        this.totalCountOrderProduct = 0;
        this.successCountPerformance = 0;
        this.successCountOrderProduct = 0;
        this.failCountPerformance = 0;
        this.failCountOrderProduct = 0;
        this.relatedRecordIdPerformance = new List<String>();
        this.relatedRecordIdOrderProduct = new List<String>();

        // [날짜조건 수정] 최근수정일자 기준 1일전까지의 데이터 조회 (Batch는 매일 오전 1시 실행)
        Datetime oneDayAgo = Datetime.now().addDays(-1);

        // 실적 처리 대상 수주 조회
        // - Performance__c = null : 실적이 없는 수주 → 신규 생성
        // - Rev__c > 0            : Revision된 수주 → 기존 실적 수정 또는 신규 생성 (REQ-018)
        return Database.getQueryLocator([
            SELECT Id, Sale_Duty__c, Sale_Duty__r.Name, Sale_Dept_Cd__c, ConFirm_Dt__c, SOAmt__c, SO_Amt_Loc__c,
                   Performance__c, Account__c, Account__r.Name, Account__r.Cust_Cd__c, Account__r.Performance_Target__c,
                   Rev__c, DRev_Dt__c, Use_Cust__c, Use_Cust__r.Cust_Cd__c
            FROM OrderProduct__c
            WHERE ConFirm_Dt__c != null
                AND Sale_Duty__c != null
                AND Account__c != null
                AND Sale_Dept_Cd__c != null
                AND SOAmt__c != 0
                AND LastModifiedDate >= :oneDayAgo
        ]);
    }

    global void execute(Database.BatchableContext bc, List<OrderProduct__c> liOrderProducts) {

        /* 목표 조회 */
        List<Target__c> liTargets = [SELECT Id, Year__c, Month__c, F_System_PK__c FROM Target__c];
        Map<String, Id> mTargets = new Map<String, Id>();
        for (Target__c tg : liTargets) {
            if (tg.F_System_PK__c != null) mTargets.put(tg.F_System_PK__c, tg.Id);
        }

        /* 수주 분류 */
        // Performance__c = null              → 실적 신규 생성
        // Performance__c != null, Rev__c > 0 → REQ-018: 기존 실적 수정 및 목표 재맵핑
        List<OrderProduct__c> liCreateList = new List<OrderProduct__c>();
        List<OrderProduct__c> liUpdateList = new List<OrderProduct__c>();
        for (OrderProduct__c op : liOrderProducts) {
            if (op.Performance__c == null) {
                liCreateList.add(op);
            } else {
                liUpdateList.add(op);
            }
        }

        // OrderProduct 업데이트(Performance__c 링크)는 신규 생성 케이스에만 해당
        this.totalCountPerformance += liOrderProducts.size();
        this.totalCountOrderProduct += liCreateList.size();

        /* ═══════════════════════════════════════════
           실적 신규 생성
           ═══════════════════════════════════════════ */
        Map<Id, Performance__c> mNewPerformances = new Map<Id, Performance__c>();
        try {

            System.debug('[Batch_Performance] Create Start!!!');
            System.debug('liOrderProducts.size() === ' + liOrderProducts.size());
            System.debug('liCreateList === ' + liCreateList);
            System.debug('liCreateList.size() === ' + liCreateList.size());
            System.debug('liUpdateList === ' + liUpdateList);
            System.debug('liUpdateList.size() === ' + liUpdateList.size());

            for (OrderProduct__c op : liCreateList) {

                /* 실적 날짜 정보 확인 */
                String yearStr = '';
                String monthStr = '';
                Date performanceDate = null;

                // 수주(OrderProduct__c)의 Rev__c가 0 일 경우
                // 실적일자를 ConFirm_Dt__c로 할당
                if (op.Rev__c == 0) {
                    yearStr = String.valueOf(op.ConFirm_Dt__c.year());
                    monthStr = String.valueOf(op.ConFirm_Dt__c.month());
                    performanceDate = op.ConFirm_Dt__c;

                // 수주(OrderProduct__c)의 Rev__c가 0이 아닐 경우
                } else {

                    // DRev_Dt__c가 null일 경우 - 에러 처리
                    if (op.DRev_Dt__c == null) {
                        Map<String, Object> mErrors = createErrorMap('리비전 처리일자가 없습니다.', op);
                        this.errorMessage += mErrors.toString() + '\n';
                        this.failCountPerformance++;
                        continue;

                    // Rev__c가 0보다 큰 경우
                    // 실적일자를 DRev_Dt__c로 할당
                    } else {
                        yearStr = String.valueOf(op.DRev_Dt__c.year());
                        monthStr = String.valueOf(op.DRev_Dt__c.month());
                        performanceDate = op.DRev_Dt__c;
                    }
                }

                /* 목표 & 실적 맵핑 key 정의 */
                // [REQ-019] buildTargetKey 내부에서 Performance_Target__c TRUE 여부에 따라 사용처 Cust_Cd__c 사용
                String key      = buildTargetKey(op, yearStr, monthStr);
                String dummyKey = buildDummyTargetKey(op, yearStr, monthStr);

                /* 목표 & 실적 맵핑 */
                // 맵핑되는 목표가 없을 경우 - 에러 처리
                if (mTargets.get(key) == null && mTargets.get(dummyKey) == null) {
                    Map<String, Object> mErrors = createErrorMap('수주정보와 일치하는 목표데이터가 없습니다.', op);
                    this.errorMessage += mErrors.toString() + '\n';
                    this.failCountPerformance++;
                    continue;

                // 맵핑되는 목표가 있을 경우
                } else {

                    // 실적 생성
                    Performance__c p = new Performance__c();
                    p.Performance_Amount__c = op.SO_Amt_Loc__c;
                    p.Date__c               = performanceDate;
                    p.Owner__c              = op.Sale_Duty__c;
                    p.UserName__c           = op.Sale_Duty__r.Name;
                    p.Department__c         = op.Sale_Dept_Cd__c;
                    p.OrderProduct__c       = op.Id;

                    // [REQ-019] 사용처 기준 실적집계 여부가 TRUE이면 거래처를 사용처(Use_Cust__c)로 지정
                    p.Account__c = (op.Account__r.Performance_Target__c == true && op.Use_Cust__c != null)
                        ? op.Use_Cust__c
                        : op.Account__c;

                    // 거래처 유무 확인
                    // 목표와 맵핑되는 거래처가 있을 경우 - 실적을 거래처 목표에 맵핑
                    if (mTargets.get(key) != null) {
                        p.Target__c = mTargets.get(key);

                    // 목표와 맵핑되는 거래처가 없을 경우 - 실적을 dummy 목표에 맵핑
                    } else if (mTargets.get(dummyKey) != null) {
                        p.Target__c = mTargets.get(dummyKey);
                    }
                    mNewPerformances.put(op.Id, p);
                }
            }

            /* 실적 Insert */
            List<Database.SaveResult> results = Database.insert(mNewPerformances.values(), false);
            for (Database.SaveResult dsr : results) {
                if (dsr.isSuccess()) {
                    this.relatedRecordIdPerformance.add(dsr.getId());
                    this.successCountPerformance++;
                } else {
                    Database.Error error = dsr.getErrors()[0];
                    this.errorMessage += 'Database insert error / ' + dsr.getId() + ', ' + error.getMessage() + '\n';
                    this.failCountPerformance++;
                }
            }

        } catch (Exception e) {
            createLog(new Map<String, Object>{ 'status' => 'Error', 'jobId' => null, 'totalCount' => null, 'successCount' => null, 'failureCount' => null, 'relatedRecordId' => null, 'errorMessage' => '실적정보 생성 오류', 'startTime' => Datetime.now(), 'endTime' => null });
        }

        try {

            /* 수주에 실적 맵핑 */
            // 생성된 실적을 일치하는 수주정보에 맵핑
            List<OrderProduct__c> liUpdateOrderProducts = new List<OrderProduct__c>();
            for (String opId : mNewPerformances.keySet()) {
                liUpdateOrderProducts.add(new OrderProduct__c(
                    Id = opId,
                    Performance__c = mNewPerformances.get(opId).Id
                ));
            }

            /* 수주 업데이트 */
            List<Database.SaveResult> results = Database.update(liUpdateOrderProducts, false);
            for (Database.SaveResult dsr : results) {
                if (dsr.isSuccess()) {
                    this.relatedRecordIdOrderProduct.add(dsr.getId());
                    this.successCountOrderProduct++;
                } else {
                    Database.Error error = dsr.getErrors()[0];
                    this.errorMessage += dsr.getId() + ' : ' + error.getMessage() + '\n';
                    this.failCountOrderProduct++;
                }
            }

        } catch (Exception e) {
            createLog(new Map<String, Object>{ 'status' => 'Error', 'jobId' => null, 'totalCount' => null, 'successCount' => null, 'failureCount' => null, 'relatedRecordId' => null, 'errorMessage' => '실적 & 수주품목 맵핑 오류', 'startTime' => Datetime.now(), 'endTime' => null });
        }

        /* ═══════════════════════════════════════════
           REQ-018: Revision된 수주의 기존 실적 수정 및 목표 재맵핑
           - 수주의 영업담당자(Sale_Duty__c) 또는 거래처(Account__c)가 변경된 경우
             → 기존 실적의 해당 필드를 수주 현재값으로 수정하고, 변경된 key 기준으로 목표 재맵핑
           - REQ-019 적용: Performance_Target__c TRUE이면 사용처(Use_Cust__c) 기준으로 거래처/목표 지정
           ═══════════════════════════════════════════ */
        if (!liUpdateList.isEmpty()) {

            System.debug('[Batch_Performance] Update Start!!!');
            System.debug('liUpdateList === ' + liUpdateList);

            try {
                List<Performance__c> liUpdatePerformances = new List<Performance__c>();

                for (OrderProduct__c op : liUpdateList) {

                    System.debug('op === ' + op);
                    /* 실적 날짜 정보 확인 */
                    // Rev된 수주는 DRev_Dt__c를 우선 사용, 없을 경우 ConFirm_Dt__c 사용
                    String yearStr = '';
                    String monthStr = '';
                    Date performanceDate = null;

                    // 수주(OrderProduct__c)의 Rev__c가 0 일 경우
                    // 실적일자를 ConFirm_Dt__c로 할당
                    if (op.Rev__c == 0) {
                        yearStr = String.valueOf(op.ConFirm_Dt__c.year());
                        monthStr = String.valueOf(op.ConFirm_Dt__c.month());
                        performanceDate = op.ConFirm_Dt__c;

                    // 수주(OrderProduct__c)의 Rev__c가 0이 아닐 경우
                    } else {

                        // DRev_Dt__c가 null일 경우 - 에러 처리
                        if (op.DRev_Dt__c == null) {
                            Map<String, Object> mErrors = createErrorMap('리비전 처리일자가 없습니다.', op);
                            this.errorMessage += mErrors.toString() + '\n';
                            this.failCountPerformance++;
                            continue;

                        // Rev__c가 0보다 큰 경우
                        // 실적일자를 DRev_Dt__c로 할당
                        } else {
                            yearStr = String.valueOf(op.DRev_Dt__c.year());
                            monthStr = String.valueOf(op.DRev_Dt__c.month());
                            performanceDate = op.DRev_Dt__c;
                        }
                    }


                    // if (op.DRev_Dt__c != null) {
                    //     yearStr = String.valueOf(op.DRev_Dt__c.year());
                    //     monthStr = String.valueOf(op.DRev_Dt__c.month());
                    //     performanceDate = op.DRev_Dt__c;
                    // } else {
                    //     yearStr = String.valueOf(op.ConFirm_Dt__c.year());
                    //     monthStr = String.valueOf(op.ConFirm_Dt__c.month());
                    //     performanceDate = op.ConFirm_Dt__c;
                    // }

                    /* 목표 & 실적 맵핑 key 정의 */
                    // [REQ-019] buildTargetKey 내부에서 Performance_Target__c TRUE 여부에 따라 사용처 Cust_Cd__c 사용
                    String key      = buildTargetKey(op, yearStr, monthStr);
                    String dummyKey = buildDummyTargetKey(op, yearStr, monthStr);

                    /* 목표 맵핑 확인 */
                    if (mTargets.get(key) == null && mTargets.get(dummyKey) == null) {
                        Map<String, Object> mErrors = createErrorMap('[REQ-018] 수주정보와 일치하는 목표데이터가 없습니다.', op);
                        this.errorMessage += mErrors.toString() + '\n';
                        this.failCountPerformance++;
                        continue;
                    }

                    /* 기존 실적 필드 수정 */
                    Performance__c p = new Performance__c();
                    p.Id                    = op.Performance__c;
                    p.Performance_Amount__c = op.SO_Amt_Loc__c;
                    p.Date__c               = performanceDate;
                    p.Owner__c              = op.Sale_Duty__c;       // 영업담당자 변경 반영
                    p.UserName__c           = op.Sale_Duty__r.Name;
                    p.Department__c         = op.Sale_Dept_Cd__c;

                    // [REQ-019] 사용처 기준 실적집계 여부가 TRUE이면 거래처를 사용처(Use_Cust__c)로 지정
                    p.Account__c = (op.Account__r.Performance_Target__c == true && op.Use_Cust__c != null)
                        ? op.Use_Cust__c
                        : op.Account__c;                             // 거래처 변경 반영

                    // 변경된 영업담당자/거래처 기준으로 목표 재맵핑
                    if (mTargets.get(key) != null) {
                        p.Target__c = mTargets.get(key);
                    } else if (mTargets.get(dummyKey) != null) {
                        p.Target__c = mTargets.get(dummyKey);
                    }

                    System.debug(p);
                    liUpdatePerformances.add(p);
                }

                /* 실적 Update */
                List<Database.SaveResult> results = Database.update(liUpdatePerformances, false);
                for (Database.SaveResult dsr : results) {
                    if (dsr.isSuccess()) {
                        this.relatedRecordIdPerformance.add(dsr.getId());
                        this.successCountPerformance++;
                    } else {
                        Database.Error error = dsr.getErrors()[0];
                        this.errorMessage += '[REQ-018] Database update error / ' + dsr.getId() + ', ' + error.getMessage() + '\n';
                        this.failCountPerformance++;
                    }
                }

            } catch (Exception e) {
                createLog(new Map<String, Object>{ 'status' => 'Error', 'jobId' => null, 'totalCount' => null, 'successCount' => null, 'failureCount' => null, 'relatedRecordId' => null, 'errorMessage' => '[REQ-018] Rev 수주 실적 수정 오류', 'startTime' => Datetime.now(), 'endTime' => null });
            }
        }
    }

    global void finish(Database.BatchableContext bc) {

        this.endTime = Datetime.now();

        createLog(new Map<String, Object>{
            'status' => 'Success',
            'jobId' => bc.getJobId(),
            'totalCount' => this.totalCountPerformance,
            'successCount' => this.successCountPerformance,
            'failureCount' => this.failCountPerformance,
            'relatedRecordId' => this.relatedRecordIdPerformance,
            'errorMessage' => this.errorMessage,
            'startTime' => this.startTime,
            'endTime' => this.endTime
        });

        createLog(new Map<String, Object>{
            'status' => 'Success',
            'jobId' => bc.getJobId(),
            'totalCount' => this.totalCountOrderProduct,
            'successCount' => this.successCountOrderProduct,
            'failureCount' => this.failCountOrderProduct,
            'relatedRecordId' => this.relatedRecordIdOrderProduct,
            'errorMessage' => this.errorMessage,
            'startTime' => this.startTime,
            'endTime' => this.endTime
        });
    }

    private void createLog(Map<String, Object> mData) {
        Log.LogWrapper lg = new Log.LogWrapper();
        lg.recordTypeId = RECORDTYPEID;
        lg.className = CLASSNAME;
        lg.relatedObject = RELATEDOBJECT;
        lg.type = LOGTYPE;
        lg.status = String.valueOf(mData.get('status'));
        lg.jobId = String.valueOf(mData.get('jobId'));
        lg.totalCount = mData.get('totalCount') != null ? Integer.valueOf(mData.get('totalCount')) : 0;
        lg.successCount = mData.get('successCount') != null ? Integer.valueOf(mData.get('successCount')) : 0;
        lg.failureCount = mData.get('failureCount') != null ? Integer.valueOf(mData.get('failureCount')) : 0;
        lg.relatedRecordId = (List<String>) mData.get('relatedRecordId');
        lg.errorMessage = String.valueOf(mData.get('errorMessage'));
        lg.startTime = mData.get('startTime') != null ? Datetime.valueOf(String.valueOf(mData.get('startTime'))) : null;
        lg.endTime = mData.get('endTime') != null ? Datetime.valueOf(String.valueOf(mData.get('endTime'))) : null;
        Log.createLog(lg);
    }

    private Map<String, Object> createErrorMap(String message, OrderProduct__c op) {
        return new Map<String, Object> {
            'message' => message,
            'OrderProduct' => op.Id,
            'SaleDuty' => op.Sale_Duty__c,
            'SaleDeptCd' => op.Sale_Dept_Cd__c,
            'CustCd' => op.Account__r.Cust_Cd__c,
            'ConfirmDt' => op.ConFirm_Dt__c,
            'MRevDt' => op.DRev_Dt__c,
            'Rev' => op.Rev__c
        };
    }

    // [REQ-019] 거래처 목표 Key 생성
    // '사용처 기준 실적집계 여부'(Performance_Target__c)가 TRUE이면
    // Account__r.Cust_Cd__c 대신 Use_Cust__r.Cust_Cd__c로 Key 구성
    private String buildTargetKey(OrderProduct__c op, String yearStr, String monthStr) {
        String custCd = (op.Account__r.Performance_Target__c == true && op.Use_Cust__r != null && op.Use_Cust__r.Cust_Cd__c != null)
            ? op.Use_Cust__r.Cust_Cd__c
            : op.Account__r.Cust_Cd__c;
        return String.valueOf(op.Sale_Duty__c).substring(0, 15) + op.Sale_Dept_Cd__c + custCd + yearStr + monthStr;
    }

    // Dummy 목표 Key 생성 (거래처 없이 담당자 + 부서 + 연 + 월)
    private String buildDummyTargetKey(OrderProduct__c op, String yearStr, String monthStr) {
        return String.valueOf(op.Sale_Duty__c).substring(0, 15) + op.Sale_Dept_Cd__c + yearStr + monthStr;
    }
}