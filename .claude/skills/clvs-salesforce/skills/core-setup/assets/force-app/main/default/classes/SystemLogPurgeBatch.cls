/**
 * CLVS Core — 보관 기간이 지난 SystemLog__c 정리 (Batch + Schedulable)
 * 설치·갱신: /clvs-salesforce:core-setup
 *
 * 예약 (비운영에서 확인한 뒤, 운영은 배포 담당자가 배포 후 수동 작업으로 등록한다):
 *   System.schedule('CLVS SystemLog 정리', '0 0 3 * * ?', new SystemLogPurgeBatch(90));
 * 보관 기간은 고객사 정책(감사·보안 요건)에 맞춰 정하고 CLAUDE.md "고객사 고유 규칙" 에 적는다.
 */
public inherited sharing class SystemLogPurgeBatch implements Database.Batchable<SObject>, Schedulable {
    public static final Integer DEFAULT_RETENTION_DAYS = 90;
    private static final Integer BATCH_SIZE = 2000;
    private final Integer retentionDays;

    public SystemLogPurgeBatch() {
        this(DEFAULT_RETENTION_DAYS);
    }

    public SystemLogPurgeBatch(Integer retentionDays) {
        this.retentionDays = (retentionDays == null || retentionDays < 1) ? DEFAULT_RETENTION_DAYS : retentionDays;
    }

    public Database.QueryLocator start(Database.BatchableContext context) {
        DateTime cutoff = DateTime.now().addDays(-retentionDays);
        // 로그 정리는 예약한 사용자의 공유·필드 권한과 관계없이 전체 로그를 대상으로 한다
        return Database.getQueryLocator([SELECT Id FROM SystemLog__c WHERE CreatedDate < :cutoff WITH SYSTEM_MODE]);
    }

    public void execute(Database.BatchableContext context, List<SystemLog__c> scope) {
        // start 와 같은 이유로 system mode 로 지운다
        List<Database.DeleteResult> results = Database.delete(scope, false, AccessLevel.SYSTEM_MODE);
        Integer failed = 0;
        for (Database.DeleteResult result : results) {
            if (!result.isSuccess()) {
                failed++;
            }
        }
        if (failed > 0) {
            Logger.warn('SystemLogPurgeBatch', '보관 기간이 지난 로그 ' + failed + '건을 지우지 못했습니다.');
        }
    }

    @SuppressWarnings('PMD.EmptyStatementBlock')
    public void finish(Database.BatchableContext context) {
        // 완료 후 할 일 없음 (실패는 execute 에서 Logger 로 남긴다)
    }

    public void execute(SchedulableContext context) {
        Database.executeBatch(new SystemLogPurgeBatch(retentionDays), BATCH_SIZE);
    }
}
