# FKSM Salesforce 운영 매뉴얼

> 고객 운영팀용. 하네스 도입 전에 구축해 운영 중인 시스템(AS-IS)의 운영 절차를 모은다.
> 근거: AS-IS 산출물(`docs/as-is/`), ERP 인터페이스 정의서(`docs/design/interfaces/IF-ERP-001~018`), Org 현황(`docs/org/overview.md`), 권한·보안 점검(`docs/security/2026-12-08_fksm-harness-prod.md`). 개선요청 작업의 기준 설계·기능 설계(`docs/design/baseline/` 등)는 아직 운영에 반영되지 않아 이 문서에 넣지 않았다 — 개선요청이 운영에 반영되면 해당 절을 갱신한다.
> "확인 필요" 는 소스로 알 수 없어 운영 Org 화면이나 담당자 확인이 필요한 칸이다.

| 항목        | 내용                                                                                                                                   |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| 대상 Org    | FKSM 운영 (https://fksm.my.salesforce.com, Enterprise Edition, KOR6)                                                                   |
| 기준        | AS-IS 산출물 v0.1·v0.2 (운영 Org 소스 retrieve 2026-12-08, 커밋 `28db868`), 릴리스 태그 `release-2026-12-08` (git 도입 시점 운영 기준) |
| 작성 / 인수 | CLVS {작성자} / {고객 운영 담당}                                                                                                       |
| 버전        | v0.1 (2026-12-10) · Claude 초안 — PL 검토 필요                                                                                         |

## 1. 시스템 구성

### 1.1 주요 객체

전체 목록·필드는 [객체 정의서](../as-is/01_객체정의서.md), [필드 정의서](../as-is/02_필드정의서.md) 를 본다. 표준 객체 Label 변경: Account = "거래처", Case = "Repair/AS", Asset = "Seal List".

| 객체 (Label / API)                                  | 용도                                                             | 주요 자동화                                                             | 관련 업무 |
| --------------------------------------------------- | ---------------------------------------------------------------- | ----------------------------------------------------------------------- | --------- |
| 거래처 / `Account`                                  | 고객사. 대표거래처 코드(`Rep_Cust_Cd__c`) 관리                   | Trigger + Flow 3개, ERP 거래처 등록·수정 (IF-ERP-011·012)               | 영업      |
| 프로젝트 / `Project__c`                             | 영업 프로젝트                                                    | Trigger, ERP 프로젝트 등록·수정 (IF-ERP-013·014)                        | 영업      |
| 패키지 / `Package__c`                               | 프로젝트 하위 입찰 패키지                                        | Trigger (하위 기회 단계 연쇄 갱신), 일 배치 `Batch_PackageStatusUpdate` | 영업      |
| 기회 / `Opportunity`                                | 영업 기회 (Record Type First_Fit, UnitPrice_Contract, AM_Market) | Trigger 2개 (고객사 + dlrs 롤업)                                        | 영업      |
| 견적 / `Quote`, 견적제품 / `QuoteLineItem`          | 견적·견적 품목. 승인 프로세스 2개 활성                           | Trigger, ERP Forecast 전송 (IF-ERP-002·006), 승인                       | 영업      |
| 수주 / `OrderProduct__c`, 수주(마스터) / `Order`    | ERP 수주                                                         | Trigger, 수주등록 (IF-ERP-003), ERP 수신 (IF-ERP-004)                   | 영업·수주 |
| 목표 / `Target__c`, 실적 / `Performance__c`         | 영업 목표·실적                                                   | 배치 `Batch_Performance`·`Batch_PerformanceDelete`                      | 영업 관리 |
| Repair/AS / `Case`                                  | 수리·AS 접수                                                     | Trigger, ERP 전송·수신 (IF-ERP-005·008), 승인 프로세스 1개              | 서비스    |
| Repair/AS Remark / `Case_Remark__c`                 | Case 진행 메모 (ERP 공유)                                        | Trigger, ERP 전송·수신 (IF-ERP-007·009), 배치 `Batch_CaseRemarkDelete`  | 서비스    |
| Seal List / `Asset`                                 | 설치 Seal 목록                                                   | Trigger + Flow, ERP 수신 (IF-ERP-010)                                   | 서비스    |
| Action Item / `Action_Item__c`, 미팅 / `Meeting__c` | 후속 조치, 미팅 관리                                             | Trigger (담당자 알림)                                                   | 활동      |
| 잠재고객 / `Lead`                                   | 리멤버 명함 연동 Lead                                            | `zz_Clvs_RE_Trigger_Lead` (CLVS Remember)                               | 영업      |
| Log / `Log__c`                                      | 연동·배치 처리 기록                                              | (§3)                                                                    | 운영      |

### 1.2 자동화 요약

상세 처리 순서는 [자동화 정의서](../as-is/03_자동화정의서.md) §1·§2 를 본다.

| 객체                    | 진입점                            | 이름                                                                                                                      | 비고                                   |
| ----------------------- | --------------------------------- | ------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| Account                 | Trigger + Record-Triggered Flow 3 | `Tri_Account`, `Account_BeforeSave_RepCust_chk`, `Account_AfterSave_RepCust_chk`, `RepCust_SealList_Update`               | Trigger·Flow 혼재                      |
| Opportunity             | Trigger 2                         | `Tri_Opportunity`, `dlrs_OpportunityTrigger` (패키지)                                                                     | 두 Trigger 간 실행 순서 보장 없음      |
| Asset (Seal List)       | Trigger + Record-Triggered Flow 1 | `Tri_SealList`, `SealList_RepCustNm_Update`                                                                               | Trigger·Flow 혼재                      |
| Task                    | Trigger + Record-Triggered Flow 1 | `Tri_TaskTrigger`, `Task`                                                                                                 | 활동목적·목적상세 필수 검증은 Flow     |
| Case                    | Trigger                           | `Tri_Case`                                                                                                                | ERP 동기화                             |
| Case_Remark__c          | Trigger                           | `Tri_CaseRemark`                                                                                                          | ERP 동기화                             |
| Quote / QuoteLineItem   | Trigger                           | `Tri_Quote`, `Tri_QuoteLineItem`                                                                                          | 견적 채번·Record Type 결정, ERP 동기화 |
| Project__c / Package__c | Trigger                           | `Tri_Project`, `Tri_Package`                                                                                              | ERP 동기화 (Project)                   |
| 그 밖                   | Trigger                           | `Tri_EventTrigger`, `Tri_Product`, `Tri_ContentDocument`, `Tri_ActionItem`, `Tri_OrderProduct`, `zz_Clvs_RE_Trigger_Lead` |                                        |

- Workflow Rule·Process Builder 는 없다. Scheduled Flow 는 없다.
- 승인 프로세스: 활성 3개 (`Case_ApprovalProcess4`, `AM_ApprovalProcess`, `FirstFit_ApprovalProcess`), 비활성 4개. 승인자는 제출자의 관리자(사용자 `관리자` 필드) 계층을 따른다 — 사용자의 관리자가 비어 있으면 승인 제출이 막힐 수 있으니 사용자 추가·조직 변경 때 함께 맞춘다. 결재 시작 단계는 사용자 필드 `F_ApprovalStartStep__c` 로 정해진다 ([자동화 정의서](../as-is/03_자동화정의서.md) §3).

## 2. 사용자 · 권한 관리

이 Org 는 **Profile 로 권한을 준다** (권한 집합 그룹 없음 — ADR [0002](../decisions/0002-profile-based-permissions.md)). 영업 사용자는 아래 Profile 중 직무에 맞는 것을 고르고, 필요한 경우에만 고객사 권한 집합을 더한다.

| 작업            | 화면 경로 (설정)                          | 절차                                                                                                                     | 주의                                                                                                  |
| --------------- | ----------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------- |
| 사용자 추가     | 설정 → 사용자 → 사용자 → 새 사용자        | 1) 라이선스 Salesforce, Profile (§2.1) 선택 2) 역할(Role), 관리자 필드, 결재 시작 단계 입력 3) MFA 권한 집합 할당 (§2.2) | 라이선스 잔여 확인. 관리자 필드가 비면 승인 제출이 막힌다                                             |
| 사용자 비활성화 | 설정 → 사용자 → 사용자 → 편집 → 활성 해제 | 소유 레코드·Action Item 담당·승인 대기 건 이관 여부 확인 → 다른 사용자의 관리자로 지정돼 있는지 확인                     | **연동 사용자(Profile `Minimum Access - API Only Integrations`)는 비활성화 금지** — ERP 수신이 멈춘다 |
| 직무 변경       | 설정 → 사용자 → 사용자 → 편집             | Profile 변경 → 권한 집합 추가·제거 (§2.2)                                                                                | 결재 단계(`F_ApprovalStartStep__c`)·관리자 필드도 함께 변경                                           |
| 비밀번호 재설정 | 설정 → 사용자 → 사용자 → 비밀번호 재설정  |                                                                                                                          |                                                                                                       |

