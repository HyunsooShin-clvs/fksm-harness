/**
 * CLVS Core — Logger 가 발행한 로그 이벤트를 SystemLog__c 로 저장한다 (Automated Process 사용자로 실행)
 */
trigger SystemLogEventTrigger on SystemLogEvent__e(after insert) {
    new SystemLogEventTriggerHandler().run();
}
