# 권한·보안 점검 — 2026-12-08 fksm-harness-prod

| 항목      | 내용                                                                   |
| --------- | ---------------------------------------------------------------------- |
| 대상 Org  | fksm-harness-prod (운영)                                               |
| 점검 범위 | 권한                                                                   |
| 기준 설계 | 없음 (`docs/design/baseline/` 미작성 — 기준 설계 대조 생략)            |
| 점검 시점 | 2026-12-08, Claude 초안 · 검토 {PL 이름}                               |
| 원자료    | `reports/security-audit/2026-12-08_fksm-harness-prod/` (커밋하지 않음) |

- 읽기 전용 조회(`sf data query`, `retrieve --target-metadata-dir`)만 했다. 사용자는 건수·Profile·PS 이름으로만 집계했다.
- 기준 설계가 없어 Profile 객체 권한 점검 대상은 `docs/org/overview.md` 의 고객사 Custom Object 와 주요 표준 객체(Account, Contact, Lead, Opportunity, Quote, QuoteLineItem, Case, Asset, Product2, Order) 32개로 했다.
- `.claude/clvs.json` `security.privilegedPermissionSets` 는 비어 있고, `.claude/rules/security.md` 의 예외도 아직 없다.

## 요약

| 등급      | 건수 | 주요 항목                                                                                                                                                          |
| --------- | ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 높음      | 2    | 연동 사용자 PS `API_Permission_Set` 의 ModifyAllData·ModifyMetadata (등록 안 된 PS), 영업 Profile 4종의 객체 Modify All (활성 53명)                                |
| 중간      | 6    | Profile 중심 객체 권한, `Seal_List_Delete_Permission` Modify All, ExportReport 57명, Chatter Free PasswordNeverExpires, 토큰 Custom Setting 노출, Profile View All |
| 낮음      | 4    | 미사용 PS 3개, 설명 없는 PS 5개, 사용자 없는 Profile, 일반 사용자 API 사용                                                                                         |
| 확인 불가 | 1    | View All Custom Settings 권한 할당                                                                                                                                 |

Health Check 점수: 범위 외 / 기준 설계 차이: 해당 없음(기준 설계 없음) / 기준 설계 갱신 후보: 0건

## 1. 기준 설계 대조

기준 설계(`docs/design/baseline/security.md`)가 없어 생략했다. 기준 설계 작성 시 이 보고서의 현황을 초안 근거로 쓴다.

## 2. 고위험 권한

활성 사용자 기준. "사용자 수"는 그 권한을 가진 서로 다른 활성 사용자 수다.

| 권한                 | 활성 사용자 수 | 주는 PS / Profile (활성 할당 수)                                                                                                                                                                               | 등록된 관리자 PS              | 등급                |
| -------------------- | -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------- | ------------------- |
| ModifyAllData        | 5              | Profile `시스템 관리자` (4), PS `API_Permission_Set` (1)                                                                                                                                                       | 아니오 (`API_Permission_Set`) | **높음**            |
| ViewAllData          | 8              | Profile `시스템 관리자` (4), PS `API_Permission_Set` (1), Profile `Sales Insights Integration User` (1), Profile `SalesforceIQ Integration User` (1), PS `sfdc_a360_sfcrm_data_extract` (1, Salesforce 시스템) | 아니오 (`API_Permission_Set`) | 높음 (위와 같은 건) |
| ModifyMetadata       | 6              | Profile `시스템 관리자` (4), PS `API_Permission_Set` (1), PS `sfdc_a360_sfcrm_data_extract` (1, Salesforce 시스템)                                                                                             | 아니오 (`API_Permission_Set`) | 높음 (위와 같은 건) |
| ManageUsers          | 5              | Profile `시스템 관리자` (4)                                                                                                                                                                                    | — (Profile)                   | 참고                |
| AuthorApex           | 4              | Profile `시스템 관리자` (4)                                                                                                                                                                                    | —                             | 참고                |
| CustomizeApplication | 5              | Profile `시스템 관리자` (4), PS `sfdc_a360_sfcrm_data_extract` (1, Salesforce 시스템)                                                                                                                          | —                             | 참고                |
| ManageSharing        | 5              | Profile `시스템 관리자` (4)                                                                                                                                                                                    | —                             | 참고                |
| ResetPasswords       | 5              | Profile `시스템 관리자` (4)                                                                                                                                                                                    | —                             | 참고                |
| PasswordNeverExpires | 12             | Profile `Chatter Free User` (9), `SalesforceIQ Integration User` (1), `Sales Insights Integration User` (1)                                                                                                    | —                             | 중간                |
| ExportReport         | 57             | Profile `FKSM 사용자` (44), `FKSM 사용자(팀장)` (6), `FKSM 사용자(부서장/본부장)` (2), `FKSM 사용자(대표)` (1), `시스템 관리자` (4)                                                                            | —                             | 중간                |
| ApiEnabled           | 70             | 위 FKSM Profile 전부 + `Chatter Free User` (9) + 연동·시스템 사용자                                                                                                                                            | —                             | 낮음                |

