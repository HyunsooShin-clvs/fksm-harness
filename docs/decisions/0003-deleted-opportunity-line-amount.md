# 0003. 삭제 플래그 기회제품은 단가를 0 으로 바꿔 기회 금액에서 뺀다

- 일자: 2026-12-08 / 결정자: {PL 이름}
- 관련: REQ-SAL-011 (2차) · 기준 설계 v0.2 README §3 #3. v0.3 은 1차 범위만 다뤄 이 결정을 싣지 않는다 — 2차 기준 설계 때 다시 반영한다 · 고객 회신 Q#9 (`docs/requirements/raw/2026-12-08_고객회신_개선요청.md`)

## 배경

REQ-SAL-011 은 견적 동기화 때 기회제품을 지우지 않고 삭제 플래그(`OpportunityLineItem.Is_Deleted__c`)를 세워 수주품목과의 연결을 유지한다. 고객은 삭제 플래그 기회제품이 기회 금액에서 빠져야 한다고 회신했다(Q#9). 기회제품이 있는 Opportunity 의 `Amount` 는 기회제품 `TotalPrice` 합계로 Salesforce 가 계산하고 직접 바꿀 수 없다.

## 결정

삭제 플래그를 세울 때 그 기회제품의 `UnitPrice` 를 0 으로 바꾸고, 원래 단가는 신규 필드 `OpportunityLineItem.Original_Unit_Price__c` 에 보관한다. `Amount` 는 표준 계산 그대로 기준 금액으로 쓴다.

## 검토한 대안

- 별도 Roll-Up Summary(`Opportunity.Active_Amount__c`, 삭제 플래그 제외 합계)를 새 기준 금액으로 쓰기: `Amount` 를 쓰는 기존 보고서·대시보드·Forecast·dlrs 롤업 기준을 모두 바꿔야 한다.
- 실제 삭제: 수주품목과의 연결이 끊긴다(REQ-SAL-011 이 고치려는 문제).

## 영향

- 수주등록 전송(IF-ERP-003)에 삭제 플래그 행이 단가 0 으로 실린다 — 금액 필드 처리를 인터페이스 정의서에서 ERP 와 합의한다.
- 기회제품의 커스텀 금액 필드(`Unit_Price__c`, `Total_Price__c` 등)도 0 으로 할지, 삭제 플래그가 풀리는 경우(같은 행이 다시 동기화될 때) 단가를 되돌릴지는 기능 설계에서 정한다.
- `Amount` 가 줄면 Opportunity 를 롤업하는 dlrs 집계(패키지·프로젝트)도 함께 줄어든다 — 고객 회신의 의도와 같다.
- 기회제품 Validation Rule·Trigger 중 단가 0 을 막는 것이 있는지 기능 설계에서 확인한다.
