# Queueable Chain 패턴 (CLVS 표준)

대량 레코드 처리, 외부 시스템 연동(ERP 등)처럼 한 트랜잭션에 끝낼 수 없는 작업에 사용한다.

## 규칙

- 한 번 실행에 `chunkSize` 건만 처리하고, 남은 작업이 있으면 **다음 Queueable 1개만** enqueue 한다.
- 체인 깊이(`depth`)를 넘겨 무한 체인을 막는다.
- 실패는 `System.Finalizer` 에서 CLVS Core `Logger.error` 로 기록하고 필요 시 재시도 큐에 넣는다. Logger 는 Platform Event 로 발행하므로 실패한 Queueable 이 롤백되어도 로그가 남는다.
- Callout이 있으면 `Database.AllowsCallouts` 를 구현한다.
- 테스트에서는 `Test.stopTest()` 시점에 첫 실행만 동기 실행된다. 체인 로직은 `AsyncOptions` / depth 값으로 검증한다.

## 예시

```apex
public with sharing class ErpSyncQueueable implements Queueable, Database.AllowsCallouts {
    private final List<Id> pendingIds;
    private final Integer depth;
    private static final Integer CHUNK_SIZE = 50;
    private static final Integer MAX_DEPTH = 100;

    public ErpSyncQueueable(List<Id> recordIds) { this(recordIds, 0); }
    private ErpSyncQueueable(List<Id> recordIds, Integer depth) {
        this.pendingIds = recordIds;
        this.depth = depth;
    }

    public void execute(QueueableContext ctx) {
        List<Id> current = new List<Id>();
        List<Id> remaining = new List<Id>();
        for (Integer i = 0; i < pendingIds.size(); i++) {
            if (i < CHUNK_SIZE) current.add(pendingIds[i]); else remaining.add(pendingIds[i]);
        }
        System.attachFinalizer(new ErpSyncFinalizer(current));

        ErpOrderIntegration.send(current); // 실제 처리

        if (!remaining.isEmpty() && depth < MAX_DEPTH && !Test.isRunningTest()) {
            System.enqueueJob(new ErpSyncQueueable(remaining, depth + 1));
        }
    }

    public class ErpSyncFinalizer implements System.Finalizer {
        private final List<Id> ids;
        public ErpSyncFinalizer(List<Id> ids) { this.ids = ids; }
        public void execute(System.FinalizerContext ctx) {
            if (ctx.getResult() == System.ParentJobResult.UNHANDLED_EXCEPTION) {
                Logger.error('ErpSyncQueueable', ctx.getException(), ids);
            }
        }
    }
}
```

- Finalizer 에는 이번 실행에서 처리한 Id(`current`)만 넘긴다. 남은 Id 는 다음 Queueable 이 맡는다.
- 연동 응답 오류처럼 예외 없이 실패를 판단하는 경우는 `execute` 안에서 `Logger.warn` / `Logger.error(source, message)` 로 남긴다.
