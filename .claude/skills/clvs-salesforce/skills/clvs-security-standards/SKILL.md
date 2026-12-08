---
name: clvs-security-standards
description: CLVS 권한·보안 표준. Permission Set, Permission Set Group, Muting Permission Set, Profile, Sharing Rule, 객체 OWD, Custom Permission 메타데이터를 만들거나 고치거나 리뷰할 때 적용한다. 기능 단위 Permission Set + 직무 단위 PSG 구조, 최소 권한, 필드 권한(FLS), 공유 모델, 연동·배치 실행 사용자, Guest·Experience Cloud 사용자, Apex·LWC 권한 확인 방식을 다룬다.
user-invocable: false
paths:
  - "**/permissionsets/**"
  - "**/permissionsetgroups/**"
  - "**/mutingpermissionsets/**"
  - "**/profiles/**"
  - "**/sharingRules/**"
  - "**/customPermissions/**"
  - "**/objects/*/*.object-meta.xml"
---

# CLVS 권한·보안 표준

고객사 프로젝트의 `.claude/rules/security.md` 나 CLAUDE.md 에 다른 규칙이 있으면 **고객사 규칙이 우선**한다. 다르게 정한 항목은 ADR 근거가 있어야 한다.

## 0. 작성 전 확인

1. **근거**: 기준 설계 `docs/design/baseline/security.md`(OWD, Permission Set·PSG, 객체·필드 권한, Sharing Rule)에 있는 권한만 만든다. 기준 설계가 없으면 해당 REQ 설계서 §5. 둘 다 없으면 만들지 않고 사용자에게 설계 반영을 요청한다.
2. **상태**: 기준 설계 행이 `확정` 인지 확인한다. `잠정`·`설계`·`변경중` 이면 작성 전에 사용자에게 알린다.
3. **고객사 규칙**: `.claude/rules/security.md`(직무 목록, 개인정보 필드, 고객사 보안 정책)와 `.claude/clvs.json` 의 `security.privilegedPermissionSets`.

## 1. 권한 구조

| 구성 | 단위 | API Name | 규칙 |
| --- | --- | --- | --- |
| Profile | 라이선스·로그인 정책 | 표준 또는 고객사 이름 | 로그인 시간·IP, 기본 앱, 페이지 레이아웃·Record Type 기본값만. **객체·필드 권한을 넣지 않는다**. 신규 사용자는 "Minimum Access - Salesforce" 기반 |
| Permission Set | 기능 | `PS_<기능>` (`PS_QuoteUser`, `PS_QuoteApprover`) | 한 기능에 필요한 객체·필드·Apex·탭·Custom Permission을 묶는다. 직무 이름을 붙이지 않는다 |
| Permission Set Group | 직무 | `PSG_<직무>` (`PSG_SalesManager`) | 사용자에게는 PSG를 할당한다. 직무별 차이는 PSG 구성으로 |
| Muting Permission Set | 예외 | `MPS_<PSG>_<사유>` | PSG 안의 특정 권한만 빼야 할 때. PS를 하나 더 만들지 않는다 |
| Custom Permission | 기능 스위치 | PascalCase / `Bypass_*` | 코드·Flow·Validation Rule의 권한 분기. Profile 이름으로 분기하지 않는다 |

- 할당은 데이터라 메타데이터 배포로 옮겨지지 않는다. PSG·PS 할당은 릴리스 이력서의 "배포 후 수동 작업"에 넣는다.
- Permission Set License가 필요한 권한(예: CPQ, Field Service)은 PS의 `license` 와 사용자 PSL 할당을 함께 적는다.

## 2. 최소 권한

- 객체 권한은 기능에 필요한 것만 준다. **Delete 는 기본으로 주지 않는다** (요구사항 근거가 있을 때만).
- **View All / Modify All(객체)** 은 공유 모델을 무시한다. 관리자·연동 사용자·전사 조회 요구가 기준 설계에 있을 때만 쓰고 PS `description` 에 사유와 REQ-ID를 쓴다.
- 아래 시스템 권한은 업무 PS에 넣지 않는다. 관리자용 PS로 분리하고 PL이 `.claude/clvs.json` `security.privilegedPermissionSets` 에 등록한다 (`check-metadata-edit` hook 이 차단한다).
  - `ModifyAllData`, `ViewAllData`, `ManageUsers`, `ManageInternalUsers`, `ManageProfilesPermissionsets`, `AssignPermissionSets`, `ManageRoles`, `ManageSharing`, `AuthorApex`, `CustomizeApplication`, `ModifyMetadata`, `ResetPasswords`, `PasswordNeverExpires`, `ManageEncryptionKeys`
- 주의 권한은 근거를 확인한다: `ApiEnabled`(연동·데이터 도구 사용자만), `ViewSetup`, `ExportReport`(개인정보 보고서 반출), `ViewAllUsers`, `ViewEncryptedData`, `BulkApiHardDelete`.

## 3. 필드 권한 (FLS)

