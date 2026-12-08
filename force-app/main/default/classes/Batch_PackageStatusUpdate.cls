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
*파일명: Batch_PackageStatusUpdate
*작성자: HN
*생성일자: 2026-05-27
*파일설명: 패키지 현황(F_Status__c) 자동 갱신 및 프로젝트 수주성공 비율(F_WonRatio__c) 산정 Batch
*주요기능:
    [패키지 F_Status__c 산정]
     1. 수주성공 CloseType 기회 1개 이상 + 전체 마감     → 수주성공
     2. 수주성공 없이 수주실패 CloseType 기회 1개 이상 + 전체 마감 → 수주실패
     3. 수주성공/수주실패 없이 전체 마감                  → 정보 미확인 마감
     4. 수주성공 또는 수주실패 기회 있는데 진행중인 기회 존재 → 오류
     5. 수주성공/수주실패 없이 진행중인 기회 1개 이상      → 진행중
     6. 하위 기회 없음                                     → null 유지
    [오류 패키지 알림] 패키지 소유자에게 Salesforce 벨 알림 전송
    [프로젝트 F_WonRatio__c 산정]
     - OEM Bidding 유형 패키지만 대상으로 산정
     - 수식: 수주성공 OEM Bidding 패키지 수 / 기회 있는 OEM Bidding 패키지 수 × 100 (%)
     - 기회 없는 OEM Bidding 패키지는 분모에서 제외
     - OEM Bidding 패키지가 없거나 기회가 없는 프로젝트는 빈값(null) 유지
