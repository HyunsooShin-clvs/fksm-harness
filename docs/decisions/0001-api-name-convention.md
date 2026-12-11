# 0001. 신규 API Name 은 기존 Org 관례를 따른다

- 일자: 2026-12-08 / 결정자: {PL 이름}
- 관련: 1차 REQ-SAL-002, REQ-SVC-001, REQ-SVC-002 · 2차 REQ-SAL-010~012 · 기준 설계 README §3 #1

## 배경

CLVS 명명 표준(`clvs-metadata-naming`)은 Custom Field API Name 을 PascalCase(`StdDirCost__c`), Picklist 값 API 이름을 영문 PascalCase 로 정한다. FKSM Org 는 기존 필드가 `Snake_Case__c`(`Ref_Level__c`, `Cust_Cd__c`, `F_Quote_No__c`)이고, `Opportunity.CloseType__c` 같은 기존 Picklist 의 값 API 이름이 한글 Label 과 같다. 기존 Trigger(`TriggerHandler_Opportunity` 등)는 마감유형 값을 한글 문자열로 비교한다.

## 결정

이 Org 의 신규 메타데이터는 기존 Org 관례를 따른다.

- Custom Field: `Snake_Case__c` (Checkbox `Is_<의미>__c`, Formula `F_<의미>__c`)
- 기존 Picklist 에 값을 더할 때: 값 API 이름 = 한글 Label

규칙은 `.claude/rules/client-conventions.md` "API Name 형식" 에 둔다.

## 검토한 대안

- CLVS 표준(PascalCase, 영문 값 API 이름): 같은 객체 안에서 두 형식이 섞이고, 기존 Picklist 에 영문 값이 한글 값과 섞여 Trigger·보고서 조건이 일관되지 않는다.

## 영향

- 기준 설계 v0.3(1차) 신규 필드 5개(`Std_Dir_Cost__c` 등)가 이 형식이다. 2차를 기준 설계에 넣을 때 신규 필드와 `CloseType__c` 값 `패키지 수주실패` 도 이 형식을 따른다.
- 새로 만드는 Custom Object·Permission Set·Custom Label 의 이름 규칙은 이 결정의 범위 밖이다 — 필요해지면 이 ADR 을 갱신한다.
- `clvs-metadata-naming` 기준으로 점검하는 리뷰(`sf-code-reviewer`)는 형식 차이를 이 ADR 로 예외 처리한다.