### `API_Permission_Set` (높음)

- 시스템 권한: ModifyAllData, ViewAllData, ModifyMetadata, TransferAnyEntity, ViewSetup. 설명 없음, 최종 수정 2026-06-25.
- 객체 권한: 457개 객체에 View All·Modify All (고객사 업무 객체 전부와 dlrs 패키지 객체 포함).
- 할당: 활성 1명 — User Id `005dJ0000015Xu1QAE`, Profile `Minimum Access - API Only Integrations` (Salesforce Integration 라이선스). ERP 연동 사용자로 추정된다.
- 연동 계정 인증정보가 유출되면 Org 전체 데이터 변경·메타데이터 변경까지 가능하다. CLVS 표준(`clvs-security-standards` 연동 실행 사용자)은 연동 대상 객체·필드만 주는 최소 권한 PS 다.

### Profile에 남은 객체 권한

Salesforce 라이선스 Profile 기준. 점검 객체 32개 중 권한이 있는 객체 수. `.claude/rules/security.md` "Profile 에 남겨 두는 권한" 예외는 없다.

| Profile                                                                                                                     | 활성 사용자 | 읽기 / 편집 / 삭제 | View All | Modify All                                                                                                                         | 예외   | 등급                  |
| --------------------------------------------------------------------------------------------------------------------------- | ----------- | ------------------ | -------- | ---------------------------------------------------------------------------------------------------------------------------------- | ------ | --------------------- |
| `FKSM 사용자`                                                                                                               | 44          | 26 / 24 / 16       | 22       | 9 — Contact, Lead, Opportunity, Package__c, Action_Item__c, FileUpload__c, Target__c, OpportunityLineDetail__c, QuoteLineDetail__c | 없음   | **높음** (Modify All) |
| `FKSM 사용자(팀장)`                                                                                                         | 6           | 27 / 23 / 18       | 26       | 12 — 위 9개 + Project__c, Quote, Asset                                                                                             | 없음   | **높음** (Modify All) |
| `FKSM 사용자(부서장/본부장)`                                                                                                | 2           | 27 / 23 / 16       | 26       | 12 — 위 9개 + Project__c, Quote, Report__c                                                                                         | 없음   | **높음** (Modify All) |
| `FKSM 사용자(대표)`                                                                                                         | 1           | 27 / 23 / 16       | 26       | 12 — `부서장/본부장` 과 같음                                                                                                       | 없음   | **높음** (Modify All) |
| `FKSM 사용자(팀장/부서장)`                                                                                                  | 0           | 27 / 6 / 3         | 26       | 1 (FileUpload__c)                                                                                                                  | 없음   | 낮음 (사용자 없음)    |
| `시스템 관리자`                                                                                                             | 4           | 27 / 27 / 27       | 27       | 27                                                                                                                                 | 관리자 | 참고                  |
| 표준 Profile (`표준 사용자`, `마케팅 사용자`, `계약 관리자`, `솔루션 관리자`, `Read Only`, `Executive Sponsor`, `End User`) | 0           | 9~12 / 3~11 / 3~10 | 0        | 0                                                                                                                                  | 없음   | 낮음 (사용자 없음)    |

