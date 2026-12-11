# 기준 설계 변경 요청 — REQ-SAL-004

> 기능 브랜치(`feature/*`·`fix/*`)에서 기능 설계·인터페이스 정의서를 쓰다가 기준 설계에 행을 추가하거나 바꿔야 할 때 `design-doc` 이 쓴다.
> 기준 설계 파일(`docs/design/baseline/*.md`)은 기능 브랜치에서 고치지 않는다. PL 이 `cmn/baseline-<요약>` 브랜치에서 `/clvs-salesforce:design-doc 기준` 으로 이 요청을 반영하고 먼저 develop 에 머지한다 (`docs/git-workflow.md` §9).
> REQ·IF 마다 파일 하나이고, 요청자만 쓴다. 행은 덧붙이기만 한다 — PL 이 처리한 행을 바꿔야 하면 새 행으로 쓴다.
> 처리 결과(반영·병합·보류·반려)는 PL 이 기준 설계 `README.md` §5 "변경 요청 처리" 에 적는다. 이 파일은 PL 도 고치지 않는다 (기능 브랜치와 `cmn/` 브랜치에서 같은 파일을 각각 고치면 머지 때 충돌한다).

| 항목            | 내용                                                           |
| --------------- | -------------------------------------------------------------- |
| 요청            | REQ-SAL-004 — [기능 설계서](../../REQ-SAL-004_AsNoCaseLink.md) |
| 브랜치 / 요청자 | `feature/REQ-SAL-004-asno-case-link` / Claude (검토 HS)        |
| 기준 버전       | v1.0 — 요청할 때 읽은 기준 설계 버전                           |
| 처리 결과       | 기준 설계 `README.md` §5                                       |

## 1. 요청 행

