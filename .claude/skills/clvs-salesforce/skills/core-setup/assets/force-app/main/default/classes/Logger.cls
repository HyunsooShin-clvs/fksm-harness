/**
 * CLVS Core — 공통 로그
 * 설치·갱신: /clvs-salesforce:core-setup (프로젝트에서 고치면 갱신 때 차이를 사람이 확인한다)
 *
 * 로그는 Platform Event(SystemLogEvent__e, Publish Immediately)로 발행되므로 업무 트랜잭션이 롤백되어도 남는다.
 * SystemLogEventTrigger 가 이벤트를 받아 SystemLog__c 에 저장하고, SystemLogPurgeBatch 가 보관 기간이 지난 로그를 지운다.
 *
 * 사용
 *   } catch (Exception e) {
 *       Logger.error('ErpOrderIntegration.send', e, orderIds);
 *       throw new BusinessException(System.Label.Erp_SendFailed);
 *   }
 *   Logger.logSaveResults('AccountService.syncOwner', Database.update(accounts, false, AccessLevel.USER_MODE), accounts);
 *   Logger.warn('QuoteService.submit', '승인자 없음 — 기본 승인자로 진행');
 *
 * 규칙
 *   - 루프 안에서 호출하지 않는다. 호출 1번 = 이벤트 발행 1번이다. 여러 건은 Entry 를 모아 Logger.log(entries) 로 한 번에.
 *   - source 는 '클래스.메서드' 또는 Flow API Name. 화면·보고서에서 이 값으로 찾는다.
 *   - 개인정보(주민번호·연락처·계좌 등)를 message 에 넣지 않는다. 레코드는 Id 로 남긴다.
 *   - Logger 는 예외를 던지지 않는다. 트랜잭션당 발행 한도(maxPublishPerTransaction)를 넘거나 발행·저장이 실패하면 디버그 로그에만 남긴다.
 */