### 2.1 직무별 Profile

활성 사용자 수는 2026-12-08 점검 기준.

| 직무            | Profile                                  | 활성 사용자 | 비고                                                                    |
| --------------- | ---------------------------------------- | ----------- | ----------------------------------------------------------------------- |
| 영업사원        | `FKSM 사용자`                            | 44          |                                                                         |
| 팀장            | `FKSM 사용자(팀장)`                      | 6           |                                                                         |
| 부서장 / 본부장 | `FKSM 사용자(부서장/본부장)`             | 2           |                                                                         |
| 대표            | `FKSM 사용자(대표)`                      | 1           |                                                                         |
| 시스템 관리자   | `시스템 관리자`                          | 4           |                                                                         |
| ERP 연동        | `Minimum Access - API Only Integrations` | 1           | 권한 집합 `API_Permission_Set` 할당 (§2.2). 일반 사용자에게 쓰지 않는다 |
| Chatter 사용자  | `Chatter Free User`                      | 9           |                                                                         |

- 영업 Profile 4종은 일부 객체에 "모든 데이터 수정(Modify All)" 권한이 있어 다른 사람의 기회·연락처 등을 수정·삭제할 수 있다. 정리 계획은 권한·보안 점검 조치 #2 를 따른다.

### 2.2 고객사 권한 집합