- **새 필드는 배포만으로 아무에게도 보이지 않는다.** 필드를 만들면 같은 변경에서 기준 설계 security.md 기준으로 PS에 `fieldPermissions` 를 넣는다. 빠뜨리면 테스트에서는 관리자로 보여서 UAT에서야 드러난다.
- 기본: 객체 R이면 필드 읽기, 객체 E이면 필드 편집. 다른 경우(읽기 전용, 숨김, 특정 PS만 편집)는 기준 설계 security.md §5 를 따른다.
- `fieldPermissions` 에 넣지 않는 필드: 필수 필드(필드 속성 required), Master-Detail, 일부 시스템 필드 — 배포 오류가 난다. Formula·Roll-Up·Auto Number는 `readable` 만.
- 개인정보·민감 필드(주민번호, 계좌, 연봉 등 `.claude/rules/security.md` 목록)는 별도 PS(`PS_<객체>SensitiveRead` 등)로 분리하고, 보고서 반출(`ExportReport`)과 함께 검토한다.

## 4. 공유 모델

- OWD는 필요한 만큼만 연다: 기본 `Private` 또는 `Public Read Only`. `Public Read/Write` 는 기준 설계와 ADR 근거가 있을 때만. 외부 OWD는 `Private`.
- OWD 변경은 공유 재계산이 일어나고 되돌리기 어렵다 (ADR 대상). 대용량 객체는 배포 시간대와 재계산 시간을 릴리스 계획에 넣는다.
- 공유 확장 순서: Role Hierarchy → Sharing Rule(Public Group·Role 대상, Criteria-based 우선) → Team(Account/Opportunity/Case) → Apex Managed Sharing.
- Sharing Rule 대상으로 **전체 내부 사용자 + 읽기/쓰기** 는 OWD를 여는 것과 같다. 쓰지 않는다.
- Apex Managed Sharing은 `<Object>__Share` 에 Custom `RowCause`(Apex Sharing Reason)를 쓰고, 재계산 Batch를 함께 만든다.
- 특정 사용자에게서 레코드를 숨겨야 하면 Restriction Rule(지원 객체)을 검토한다. OWD를 바꾸기 전에 먼저 본다.

## 5. 연동 · 배치 실행 사용자

- 연동 사용자: Salesforce Integration 라이선스 + "Minimum Access - API Only Integrations" Profile + 연동 전용 PS(`PS_Integration<시스템>`). 사람 사용자 계정을 연동에 쓰지 않는다.
- API 67.0+ Apex는 기본 user mode다. 배치·스케줄·Platform Event 구독 Apex의 실행 사용자에게도 필요한 객체·필드 권한이 PS로 있어야 한다. 기준 설계 automation.md §4 의 "실행 사용자" 와 맞춘다.
- Outbound 인증은 Named Credential + External Credential. External Credential의 Principal 접근 권한도 PS(`externalCredentialPrincipalAccesses`)로 준다.

## 6. Guest · Experience Cloud 사용자

- Guest 사용자 외부 OWD는 `Private`. 레코드는 Guest Sharing Rule로 **Read Only** 만 연다. Guest에 Edit·Delete 객체 권한을 주지 않는다.
- Guest가 호출하는 Apex는 `with sharing` + `WITH USER_MODE`. `without sharing`·system mode는 쓰지 않는다 (사유가 있으면 ADR).
- 포털(Customer/Partner) 사용자는 Sharing Set·Share Group 등 외부 공유 기능으로 범위를 정하고, 내부 Sharing Rule로 열지 않는다.

## 7. Apex · LWC · Flow 연계

- 권한 확인은 Custom Permission으로 한다: Apex `FeatureManagement.checkPermission('<Name>')`, LWC `@salesforce/customPermission/<Name>`, Flow `$Permission`. Profile 이름·Id로 분기하지 않는다.
- 사용자 데이터 조회·변경은 `WITH USER_MODE` / `AccessLevel.USER_MODE` (clvs-apex-standards). 권한 부족 예외는 사용자용 메시지(Custom Label)로 바꾼다.
- 화면에서 버튼을 숨기는 것은 보안이 아니다. 서버(Apex·Flow)에서도 같은 권한을 확인한다.

## 8. 메타데이터 작성

- PS XML에는 **부여하는 권한만**(`true`) 넣는다. 전부 `false` 인 블록을 나열하지 않는다. 예시는 `references/permission-set-examples.md`.
- `description` 에 용도와 REQ-ID를 쓴다 (`clvs-metadata-naming`).
- 배포 순서: 객체·필드·Apex 클래스·Custom Permission → PS → PSG. 한 번에 배포해도 되지만 PS가 참조하는 메타데이터가 패키지에 없으면 실패한다.
- PSG는 배포 후 상태가 `Updated` 가 될 때까지 재계산된다. 할당은 그 뒤에 한다.
- Org에서 retrieve 한 Profile은 권한이 많이 들어 있다. Profile 파일을 고칠 때는 필요한 블록(레이아웃 할당, Record Type 기본값 등)만 바꾸고 객체·필드 권한을 추가하지 않는다.

## 9. 작성 후

- 저장 직후 `check-metadata-edit` hook 이 Profile 권한 추가, 고위험 시스템 권한, View All/Modify All, OWD 변경, 전체 공유를 돌려준다. 수정 필요는 바로 고치고, 확인 권장은 기준 설계 근거를 확인한다.
- 권한 변경이 큰 배포 전에는 `/clvs-salesforce:security-audit --target-org <alias>` 로 기준 설계와 Org를 대조한다.
- 테스트: `System.runAs` + 최소 권한 사용자 + 해당 PS 할당으로 권한 시나리오를 만든다 (`sf-test-engineer`).
