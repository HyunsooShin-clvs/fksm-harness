---
name: security-audit
description: Salesforce Org의 권한·보안 설정을 읽기 전용으로 점검한다. 기준 설계(docs/design/baseline/security.md)와 실제 Org의 OWD·Permission Set·PSG·객체 권한·Sharing Rule 차이, 고위험 시스템 권한 보유 현황, Profile에 남은 객체 권한, 미사용 Permission Set, Guest 사용자 권한, Health Check 위험 항목을 찾아 docs/security/ 에 보고서로 남긴다. 운영 배포 전 점검(G5·G6), 정기 점검, 진행 중 프로젝트 인수 시 사용한다. Org를 변경하지 않는다.
argument-hint: "--target-org <alias> [전체 | 기준 | 권한 | 공유 | guest | health]"
disable-model-invocation: true
---

# 권한·보안 점검

인자: $ARGUMENTS — `--target-org` 는 필수. 없으면 묻는다. 범위가 없으면 `전체`.

## 원칙

- **읽기 전용**: `sf data query`(`--use-tooling-api` 포함), `sf sobject describe`, `sf project retrieve start --target-metadata-dir` 만 쓴다. 권한 할당·해제, 메타데이터 배포, 데이터 변경은 하지 않는다. 고칠 것은 보고서의 "조치 제안"으로만 남긴다.
- **retrieve 는 프로젝트 소스를 덮어쓰지 않게** `--target-metadata-dir reports/security-audit/<YYYY-MM-DD>_<alias> --unzip` 으로 받는다 (`reports/` 는 커밋하지 않는다).
- **개인정보**: 사용자 이름·이메일·username 을 보고서에 쓰지 않는다. 건수와 Permission Set·Profile 이름으로 집계한다. 특정 사용자를 짚어야 하면 User Id만 쓴다.
- **조회 실패**: 에디션·권한·API 버전 차이로 조회가 실패하면 그 항목은 "확인 불가 — 오류 요약"으로 적고 다음 항목으로 넘어간다. 추정으로 채우지 않는다.
- 운영 Org도 점검할 수 있다 (조회만 한다). 대상 Org 분류(운영/비운영)는 보고서 머리말에 적는다.

## 점검 항목

### 1. 기준 설계 대조 (`기준`)

`docs/design/baseline/security.md` 가 없으면 이 항목은 건너뛰고 알린다. 기준 설계의 `확정` 행만 비교한다 (`잠정`·`설계`·`변경중` 은 참고로 따로 표시).

| 대상 | 조회 | 비교 |
| --- | --- | --- |
| OWD | `SELECT QualifiedApiName, InternalSharingModel, ExternalSharingModel FROM EntityDefinition WHERE QualifiedApiName IN (<기준 설계 객체>)` | security.md §1 |
| Permission Set·PSG | `SELECT Name, Label, Type, IsCustom FROM PermissionSet WHERE IsOwnedByProfile = false AND NamespacePrefix = null` / `SELECT DeveloperName, Status FROM PermissionSetGroup` | §3 — Org에만 있는 PS, 기준 설계에만 있는 PS, PSG 구성 차이(`PermissionSetGroupComponent`), Status가 `Updated` 가 아닌 PSG |
| 객체 권한 | `SELECT Parent.Name, SobjectType, PermissionsRead, PermissionsCreate, PermissionsEdit, PermissionsDelete, PermissionsViewAllRecords, PermissionsModifyAllRecords FROM ObjectPermissions WHERE Parent.Name IN (<기준 설계 PS>)` | §4 매트릭스 |
| 필드 권한 | `SELECT Parent.Name, Field, PermissionsRead, PermissionsEdit FROM FieldPermissions WHERE Parent.Name IN (<PS>) AND SobjectType IN (<객체>)` | §5 (기본과 다른 필드) + 기준 설계 data-model 의 신규 필드 중 어느 PS에도 읽기 권한이 없는 필드 |
| Sharing Rule | retrieve `SharingRules:<객체>` | §6 |

### 2. 고위험 권한 (`권한`)

- 시스템 권한별 활성 사용자 수와 그 권한을 주는 PS·Profile:
  `SELECT PermissionSet.Name, PermissionSet.IsOwnedByProfile, PermissionSet.Profile.Name, COUNT(Id) FROM PermissionSetAssignment WHERE Assignee.IsActive = true AND PermissionSet.Permissions<권한> = true GROUP BY PermissionSet.Name, PermissionSet.IsOwnedByProfile, PermissionSet.Profile.Name`
  - 대상 권한: `ModifyAllData`, `ViewAllData`, `ManageUsers`, `AuthorApex`, `CustomizeApplication`, `ModifyMetadata`, `ManageSharing`, `ResetPasswords`, `PasswordNeverExpires`, `ExportReport`, `ApiEnabled`
  - `.claude/clvs.json` `security.privilegedPermissionSets` 에 없는 PS가 고위험 권한을 주면 "높음".