| 권한 집합                                                     | 용도                      | 할당 기준 (2026-12-08 할당 수)    |
| ------------------------------------------------------------- | ------------------------- | --------------------------------- |
| `MFA_PermissionSet`                                           | 다중 인증(MFA) 적용       | 일반 사용자 전원 (50)             |
| `Account_Owner_Modify`                                        | 거래처 소유자 변경 (팀장) | 확인 필요 — 고객 관리자 기준 (11) |
| `Seal_List_Delete_Permission`                                 | Seal List 삭제            | 확인 필요 (4)                     |
| `API_Permission_Set`                                          | ERP 연동 사용자 전용      | 연동 사용자 1명만 (1)             |
| `permset_Oppty_Del`, `Restrict_Activity_Access`, `Sales_User` | 미사용 (할당 0)           | 정리 여부 확인 필요               |

## 3. 시스템 로그 확인

CLVS Core 로그(`SystemLog__c`)는 설치하지 않았다. 고객사 로그 객체 `Log__c` 를 쓴다.

| 작업        | 방법                                                                                                                                                                                    |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 로그 화면   | Log 탭 (앱 Inside Sales·Sales Leader·Sales Operations·Success Manager 에 포함). 목록 보기: `Automation`(배치·Queueable·Trigger), `Inbound_API`, `Outbound_API`, `Outbound_API_Remember` |
| 레코드 유형 | `OutboundAPI` (Salesforce → ERP 호출), `InboundAPI` (ERP → Salesforce 호출), `Automation` (배치·자동화)                                                                                 |
| 상태        | `Status__c` = Success / In Progress / Error. 오류 내용은 `ErrorMessage__c`·`ExceptionMessage__c`, 호출 클래스 `ClassName__c`, 대상 `RelatedObject__c`·`RelatedRecordId__c`              |
| 오류 찾기   | 목록 보기에서 `Status__c` = Error, 생성일 기준으로 필터 (오류 전용 목록 보기는 없음 — 필요하면 운영 담당이 개인 목록 보기로 만든다)                                                     |
| 추적 순서   | 사용자 보고 시각·화면·레코드 → 같은 시각의 `Log__c` (`RelatedRecordId__c`) → `StatusCode__c`·`ErrorMessage__c` → 연동이면 §5 재처리, 그 밖은 CLVS 유지보수 문의                         |
| 보관 기간   | **정리 배치 없음** — 로그가 계속 쌓인다. 보관 기간·정리 방법은 확인 필요 (CLVS 유지보수와 협의)                                                                                         |

주의

- 목록 보기 `All` 은 이름과 달리 InboundAPI 레코드 유형만 보이도록 필터되어 있다. 전체를 보려면 목록 보기 필터를 확인한다.
- `Log__c` 에는 연동 요청·응답 본문(`RequestBody__c`·`ResponseBody__c`)이 그대로 저장된다. 고객 담당자명·연락처, ERP 인증 토큰과 인증 요청(IF-ERP-018)이 들어 있으므로 **Log 객체 조회 권한은 관리자·운영 담당으로 제한**하고 로그 내용을 메일 등으로 전달하지 않는다.
- 로그는 일반 저장(DML)이라 처리가 롤백되면 로그도 남지 않는다.

