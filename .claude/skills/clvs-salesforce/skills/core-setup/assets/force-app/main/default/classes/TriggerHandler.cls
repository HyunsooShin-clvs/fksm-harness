/**
 * CLVS Core — Trigger Handler 기반 클래스
 * 설치·갱신: /clvs-salesforce:core-setup (프로젝트에서 고치면 갱신 때 차이를 사람이 확인한다)
 *
 * 사용
 *   trigger AccountTrigger on Account (before insert, before update, before delete,
 *                                      after insert, after update, after delete, after undelete) {
 *       new AccountTriggerHandler().run();
 *   }
 *   public with sharing class AccountTriggerHandler extends TriggerHandler {
 *       protected override void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
 *           AccountService.syncOwnerToContacts((List<Account>) newList, (Map<Id, Account>) oldMap);
 *       }
 *   }
 *
 * - Handler 에는 이벤트 분기만 두고 로직은 Service 클래스에 둔다.
 * - 우회: TriggerHandler.bypass('AccountTriggerHandler') — 같은 트랜잭션 안에서만 (데이터 보정, 테스트).
 *         Custom Permission Bypass_Triggers 보유 사용자(PS_TriggerBypass)는 모든 Handler 를 우회한다 (데이터 이관 기간에만 할당).
 * - 재귀: Handler 가 자기 DML 로 다시 호출되면 깊이가 올라간다. maxDepth(기본 5)를 넘으면 예외.
 *         한 번만 처리해야 하는 로직은 isRecursive() 또는 isChanged() 로 거른다.
 *         (트랜잭션당 실행 횟수로 세지 않는다 — 200건 단위 chunk 로 여러 번 호출되는 대량 DML 이 막히기 때문이다)
 */
// 이벤트별 virtual 메서드는 Handler 가 필요한 것만 오버라이드하도록 일부러 비워 둔다
@SuppressWarnings('PMD.EmptyStatementBlock')
public inherited sharing virtual class TriggerHandler {
    private static final String BYPASS_PERMISSION = 'Bypass_Triggers';
    private static Set<String> bypassedHandlers = new Set<String>();
    private static Map<String, Integer> depths = new Map<String, Integer>();

    @TestVisible
    private System.TriggerOperation operation = Trigger.operationType;
    private String cachedName;

    /** 같은 Handler 의 최대 중첩 깊이. Handler 에서 생성자로 바꿀 수 있다. */
    protected Integer maxDepth = 5;

    public void run() {
        String name = handlerName();
        if (isBypassed(name)) {
            return;
        }
        Integer depth = (depths.containsKey(name) ? depths.get(name) : 0) + 1;
        if (depth > maxDepth) {
            throw new TriggerHandlerException(
                name + ': 재귀 호출 깊이 ' + maxDepth + ' 초과 — 같은 객체를 다시 저장하는 로직에 isChanged()/isRecursive() 조건이 있는지 확인하세요.'
            );
        }
        depths.put(name, depth);
        try {
            dispatch();
        } finally {
            depths.put(name, depth - 1);
        }
    }

    /** 이 Handler 가 자기 DML 로 다시 호출된 상태인가 (바깥 실행이 아직 끝나지 않았다) */
    protected Boolean isRecursive() {
        String name = handlerName();
        return depths.containsKey(name) && depths.get(name) > 1;
    }

    public static void bypass(String handlerName) {
        bypassedHandlers.add(handlerName);
    }

    public static void clearBypass(String handlerName) {
        bypassedHandlers.remove(handlerName);
    }

    public static void clearAllBypasses() {
        bypassedHandlers.clear();
    }

    public static Boolean isBypassed(String handlerName) {
        return bypassedHandlers.contains(handlerName) || FeatureManagement.checkPermission(BYPASS_PERMISSION);
    }

    /**
     * 필드 값이 바뀌었는가. oldMap 이 없거나(insert) 이전 값이 없으면 true.
     * 문자열은 대소문자까지 비교한다 (Apex == 는 문자열 대소문자를 구분하지 않는다).
     */
    public static Boolean isChanged(SObject record, Map<Id, SObject> oldMap, SObjectField field) {
        if (oldMap == null || record.Id == null || !oldMap.containsKey(record.Id)) {
            return true;
        }
        Object newValue = record.get(field);
        Object oldValue = oldMap.get(record.Id).get(field);
        if (newValue instanceof String && oldValue instanceof String) {
            return !((String) newValue).equals((String) oldValue);
        }
        return newValue != oldValue;
    }

    protected virtual void beforeInsert(List<SObject> newList) {
    }
    protected virtual void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
    }
    protected virtual void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {
    }
    protected virtual void afterInsert(List<SObject> newList, Map<Id, SObject> newMap) {
    }
    protected virtual void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
    }
    protected virtual void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {
    }
    protected virtual void afterUndelete(List<SObject> newList, Map<Id, SObject> newMap) {
    }

    private void dispatch() {
        switch on operation {
            when BEFORE_INSERT {
                beforeInsert(Trigger.new);
            }
            when BEFORE_UPDATE {
                beforeUpdate(Trigger.new, Trigger.oldMap);
            }
            when BEFORE_DELETE {
                beforeDelete(Trigger.old, Trigger.oldMap);
            }
            when AFTER_INSERT {
                afterInsert(Trigger.new, Trigger.newMap);
            }
            when AFTER_UPDATE {
                afterUpdate(Trigger.new, Trigger.oldMap);
            }
            when AFTER_DELETE {
                afterDelete(Trigger.old, Trigger.oldMap);
            }
            when AFTER_UNDELETE {
                afterUndelete(Trigger.new, Trigger.newMap);
            }
        }
    }

    /** 클래스 이름 (Apex 에는 getClass() 가 없어 String.valueOf 의 "ClassName:[...]" 앞부분을 쓴다) */
    private String handlerName() {
        if (cachedName == null) {
            cachedName = String.valueOf(this).substringBefore(':');
        }
        return cachedName;
    }

    public class TriggerHandlerException extends Exception {
    }
}
