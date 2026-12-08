# 권한 · 공유

> 기준 버전 v0.2 (영역 SAL·SVC·INT). 권한은 CLVS 표준은 Permission Set / Permission Set Group 중심이고 Profile 에는 최소 권한만 둔다 (CLAUDE.md 플랫폼 기준). 이 프로젝트는 아래 예외를 따른다.
> 권한 주체가 원문에 없으면 `잠정` 으로 두고 `README.md` §3 `미결` 로 올린다.
> **이 프로젝트의 예외**: 현재 Org 는 영업 Profile 4종이 업무 객체 권한을 Profile 로 받는다 (`docs/security/2026-12-08_fksm-harness-prod.md`). PL 결정(README §3 #2, ADR 0002)으로 이 방식을 유지하고, 신규 필드·클래스 권한도 Profile 에 PL 이 직접 준다. 작업 목록은 §5.

## 1. OWD (조직 전체 기본값)

이 영역은 OWD 를 바꾸지 않는다. 값은 `docs/org/overview.md` (운영 Org 조회 2026-12-08)와 로컬 `sharingModel` 기준.

| 객체                  | 내부                       | 외부              | Grant Access Using Hierarchies | 변경 여부 | 근거                                                                                   | 출처 REQ                              | 상태 |
| --------------------- | -------------------------- | ----------------- | ------------------------------ | --------- | -------------------------------------------------------------------------------------- | ------------------------------------- | ---- |
| `Opportunity`         | Public Read/Write          | Private           | 기존                           | 기존      |                                                                                        | REQ-SAL-010, REQ-SAL-011, REQ-SAL-012 | 설계 |
| `OpportunityLineItem` | Controlled by Parent       | —                 | —                              | 기존      | `Opportunity` 따름                                                                     | REQ-SAL-011                           | 잠정 |
| `Quote`               | Public Read/Write          | Private           | 기존                           | 기존      | 과거 댓글 조회(`WITH USER_MODE`)가 전체 거래처를 조회해도 결과가 공유 범위로 줄지 않음 | REQ-SAL-009                           | 설계 |
| `QuoteLineItem`       | Controlled by Parent       | —                 | —                              | 기존      | `Quote` 따름                                                                           | REQ-SAL-002, REQ-SAL-003              | 설계 |
| `Package__c`          | Public Read/Write          | Private           | 기존                           | 기존      |                                                                                        | REQ-SAL-010, REQ-SAL-012              | 설계 |
| `OrderProduct__c`     | Public Read/Write          | Private           | 기존                           | 기존      |                                                                                        | REQ-SAL-011                           | 잠정 |
| `Case`                | Public Read/Write/Transfer | Private           | 기존                           | 기존      |                                                                                        | REQ-SVC-001                           | 설계 |
| `Asset`               | Public Read/Write          | Public Read/Write | 기존                           | 기존      |                                                                                        | REQ-SVC-002                           | 설계 |

> Public Read/Write OWD 는 CLVS 표준의 예외 대상이지만 기존 운영 설정이다. 예외 기록은 `.claude/rules/security.md` "CLVS 표준의 예외" 에서 PL 이 정한다 (이 영역 범위 밖).

## 2. Role 계층 (변경분만)

변경 없음.

## 3. Permission Set · Permission Set Group

이 영역은 Permission Set·PSG 를 새로 만들지 않는다. 신규 필드·클래스 권한은 기존 영업 Profile 에 직접 준다 (README §3 #2 결정, ADR 0002). v0.1 초안의 기능 PS 후보 4개는 폐기했다.

| API Name                    | Label               | 대상 사용자     | 포함 Permission Set (PSG만) | 시스템 권한·Custom Permission                                         | 출처 REQ                 | 상태                       |
| --------------------------- | ------------------- | --------------- | --------------------------- | --------------------------------------------------------------------- | ------------------------ | -------------------------- |
| `PS_QuoteStandardCost`      | 견적 표준원가       | —               |                             | —                                                                     | REQ-SAL-002              | 폐기 (Profile 방식, §3 #2) |
| `PS_PastApprovalComment`    | 과거 승인 댓글 조회 | —               |                             | —                                                                     | REQ-SAL-009              | 폐기 (Profile 방식, §3 #2) |
| `PS_QuoteRevisionSync`      | 견적 리비전 동기화  | —               |                             | —                                                                     | REQ-SAL-011              | 폐기 (Profile 방식, §3 #2) |
| `PS_PackageOEMConversion`   | 패키지 OEM 전환     | —               |                             | —                                                                     | REQ-SAL-012              | 폐기 (Profile 방식, §3 #2) |
| `API_Permission_Set` (기존) | (설명 없음)         | ERP 연동 사용자 |                             | 기존 — 변경 없음 (ModifyAllData·ModifyMetadata 보안 점검 지적은 별건) | REQ-SAL-011 (IF-ERP-004) | 설계                       |

## 4. Profile 권한 대상

객체 권한(CRUD)은 바꾸지 않는다. 이 영역에서 PL 이 Profile 에 추가하는 것은 신규 필드 FLS(§5)와 신규 Apex 클래스 접근(§5.2)뿐이다.

| Profile (운영 Org 이름)                   | 활성 사용자 (2026-12-08) | 대상              | 비고                                                                                               |
| ----------------------------------------- | ------------------------ | ----------------- | -------------------------------------------------------------------------------------------------- |
| `FKSM 사용자`                             | 44                       | 영업사원          |                                                                                                    |
| `FKSM 사용자(팀장)`                       | 6                        | 영업팀장          |                                                                                                    |
| `FKSM 사용자(부서장/본부장)`              | 2                        | 부서장·본부장     |                                                                                                    |
| `FKSM 사용자(대표)`                       | 1                        | 대표              |                                                                                                    |
| `FKSM 사용자(팀장/부서장)`                | 0                        | —                 | 사용자 없음. 같은 권한으로 맞출지 PL 판단                                                          |
| `시스템 관리자`                           | 4                        | 관리자·배포 담당  | 신규 필드는 Metadata API 배포만으로는 어떤 Profile 에도 보이지 않는다                              |
| ERP 연동 사용자의 Profile (이름 Org 확인) | 1                        | `IF-ERP-004` 수신 | `Ctr_UpdateOrderProduct`(API 64.0)는 system mode 라 FLS 없이도 저장된다. 조회·점검용으로 읽기 권장 |

> 영업 Profile 4종 = 위 4개 (활성 53명). 출처: `docs/security/2026-12-08_fksm-harness-prod.md`.

## 5. Profile 작업 목록 (PL 직접 수행)

PL 이 Setup 에서 직접 설정한다. Claude 는 Profile 메타데이터를 만들거나 고치지 않는다 (CLAUDE.md "하지 말 것"). 필드·클래스가 배포된 **뒤에** Org 마다(dev → qa → uat → 운영) 같은 설정을 한다. 운영 반영 때는 릴리스 이력서의 "배포 후 수동 작업" 에 이 표를 옮긴다 (`/clvs-salesforce:release-note`).

### 5.1 필드 권한 (FLS)

"편집" 은 사용자 작업 중 실행되는 코드가 그 필드를 쓰는 경우다. 기능 설계에서 그 처리를 system mode 로 정하면 읽기로 낮춘다 (§7).

| #   | 객체.필드                                    | 영업 Profile 4종 | 시스템 관리자 | 연동 사용자 | 근거                                                                                                            | 배포 시점 | 출처 REQ    | 상태 |
| --- | -------------------------------------------- | ---------------- | ------------- | ----------- | --------------------------------------------------------------------------------------------------------------- | --------- | ----------- | ---- |
| 1   | `QuoteLineItem.Std_Dir_Cost__c`              | 읽기·편집        | 읽기·편집     | —           | 원문 "견적제품을 다루는 사용자 전체 읽기·편집". 저장은 `Ctr_CreateQuote`(API 64.0)                              | 1차       | REQ-SAL-002 | 설계 |
| 2   | `QuoteLineItem.Std_Product_Cost__c`          | 읽기·편집        | 읽기·편집     | —           | 위와 같음                                                                                                       | 1차       | REQ-SAL-002 | 설계 |
| 3   | `QuoteLineItem.Std_Cost_Date__c`             | 읽기·편집        | 읽기·편집     | —           | 위와 같음                                                                                                       | 1차       | REQ-SAL-002 | 설계 |
| 4   | `QuoteLineItem.Opportunity_Line_Item__c`     | 읽기·편집        | 읽기·편집     | —           | 견적 동기화(`QuoteSyncService`, 신규 API 68.0)가 사용자 작업 중 설정                                            | 2차       | REQ-SAL-011 | 잠정 |
| 5   | `OpportunityLineItem.Is_Deleted__c`          | 읽기·편집        | 읽기·편집     | 읽기·편집   | 위와 같음. 관련 목록 필터 조건                                                                                  | 2차       | REQ-SAL-011 | 잠정 |
| 6   | `OpportunityLineItem.Deleted_Date__c`        | 읽기·편집        | 읽기·편집     | 읽기        | 위와 같음                                                                                                       | 2차       | REQ-SAL-011 | 잠정 |
| 7   | `OpportunityLineItem.Original_Unit_Price__c` | 읽기·편집        | 읽기·편집     | 읽기        | 위와 같음 (README §3 #3)                                                                                        | 2차       | REQ-SAL-011 | 잠정 |
| 8   | `OpportunityLineItem.Active_Order__c`        | 읽기             | 읽기·편집     | 읽기·편집   | ERP 수신(`TriggerHandler_OrderProduct`)이 설정                                                                  | 2차       | REQ-SAL-011 | 잠정 |
| 9   | `OrderProduct__c.Is_Deleted__c`              | 읽기             | 읽기·편집     | 읽기·편집   | ERP DELETE 수신이 설정                                                                                          | 2차       | REQ-SAL-011 | 잠정 |
| 10  | `Quote.F_Excel_Upload_Blocked__c`            | 읽기             | 읽기          | —           | Formula. Dynamic Actions 조건이라 화면 사용자가 읽을 수 있어야 버튼 조건이 맞게 동작                            | 2차       | REQ-SAL-011 | 잠정 |
| 11  | `Package__c.Source_Package__c`               | 읽기·편집        | 읽기·편집     | —           | OEM 전환(`Ctr_ConvertPackageToOEM`, 신규 API 68.0)이 사용자 작업 중 설정                                        | 2차       | REQ-SAL-012 | 잠정 |
| 12  | `Asset.F_Account_BoM__c`                     | 읽기             | 읽기          | —           | Formula. Case 를 만드는 사용자가 picker 에서 봄                                                                 | 1차       | REQ-SVC-002 | 설계 |
| 13  | `Case.Approval_Step_Action_Dt__c`            | 없음             | 읽기          | —           | 승인 프로세스 필드 업데이트가 쓰고 Trigger 가 읽는다(둘 다 시스템 처리라 사용자 FLS 불필요). 관리자 점검용 읽기 | 1차       | REQ-SVC-001 | 설계 |

### 5.2 Apex 클래스 접근

화면(LWC)이 직접 부르는 신규 클래스만 적는다. 내부에서만 부르는 `QuoteSyncService`·`Que_CopyQuoteFiles` 는 Profile 접근이 필요 없다.

| #   | Apex 클래스               | 대상 Profile                                                                                                                                                    | 근거                | 배포 시점 | 출처 REQ    | 상태 |
| --- | ------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------- | --------- | ----------- | ---- |
| 1   | `Lwc_PastApprovalComment` | 승인 화면을 여는 Profile — 최소 `FKSM 사용자(팀장)`·`(부서장/본부장)`·`(대표)`, 승인 완료 화면을 영업사원도 보면 `FKSM 사용자` 포함 (PL 판단) + `시스템 관리자` | 과거 댓글 조회 버튼 | 1차       | REQ-SAL-009 | 설계 |
| 2   | `Ctr_ConvertPackageToOEM` | OEM 전환을 실행하는 Profile (PL 판단) + `시스템 관리자`                                                                                                         | OEM 전환 버튼       | 2차       | REQ-SAL-012 | 잠정 |

### 5.3 그 밖에 확인할 것

- 승인 완료 Lightning Page(README §3 #5)를 retrieve 할 때 Profile 별 페이지 할당이 있는지 본다. 새 페이지를 만들지 않으므로 할당 변경은 없다.
- `Opportunity.CloseType__c` 새 값의 `First_Fit` Record Type 할당은 메타데이터 배포로 한다 (Profile 작업 아님).
- 이 표의 설정을 Org 에서 retrieve 해 Profile 메타데이터로 커밋하려면 PL 이 직접 한다 (Claude 는 Profile 파일을 고치지 않는다).

## 6. Sharing Rule · Team · 수동 공유

변경 없음.

## 7. System mode 사용 범위

이 영역에서 수정하는 기존 클래스는 모두 API 61.0~66.0 이다 (API 67.0 미만 — 기존 실행 방식 유지, apiVersion 상향은 기능 변경과 다른 커밋). 신규 클래스는 API 68.0 user mode 가 기본이다.

| 클래스·처리                                                         | 방식                    | 사유                                                                                                                                                                         | 출처 REQ                 | 상태 |
| ------------------------------------------------------------------- | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------ | ---- |
| `Lwc_PastApprovalComment`                                           | 없음 (`WITH USER_MODE`) | 사용자 공유 범위 그대로 조회. Quote OWD Public Read/Write 라 영향 적음. 일반 사용자 권한으로 `ProcessInstanceStep` 조회 가능 여부는 기능 설계에서 확인 (REQ-SVC-001 과 같이) | REQ-SAL-009              | 설계 |
| `QuoteSyncService`, `Ctr_ConvertPackageToOEM`, `Que_CopyQuoteFiles` | 기능 설계에서 정함      | 사용자에게 읽기만 주는 필드(삭제 플래그·연결 필드)를 서비스가 쓰려면 system mode 가 필요할 수 있다. describe 동적 복제는 FLS 없는 필드를 만나면 user mode 에서 실패          | REQ-SAL-011, REQ-SAL-012 | 잠정 |
