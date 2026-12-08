# Apex 테스트 패턴 — 모킹·비동기 (CLVS)

`apex-test` 3단계에서 대상 클래스에 callout·비동기·SOSL·이벤트·메일이 있을 때 본다. 기준은 `clvs-apex-standards` 6장이다 (Core `TestDataFactory`, `Assert` 클래스, 정상·예외·권한·Bulk, 클래스별 85%).

> 참고: Salesforce 공식 skill `platform-apex-test-generate`(forcedotcom/sf-skills, Apache 2.0)의 references 를 CLVS 기준으로 다시 정리했다. 그 skill 은 CLVS `apex-test` 와 중복이라 하네스에 넣지 않는다 (clvs-salesforce 0.22.0).

## 1. 공통

- `Assert` 클래스만 쓴다: `areEqual`, `areNotEqual`, `isTrue`, `isFalse`, `isNull`, `isNotNull`, `fail`, `isInstanceOfType`. 메시지에 기대 동작을 쓴다.
- 기대값은 테스트 데이터에서 계산한다. 결정되는 값에 범위 비교(`>= 1`)를 쓰지 않는다.
- 예외 시나리오:

```apex
try {
    QuoteService.submit(quoteIds);
    Assert.fail('무상제공 사유가 없으면 BusinessException 이 나야 한다');
} catch (BusinessException e) {
    Assert.isTrue(e.getMessage().contains(System.Label.Quote_FreeReasonRequired), '사용자 메시지(Custom Label)를 돌려줘야 한다');
}
```

- 비동기·callout·이벤트는 모두 `Test.startTest()` ~ `Test.stopTest()` 안에서 실행하고, `stopTest()` 뒤에 결과를 조회한다.

## 2. Callout

- `Test.setMock(HttpCalloutMock.class, …)` 는 `Test.startTest()` 전에 둔다.
- 시나리오는 인터페이스 정의서(`docs/design/interfaces/<IF-ID>.md`) §8 의 응답별로 만든다 (200·4xx·5xx·타임아웃). 응답별 기대 처리(재시도·기록)는 §7 이다.
- 한 처리에서 여러 endpoint 를 부르면 endpoint 별로 응답을 고르는 mock 하나를 쓴다.

```apex
@IsTest
public class ErpMultiResponseMock implements HttpCalloutMock {
    private Map<String, HttpResponse> byPath;
    public ErpMultiResponseMock(Map<String, HttpResponse> byPath) { this.byPath = byPath; }
    public HttpResponse respond(HttpRequest req) {
        for (String key : byPath.keySet()) {
            if (req.getEndpoint().contains(key)) { return byPath.get(key); }
        }
        HttpResponse notFound = new HttpResponse();
        notFound.setStatusCode(404);
        return notFound;
    }
}
```

- 큰 JSON 응답은 `StaticResourceCalloutMock` 으로 Static Resource 에서 읽는다 (테스트 전용 Static Resource 는 이름에 `Test` 를 붙인다).
- endpoint 는 `callout:<Named Credential>` 이므로 mock 은 경로 부분(`/orders` 등)으로 구분한다.

## 3. 의존 클래스 대체 — 생성자 주입·StubProvider

- DML·callout·다른 Service 를 테스트에서 바꿔야 하면 공개 생성자는 실제 구현을, `@TestVisible private` 생성자는 interface 를 받게 만든다.
- interface 의 가짜 구현은 `System.StubProvider` + `Test.createStub(IErpClient.class, provider)` 로 만든다. 업무 클래스에 테스트 분기(`Test.isRunningTest()`)를 넣지 않는다.
- 대체는 외부 경계(연동·메일·다른 도메인 Service)에만 쓴다. 같은 Service 안의 로직은 실제 DML 로 검증한다.

## 4. SOSL · 메일 · Platform Event

| 대상 | 방법 |
| --- | --- |
| SOSL | 테스트에서 SOSL 결과는 기본적으로 비어 있다. 검색 전에 `Test.setFixedSearchResults(new List<Id>{ … })` |
| 메일 발송 | 실제로 보내지 않는다. `Test.stopTest()` **전에** `Limits.getEmailInvocations()` 로 건수를 확인한다 (`stopTest()` 뒤에는 바깥 문맥의 Limits 로 돌아간다) |
| Platform Event | 발행 후 `Test.getEventBus().deliver()` 로 구독 trigger 를 실행한다. CLVS Core `Logger` 로그(`SystemLog__c`)도 `Test.stopTest()` 또는 `deliver()` 뒤에 조회한다 |
| Change Data Capture | `Test.enableChangeDataCapture()` 후 DML → `Test.getEventBus().deliver()` |

## 5. 비동기

| 유형 | 테스트에서의 동작 | 방법 |
| --- | --- | --- |
| Queueable | `Test.stopTest()` 에서 동기 실행 | 결과 레코드를 조회한다 |
| Queueable Chain | **첫 실행만** 돈다. 다음 Queueable 은 실행되지 않는다 | 첫 chunk 결과 + 다음 실행이 enqueue 됐는지(`AsyncApexJob`) 또는 depth·남은 건수를 따로 검증한다. 패턴은 `clvs-apex-standards` `references/queueable-chain.md` |
| Queueable + callout | 위와 같다 | `Test.setMock` 을 `Test.startTest()` 전에 |
| Batch | `execute()` 가 **한 번만** 돈다 | `Database.executeBatch(batch, n)` 의 `n` 을 테스트 레코드 수 이상으로 둔다. `finish()` 의 다음 Batch 호출은 별도 테스트 메서드로 검증한다 |
| Schedulable | `System.schedule` 은 등록만 한다 | 로직은 `new MySchedulable().execute(null)` 로 직접 검증하고, 등록은 `CronTrigger` 의 `CronExpression`·`State`(`WAITING`)로 따로 검증한다 |

## 6. 자주 하는 실수

| 실수 | 결과 |
| --- | --- |
| `Test.stopTest()` 없음 | 비동기가 실행되지 않아 결과 조회가 빈다 |
| Chain 의 모든 실행을 기대 | 첫 실행만 돈다 |
| Batch 크기 < 테스트 레코드 수 | 첫 chunk 만 처리된다 |
| `Test.startTest()` 뒤에 `setMock` | callout 시점에 mock 이 없을 수 있다 |
| 메일 건수를 `stopTest()` 뒤에 확인 | 0 건으로 보인다 |
