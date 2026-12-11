# 기준 설계 변경 요청 — REQ-SAL-002

> 기능 브랜치(`feature/*`·`fix/*`)에서 기능 설계·인터페이스 정의서를 쓰다가 기준 설계에 행을 추가하거나 바꿔야 할 때 `design-doc` 이 쓴다.
> 기준 설계 파일(`docs/design/baseline/*.md`)은 기능 브랜치에서 고치지 않는다. PL 이 `cmn/baseline-<요약>` 브랜치에서 `/clvs-salesforce:design-doc 기준` 으로 이 요청을 반영하고 먼저 develop 에 머지한다 (`docs/git-workflow.md` §9).
> REQ·IF 마다 파일 하나이고, 요청자만 쓴다. 행은 덧붙이기만 한다 — PL 이 처리한 행을 바꿔야 하면 새 행으로 쓴다.
> 처리 결과(반영·병합·보류·반려)는 PL 이 기준 설계 `README.md` §5 "변경 요청 처리" 에 적는다. 이 파일은 PL 도 고치지 않는다 (기능 브랜치와 `cmn/` 브랜치에서 같은 파일을 각각 고치면 머지 때 충돌한다).

| 항목            | 내용                                                             |
| --------------- | ---------------------------------------------------------------- |
| 요청            | REQ-SAL-002 — [기능 설계서](../../REQ-SAL-002_StdCostDisplay.md) |
| 브랜치 / 요청자 | `feature/REQ-SAL-002-std-cost` / Claude (검토 HS)                |
| 기준 버전       | v1.0 — 요청할 때 읽은 기준 설계 버전                             |
| 처리 결과       | 기준 설계 `README.md` §5                                         |

## 1. 요청 행

| #   | 요청일     | 구분 | 유형   | 구성요소                                        | 기준 설계 위치                                 | 현재 (기준 상태)                                | 요청                                                                                                                                                                                                                                           | 근거                                            |
| --- | ---------- | ---- | ------ | ----------------------------------------------- | ---------------------------------------------- | ----------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------- |
| 1   | 2026-12-11 | 추가 | UI     | `QuoteLineItem-Quote Line Item Layout` (Layout) | data-model.md `QuoteLineItem` Record Type·화면 | 없음 (화면 행은 LWC `createQuoteLineItemV2` 만) | 기존 Layout 수정 행 추가. 'List Price 정보' 섹션 왼쪽 열 `Base_Cost__c` 다음에 `Std_Dir_Cost__c`·`Std_Product_Cost__c`, 오른쪽 열 `Reference_Level__c` 다음에 `Std_Cost_Date__c`. 3개 모두 읽기 전용(Readonly) — ERP 값을 그대로 보관하는 필드 | PL 결정 2026-12-11 (설계서 §10 #4), 설계서 §4.1 |
| 2   | 2026-12-11 | 추가 | Report | `Quote_QuoteLineItem_Acocunt` (Report Type)     | traceability.md                                | 없음                                            | 기존 Custom Report Type 수정. '견적서 행 아이템' 섹션(`Account.Opportunities.Quotes.QuoteLineItems`)에 3개 필드 추가, 기본 선택 안 함 (기존 `Base_Cost__c` 와 같음)                                                                            | PL 결정 2026-12-11 (설계서 §10 #4), 설계서 §4.2 |
| 3   | 2026-12-11 | 추가 | Report | `Case_QuoteLineItems` (Report Type)             | traceability.md                                | 없음                                            | 기존 Custom Report Type 수정. '견적제품' 섹션(`Case.QuoteLineItem__r`)에 3개 필드 추가, 기본 선택 안 함                                                                                                                                        | 위와 같음                                       |

> 구분: `추가`(기준 설계에 없음) / `변경`(기존 행 속성 변경 — `확정` 행이면 `확정` REQ·`승인` CR 근거가 있어야 하고, 반영되면 `변경중`) / `참조`(이 REQ 도 쓴다 — 추적표에 행만 추가).
> 표기는 design-doc 기준 설계 공통 규칙의 "표기" 표를 따른다. API Name 은 `clvs-metadata-naming` 규칙.
> 번호(#)는 바꾸지 않는다. README §5 가 "파일·행 번호" 로 처리 여부를 기록한다.

## 2. 영향 — 같은 구성요소를 쓰는 다른 REQ

`변경` 행이 없다. 세 구성요소를 쓰는 다른 1차 REQ 는 없다 (기준 설계 v1.0 추적표, 1차 기능 브랜치 설계서 기준).

| 구성요소                               | 다른 REQ | 담당 | 그 REQ 상태 | 영향 |
| -------------------------------------- | -------- | ---- | ----------- | ---- |
| `QuoteLineItem-Quote Line Item Layout` | 없음     | —    | —           | —    |

## 3. 추적표에 넣을 행

| REQ-ID      | 유형   | 구성요소                               | 구분 | 기능 설계서                     |
| ----------- | ------ | -------------------------------------- | ---- | ------------------------------- |
| REQ-SAL-002 | UI     | `QuoteLineItem-Quote Line Item Layout` | 수정 | `REQ-SAL-002_StdCostDisplay.md` |
| REQ-SAL-002 | Report | `Quote_QuoteLineItem_Acocunt`          | 수정 | `REQ-SAL-002_StdCostDisplay.md` |
| REQ-SAL-002 | Report | `Case_QuoteLineItems`                  | 수정 | `REQ-SAL-002_StdCostDisplay.md` |

## 비고

- 두 Report Type 은 로컬 소스에 없어 운영 Org(fksm-harness-prod)에서 읽기 전용으로 retrieve 해 확인했다 (2026-12-11). 개발 때 `force-app/main/default/reportTypes/` 로 retrieve 해 수정한다.
- 표준 Report Type(견적과 견적제품 등)은 새 필드가 자동으로 포함된다. 보고서에서 보이려면 FLS 읽기(security.md §5.1 #1~#3, `확정`)가 필요하다.
- 기존 보고서(Report)에 열을 추가하는 것은 범위에 넣지 않았다. 필요한 보고서가 정해지면 새 행으로 요청한다.