## 4. 배치 · 스케줄

실제 등록 여부·실행 시각·실행 사용자는 소스로 알 수 없다 — **설정 → 예약된 작업** 화면에서 확인해 아래 표의 "확인 필요" 를 채운다.

| 이름 (예약 클래스 → 배치)                                                | 주기                                    | 처리                                                              | 실행 사용자 | 실패 확인                                           | 재실행 (운영 담당자가 직접 실행)                                                                                               |
| ------------------------------------------------------------------------ | --------------------------------------- | ----------------------------------------------------------------- | ----------- | --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `Sch_PackageStatusUpdate` → `Batch_PackageStatusUpdate`                  | 매일 03:00 (코드 주석) — 등록 확인 필요 | 패키지 현황·수주성공 비율 갱신, 단계 불일치 시 패키지 소유자 알림 | 확인 필요   | 설정 → Apex 작업 / 예약된 작업, `Log__c` Automation | 개발자 콘솔 → 익명 실행: `Database.executeBatch(new Batch_PackageStatusUpdate(), 200);`                                        |
| `Sch_CaseRemarkDelete` → `Batch_CaseRemarkDelete`                        | 매 정시 (코드 주석) — 등록 확인 필요    | Case 가 삭제되어 남은 Remark 삭제                                 | 확인 필요   | 같음                                                | `Database.executeBatch(new Batch_CaseRemarkDelete(), 200);`                                                                    |
| `Sch_Performance` → `Batch_Performance`                                  | 확인 필요                               | 최근 1일 수정된 수주로 실적 생성                                  | 확인 필요   | 같음                                                | `Database.executeBatch(new Batch_Performance(), 100);` — **최근 1일분만 처리**하므로 하루 넘게 실패했다면 CLVS 유지보수에 문의 |
| `Sch_PerformanceDelete` → `Batch_PerformanceDelete`                      | 확인 필요                               | 수주가 삭제된 실적 삭제                                           | 확인 필요   | 같음                                                | `Database.executeBatch(new Batch_PerformanceDelete(), 100);`                                                                   |
| `Sch_MinorProjectOpportunityScheduler` → `Batch_MinorProjectOpportunity` | 확인 필요                               | Minor 프로젝트의 마감일 지난 기회 자동 마감                       | 확인 필요   | 같음                                                | `Database.executeBatch(new Batch_MinorProjectOpportunity(), 100);`                                                             |
| `Scheduler_AccessToken` → `Ctr_GetAccessToken`                           | 확인 필요                               | ERP 인증 토큰 재발급 (IF-ERP-018)                                 | 확인 필요   | `Log__c` OutboundAPI                                | §5.1                                                                                                                           |
| `zz_Clvs_RE_Schedule_Execute` (Remember Job Schedule)                    | 리멤버 설정 화면에서 지정 — 확인 필요   | 리멤버 명함 → Lead/Contact (CLVS Remember)                        | 확인 필요   | `Log__c` 목록 보기 `Outbound_API_Remember`          | CLVS_Remember 앱 → RE_Setup 화면                                                                                               |
| `Batch_RepCustSealCount`                                                 | 수동 (필요할 때만)                      | 대표거래처 Seal 카운트 5개 일괄 재집계                            | 실행자      | Apex 작업                                           | `Database.executeBatch(new Batch_RepCustSealCount(), 200);`                                                                    |

- 예약 작업이 사라졌을 때(실행 사용자 비활성화 등) 다시 등록하는 문장 예: `System.schedule('Sch_PackageStatusUpdate', '0 0 3 * * ?', new Sch_PackageStatusUpdate());` — 다른 작업의 cron 값은 예약된 작업 화면에서 확인한 값을 쓴다. 실행 사용자는 퇴사·비활성화되지 않을 운영 계정으로 한다.
- 익명 Apex 는 운영 Org 데이터를 바로 바꾼다. 운영 담당자가 직접 실행하고, 실행 일시·문장을 기록한다.
- `Batch_MigrateQuoteFiles` 는 일회성 이관용(파일 삭제 포함)이다. 실행하지 않는다.

## 5. 연동

상대 시스템: FKSM ERP 중계서버 (`CRMIF.ksm.co.kr:8080`, http). 모든 호출 결과는 `Log__c` 에 남는다. 인터페이스별 상세는 `docs/design/interfaces/IF-ERP-<번호>.md` §7 을 본다.