- Profile에 남은 객체 권한 (CLVS 규칙 위반): `SELECT Parent.Profile.Name, SobjectType, PermissionsEdit, PermissionsDelete FROM ObjectPermissions WHERE Parent.IsOwnedByProfile = true AND Parent.Profile.UserLicense.Name = 'Salesforce' AND SobjectType IN (<기준 설계 객체>)`. `.claude/rules/security.md` "Profile에 남겨 두는 권한"에 있으면 예외로 표시.
- 객체 View All / Modify All 을 주는 PS 목록.
- 미사용 PS: `SELECT PermissionSetId, COUNT(Id) FROM PermissionSetAssignment WHERE Assignee.IsActive = true GROUP BY PermissionSetId` 결과에 없는 커스텀 PS (Profile 소유 제외). 삭제는 제안만 한다.

### 3. 공유 (`공유`)

- OWD가 `ReadWrite`/`ReadWriteTransfer`/`FullAccess` 인 커스텀 객체 목록 (기준 설계 근거 여부 표시).
- retrieve 한 Sharing Rule 중 전체 내부 사용자·전체 포털 사용자 대상 규칙.
- 공유 재계산 지연·실패가 의심되면 사용자에게 Setup > Background Jobs 확인을 안내한다 (조회 API로 확인하지 않는다).

### 4. Guest · Experience Cloud (`guest`)

- `SELECT Name, Status FROM Site` 와 Guest Profile(`Profile WHERE UserType = 'Guest'`)이 있을 때만 점검한다.
- Guest Profile 객체 권한 중 Create·Edit·Delete, View All/Modify All → "높음".
- `sharingGuestRules` 목록과 접근 수준.
- Guest가 접근 가능한 Apex 클래스(`SetupEntityAccess` WHERE Parent.Profile.UserType='Guest' AND SetupEntityType='ApexClass') 중 소스가 `without sharing` 이거나 system mode를 쓰는 클래스 (로컬 `force-app/` 에서 확인).

### 5. Health Check (`health`)

- Tooling API: `SELECT Score FROM SecurityHealthCheck`, `SELECT RiskType, Setting, SettingGroup, OrgValue, StandardValue FROM SecurityHealthCheckRisks WHERE RiskType IN ('HIGH_RISK', 'MEDIUM_RISK')`.
- 점수와 고위험·중위험 항목을 표로 옮긴다. 조치 여부는 고객사 보안 정책(`.claude/rules/security.md`)과 함께 판단하도록 둔다.

## 등급

| 등급 | 기준 | 예 |
| --- | --- | --- |
| 높음 | 데이터 유출·변경 범위가 Org 전체이거나 외부 사용자에게 열림 | 등록되지 않은 PS의 ModifyAllData, Guest Edit 권한, 기준 설계와 다른 OWD(더 열림) |
| 중간 | CLVS 표준·기준 설계와 다르고 범위가 한정됨 | Profile에 남은 객체 권한, 기준 설계에 없는 PS, 신규 필드 FLS 누락 |
| 낮음 | 정리 대상 | 미사용 PS, 설명 없는 PS, Status가 Updated가 아닌 PSG |

## 절차

1. `.claude/clvs.json`, `.claude/rules/security.md`, `docs/design/baseline/security.md`·`data-model.md`, `docs/org/overview.md` 를 읽는다.
2. 범위에 해당하는 항목을 조회한다. 쿼리는 `--json` 으로 받아 집계하고, 큰 결과는 `reports/security-audit/` 에 저장해 요약만 보고서에 옮긴다.
3. `templates/audit-template.md` 양식으로 `docs/security/<YYYY-MM-DD>_<alias>.md` 를 만든다. 같은 날 같은 Org를 다시 점검하면 그 파일을 갱신한다.
4. 기준 설계와 다른데 Org 쪽이 맞아 보이는 항목(고객이 직접 바꾼 설정 등)은 "기준 설계 갱신 후보"로 분리한다. 기준 설계는 고치지 않는다.

## 마지막 요약

- 등급별 건수, 기준 설계 차이 건수, 확인 불가 항목
- 다음 할 일
  - 높음: 운영 배포 전(G6) 해소 또는 PM·고객 합의 필요
  - 기준 설계 갱신 후보: `/clvs-salesforce:design-doc 기준` 또는 CR
  - 메타데이터 수정이 필요한 항목: REQ-ID 를 정해 개발 (Profile 권한 → PS 이동 등)
  - 할당 정리(미사용 PS, 과잉 할당): 고객 관리자 또는 배포 담당자 수동 작업