public inherited sharing class Logger {
    public static final String LEVEL_ERROR = 'Error';
    public static final String LEVEL_WARN = 'Warn';
    public static final String LEVEL_INFO = 'Info';

    private static final Map<String, String> LEVEL_ALIASES = new Map<String, String>{
        'error' => LEVEL_ERROR,
        'warn' => LEVEL_WARN,
        'warning' => LEVEL_WARN,
        'info' => LEVEL_INFO
    };
    private static final Integer TEXT_LENGTH = 255;
    private static final Integer LONG_TEXT_LENGTH = 32768;

    /** 한 트랜잭션에서 Logger 가 이벤트를 발행하는 최대 횟수 (업무 트랜잭션의 Governor Limit 보호) */
    @TestVisible
    private static Integer maxPublishPerTransaction = 50;
    @TestVisible
    private static Integer publishCount = 0;
    @TestVisible
    private static Integer droppedCount = 0;

    /** 로그 한 건. 여러 건을 한 번에 남길 때 Logger.log(List<Entry>) 로 넘긴다. */
    public class Entry {
        public String level;
        public String source;
        public String message;
        public String exceptionType;
        public String stackTrace;
        public List<Id> recordIds;

        public Entry(String level, String source, String message) {
            this.level = Logger.normalizeLevel(level);
            this.source = source;
            this.message = message;
        }

        public Entry withException(Exception e) {
            if (e == null) {
                return this;
            }
            this.exceptionType = e.getTypeName();
            this.stackTrace = e.getStackTraceString();
            String detail = e.getMessage();
            if (e.getCause() != null) {
                detail += '\nCause: ' + e.getCause().getTypeName() + ': ' + e.getCause().getMessage();
            }
            this.message = String.isBlank(this.message) ? detail : this.message + '\n' + detail;
            return this;
        }

        public Entry withRecordIds(List<Id> ids) {
            this.recordIds = ids;
            return this;
        }
    }

    public static void error(String source, String message) {
        log(new Entry(LEVEL_ERROR, source, message));
    }

    public static void error(String source, Exception e) {
        log(new Entry(LEVEL_ERROR, source, null).withException(e));
    }

    public static void error(String source, Exception e, List<Id> recordIds) {
        log(new Entry(LEVEL_ERROR, source, null).withException(e).withRecordIds(recordIds));
    }

    public static void warn(String source, String message) {
        log(new Entry(LEVEL_WARN, source, message));
    }

    public static void warn(String source, String message, List<Id> recordIds) {
        log(new Entry(LEVEL_WARN, source, message).withRecordIds(recordIds));
    }

    public static void info(String source, String message) {
        log(new Entry(LEVEL_INFO, source, message));
    }

    /**
     * 부분 성공 DML(Database.insert/update(records, false, ...)) 결과 중 실패한 행을 한 건의 오류 로그로 남긴다.
     * @param records 같은 순서의 원본 레코드 (update 실패 행의 Id 를 찾는 데 쓴다. 없으면 null)
     * @return 실패 건수
     */
    public static Integer logSaveResults(String source, List<Database.SaveResult> results, List<SObject> records) {
        List<String> lines = new List<String>();
        List<Id> failedIds = new List<Id>();
        for (Integer i = 0; results != null && i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                Id recordId = failedRecordId(results[i], records, i);
                if (recordId != null) {
                    failedIds.add(recordId);
                }
                lines.add(failureLine(i, recordId, results[i].getErrors()));
            }
        }
        if (!lines.isEmpty()) {
            String summary = lines.size() + '/' + results.size() + '건 저장 실패';
            log(new Entry(LEVEL_ERROR, source, summary + '\n' + String.join(lines, '\n')).withRecordIds(failedIds));
        }
        return lines.size();
    }

    public static void log(Entry entry) {
        log(new List<Entry>{ entry });
    }

    /** 여러 건을 이벤트 발행 1번으로 남긴다 (Flow 일괄 처리, 배치 실패 목록 등) */
    public static void log(List<Entry> entries) {
        if (entries == null || entries.isEmpty()) {
            return;
        }
        List<SystemLogEvent__e> events = new List<SystemLogEvent__e>();
        for (Entry entry : entries) {
            events.add(toEvent(entry));
        }
        publish(events);
    }

    /**
     * SystemLogEventTrigger 가 호출한다 — 이벤트를 SystemLog__c 로 저장한다.
     * Platform Event 구독 Trigger 는 Automated Process 사용자로 실행된다.
     */
    public static void persist(List<SystemLogEvent__e> events) {
        List<SystemLog__c> logs = new List<SystemLog__c>();
        for (SystemLogEvent__e logEvent : events) {
            logs.add(toLog(logEvent));
        }
        // 로그 저장은 구독 사용자(Automated Process)의 객체·필드 권한과 무관해야 하므로 system mode 로 저장한다 (CLVS Core 설계)
        Integer failed = countFailures(Database.insert(logs, false, AccessLevel.SYSTEM_MODE));
        if (failed > 0) {
            fallback('SystemLog__c 저장 실패 ' + failed + '건');
        }
    }

    private static void publish(List<SystemLogEvent__e> events) {
        if (publishCount >= maxPublishPerTransaction || Limits.getDmlStatements() >= Limits.getLimitDmlStatements()) {
            droppedCount += events.size();
            fallback('발행 한도 초과로 로그 ' + events.size() + '건 생략');
            return;
        }
        publishCount++;
        Integer failed = countFailures(EventBus.publish(events));
        if (failed > 0) {
            droppedCount += failed;
            fallback('SystemLogEvent__e 발행 실패 ' + failed + '건 (이벤트 권한·설정 확인)');
        }
    }

    /** 로그를 남길 수 없을 때의 마지막 기록 위치. 다시 Logger 를 부르면 순환하고 예외를 던지면 업무가 멈추므로 디버그 로그만 쓴다. */
    @SuppressWarnings('PMD.AvoidDebugStatements')
    private static void fallback(String message) {
        System.debug(LoggingLevel.ERROR, 'CLVS Logger: ' + message);
    }

    private static Integer countFailures(List<Database.SaveResult> results) {
        Integer failed = 0;
        for (Database.SaveResult result : results) {
            failed += result.isSuccess() ? 0 : 1;
        }
        return failed;
    }

    private static Id failedRecordId(Database.SaveResult result, List<SObject> records, Integer index) {
        if (result.getId() != null) {
            return result.getId();
        }
        return records != null && index < records.size() ? records[index].Id : null;
    }

    private static String failureLine(Integer index, Id recordId, List<Database.Error> errors) {
        List<String> reasons = new List<String>();
        for (Database.Error err : errors) {
            String fields = err.getFields().isEmpty() ? '' : ' ' + String.join(err.getFields(), ',');
            reasons.add(err.getStatusCode() + ': ' + err.getMessage() + fields);
        }
        return '[' + index + ']' + (recordId == null ? '' : ' ' + recordId) + ' ' + String.join(reasons, ' / ');
    }

    private static SystemLogEvent__e toEvent(Entry entry) {
        Request current = Request.getCurrent();
        return new SystemLogEvent__e(
            Level__c = entry.level,
            Source__c = abbreviate(entry.source, TEXT_LENGTH),
            Message__c = abbreviate(entry.message, LONG_TEXT_LENGTH),
            ExceptionType__c = abbreviate(entry.exceptionType, TEXT_LENGTH),
            StackTrace__c = abbreviate(entry.stackTrace, LONG_TEXT_LENGTH),
            RecordIds__c = abbreviate(joinIds(entry.recordIds), LONG_TEXT_LENGTH),
            RequestId__c = current.getRequestId(),
            Quiddity__c = String.valueOf(current.getQuiddity()),
            UserId__c = UserInfo.getUserId()
        );
    }

    private static SystemLog__c toLog(SystemLogEvent__e logEvent) {
        return new SystemLog__c(
            Level__c = normalizeLevel(logEvent.Level__c),
            Source__c = logEvent.Source__c,
            Message__c = logEvent.Message__c,
            ExceptionType__c = logEvent.ExceptionType__c,
            StackTrace__c = logEvent.StackTrace__c,
            RecordIds__c = logEvent.RecordIds__c,
            RequestId__c = logEvent.RequestId__c,
            Quiddity__c = logEvent.Quiddity__c,
            User__c = String.isBlank(logEvent.UserId__c) ? null : Id.valueOf(logEvent.UserId__c)
        );
    }

    private static String normalizeLevel(String level) {
        String key = level == null ? '' : level.trim().toLowerCase();
        return LEVEL_ALIASES.containsKey(key) ? LEVEL_ALIASES.get(key) : LEVEL_ERROR;
    }

    private static String joinIds(List<Id> ids) {
        return ids == null || ids.isEmpty() ? null : String.join(ids, ',');
    }

    private static String abbreviate(String value, Integer maxLength) {
        return value == null ? null : value.abbreviate(maxLength);
    }
}