- 영업 Profile 4종(활성 53명)이 업무 객체 CRUD 를 Profile 로 받는다 — CLVS 권한 모델(기능 PS + 직무 PSG, Profile 최소 권한)과 다르다 (중간).
- 그중 Modify All 은 그 객체의 **모든 레코드 수정·삭제·소유자 변경**을 허용한다. 영업사원 44명이 전체 기회·연락처·리드를 삭제할 수 있다 (높음).
- View All 은 내부 OWD 가 대부분 Public Read/Write 라 실제 노출 증가는 적다. Case(Public Read/Write/Transfer)·Asset 포함 22~26개 객체 (중간). OWD 를 Private 으로 바꾸는 설계를 하면 이 View All 때문에 효과가 없어진다.

### View All / Modify All (Permission Set)

고객사 PS 와 고객사 객체에 권한을 주는 Salesforce 시스템 PS 만 적는다. Salesforce 기본 PS·PSG(`force__*`, Data Cloud·Marketing 관련 시스템 PS)의 시스템 객체 권한은 제외했다.

| Permission Set                                     | 객체                               | 권한                           | 활성 할당 | 기준 설계 근거 | 등급                          |
| -------------------------------------------------- | ---------------------------------- | ------------------------------ | --------- | -------------- | ----------------------------- |
| `API_Permission_Set`                               | 457개 객체 (고객사 업무 객체 전부) | View All + Modify All          | 1         | 없음           | 높음 (위 건)                  |
| `Seal_List_Delete_Permission`                      | Asset                              | View All + Modify All (+ 삭제) | 4         | 없음           | 중간                          |
| `Seal_List_Delete_Permission`                      | Account                            | View All                       | 4         | 없음           | (위 건)                       |
| `sfdc_a360_sfcrm_data_extract` (Salesforce 시스템) | 고객사 객체 포함 457개             | View All                       | 1         | —              | 참고 (Data Cloud 추출 사용자) |

### 미사용 Permission Set

고객사 PS(Profile 소유·namespace 제외) 7개 중 활성 할당이 없는 것.

| Permission Set             | 설명 | 마지막 수정일 | 내용                         | 제안                                   |
| -------------------------- | ---- | ------------- | ---------------------------- | -------------------------------------- |
| `permset_Oppty_Del`        | 없음 | 2025-12-04    | Opportunity 삭제             | 확인 후 삭제                           |
| `Restrict_Activity_Access` | 있음 | 2026-05-21    | 객체 권한 없음               | 용도 확인 (Restriction Rule 연계 여부) |
| `Sales_User`               | 없음 | 2025-06-23    | 객체 권한 없음, Type 값 없음 | 확인 후 삭제                           |

- 그 밖의 고객사 PS: `MFA_PermissionSet` (50명), `Account_Owner_Modify` (11명), `Seal_List_Delete_Permission` (4명), `API_Permission_Set` (1명).
- 설명 없는 PS: `API_Permission_Set`, `permset_Oppty_Del`, `Account_Owner_Modify`, `Sales_User`, `MFA_PermissionSet` (낮음).
- Permission Set Group 14개는 모두 Salesforce 기본(`force__*`)이고 Status `Updated`, 활성 할당 0건. 고객사 PSG 는 없다.

### 연동 인증정보 저장 (중간)

| 객체                    | 유형                     | Visibility | 내용             |
| ----------------------- | ------------------------ | ---------- | ---------------- |
| `FKSM_ACCESS_TOKEN__c`  | Hierarchy Custom Setting | Protected  | ERP 접근 토큰    |
| `FKSM_API_KEY__c`       | Hierarchy Custom Setting | Protected  | ERP API 키       |
| `RememberAccessInfo__c` | Hierarchy Custom Setting | Public     | 리멤버 접근 정보 |

- `Protected` 는 관리 패키지 안에서만 효과가 있어, 이 Org(비패키지)에서는 Customize Application·View All Custom Settings 권한이 있는 사용자가 Setup 에서 값을 볼 수 있다. Named Credential + External Credential 로 옮기면 값이 암호화되고 조회 권한을 External Credential Principal 접근으로 제한할 수 있다.

## 3. 공유

범위 외. (참고: 내부 OWD 는 대부분 Public Read/Write — `docs/org/overview.md`)

