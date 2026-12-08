# {REQ-ID} {화면 이름} — 화면 시안 기록

| 항목 | 내용 |
| --- | --- |
| 요구사항 | {REQ-ID} — {요구사항 이름} |
| 상태 | 시안작성 / 고객검토 / 결정 / 폐기 |
| brief | `brief.md` |
| 디자인 시스템 | {SLDS 2 Design System artifact 링크 / 없음} |
| 운영 Org 테마 | {Salesforce Cosmos (SLDS 2) / SLDS 1 / 확인 필요} |
| 기능 설계서 | {`docs/design/<REQ-ID>_<영문요약>.md` §4.1 / 없음} |

> `시안작성` 만 screen-design 이 붙인다. `고객검토`·`결정`·`폐기` 는 PL 지시로 바꾼다. 시안 artifact 는 작성자만 볼 수 있고, 공유 범위는 사람이 claude.ai 에서 정한다.

## 1. 시안 이력

| 버전 | 날짜 | artifact | 안 | 변경 요약 |
| --- | --- | --- | --- | --- |
| v0.1 | {YYYY-MM-DD} | {링크} | A, B | 최초 시안 |

## 2. 표준과 다른 점

시안 중 Base Component·SLDS 유틸리티로 옮길 수 없어 커스텀 CSS 가 필요한 요소. 없으면 "없음".

| 요소 | 안 | 이유 | 구현 방향 (SLDS 2 hook) |
| --- | --- | --- | --- |
| | | | |

## 3. 고객 리뷰

| 일자 | 출처 (회의록·메일) | 피드백 | 반영 (버전 / 기준 설계 변경 필요 / 반영 안 함 — 사유) |
| --- | --- | --- | --- |
| | | | |

## 4. 결정

| 항목 | 내용 |
| --- | --- |
| 결정 안 | {안 A / v0.3} |
| 결정일 · 결정자 | {YYYY-MM-DD} · {PL / 고객 담당} |
| 근거 | {고객 리뷰 일자·회의록} |

## 5. 컴포넌트 분해

결정 안을 개발 단위로 나눈 것이다. 개발은 이 표와 `clvs-lwc-standards` 로 한다 (시안 HTML 은 옮기지 않는다).

| # | 화면 요소 | 구현 (Base Component · 하위 LWC · 표준 기능) | 데이터 (LDS / Apex / 정적) | 이벤트 · 통신 | 비고 |
| --- | --- | --- | --- | --- | --- |
| 1 | {승인 정보 카드} | `lightning-card` > `lightning-record-view-form` | LDS (`Quote`) | — | |
| 2 | {견적 품목 표} | 하위 LWC `quoteLineTable` > `lightning-datatable` | Apex `QuoteApprovalController.getLines` (`@wire`) | `rowselect` → 부모 | |

Custom Label 후보

| Label 이름 | 문구 | 쓰는 곳 |
| --- | --- | --- |
| {Quote_SubmitApproval} | {승인 요청} | {버튼} |

## 6. 확인 필요

| # | 내용 | 담당 | 기한 |
| --- | --- | --- | --- |
| | | | |
