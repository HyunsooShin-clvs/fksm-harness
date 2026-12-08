---
name: clvs-metadata-naming
description: CLVS 메타데이터 명명 규칙. Custom Object, Field, Picklist, Record Type, Permission Set, Custom Metadata, Custom Label, Layout 등 메타데이터를 새로 만들거나 이름을 정하거나 리뷰할 때 적용한다. 한글 Label과 영문 PascalCase API Name 규칙.
user-invocable: false
paths:
  - "**/objects/**"
  - "**/permissionsets/**"
  - "**/customMetadata/**"
  - "**/labels/**"
  - "**/layouts/**"
---

# CLVS 메타데이터 명명 규칙

**원칙: Label은 한글, API Name은 영문 PascalCase.** 고객사 접두어 규칙(`.claude/rules/`)이 있으면 그것을 앞에 붙인다.

| 유형 | API Name 규칙 | 예시 API Name | Label 예시 |
| --- | --- | --- | --- |
| Custom Object | 단수형 PascalCase | `ServiceRequest__c` | 서비스 요청 |
| Custom Field | PascalCase, 약어 지양 | `ContractStartDate__c` | 계약 시작일 |
| Lookup/Master-Detail | 참조 대상 이름 | `PrimaryContact__c` | 주 담당자 |
| Checkbox | `Is` / `Has` 접두 | `IsFreeOfCharge__c` | 무상제공여부 |
| Formula | 결과 의미 + 필요 시 `Formula` 생략 | `RemainingDays__c` | 잔여 일수 |
| Picklist 값 | API 값 영문 PascalCase, Label 한글 | `InProgress` | 진행중 |
| Record Type | DeveloperName PascalCase | `EducationInstitution` | 교육기관 |
| Permission Set | `PS_<역할/기능>` | `PS_QuoteApprover` | 견적 승인자 |
| Permission Set Group | `PSG_<역할>` | `PSG_SalesManager` | 영업 관리자 |
| Custom Metadata Type | PascalCase + `__mdt` | `IntegrationSetting__mdt` | 연동 설정 |
| Custom Label | `<영역>_<의미>` | `Quote_SubmitConfirm` | (값: 한글 문구) |
| Custom Permission | PascalCase 또는 `Bypass_*` | `Bypass_Triggers` | 트리거 우회 |
| Named Credential | `NC_<시스템>` | `NC_ERP` | ERP |

## 필수 항목

- 모든 Custom Object/Field에 **Description**(용도, 요구사항 ID)과 사용자용 **Help Text** 를 작성한다.
- API Name은 만든 뒤 바꾸기 어렵다. 새 객체·필드는 설계서(`docs/design/`)의 데이터 모델 표에 먼저 적고 만든다.
- Label을 다국어로 써야 하는 고객사는 Translation Workbench 대상 여부를 설계서에 표시한다.
