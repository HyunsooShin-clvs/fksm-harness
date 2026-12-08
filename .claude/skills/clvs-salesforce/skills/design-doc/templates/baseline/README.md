# 기준 설계 (Baseline)

| 항목 | 내용 |
| --- | --- |
| 기준 버전 | v0.1 (초안) |
| 대상 REQ | {n}건 — 확정 이후 {n} · 분석완료 {n} · 고객확인중 {n} / 영역 {SAL, SVC, ...} |
| 구성요소 상태 | 확정 {n} · 설계 {n} · 잠정 {n} · 변경중 {n} |
| 충돌 · 미결 | {n}건 (ADR 필요 {n}) |
| 변경 요청 | 미처리 {n}행 · 보류 {n}행 (§5) |
| 최종 갱신 | {YYYY-MM-DD} (`/clvs-salesforce:design-doc 기준`, 브랜치 `cmn/baseline-…`) |
| 확정 | {PL 이름, YYYY-MM-DD} · 고객 리뷰 {YYYY-MM-DD, 회의록·메일} |

> 이 폴더가 Org 구조(객체·필드·Picklist 값·Record Type·자동화 진입점·권한)의 단일 원장이다. 기능 설계서(`docs/design/<REQ-ID>_*.md`)는 여기 행을 가져다 쓰고, 속성이 다르면 이 폴더를 먼저 고친다. 메타데이터는 `확정` 행만 만든다.
> 여러 개발자가 함께 쓰는 원장이다. 이 폴더의 파일(`requests/` 제외)은 PL 이 `cmn/baseline-<요약>` 브랜치에서 고치고 먼저 develop 에 머지한다. 기능 브랜치에서는 `requests/<REQ-ID>.md` 에 변경 요청을 남긴다 (`docs/git-workflow.md` §9).

## 구성

| 파일 | 내용 |
| --- | --- |
| `README.md` | 개요, 객체 목록, ERD, 충돌·미결, 버전 이력, 변경 요청 처리 |
| `data-model.md` | 객체별 필드, Record Type·화면, Validation Rule, Picklist 값 집합 |
| `automation.md` | 객체별 자동화 진입점과 처리 순서, 승인, 스케줄·비동기, 연동, 알림 |
| `security.md` | OWD, Role, Permission Set·PSG, 객체·필드 권한, Sharing Rule, system mode 범위 |
| `traceability.md` | REQ × 구성요소 추적표, 공유 구성요소 |
| `requests/<REQ-ID>.md` | 기능 브랜치에서 남긴 기준 설계 변경 요청 (요청자만 쓴다, 행은 덧붙이기만) |

## 구성요소 상태

| 상태 | 뜻 | 바꾸는 주체 |
| --- | --- | --- |
| `잠정` | 근거 REQ가 모두 확정 전이거나 충돌 미결 | design-doc |
| `설계` | 확정 REQ 근거, 충돌 없음. PL 확정 대기 | design-doc |
| `확정` | PL 기준 확정(G3). 이 행대로 메타데이터를 만든다 | PL 지시 |
| `변경중` | 확정 행을 바꾸는 근거(확정 REQ·승인 CR)가 생겨 재확정 대기 | design-doc |
| `폐기` | 근거 REQ가 모두 제외되었거나 다른 행에 병합됨 | PL 지시 |

## 1. 객체 목록

| 객체 | API Name | 구분 | 용도 | 주요 관계 | 예상 건수 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 견적 | `Quote` | 수정 | | `Opportunity` (Lookup) | | REQ-SAL-001 | 설계 |

> 구분: 신규 / 수정 / 기존. 예상 건수는 연 단위 증가량. 대용량(수백만 건 이상)이면 README §3 에 ADR 대상으로 올린다.

## 2. ERD

관계 필드와 External ID만 그린다. 필드 전체는 `data-model.md` 에 있다.

```mermaid
erDiagram
    Account ||--o{ Opportunity : "AccountId"
    Opportunity ||--o{ Quote : "OpportunityId"
```

## 3. 충돌 · 미결

| # | 구분 | 대상 | 관련 REQ | 내용 | 해결안 | 권장 | ADR | 상태 | 결정 (일자·결정자·근거) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 충돌 | `Quote.FreeOfChargeReason__c` | REQ-SAL-001, REQ-SAL-007 | Picklist 값이 REQ마다 다름 | A) 합집합 B) Text로 변경 | A — 집계 필요 | | 미결 | |

> 구분: `충돌`(속성 불일치) · `중복 병합`(이름만 다른 같은 항목) · `진입점`(같은 객체의 Flow·Trigger 혼재) · `변경`(확정 행 변경 전 → 후) · `폐기 후보` · `Org 확인` · `미결`(권한 주체 등 원문에 없음)
> 변경 요청에서 온 항목은 관련 REQ 에 요청 파일·행을 함께 적는다 (예: `REQ-SAL-007 (requests/REQ-SAL-007.md #2)`).
> ADR: `필요` / ADR 파일명. 상태: `미결` / `결정`. 고객 결정이 필요한 미결은 `req-analysis 질문지` 에 함께 나온다.

## 4. 버전 이력

| 버전 | 일자 | 내용 | 근거 (REQ · CR · 변경 요청) | 확정자 |
| --- | --- | --- | --- | --- |
| v0.1 | {YYYY-MM-DD} | 최초 작성 | {REQ 목록} | — |

## 5. 변경 요청 처리

`requests/` 의 요청 행을 처리한 기록이다. design-doc `기준` 이 처리할 때 한 행씩 덧붙인다. 여기에 없는 요청 행은 미처리다.

| 요청 파일 | 행 | 요청자 | 결과 | 반영 버전 | 처리일 | 사유 · 대상 행 |
| --- | --- | --- | --- | --- | --- | --- |
| `requests/REQ-SAL-001.md` | 1 | {이름} | 반영 | v0.3 | {YYYY-MM-DD} | data-model `Quote.DiscountReason__c` |
| `requests/REQ-SAL-001.md` | 2 | {이름} | 보류 | — | {YYYY-MM-DD} | §3 #4 충돌 미결 (REQ-SAL-007) |

> 결과: `반영`(기준 설계에 들어감) · `병합`(같은 뜻의 다른 행으로, 사유에 대상 행) · `보류`(근거 REQ·CR 미확정, 충돌 미결 — 다음 실행 때 다시 본다) · `반려`(PL 지시로만, 사유 필수). 같은 행이 `보류` 뒤 `반영` 되면 새 행을 덧붙인다.
