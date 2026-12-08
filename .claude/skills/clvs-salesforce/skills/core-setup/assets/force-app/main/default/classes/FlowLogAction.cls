/**
 * CLVS Core — Flow 로그 Invocable Action
 * 설치·갱신: /clvs-salesforce:core-setup
 *
 * Flow 의 Fault Path 에서 공통 Subflow Common_AL_LogError 를 통해 호출한다 (Action 으로 직접 불러도 된다).
 * Record-Triggered Flow 에서 여러 레코드가 한꺼번에 실패해도 Logger 발행은 1번이다.
 * Logger 는 예외를 던지지 않는다. Common_AL_LogError 의 Fault Path 는 클래스 접근 권한 같은 플랫폼 오류용이다.
 */
public inherited sharing class FlowLogAction {
    public class LogRequest {
        @InvocableVariable(label='출처' description='오류가 난 Flow API Name (예: Opportunity_AS_CreateFollowUpTask)' required=true)
        public String source;

        @InvocableVariable(label='메시지' description='Fault Path 에서는 {!$Flow.FaultMessage}' required=true)
        public String message;

        @InvocableVariable(label='레코드 Id' description='관련 레코드 Id (선택). Id 형식이 아니면 메시지에 붙여 남긴다')
        public String recordId;

        @InvocableVariable(label='레벨' description='Error(기본) / Warn / Info')
        public String level;
    }

    @InvocableMethod(label='CLVS 로그 기록' description='Flow 오류·경고를 시스템 로그(SystemLog__c)에 남긴다 (CLVS Core Logger)' category='CLVS Core')
    public static void log(List<LogRequest> requests) {
        List<Logger.Entry> entries = new List<Logger.Entry>();
        for (LogRequest request : requests) {
            List<Id> ids = toIds(request.recordId);
            String message = request.message;
            if (ids == null && String.isNotBlank(request.recordId)) {
                message = message + ' (recordId: ' + request.recordId + ')';
            }
            entries.add(new Logger.Entry(request.level, request.source, message).withRecordIds(ids));
        }
        Logger.log(entries);
    }

    private static List<Id> toIds(String value) {
        if (String.isBlank(value)) {
            return null;
        }
        try {
            return new List<Id>{ Id.valueOf(value.trim()) };
        } catch (StringException e) {
            return null; // Id 형식이 아니면 레코드 Id 없이 남긴다 (호출부에서 메시지에 원문을 붙인다)
        }
    }
}
