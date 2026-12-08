# 데이터 모델 (Data Model Master)

> 기준 버전 v{x.y}. 필드 하나당 한 행. 객체 순서는 `README.md` 객체 목록과 같게 둔다.
> 구분: 신규 / 수정 / 기존. 상태: 잠정 / 설계 / 확정 / 변경중 / 폐기 (`README.md` 참고).
> 모든 Custom Object·Field는 Description(용도, REQ-ID)과 Help Text를 둔다 (`clvs-metadata-naming`).

## 견적 (`Quote`)

- 구분: 수정 · 예상 건수: {연 n건} · OWD: `security.md` §1
- 용도: {한 줄}

### 필드

| Label | API Name | 유형 | 길이·정밀도 | 필수 | 기본값 | 고유·External ID | 설명·규칙 | Help Text | 구분 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 무상제공여부 | `IsFreeOfCharge__c` | Checkbox | | | false | | 무상제공 견적 표시. 결재라인 분기 조건 | 무상으로 제공하는 견적이면 선택 | 신규 | REQ-SAL-001, REQ-SAL-003 | 설계 |

> 유형 표기: Text(255) · Long Text Area(32768) · Number(16,2) · Currency(16,2) · Percent · Date · Date/Time · Checkbox · Picklist · Multi-Select Picklist · Lookup(대상) · Master-Detail(대상) · Formula(반환 유형) · Roll-Up Summary(함수·대상) · Email · Phone · URL
> 필수: `필수`(필드 속성) / `레이아웃`(Page Layout 필수) / `VR`(Validation Rule 조건부) / 빈칸

### Record Type · 화면

| Record Type (DeveloperName) | Label | 용도 | Page Layout / Lightning Page | 할당 대상 (Permission Set·Profile) | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| `EducationInstitution` | 교육기관 | | | | | |

### Validation Rule

| 이름 | 조건 요약 | 오류 메시지 (Custom Label) | 오류 위치 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- |
| `VR_FreeOfChargeReasonRequired` | 무상제공여부 = true 이고 사유 공란 | `Quote_FreeOfChargeReasonRequired` | 사유 필드 | REQ-SAL-001 | 설계 |

<!-- 객체마다 위 절(객체 머리말 · 필드 · Record Type·화면 · Validation Rule)을 반복한다 -->

## Picklist 값 집합

| 객체.필드 또는 Global Value Set | 값 API Name | Label | 순서 | 기본 | Record Type 제한 | 출처 REQ | 상태 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Quote.FreeOfChargeReason__c` | `Demo` | 시연 | 1 | | | REQ-SAL-001 | 잠정 |

> 여러 객체에서 같은 값 목록을 쓰면 Global Value Set으로 묶는다. 값 API Name은 영문 PascalCase, Label은 한글.