| IF-ID          | 내용 (방향)               | 주기                                                  | 장애 확인                                  | 재처리                                                                                 | 상대 담당  |
| -------------- | ------------------------- | ----------------------------------------------------- | ------------------------------------------ | -------------------------------------------------------------------------------------- | ---------- |
| IF-ERP-001     | 단가 조회 (→ERP)          | 화면 요청                                             | 화면 오류 토스트, `Log__c`                 | 사용자가 다시 조회. 인증 오류면 한 번 더 누른다 (토큰 자동 재발급)                     | {ERP 담당} |
| IF-ERP-002     | 견적 Forecast 전송 (→ERP) | 기회 단계 네고/수주검토 전환, 견적제품 변경           | `Log__c`, 견적제품 `Is_ERP_Synced__c`      | 수동 재전송 기능 없음 — 견적제품을 다시 저장하거나 기회 단계를 다시 바꾼다 (확인 필요) | {ERP 담당} |
| IF-ERP-003     | 수주 등록 (→ERP)          | 화면 `수주등록`                                       | 화면 오류, `Log__c`                        | 사용자가 `수주등록` 을 다시 실행                                                       | {ERP 담당} |
| IF-ERP-004     | 수주품목 수신 (ERP→)      | ERP 호출                                              | `Log__c` Inbound                           | Salesforce 쪽 기능 없음 — ERP 재전송 (절차 확인 필요)                                  | {ERP 담당} |
| IF-ERP-005     | Repair/AS 전송 (→ERP)     | Case 생성·수정·삭제                                   | Case `syncStatus__c` = 연동 실패, `Log__c` | Case 화면 Quick Action `재연동` (1건). 삭제 실패 시 Case 가 복원되고 소유자에게 알림   | {ERP 담당} |
| IF-ERP-006     | 견적제품 삭제 전송 (→ERP) | 연동된 견적제품 삭제                                  | 복원 알림, `Log__c`                        | 복원된 견적제품을 다시 삭제                                                            | {ERP 담당} |
| IF-ERP-007     | Case Remark 전송 (→ERP)   | Remark 생성·수정·삭제                                 | Remark `syncStatus__c`, `Log__c`           | Remark 를 다시 저장 (확인 필요). 삭제 실패 시 복원·알림                                | {ERP 담당} |
| IF-ERP-008     | Repair/AS 수신 (ERP→)     | ERP 호출                                              | `Log__c` Inbound                           | ERP 재전송                                                                             | {ERP 담당} |
| IF-ERP-009     | Case Remark 수신 (ERP→)   | ERP 호출                                              | `Log__c` Inbound                           | ERP 재전송                                                                             | {ERP 담당} |
| IF-ERP-010     | Seal List 수신 (ERP→)     | ERP 호출                                              | `Log__c` Inbound (목록 보기 `Inbound_API`) | ERP 재전송                                                                             | {ERP 담당} |
| IF-ERP-011     | 거래처 등록 (→ERP)        | 거래처 생성                                           | `Log__c`, 거래처 `Cust_Cd__c` 비어 있음    | 수동 재전송 없음 — 처리 방법 확인 필요 (CLVS 유지보수 문의)                            | {ERP 담당} |
| IF-ERP-012     | 거래처 수정 (→ERP)        | 거래처 수정                                           | `Log__c`                                   | 거래처를 다시 저장                                                                     | {ERP 담당} |
| IF-ERP-013     | 프로젝트 등록 (→ERP)      | 프로젝트 생성                                         | `Log__c`, `Project_Cd__c` 비어 있음        | 프로젝트를 다시 저장 (수정 인터페이스로 재전송)                                        | {ERP 담당} |
| IF-ERP-014     | 프로젝트 수정 (→ERP)      | 프로젝트 수정                                         | `Log__c`                                   | 프로젝트를 다시 저장                                                                   | {ERP 담당} |
| IF-ERP-015·016 | 품목 검색·검증 (→ERP)     | 화면 요청                                             | 화면 오류, `Log__c`                        | 다시 조회                                                                              | {ERP 담당} |
| IF-ERP-017     | 수리 이력 조회 (→ERP)     | Case 화면 요청                                        | 화면 오류, `Log__c`                        | 다시 조회                                                                              | {ERP 담당} |
| IF-ERP-018     | 인증 토큰 발급 (→ERP)     | `Scheduler_AccessToken` (주기 확인 필요), 401 응답 시 | `Log__c`                                   | §5.1                                                                                   | {ERP 담당} |

