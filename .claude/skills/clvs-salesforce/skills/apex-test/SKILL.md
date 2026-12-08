---
name: apex-test
description: 지정한(또는 변경된) Apex 클래스의 테스트 클래스를 CLVS 표준(CLVS Core TestDataFactory, 의미 있는 Assert, 정상/예외/권한/Bulk 시나리오)으로 작성하고 비운영 Org에서 실행해 클래스별 커버리지 85% 이상을 확인한다.
when_to_use: '"테스트 클래스 만들어줘", "테스트 돌려줘", "커버리지 확인해줘", "85% 넘겨줘", "이 클래스 테스트 보강해줘" 라고 할 때.'
argument-hint: "[ApexClass ...] [--target-org <sandbox-alias>]"
---

# Apex 테스트 작성 · 실행

대상: $ARGUMENTS
- 클래스명이 없으면 `git diff --name-only <기준>...HEAD` 로 변경된 `.cls`/`.trigger` 를 찾는다. 기준은 PR 대상 브랜치(`origin/develop` 등, `docs/git-workflow.md`).
- target-org 가 없으면 `.claude/clvs.json` 의 `orgs.nonProduction` 첫 번째 alias를 제안하고 확인받는다. **운영 Org에서는 실행하지 않는다.**

## 절차

1. 대상 클래스와 기존 테스트, `TestDataFactory` 를 읽는다.
   - `TestDataFactory` 는 CLVS Core 구성요소다. 없으면 새로 만들지 말고 PL에게 `/clvs-salesforce:core-setup 설치 test-data` 를 요청한다.
   - 필요한 객체 생성 메서드가 없으면 TestDataFactory 에 추가한다 (설치 후 프로젝트 소유 파일). 범용 `create(SObjectType, overrides)` / `createList(SObjectType, count, overrides)` 를 감싸는 `create<Object>s(...)` 형태로, 필수 필드 기본값은 `DEFAULTS` 에 둔다.
2. 시나리오를 설계 문서(`docs/design/`)의 테스트 시나리오 표와 맞춘다: 정상 / 예외 / 권한(`TestDataFactory.createUser` + `System.runAs`) / Bulk(200건). 연동 클래스는 인터페이스 정의서(`docs/design/interfaces/<IF-ID>.md`) §8 의 응답 코드별 시나리오를 `HttpCalloutMock` 으로 만든다.
3. `clvs-apex-standards` 6장 기준으로 테스트 클래스를 작성한다. 커버리지만 올리는 테스트는 만들지 않는다.
   - 대상이 `Logger` 로 로그를 남기면 `Test.stopTest()` 뒤 `SystemLog__c` 를 조회해 확인할 수 있다 (`WITH SYSTEM_MODE` + 검증용 조회 주석).
   - callout·Queueable Chain·Batch·Schedulable·SOSL·메일·Platform Event 가 있으면 `references/testing-patterns.md` 의 패턴을 따른다.
4. 실행 — 비동기로 시작해 결과를 조회한다 (Claude 세션 셸 명령의 시간 제한 때문):
   ```bash
   sf apex run test --class-names <TestClass> --code-coverage --result-format human --async --target-org <sandbox-alias>
   sf apex get test --test-run-id <Test Run Id> --code-coverage --result-format human --target-org <sandbox-alias>
   ```
   - 조회 결과가 아직 진행 중이면 1분 뒤 다시 조회한다. 사용자에게 진행 상황을 알린다.
5. 결과에서 대상 클래스별 커버리지를 확인하고 85% 미만이면 누락 분기를 찾아 보완 → 재실행. 최대 3회 반복 후에도 미달이면 원인(테스트 불가 코드 등)을 보고한다.
6. 결과 요약: 클래스별 커버리지, 실패 테스트와 원인, 추가한 시나리오, TestDataFactory 에 추가한 메서드, `RunSpecifiedTests` 용 테스트 클래스 목록(변경 클래스 → 커버하는 테스트).

작업량이 크면 `sf-test-engineer` subagent 에 위임한다.
