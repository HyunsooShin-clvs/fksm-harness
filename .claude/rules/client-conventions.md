---
paths:
  - "force-app/**"
---

# FKSM 고유 규칙

> 회사 공통 표준(clvs-salesforce 플러그인)과 다르거나 추가되는 규칙만 적는다. 이 파일은 force-app 아래 파일을 다룰 때만 로드된다.
> 규칙이 늘어나면 영역별로 파일을 나눈다 (예: `integration.md` 에 `paths: ["force-app/**/classes/*Integration*.cls"]`). 권한·보안 규칙은 `security.md` 에 둔다.

- API Name 접두어: {없음}
- 연동 Named Credential: {NC_ERP 등 — Named Credential + External Credential 모델. Legacy Named Credential 이 남아 있으면 이름과 전환 계획}
- 그 밖의 고객사 요청 사항: {예: 모든 화면 문구는 Custom Label, 날짜 형식 YYYY.MM.DD}

## CLVS Core

`/clvs-salesforce:core-setup` 결과를 적는다. 설치 기록의 원본은 `.claude/clvs.json` 의 `core` 이고, 이 절은 Claude와 리뷰어가 읽는 설명이다.

- 설치: {예: CLVS Core 1.0.0 — trigger-handler, logger, error-handling, flow-logging, test-data, lwc-utils / 미설치}
- 고객사 프레임워크로 대체: {예: Trigger 기반 클래스 = 고객사 `TriggerHandler`(Kevin O'Hara, 메서드에 인자 없음) — Core trigger-handler 미설치 / 없음}
- 로그 보관 기간: {예: SystemLog__c 90일 — SystemLogPurgeBatch 매일 03:00, 운영 등록은 배포 담당자}
- Core 파일 수정: {프로젝트에서 고친 Core 파일과 사유·승인자 / 없음 — TestDataFactory 는 프로젝트 소유라 적지 않는다}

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
