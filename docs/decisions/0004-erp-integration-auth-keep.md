# 0004. 개선요청 범위에서는 기존 ERP 연동 인증 방식을 유지한다

- 일자: 2026-12-08 / 결정자: {PL 이름}
- 관련: REQ-SAL-002, REQ-SAL-011, REQ-SVC-001, REQ-INT-001 · 기준 설계 README §3 #3 (v0.2 까지 #7), `automation.md` §5 (`IF-ERP-001`~`005`)

## 배경

CLAUDE.md 연동 기준은 Named Credential + External Credential(`callout:<이름>`)이다. 기존 FKSM ERP 연동은 Named Credential 없이 엔드포인트를 코드 상수(`Ctr_CreateOrder`, `Que_QuoteEstimateSync`) 또는 `FKSM_API_KEY__c` 에서 읽고 `http://` 로 호출하며, 토큰은 `FKSM_ACCESS_TOKEN__c` 에 둔다 (`docs/org/overview.md`). 개선요청은 이 연동의 요청·응답 항목을 바꾼다.

## 결정

이번 개선요청 범위에서는 인증·엔드포인트 방식을 바꾸지 않는다. 요청·응답 항목만 바꾼다. Named Credential(`NC_ERP`) 전환은 별도 REQ 로 다룬다.

## 검토한 대안

- 이번 범위에서 `NC_ERP` 로 전환: ERP 쪽 TLS·인증 합의가 필요하고, 개선요청과 무관한 연동 클래스까지 바뀌어 회귀 범위가 커진다.

## 영향

- `IF-ERP-001`~`005` 는 `http://` 평문 통신과 코드 상수 엔드포인트를 계속 쓴다. 보안 위험은 그대로 남는다 — 전환 REQ 를 PM 이 고객과 일정 협의한다.
- 수정하는 연동 클래스에 새 하드코딩 엔드포인트를 더하지 않는다.
