---
paths:
  - "force-app/**"
---

# FKSM 고유 규칙

> 회사 공통 표준(clvs-salesforce 플러그인)과 다르거나 추가되는 규칙만 적는다. 이 파일은 force-app 아래 파일을 다룰 때만 로드된다.
> 규칙이 늘어나면 영역별로 파일을 나눈다 (예: `integration.md` 에 `paths: ["force-app/**/classes/*Integration*.cls"]`). 권한·보안 규칙은 `security.md` 에 둔다.

- API Name 접두어: 없음
- API Name 형식: 기존 Org 관례를 따른다 — Custom Field 는 `Snake_Case__c`(예: `Std_Dir_Cost__c`, Checkbox `Is_Deleted__c`, Formula `F_<의미>__c`), 기존 Picklist 에 값을 더할 때 값 API 이름은 한글 Label 과 같게 둔다(예: `CloseType__c` 의 `패키지 수주실패`). CLVS 표준(PascalCase, 영문 값 API 이름)과 다르다 — ADR 0001 (2026-12-08 PL 결정)
- 연동 Named Credential: {NC_ERP 등 — Named Credential + External Credential 모델. Legacy Named Credential 이 남아 있으면 이름과 전환 계획}
- 그 밖의 고객사 요청 사항: {예: 모든 화면 문구는 Custom Label, 날짜 형식 YYYY.MM.DD}

## CLVS Core

`/clvs-salesforce:core-setup` 결과를 적는다. 설치 기록의 원본은 `.claude/clvs.json` 의 `core` 이고, 이 절은 Claude와 리뷰어가 읽는 설명이다.

- 설치: 미설치 — PL 결정 (2026-12-08, `core-setup 점검 --target-org fksm-harness-dev` 후). 6개 구성요소 모두 설치하지 않고 고객사 프레임워크를 쓴다. 표준 skill 이 Core 이름(`Logger`, `BusinessException`, `ControllerErrorHandler`, `Common_AL_LogError`, `c/ldsUtils`, `Bypass_Triggers`)을 말하면 아래 고객사 구성요소로 바꿔 읽고, 대응이 없는 것은 새로 만들지 않는다.
- 고객사 프레임워크로 대체:
  - Trigger: 고객사 `TriggerHandler` (Kevin O'Hara 계열 — loopCount·`setMaxLoopCount()`, Handler 단위 `TriggerHandler.bypass('<Handler>')`/`clearBypass()`). Handler 는 `TriggerHandler_<Object>` 이름으로 상속하고 `public override void afterInsert()` 처럼 인자 없이 `Trigger.new`·`Trigger.oldMap` 을 쓴다. Core 의 전체 우회(Custom Permission `Bypass_Triggers`, `PS_TriggerBypass`)와 `isChanged()` 는 없다 — 데이터 이관 때 Trigger 우회 방법은 이관 계획에서 정한다.
  - 로그: 고객사 `Log.createLog(Log.LogWrapper)` + `Log__c` (Record Type InboundAPI·OutboundAPI·Automation, Type Batch·Queueable·Flow·Trigger). 연동·배치·비동기 처리 기록에 쓴다. 일반 DML 저장이라 트랜잭션이 롤백되면 로그도 사라진다. Core `Logger`·`SystemLog__c` 없음.
  - 사용자 예외·Controller 오류 변환(Core error-handling): 고객사 대응 없음 — Controller 는 `AuraHandledException` 으로 사용자 메시지를 던지고, 공통 클래스가 필요해지면 ADR 로 정한다.
  - Flow Fault Path(Core flow-logging): `Common_AL_LogError` 없음 — Fault Path 처리 방식은 첫 Flow 개발 때 PL 이 정한다 (기존 고객사 Flow 18개 중 5개만 Fault Path 사용).
  - 테스트 데이터: 고객사 `TestDataFactory` (`createUser()`, `createSalesDatas()`, `createAccountsAndContacts()`, `createOpportunities()` 등 static 메서드, 테스트 클래스 43개 사용). Core `TestDataFactory.DEFAULTS` API 아님.
  - LWC 오류 유틸(Core lwc-utils): `c/ldsUtils` 없음 — 오류 표시는 컴포넌트에서 `ShowToastEvent` 로 한다. 공통 유틸이 필요해지면 ADR 로 정한다.
- 로그 보관 기간: `Log__c` 정리 배치 확인 필요 (SystemLog__c 해당 없음)
- Core 파일 수정: 없음 (Core 미설치)

## 화면 디자인

CLVS 화면 기준은 Salesforce 표준 디자인(SLDS 2, Salesforce Cosmos)이다 (`clvs-lwc-standards` §6). 다르게 운영하는 것만 적는다.

- 운영 Org UI 테마: 확인 필요 (2026-12-08 온보딩 시 미확인) — `docs/org/overview.md`
- 화면 시안 artifact: {허용 / 금지 — 고객 보안 정책상 화면 설계를 외부 서비스(claude.ai)에 올릴 수 없음. screen-design 은 brief 까지만 만든다} (PL 이 정한다)
- 커스텀 CSS 예외: {SLDS 2 hook 으로 표현할 수 없어 고정 값을 허용한 컴포넌트와 사유 / 없음}

## 플랫폼 기준의 고객사 예외

CLAUDE.md "플랫폼 기준" 과 다르게 운영하는 항목만 적고, 근거 ADR 번호를 단다. 없으면 "없음".

- apiVersion 정책: {예: 기존 클래스는 66.0 유지, 신규만 67.0 — ADR-0002 / 없음}
- system mode / without sharing 허용 클래스: {클래스명과 사유 — ADR 번호 / 없음}
- Flow·Apex Trigger 공존 객체: {객체명과 사유 — ADR 번호 / 없음}
- Profile·OWD·공유 예외: `security.md` "CLVS 표준의 예외" 에 적는다
- 레거시 자동화(Workflow Rule·Process Builder) 잔존: {목록과 Flow 전환 일정 / 없음}
- Code Analyzer 조정: {code-analyzer.yml 에서 낮추거나 끈 규칙과 사유 / 없음}
