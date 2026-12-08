/**
 * CLVS Core — SystemLogEvent__e 구독 Handler (SystemLogEventTrigger 에서 호출)
 *
 * TriggerHandler 를 상속하지 않는다.
 * - 로그 저장은 업무 Trigger 우회(Bypass_Triggers)·재귀 한도와 관계없이 항상 실행되어야 한다.
 * - 고객사가 다른 Trigger 프레임워크를 쓰는 Org 에도 Logger 만 따로 설치할 수 있어야 한다.
 */
public inherited sharing class SystemLogEventTriggerHandler {
    public void run() {
        if (Trigger.operationType == System.TriggerOperation.AFTER_INSERT) {
            Logger.persist((List<SystemLogEvent__e>) Trigger.new);
        }
    }
}