## 4. Guest · Experience Cloud

범위 외.

## 5. Health Check

범위 외.

## 6. 기준 설계 갱신 후보

기준 설계가 없어 해당 없음. `/clvs-salesforce:design-doc 기준` 으로 권한·공유 매트릭스를 만들 때 이 보고서의 현황(Profile 4종, 고객사 PS 7개)을 출발점으로 쓴다.

## 7. 조치 제안

| #   | 등급 | 조치                                                                                                                                                                                                                                                                                               | 방법 (메타데이터 / 수동 / CR)     | 담당             | 기한              |
| --- | ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------- | ---------------- | ----------------- |
| 1   | 높음 | `API_Permission_Set` 를 연동 대상 객체·필드만 주는 최소 권한 PS(예: `PS_Integration_ERP`)로 대체하고, ModifyAllData·ModifyMetadata·전체 Modify All 을 뺀다. 연동이 실제로 쓰는 객체는 인터페이스 정의서(`:design-doc 인터페이스`)로 확정. 당장 유지해야 하면 `privilegedPermissionSets` 등록 + ADR | 메타데이터 (REQ) + 할당 수동      | PL / 배포 담당자 | 운영 배포 전 (G6) |
| 2   | 높음 | 영업 Profile 4종의 Modify All 제거. 업무상 필요한 대량 수정·삭제는 직무 PSG(팀장 등)의 기능 PS 로 범위를 좁혀 부여                                                                                                                                                                                 | 메타데이터 (REQ) — 고객 합의 필요 | PL · 고객        | G6                |
| 3   | 중간 | Profile 중심 객체 권한을 기능 PS + 직무 PSG 로 옮기는 전환 계획 수립 (기준 설계 security.md 에서 정의). 전환 전까지 예외로 둘 항목은 `.claude/rules/security.md` "Profile 에 남겨 두는 권한" 에 ADR 과 함께 기록                                                                                   | 기준 설계 + ADR                   | PL               | 기준 설계 작성 시 |
| 4   | 중간 | `Seal_List_Delete_Permission` 의 Asset Modify All·Account View All 필요성 확인 (삭제 권한만이면 Modify All 제거)                                                                                                                                                                                   | 메타데이터 (REQ)                  | PL               | G6                |
| 5   | 중간 | 보고서 내보내기(ExportReport) 허용 직무를 고객 보안 정책으로 정하고 `.claude/rules/security.md` "데이터 반출 제한" 에 기록. 영업사원 Profile 에서 제거 여부 결정                                                                                                                                   | 고객 협의 → 메타데이터            | PM · 고객        | 기준 설계 작성 시 |
| 6   | 중간 | Chatter Free 사용자 9명의 PasswordNeverExpires 해제 (또는 SSO/MFA 정책으로 대체 근거 기록)                                                                                                                                                                                                         | 수동 (Profile 설정) — 고객 관리자 | 고객 관리자      | 협의              |
| 7   | 중간 | ERP 토큰·API 키를 Custom Setting 에서 Named Credential + External Credential 로 이전 (overview.md 연동 위험과 같은 건). 이전 전까지 Customize Application 보유자 범위 확인                                                                                                                         | CR / ADR                          | PL               | 연동 개편 시      |
| 8   | 낮음 | 미사용 PS 3개(`permset_Oppty_Del`, `Restrict_Activity_Access`, `Sales_User`) 용도 확인 후 정리, 설명 없는 PS 5개에 설명 추가                                                                                                                                                                       | 고객 관리자 확인 → 메타데이터     | 고객 관리자      | 협의              |
| 9   | 낮음 | 사용자 없는 Profile(`FKSM 사용자(팀장/부서장)` 와 표준 Profile 7종) 정리 여부 확인, 일반 사용자 API Enabled 필요성 확인                                                                                                                                                                            | 고객 관리자 확인                  | 고객 관리자      | 협의              |

## 확인 불가 항목

| 항목                               | 오류 요약                                                                                                                      |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| View All Custom Settings 권한 할당 | `PermissionSet.PermissionsViewAllCustomSettings` 집계 조회가 결과를 돌려주지 않음 (오류와 0건 구분 불가). Setup 에서 확인 필요 |