### 5.1 ERP 연결 설정과 장애 시 확인 순서

1. 여러 인터페이스가 동시에 실패하면 먼저 ERP 중계서버 상태를 ERP 담당에게 확인한다.
2. 401(인증 오류)이 반복되면 토큰 발급(IF-ERP-018) 로그를 본다. 발급 실패면 `FKSM_API_KEY__c` 의 인증 값이 ERP 와 맞는지 ERP 담당과 확인한다 (값은 문서·메일에 적지 않는다).
3. 연결 설정 위치: 설정 → 사용자 정의 설정 → `FKSM_API_KEY__c`(엔드포인트·인증 값), `FKSM_ACCESS_TOKEN__c`(토큰), 설정 → 원격 사이트 설정 → `FKSM_Auth_Test`. 일부 인터페이스(IF-ERP-002·003·006)는 주소가 코드에 고정되어 있어, **ERP 주소가 바뀌면 코드 배포가 필요**하다.
4. Sandbox 를 새로 고친(Refresh) 뒤에는 위 사용자 정의 설정 값과 `Scheduler_AccessToken` 예약을 다시 설정한다 (IF-ERP-018 §9).

- 인증 갱신: Named Credential 은 쓰지 않는다 (ADR [0004](../decisions/0004-erp-integration-auth-keep.md)). 토큰 만료 시각은 Salesforce 가 관리하지 않고 401 응답 때 재발급한다. ERP 인증 값(client secret) 교체 주기는 확인 필요.
- 리멤버(명함) 연동은 CLVS Remember 패키지 영역이다 — CLVS_Remember 앱의 설정 화면과 `Outbound_API_Remember` 로그로 확인한다.

## 6. 배포 · 롤백

- 변경 반영 절차: 요청(문의 → REQ·CR·DEF) → 개발 Sandbox → QA → UAT 검수 → 운영 배포 ([git-workflow](../git-workflow.md), [배포 변경 이력](../release/README.md)).
- 운영 배포는 검증(validate) → 승인 → Quick Deploy 순서로 배포 담당자가 한다. 배포 이력은 `docs/release/README.md` 표에 남는다.
- 롤백: 직전 릴리스 태그(현재 `release-2026-12-08`, git 도입 시점의 운영 상태) 기준 재배포. 데이터 변경은 각 변경 이력서의 롤백 절을 따른다.
- 운영 Org 에서 설정을 직접 바꾸면 다음 배포 때 덮어쓸 수 있다. 직접 바꾼 내용은 CLVS 유지보수에 알린다.

## 7. 정기 작업

| 주기                    | 작업                                                                                 | 담당                        |
| ----------------------- | ------------------------------------------------------------------------------------ | --------------------------- |
| 매일 (업무 시작)        | `Log__c` Error 건 확인, 연동 실패(`syncStatus__c` = 연동 실패) Case·Remark 확인      | {고객 운영 담당}            |
| 주 1회                  | 설정 → 예약된 작업: §4 작업이 모두 등록·대기 상태인지 확인                           | {고객 운영 담당}            |
| 정기 릴리스 전 (연 3회) | 정기 점검 (`/clvs-salesforce:handover 점검`) — API 버전, 스케줄, 실패 작업, 라이선스 | CLVS 유지보수               |
| 분기                    | 권한 점검 (`/clvs-salesforce:security-audit`), 퇴사자·미사용 계정 정리               | CLVS 유지보수 · 고객 관리자 |
| 분기                    | `Log__c` 건수 확인 (정리 배치 없음 — §3)                                             | {고객 운영 담당}            |
| 연 1회                  | ERP 인증 값 교체 여부, 라이선스 갱신, Sandbox refresh                                | {고객 관리자}               |

## 8. 연락 체계

| 구분          | 이름 | 연락처 | 범위                               |
| ------------- | ---- | ------ | ---------------------------------- |
| 고객 운영     |      |        | 사용자·권한 관리, 1차 확인         |
| CLVS 유지보수 |      |        | 문의·장애 대응, 변경 요청          |
| 연동 상대     |      |        | FKSM ERP 중계서버 (IF-ERP-001~018) |

## 9. 변경 이력

| 버전 | 일자       | 내용                                                              | 작성   |
| ---- | ---------- | ----------------------------------------------------------------- | ------ |
| v0.1 | 2026-12-10 | 최초 작성 — AS-IS 산출물 기준 (개선요청 기준 설계·기능 설계 제외) | Claude |
