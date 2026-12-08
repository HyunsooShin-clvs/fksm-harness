# REQ 추적표

> 기준 버전 v{x.y}. REQ × 구성요소 한 행. `/clvs-salesforce:design-doc 기준` 이 다시 만들고, 기능 설계(`design-doc REQ-...`)가 "기능 설계서" 열과 추가 행을 채운다.
> 영향 범위는 `/clvs-salesforce:design-doc 추적 <REQ-ID | API Name>` 으로 본다. REQ 상태는 `docs/requirements/README.md` 가 원장이라 여기 적지 않는다.

## 1. REQ × 구성요소

| REQ-ID | 유형 | 구성요소 | 위치 | 구분 | 기능 설계서 | 비고 |
| --- | --- | --- | --- | --- | --- | --- |
| REQ-SAL-001 | Field | `Quote.IsFreeOfCharge__c` | data-model.md `Quote` | 신규 | `REQ-SAL-001_QuoteFreeOfCharge.md` | |
| REQ-SAL-001 | ValidationRule | `Quote.VR_FreeOfChargeReasonRequired` | data-model.md `Quote` | 신규 | `REQ-SAL-001_QuoteFreeOfCharge.md` | |
| REQ-SAL-003 | Field | `Quote.IsFreeOfCharge__c` | data-model.md `Quote` | 참조 | | |
| REQ-SAL-003 | Approval | `Quote_FreeOfChargeApproval` | automation.md §3 | 신규 | | |

> 정렬: REQ-ID → 유형 → 구성요소. 구분: 신규(이 REQ가 만듦) / 수정(이 REQ가 바꿈) / 참조(이 REQ가 씀). 같은 구성요소를 처음 요구한 REQ가 `신규`, 이후 REQ는 `수정` 또는 `참조`.
> 비고: `(추출)` — 분석 문서에 구성요소 후보 표가 없어 요구 내용에서 뽑은 행. `CR-001` — 승인 CR로 생긴 행.

## 2. 공유 구성요소

2개 이상 REQ가 쓰는 구성요소. 바꿀 때 영향이 큰 항목이다.

| 구성요소 | 유형 | REQ 수 | REQ | 기준 상태 |
| --- | --- | --- | --- | --- |
| `Quote.IsFreeOfCharge__c` | Field | 2 | REQ-SAL-001 (신규), REQ-SAL-003 (참조) | 설계 |