***********************************************************************/
global with sharing class Batch_PackageStatusUpdate implements Database.Batchable<sObject>, Database.Stateful {

    private DateTime     startTime;
    private DateTime     endTime;
    private Integer      totalCount;
    private Integer      successCount;
    private Integer      failCount;
    private List<String> relatedRecordIds;
    private String       errorMessage = '';
    private Id           notifTypeId;

    private Integer      projectTotalCount;
    private Integer      projectSuccessCount;
    private Integer      projectFailCount;
    private String       projectErrorMessage = '';
    private Map<Id, Integer> projectTotalMap;
    private Map<Id, Integer> projectWonMap;
    private Set<Id>          projectAllIds;

    private static final String RECORDTYPEID        = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Automation').getRecordTypeId();
    private static final String CLASSNAME           = 'Batch_PackageStatusUpdate';
    private static final String LOGTYPE             = 'Batch';
    private static final String RELATEDOBJECT_PKG   = 'Package__c';
    private static final String RELATEDOBJECT_PRJ   = 'Project__c';

    private static final String STATUS_WON          = '수주성공';
    private static final String STATUS_LOST         = '수주실패';
    private static final String STATUS_UNKNOWN      = '정보 미확인 마감';
    private static final String STATUS_ERROR        = '오류';
    private static final String STATUS_IN_PROGRESS  = '진행중';
    private static final String NOTIF_TYPE_NAME     = 'Common_Notification';
    private static final String PKG_TYPE_OEM        = 'OEM Bidding';

    /**
     * [Batch 시작] 카운터 초기화 → 알림 타입 ID 조회 → 처리할 Package__c 전체 반환
     * - 배치 실행에 필요한 상태 변수를 모두 초기화
     * - 오류 패키지 알림 전송에 사용할 CustomNotificationType ID를 사전 조회하여 캐싱
     * - 하위 기회(Opportunity_Package__r) 목록을 포함한 전체 Package__c를 배치 대상으로 반환
     */
    global Database.QueryLocator start(Database.BatchableContext bc) {
        // 배치 시작 시각 기록 및 집계 카운터 초기화
        this.startTime          = Datetime.now();
        this.totalCount         = 0;
        this.successCount       = 0;
        this.failCount          = 0;
        this.relatedRecordIds   = new List<String>();
        this.projectTotalCount   = 0;
        this.projectSuccessCount = 0;
        this.projectFailCount    = 0;
        this.projectTotalMap     = new Map<Id, Integer>();
        this.projectWonMap       = new Map<Id, Integer>();
        this.projectAllIds       = new Set<Id>();

        // 오류 패키지 알림 전송에 사용할 CustomNotificationType ID 사전 조회
        // execute()에서 패키지마다 반복 조회하지 않도록 start()에서 한 번만 캐싱
        List<CustomNotificationType> notifTypes = [
            SELECT Id FROM CustomNotificationType
            WHERE DeveloperName = :NOTIF_TYPE_NAME
            WITH USER_MODE
            LIMIT 1
        ];
        if (!notifTypes.isEmpty()) {
            this.notifTypeId = notifTypes[0].Id;
        }

        // 하위 기회 목록(IsClosed, CloseType__c)을 서브쿼리로 함께 조회하여 배치 처리 대상으로 반환
        return Database.getQueryLocator([
            SELECT Id, Name, OwnerId, F_Status__c, Project__c, Type__c,
                   (SELECT Id, IsClosed, CloseType__c FROM Opportunity_Package__r)
            FROM Package__c
            WITH USER_MODE
        ]);
    }

    /**
     * [Batch 실행] 패키지별 F_Status__c 산정 → 변경분 일괄 업데이트 → 오류 패키지 벨 알림 전송
     * - 각 패키지의 하위 기회 목록을 분석하여 수주성공/수주실패/진행중 여부를 판별
     * - 현재 값과 다를 때만 toUpdate 목록에 추가하여 불필요한 DML을 최소화
     * - STATUS_ERROR 패키지는 소유자에게 Salesforce 벨 알림(CustomNotification)을 전송
     */
    global void execute(Database.BatchableContext bc, List<Package__c> packages) {

        List<Package__c> toUpdate  = new List<Package__c>();   // F_Status__c 변경이 필요한 패키지
        List<Package__c> errorPkgs = new List<Package__c>();   // 오류 상태로 판정된 패키지 (알림 대상)

        this.totalCount += packages.size();

        for (Package__c pkg : packages) {
            List<Opportunity> opps = pkg.Opportunity_Package__r;

            // 프로젝트 ID 수집 (OEM Bidding 패키지가 없는 프로젝트도 null 처리를 위해 전체 수집)
            if (pkg.Project__c != null) {
                projectAllIds.add(pkg.Project__c);
            }

            // 하위 기회가 없으면 F_Status__c를 null 유지 (산정 로직 건너뜀)
            // 기회 없는 OEM Bidding 패키지는 패키지 성공 비율 분모에서 제외
            if (opps == null || opps.isEmpty()) {
                continue;
            }

            // 하위 기회 전체를 순회하여 수주성공/수주실패/진행중 기회 존재 여부 파악
            Boolean hasWon    = false;
            Boolean hasFailed = false;
            Boolean hasOpen   = false;

            for (Opportunity opp : opps) {
                if (opp.CloseType__c == STATUS_WON)  hasWon    = true;
                if (opp.CloseType__c == STATUS_LOST) hasFailed = true;
                if (!opp.IsClosed)                   hasOpen   = true;
            }

            // 파악된 플래그를 기반으로 패키지 현황(newStatus) 결정
            // 진행중 기회가 있으면서 수주성공/수주실패가 섞여 있으면 데이터 오류로 판정
            String newStatus;
            if (hasOpen) {
                newStatus = (hasWon || hasFailed) ? STATUS_ERROR : STATUS_IN_PROGRESS;
            } else {
                if      (hasWon)    newStatus = STATUS_WON;
                else if (hasFailed) newStatus = STATUS_LOST;
                else                newStatus = STATUS_UNKNOWN;
            }

            // 기존 값과 달라진 경우에만 업데이트 목록에 추가 (변경 없는 레코드 DML 방지)
            if (pkg.F_Status__c != newStatus) {
                toUpdate.add(new Package__c(Id = pkg.Id, F_Status__c = newStatus));
            }
            // 오류 상태 패키지는 소유자 알림 대상으로 별도 수집
            if (newStatus == STATUS_ERROR) {
                errorPkgs.add(pkg);
            }
            // OEM Bidding 패키지만 패키지 성공 비율 산정에 포함 (기회 있는 경우만 분모 산입)
            if (pkg.Project__c != null && pkg.Type__c == PKG_TYPE_OEM) {
                Integer t = projectTotalMap.containsKey(pkg.Project__c) ? projectTotalMap.get(pkg.Project__c) : 0;
                projectTotalMap.put(pkg.Project__c, t + 1);
                if (newStatus == STATUS_WON) {
                    Integer w = projectWonMap.containsKey(pkg.Project__c) ? projectWonMap.get(pkg.Project__c) : 0;
                    projectWonMap.put(pkg.Project__c, w + 1);
                }
            }
        }

        // 변경된 패키지를 부분 성공(allOrNone=false) 방식으로 일괄 업데이트하고 결과를 집계
        if (!toUpdate.isEmpty()) {
            List<Database.SaveResult> results = Database.update(toUpdate, false);
            for (Database.SaveResult dsr : results) {
                if (dsr.isSuccess()) {
                    this.relatedRecordIds.add(dsr.getId());
                    this.successCount++;
                } else {
                    this.errorMessage += dsr.getId() + ' : ' + dsr.getErrors()[0].getMessage() + '\n';
                    this.failCount++;
                }
            }
        }

        // 오류 패키지의 소유자에게 Salesforce 벨 알림 전송 (알림 타입 조회에 실패한 경우 건너뜀)
        if (!errorPkgs.isEmpty() && this.notifTypeId != null) {
            for (Package__c pkg : errorPkgs) {
                try {
                    Messaging.CustomNotification notif = new Messaging.CustomNotification();
                    notif.setTitle('[패키지 오류] 기회 단계 확인 필요');
                    notif.setBody(
                        '패키지 \'' + pkg.Name + '\' 의 단계에 오류가 있습니다.' +
                        '패키지와 기회의 단계 정보를 확인하고 수정해 주세요.'
                    );
                    notif.setNotificationTypeId(this.notifTypeId);
                    notif.setTargetId(pkg.Id);          // 알림 클릭 시 이동할 레코드
                    notif.send(new Set<String>{ pkg.OwnerId });
                } catch (Exception e) {
                    // 알림 전송 실패는 배치 전체를 중단시키지 않고 에러 메시지에만 기록
                    this.errorMessage += '[Notification Error] PackageId=' + pkg.Id + ' : ' + e.getMessage() + '\n';
                }
            }
        }
    }

    /**
     * [Batch 종료] 패키지 처리 로그 생성 → 프로젝트 수주성공 비율(F_WonRatio__c) 갱신 호출
     * - execute() 전 구간의 집계 결과를 Log__c에 기록
     * - 패키지 현황이 모두 갱신된 후에 프로젝트 비율을 산정해야 하므로 finish()에서 호출
     */
    global void finish(Database.BatchableContext bc) {
        this.endTime = Datetime.now();

        // 패키지 업데이트 결과를 Log__c(Automation 레코드 타입)에 기록
        createLog(new Map<String, Object>{
            'relatedObject'   => RELATEDOBJECT_PKG,
            'status'          => 'Success',
            'jobId'           => bc.getJobId(),
            'totalCount'      => this.totalCount,
            'successCount'    => this.successCount,
            'failureCount'    => this.failCount,
            'relatedRecordId' => this.relatedRecordIds,
            'errorMessage'    => this.errorMessage,
            'startTime'       => this.startTime,
            'endTime'         => this.endTime
        });

        // 패키지 현황 갱신 완료 후 프로젝트별 수주성공 비율 산정 및 업데이트 실행
        updateProjectStatuses(bc.getJobId());
    }

    /**
     * [프로젝트 비율 갱신] OEM Bidding 패키지 기준으로 패키지 성공 비율(F_WonRatio__c) 산정 → 일괄 업데이트 → 로그 기록
     * - OEM Bidding 유형이면서 기회가 있는 패키지만 분모/분자에 반영
     * - OEM Bidding 패키지가 없거나 기회가 없는 프로젝트는 F_WonRatio__c를 null로 업데이트
     */
    private void updateProjectStatuses(String jobId) {

        // execute()에서 누적한 맵 사용 (집계 SOQL for-loop 제거 — queryMore() 미지원 오류 방지)
        if (projectAllIds.isEmpty()) return;

        List<Project__c>  toUpdate        = new List<Project__c>();
        List<String>      projectRecordIds = new List<String>();

        // 각 프로젝트의 패키지 성공 비율(%) 계산 후 업데이트 목록 구성
        // OEM Bidding 패키지가 없거나 기회가 없는 프로젝트는 null 처리
        for (Id projectId : projectAllIds) {
            if (projectTotalMap.containsKey(projectId)) {
                Integer total = projectTotalMap.get(projectId);
                Integer won   = projectWonMap.containsKey(projectId) ? projectWonMap.get(projectId) : 0;
                Decimal ratio = (total > 0) ? (won * 100.0 / total) : 0;
                toUpdate.add(new Project__c(Id = projectId, F_WonRatio__c = ratio));
            } else {
                toUpdate.add(new Project__c(Id = projectId, F_WonRatio__c = null));
            }
        }

        this.projectTotalCount = toUpdate.size();

        // 프로젝트를 부분 성공(allOrNone=false) 방식으로 일괄 업데이트하고 결과를 집계
        if (!toUpdate.isEmpty()) {
            List<Database.SaveResult> results = Database.update(toUpdate, false);
            for (Database.SaveResult dsr : results) {
                if (dsr.isSuccess()) {
                    projectRecordIds.add(dsr.getId());
                    this.projectSuccessCount++;
                } else {
                    this.projectErrorMessage += dsr.getId() + ' : ' + dsr.getErrors()[0].getMessage() + '\n';
                    this.projectFailCount++;
                }
            }
        }

        // 프로젝트 업데이트 결과를 Log__c(Automation 레코드 타입)에 기록
        createLog(new Map<String, Object>{
            'relatedObject'   => RELATEDOBJECT_PRJ,
            'status'          => 'Success',
            'jobId'           => jobId,
            'totalCount'      => this.projectTotalCount,
            'successCount'    => this.projectSuccessCount,
            'failureCount'    => this.projectFailCount,
            'relatedRecordId' => projectRecordIds,
            'errorMessage'    => this.projectErrorMessage,
            'startTime'       => this.startTime,
            'endTime'         => this.endTime
        });
    }

    /**
     * [로그 생성] mData Map의 값을 LogWrapper에 매핑하여 Log__c 레코드를 생성
     * - Map 값은 Object 타입이므로 각 필드에 맞게 타입 캐스팅 후 할당
     * - startTime/endTime은 Datetime.valueOf(String) 변환이 필요하여 명시적으로 처리
     */
    private void createLog(Map<String, Object> mData) {
        Log.LogWrapper lg = new Log.LogWrapper();
        lg.recordTypeId    = RECORDTYPEID;
        lg.className       = CLASSNAME;
        lg.relatedObject   = mData.containsKey('relatedObject') ? String.valueOf(mData.get('relatedObject')) : RELATEDOBJECT_PKG;
        lg.type            = LOGTYPE;
        lg.status          = String.valueOf(mData.get('status'));
        lg.jobId           = String.valueOf(mData.get('jobId'));
        lg.totalCount      = mData.get('totalCount')   != null ? Integer.valueOf(mData.get('totalCount'))   : 0;
        lg.successCount    = mData.get('successCount') != null ? Integer.valueOf(mData.get('successCount')) : 0;
        lg.failureCount    = mData.get('failureCount') != null ? Integer.valueOf(mData.get('failureCount')) : 0;
        lg.relatedRecordId = (List<String>) mData.get('relatedRecordId');
        lg.errorMessage    = String.valueOf(mData.get('errorMessage'));
        lg.startTime       = mData.get('startTime') != null ? Datetime.valueOf(String.valueOf(mData.get('startTime'))) : null;
        lg.endTime         = mData.get('endTime')   != null ? Datetime.valueOf(String.valueOf(mData.get('endTime')))   : null;
        Log.createLog(lg);
    }
}