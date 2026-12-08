# 기준 설계 변경 요청 — {REQ-ID | IF-ID}

> 기능 브랜치(`feature/*`·`fix/*`)에서 기능 설계·인터페이스 정의서를 쓰다가 기준 설계에 행을 추가하거나 바꿔야 할 때 `design-doc` 이 쓴다.
> 기준 설계 파일(`docs/design/baseline/*.md`)은 기능 브랜치에서 고치지 않는다. PL 이 `cmn/baseline-<요약>` 브랜치에서 `/clvs-salesforce:design-doc 기준` 으로 이 요청을 반영하고 먼저 develop 에 머지한다 (`docs/git-workflow.md` §9).
> REQ·IF 마다 파일 하나이고, 요청자만 쓴다. 행은 덧붙이기만 한다 — PL 이 처리한 행을 바꿔야 하면 새 행으로 쓴다.
> 처리 결과(반영·병합·보류·반려)는 PL 이 기준 설계 `README.md` §5 "변경 요청 처리" 에 적는다. 이 파일은 PL 도 고치지 않는다 (기능 브랜치와 `cmn/` 브랜치에서 같은 파일을 각각 고치면 머지 때 충돌한다).

| 항목 | 내용 |
| --- | --- |
| 요청 | {REQ-ID / IF-ID} — {기능 설계서 또는 인터페이스 정의서 링크} |
| 브랜치 / 요청자 | `{feature/REQ-SAL-001-quote}` / {이름} |
| 기준 버전 | {v1.2 — 요청할 때 읽은 기준 설계 버전} |
| 처리 결과 | 기준 설계 `README.md` §5 |

## 1. 요청 행

| # | 요청일 | 구분 | 유형 | 구성요소 | 기준 설계 위치 | 현재 (기준 상태) | 요청 | 근거 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | {YYYY-MM-DD} | 추가 | Field | `Quote.DiscountReason__c` | data-model.md `Quote` | 없음 | Picklist, 필수 아님, 값: 정책·경쟁·기타 | REQ-SAL-001 분석 §2 |
| 2 | {YYYY-MM-DD} | 변경 | Picklist | `Quote.FreeOfChargeReason__c` | data-model.md Picklist | 교육·시연 (확정) | 값 `파일럿` 추가 | CR-003 (승인) |

> 구분: `추가`(기준 설계에 없음) / `변경`(기존 행 속성 변경 — `확정` 행이면 `확정` REQ·`승인` CR 근거가 있어야 하고, 반영되면 `변경중`) / `참조`(이 REQ 도 쓴다 — 추적표에 행만 추가).
> 표기는 design-doc 기준 설계 공통 규칙의 "표기" 표를 따른다. API Name 은 `clvs-metadata-naming` 규칙.
> 번호(#)는 바꾸지 않는다. README §5 가 "파일·행 번호" 로 처리 여부를 기록한다.

## 2. 영향 — 같은 구성요소를 쓰는 다른 REQ

`/clvs-salesforce:design-doc 추적 <구성요소>` 결과에서 옮긴다. `변경` 행은 반드시 채운다.

| 구성요소 | 다른 REQ | 담당 | 그 REQ 상태 | 영향 |
| --- | --- | --- | --- | --- |
| `Quote.FreeOfChargeReason__c` | REQ-SAL-007 | {이름} | 개발중 | Picklist 값 추가 — 그 REQ 의 Flow 분기 확인 필요 |

## 3. 추적표에 넣을 행

기준 설계에 반영될 때 `traceability.md` §1 에 들어갈 행이다 (기능 설계서 열 포함).

| REQ-ID | 유형 | 구성요소 | 구분 | 기능 설계서 |
| --- | --- | --- | --- | --- |
| REQ-SAL-001 | Field | `Quote.DiscountReason__c` | 신규 | `REQ-SAL-001_QuoteApproval.md` |

## 비고

<!-- 요청자 메모: 함께 논의한 사람·채널, 다른 요청과 겹치는 점 (예: REQ-SAL-007 요청 #2 와 같은 필드 다른 길이). PL 결정은 README §5·§3 에 -->
