# 기준 설계 변경 요청 — REQ-SAL-003

> 기능 브랜치(`feature/*`·`fix/*`)에서 기능 설계·인터페이스 정의서를 쓰다가 기준 설계에 행을 추가하거나 바꿔야 할 때 `design-doc` 이 쓴다.
> 기준 설계 파일(`docs/design/baseline/*.md`)은 기능 브랜치에서 고치지 않는다. PL 이 `cmn/baseline-<요약>` 브랜치에서 `/clvs-salesforce:design-doc 기준` 으로 이 요청을 반영하고 먼저 develop 에 머지한다 (`docs/git-workflow.md` §9).
> REQ·IF 마다 파일 하나이고, 요청자만 쓴다. 행은 덧붙이기만 한다 — PL 이 처리한 행을 바꿔야 하면 새 행으로 쓴다.
> 처리 결과(반영·병합·보류·반려)는 PL 이 기준 설계 `README.md` §5 "변경 요청 처리" 에 적는다. 이 파일은 PL 도 고치지 않는다 (기능 브랜치와 `cmn/` 브랜치에서 같은 파일을 각각 고치면 머지 때 충돌한다).

| 항목            | 내용                                                              |
| --------------- | ----------------------------------------------------------------- |
| 요청            | REQ-SAL-003 — [기능 설계서](../../REQ-SAL-003_RefLevelDisable.md) |
| 브랜치 / 요청자 | `feature/REQ-SAL-003-reflevel-disable` / Claude (검토 HS)         |
| 기준 버전       | v1.0 — 요청할 때 읽은 기준 설계 버전                              |
| 처리 결과       | 기준 설계 `README.md` §5                                          |

## 1. 요청 행

| #   | 요청일     | 구분 | 유형        | 구성요소                         | 기준 설계 위치                         | 현재 (기준 상태)                    | 요청                                                                                                                                                                    | 근거                                                                            |
| --- | ---------- | ---- | ----------- | -------------------------------- | -------------------------------------- | ----------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| 1   | 2026-12-09 | 참조 | Field       | `Quote.Status`                   | data-model.md `Quote` 필드             | 없음                                | 기존 필드 행 추가(구분 기존). 저장 가드의 잠긴 견적 판단 — 값 `마감`·`고객 제출완료` (`QuoteLineItemValidationRule_01` 과 같은 조건)                                    | 분석 §2 REQ-SAL-003 영향 범위(확인 규칙 따름), 설계서 §3.1                      |
| 2   | 2026-12-09 | 참조 | Field       | `Quote.Approval_Status__c`       | data-model.md `Quote` 필드             | 없음                                | 기존 필드 행 추가(구분 기존, GVS `Approval_Status`). 잠긴 견적 판단 — 값 `승인`                                                                                         | 위와 같음                                                                       |
| 3   | 2026-12-09 | 참조 | RecordType  | `Quote.NonQuote_Req`             | data-model.md `Quote` Record Type·화면 | 없음                                | 기존 Record Type 행 추가. 잠긴 견적 판단에서 제외하는 유형                                                                                                              | 위와 같음                                                                       |
| 4   | 2026-12-09 | 참조 | RecordType  | `Opportunity.UnitPrice_Contract` | data-model.md (`Opportunity` 절 없음)  | 없음                                | `Opportunity` 를 README §1 객체 목록에 `기존` 으로 넣고 Record Type 행 추가. 잠긴 견적 판단에서 제외하는 유형                                                           | 위와 같음                                                                       |
| 5   | 2026-12-09 | 참조 | Field       | `Opportunity.Type`               | data-model.md (`Opportunity` 절 없음)  | 없음                                | 기존 표준 필드 행 추가. 값 `Repair` 이면 견적제품 Price Type `Refurbish` 고정·`New` 선택 비활성 (`Ctr_CreateQuote.getQuoteAccountOpportunityInfo` 기존 반환 `optyType`) | 분석 §2 REQ-SAL-003 요구 내용, data-model.md `QuoteLineItem.Price_Type__c` 설명 |
| 6   | 2026-12-09 | 참조 | Integration | `IF-ERP-001`                     | automation.md §5                       | REQ-SAL-002·REQ-INT-001 근거 (확정) | 근거 REQ 에 REQ-SAL-003 추가 — 변경 없음, Price Type New 행은 요청 `RefLevel` 이 `""` 로 감                                                                             | 설계서 §4.1 `searchPrice`, §6                                                   |

> 구분: `추가`(기준 설계에 없음) / `변경`(기존 행 속성 변경 — `확정` 행이면 `확정` REQ·`승인` CR 근거가 있어야 하고, 반영되면 `변경중`) / `참조`(이 REQ 도 쓴다 — 추적표에 행만 추가).
> 표기는 design-doc 기준 설계 공통 규칙의 "표기" 표를 따른다. API Name 은 `clvs-metadata-naming` 규칙.
> 번호(#)는 바꾸지 않는다. README §5 가 "파일·행 번호" 로 처리 여부를 기록한다.

## 2. 영향 — 같은 구성요소를 쓰는 다른 REQ

`변경` 행이 없다. 참고로 같은 구성요소를 쓰는 1차 REQ 를 적는다.

| 구성요소     | 다른 REQ                 | 담당        | 그 REQ 상태 | 영향                                                                         |
| ------------ | ------------------------ | ----------- | ----------- | ---------------------------------------------------------------------------- |
| `IF-ERP-001` | REQ-SAL-002, REQ-INT-001 | 담당 미지정 | 확정        | 없음 — 같은 `searchPrice` apiParams 를 함께 고친다 (설계서 §10 #1 머지 순서) |

## 3. 추적표에 넣을 행

| REQ-ID      | 유형           | 구성요소                                       | 구분 | 기능 설계서                      |
| ----------- | -------------- | ---------------------------------------------- | ---- | -------------------------------- |
| REQ-SAL-003 | Field          | `Quote.Status`                                 | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | Field          | `Quote.Approval_Status__c`                     | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | RecordType     | `Quote.NonQuote_Req`                           | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | RecordType     | `Opportunity.UnitPrice_Contract`               | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | Field          | `Opportunity.Type`                             | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | Integration    | `IF-ERP-001`                                   | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | Automation     | `Ctr_CreateQuote`                              | 수정 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | Field          | `QuoteLineItem.Price_Type__c`                  | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | Field          | `QuoteLineItem.Ref_Level__c`                   | 참조 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | UI             | `createQuoteLineItemV2`                        | 수정 | `REQ-SAL-003_RefLevelDisable.md` |
| REQ-SAL-003 | ValidationRule | `QuoteLineItem.QuoteLineItemValidationRule_01` | 참조 | `REQ-SAL-003_RefLevelDisable.md` |

> 위 표의 마지막 5행(`Ctr_CreateQuote` 부터)은 추적표에 이미 있는 행이다. 기능 설계서 열만 채운다.

## 비고

- 요청 행은 모두 `참조`(기존 구성요소를 읽음)라 메타데이터를 새로 만들지 않는다.
- 행 1~4 는 확인 규칙 `QuoteLineItemValidationRule_01`(기준 설계에 `확정`)의 조건 필드다. 저장 가드가 이 조건을 같이 읽는다.
- `Opportunity` 는 1차 기준 설계 객체 목록에 없다 — 행 4·5 를 반영하면 객체 목록에 `기존` 으로 들어간다.