| #   | 요청일     | 구분 | 유형  | 구성요소                                  | 기준 설계 위치                     | 현재 (기준 상태) | 요청                                                                                                                                                 | 근거                                                  |
| --- | ---------- | ---- | ----- | ----------------------------------------- | ---------------------------------- | ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------- |
| 1   | 2026-12-10 | 참조 | Field | `Case.Co_Cd__c`                           | data-model.md `Case` 필드          | 없음             | 기존 필드 행 추가(구분 기존, GVS `Co_Cd`). AS No 조회 조건 — 견적 거래처 법인코드와 같은 Case 만 (`Ctr_RepairSearch.searchCaseByRepairReqNo`)        | 분석 §2 REQ-SAL-004 (법인코드 조건 추가), 설계서 §3.1 |
| 2   | 2026-12-10 | 참조 | Field | `Case.Repair_Req_No__c`                   | data-model.md `Case` 필드          | 없음             | 기존 필드 행 추가(구분 기존). AS No 조회 키 (화면 입력 요청서번호)                                                                                   | 설계서 §3.1                                           |
| 3   | 2026-12-10 | 참조 | Field | `Account.Co_Cd__c`                        | data-model.md `Account`            | 없음             | 기존 필드 행 추가(구분 기존, GVS `Co_Cd`). 조회 조건 값 — 견적 거래처의 법인코드 (`Ctr_CreateQuote.getQuoteAccountOpportunityInfo` 기존 반환 `coCd`) | 설계서 §2, §4.1 `searchRepairNo()`                    |
| 4   | 2026-12-10 | 참조 | Field | `QuoteLineItem.Equipment_Item_No_Text__c` | data-model.md `QuoteLineItem` 필드 | 없음             | 기존 필드 행 추가(구분 기존). First Fit 기회 화면은 Equip Item No 를 이 텍스트 필드로 쓴다 — AS No 적용 시 Case Seal List 의 `Item_No__c` 로 덮어씀  | 설계서 §2, §4.1 `applyRepairNo()` (§10 #4 확인 필요)  |
| 5   | 2026-12-10 | 참조 | Field | `QuoteLineItem.Quantity__c`               | data-model.md `QuoteLineItem` 필드 | 없음             | 기존 필드 행 추가(구분 기존). AS No 적용 시 Case `Req_Qty__c` 로 덮어씀 (표준 `Quantity` 는 기존대로 1 고정)                                         | 분석 §2 REQ-SAL-004 (수량 매핑), 설계서 §2            |
| 6   | 2026-12-10 | 참조 | Field | `QuoteLineItem.Case__c`                   | data-model.md `QuoteLineItem` 필드 | 없음             | 기존 필드 행 추가(구분 기존, Lookup(Case)). AS No 적용 시 찾은 Case 연결 — 기존 동작, 변경 없음. README §2 ERD 의 `Case__c` 관계와 같은 필드         | 설계서 §2, §3                                         |

> 구분: `추가`(기준 설계에 없음) / `변경`(기존 행 속성 변경 — `확정` 행이면 `확정` REQ·`승인` CR 근거가 있어야 하고, 반영되면 `변경중`) / `참조`(이 REQ 도 쓴다 — 추적표에 행만 추가).
> 표기는 design-doc 기준 설계 공통 규칙의 "표기" 표를 따른다.
> 번호(#)는 바꾸지 않는다. README §5 가 "파일·행 번호" 로 처리 여부를 기록한다.

## 2. 영향 — 같은 구성요소를 쓰는 다른 REQ

`변경` 행이 없다. 참고로 같은 화면·클래스를 고치는 1차 REQ 를 적는다 (요청 행의 구성요소 자체를 쓰는 다른 REQ 는 없다).

| 구성요소                | 다른 REQ                              | 담당        | 그 REQ 상태 | 영향                                                                                                         |
| ----------------------- | ------------------------------------- | ----------- | ----------- | ------------------------------------------------------------------------------------------------------------ |
| `createQuoteLineItemV2` | REQ-INT-001, REQ-SAL-002, REQ-SAL-003 | 담당 미지정 | 설계완료    | 같은 LWC 파일을 고친다. 이 REQ 의 `recalcRow()` 정리(기존 5곳)를 먼저 머지하는 순서를 권한다 (설계서 §10 #1) |

## 3. 추적표에 넣을 행

| REQ-ID      | 유형       | 구성요소                                  | 구분 | 기능 설계서                   |
| ----------- | ---------- | ----------------------------------------- | ---- | ----------------------------- |
| REQ-SAL-004 | Field      | `Case.Co_Cd__c`                           | 참조 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | Field      | `Case.Repair_Req_No__c`                   | 참조 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | Field      | `Account.Co_Cd__c`                        | 참조 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | Field      | `QuoteLineItem.Equipment_Item_No_Text__c` | 참조 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | Field      | `QuoteLineItem.Quantity__c`               | 참조 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | Field      | `QuoteLineItem.Case__c`                   | 참조 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | Automation | `Ctr_RepairSearch`                        | 수정 | `REQ-SAL-004_AsNoCaseLink.md` |
| REQ-SAL-004 | UI         | `createQuoteLineItemV2`                   | 수정 | `REQ-SAL-004_AsNoCaseLink.md` |

> 마지막 2행은 추적표에 이미 있는 행이다. 기능 설계서 열만 채운다. 추적표의 나머지 REQ-SAL-004 행(`Asset.Item_No__c`, `Case.AssetId`·`Item_Cd__c`·`Req_Qty__c`, `QuoteLineItem.Equipment_Item_No__c`·`Product_Code__c`, `IF-ERP-002`)도 같은 설계서로 채운다.

## 비고

- 요청 행은 모두 `참조`(기존 필드를 읽거나 기존 매핑으로 저장)라 메타데이터를 새로 만들지 않는다.
- 신규 Custom Label 6개(`Quote_RepairCase*`)는 기준 설계 관리 유형이 아니라 설계서 §4.1·§9 에만 둔다.
