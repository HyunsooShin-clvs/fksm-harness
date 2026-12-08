# 권한 · 공유

> 기준 버전 v0.3 (개선요청 1차, 영역 SAL·SVC·INT). 권한은 CLVS 표준은 Permission Set / Permission Set Group 중심이고 Profile 에는 최소 권한만 둔다 (CLAUDE.md 플랫폼 기준). 이 프로젝트는 아래 예외를 따른다.
> 권한 주체가 원문에 없으면 `잠정` 으로 두고 `README.md` §3 `미결` 로 올린다.
> **이 프로젝트의 예외**: 현재 Org 는 영업 Profile 4종이 업무 객체 권한을 Profile 로 받는다 (`docs/security/2026-12-08_fksm-harness-prod.md`). PL 결정(README §3 #2, ADR 0002)으로 이 방식을 유지하고, 신규 필드·클래스 권한도 Profile 에 PL 이 직접 준다. 작업 목록은 §5.

## 1. OWD (조직 전체 기본값)

1차는 OWD 를 바꾸지 않는다. 값은 `docs/org/overview.md` (운영 Org 조회 2026-12-08)와 로컬 `sharingModel` 기준.

| 객체            | 내부                       | 외부              | Grant Access Using Hierarchies | 변경 여부 | 근거                                                                                   | 출처 REQ                 | 상태 |
| --------------- | -------------------------- | ----------------- | ------------------------------ | --------- | -------------------------------------------------------------------------------------- | ------------------------ | ---- |
| `Quote`         | Public Read/Write          | Private           | 기존                           | 기존      | 과거 댓글 조회(`WITH USER_MODE`)가 전체 거래처를 조회해도 결과가 공유 범위로 줄지 않음 | REQ-SAL-009              | 설계 |
| `QuoteLineItem` | Controlled by Parent       | —                 | —                              | 기존      | `Quote` 따름                                                                           | REQ-SAL-002, REQ-SAL-003 | 설계 |
| `Case`          | Public Read/Write/Transfer | Private           | 기존                           | 기존      |                                                                                        | REQ-SVC-001              | 설계 |
| `Asset`         | Public Read/Write          | Public Read/Write | 기존                           | 기존      |                                                                                        | REQ-SVC-002              | 설계 |

> Public Read/Write OWD 는 CLVS 표준의 예외 대상이지만 기존 운영 설정이다. 예외 기록은 `.claude/rules/security.md` "CLVS 표준의 예외" 에서 PL 이 정한다 (이 범위 밖).

## 2. Role 계층 (변경분만)

변경 없음.

## 3. Permission Set · Permission Set Group

1차는 Permission Set·PSG 를 새로 만들지 않는다. 신규 필드·클래스 권한은 기존 영업 Profile 에 직접 준다 (README §3 #2 결정, ADR 0002).

## 4. Profile 권한 대상

객체 권한(CRUD)은 바꾸지 않는다. 1차에서 PL 이 Profile 에 추가하는 것은 신규 필드 FLS(§5.1)와 신규 Apex 클래스 접근(§5.2)뿐이다.

| Profile (운영 Org 이름)      | 활성 사용자 (2026-12-08) | 대상             | 비고                                                                  |
| ---------------------------- | ------------------------ | ---------------- | --------------------------------------------------------------------- |
| `FKSM 사용자`                | 44                       | 영업사원         |                                                                       |
| `FKSM 사용자(팀장)`          | 6                        | 영업팀장         |                                                                       |
| `FKSM 사용자(부서장/본부장)` | 2                        | 부서장·본부장    |                                                                       |
| `FKSM 사용자(대표)`          | 1                        | 대표             |                                                                       |
| `FKSM 사용자(팀장/부서장)`   | 0                        | —                | 사용자 없음. 같은 권한으로 맞출지 PL 판단                             |
| `시스템 관리자`              | 4                        | 관리자·배포 담당 | 신규 필드는 Metadata API 배포만으로는 어떤 Profile 에도 보이지 않는다 |

> 영업 Profile 4종 = 위 4개 (활성 53명). 출처: `docs/security/2026-12-08_fksm-harness-prod.md`.

## 5. Profile 작업 목록 (PL 직접 수행)

PL 이 Setup 에서 직접 설정한다. Claude 는 Profile 메타데이터를 만들거나 고치지 않는다 (CLAUDE.md "하지 말 것"). 필드·클래스가 배포된 **뒤에** Org 마다(dev → qa → uat → 운영) 같은 설정을 한다. 운영 반영 때는 릴리스 이력서의 "배포 후 수동 작업" 에 이 표를 옮긴다 (`/clvs-salesforce:release-note`).

### 5.1 필드 권한 (FLS)

"편집" 은 사용자 작업 중 실행되는 코드가 그 필드를 쓰는 경우다.

| #   | 객체.필드                           | 영업 Profile 4종 | 시스템 관리자 | 근거                                                                                                            | 출처 REQ    | 상태 |
| --- | ----------------------------------- | ---------------- | ------------- | --------------------------------------------------------------------------------------------------------------- | ----------- | ---- |
| 1   | `QuoteLineItem.Std_Dir_Cost__c`     | 읽기·편집        | 읽기·편집     | 원문 "견적제품을 다루는 사용자 전체 읽기·편집". 저장은 `Ctr_CreateQuote`(API 64.0)                              | REQ-SAL-002 | 설계 |
| 2   | `QuoteLineItem.Std_Product_Cost__c` | 읽기·편집        | 읽기·편집     | 위와 같음                                                                                                       | REQ-SAL-002 | 설계 |
| 3   | `QuoteLineItem.Std_Cost_Date__c`    | 읽기·편집        | 읽기·편집     | 위와 같음                                                                                                       | REQ-SAL-002 | 설계 |
| 4   | `Asset.F_Account_BoM__c`            | 읽기             | 읽기          | Formula. Case 를 만드는 사용자가 picker 에서 봄                                                                 | REQ-SVC-002 | 설계 |
| 5   | `Case.Approval_Step_Action_Dt__c`   | 없음             | 읽기          | 승인 프로세스 필드 업데이트가 쓰고 Trigger 가 읽는다(둘 다 시스템 처리라 사용자 FLS 불필요). 관리자 점검용 읽기 | REQ-SVC-001 | 설계 |

### 5.2 Apex 클래스 접근

화면(LWC)이 직접 부르는 신규 클래스만 적는다.

| #   | Apex 클래스               | 대상 Profile                                                                                                                                                    | 근거                | 출처 REQ    | 상태 |
| --- | ------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------- | ----------- | ---- |
| 1   | `Lwc_PastApprovalComment` | 승인 화면을 여는 Profile — 최소 `FKSM 사용자(팀장)`·`(부서장/본부장)`·`(대표)`, 승인 완료 화면을 영업사원도 보면 `FKSM 사용자` 포함 (PL 판단) + `시스템 관리자` | 과거 댓글 조회 버튼 | REQ-SAL-009 | 설계 |

### 5.3 그 밖에 확인할 것

- 승인 완료 Lightning Page(README §3 #4)를 retrieve 할 때 Profile 별 페이지 할당이 있는지 본다. 새 페이지를 만들지 않으므로 할당 변경은 없다.
- 이 표의 설정을 Org 에서 retrieve 해 Profile 메타데이터로 커밋하려면 PL 이 직접 한다 (Claude 는 Profile 파일을 고치지 않는다).

## 6. Sharing Rule · Team · 수동 공유

변경 없음.

## 7. System mode 사용 범위

1차에서 수정하는 기존 클래스는 모두 API 61.0~66.0 이다 (API 67.0 미만 — 기존 실행 방식 유지, apiVersion 상향은 기능 변경과 다른 커밋). 신규 클래스는 API 68.0 user mode 가 기본이다.

| 클래스·처리                                    | 방식                    | 사유                                                                                                                                                                         | 출처 REQ    | 상태 |
| ---------------------------------------------- | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- | ---- |
| `Lwc_PastApprovalComment`                      | 없음 (`WITH USER_MODE`) | 사용자 공유 범위 그대로 조회. Quote OWD Public Read/Write 라 영향 적음. 일반 사용자 권한으로 `ProcessInstanceStep` 조회 가능 여부는 기능 설계에서 확인 (REQ-SVC-001 과 같이) | REQ-SAL-009 | 설계 |
| `TriggerHandler_Case.handleApprovalComments()` | 기존 system mode        | 기존 Handler(API 66.0) 안의 처리. 승인 Step·노드 조회는 사용자 권한과 무관하게 필요                                                                                          | REQ-SVC-001 | 설계 |
