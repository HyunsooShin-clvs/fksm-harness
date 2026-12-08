# Org 현황 — FKSM

> `/clvs-salesforce:org-onboard --target-org <alias>` 로 초안을 만들고 사람이 검토한다. 기준 Org: fksm-harness-prod (운영, 읽기 전용 조회), 조사일: 2026-12-08

## 기본 정보

| 항목                       | 값                                                                                |
| -------------------------- | --------------------------------------------------------------------------------- |
| Org 이름 / Org ID          | FKSM / 00DdJ000002WeIv                                                            |
| Edition (OrganizationType) | Enterprise Edition (IsSandbox = false)                                            |
| Instance                   | KOR6 (https://fksm.my.salesforce.com)                                             |
| 기본 언어 / 시간대         | ko / Asia/Seoul (Locale ko_KR)                                                    |
| 사용 Cloud                 | Sales Cloud (Lead·Opportunity·Quote), Service Cloud (Case 를 "Repair/AS" 로 사용) |
| 활성 사용자 (Standard)     | 60                                                                                |
| UI 테마 (SLDS)             | 확인 필요 · 고객사 커스텀 테마 확인 필요                                          |
| Dark mode                  | 확인 필요                                                                         |

- UI 테마·Dark mode 는 Setup 의 테마 및 브랜딩 화면에서 사람이 확인한다. CLVS 화면 기준은 SLDS 2 이고, 커스텀 LWC 는 SLDS 2 hook(+ SLDS 1 fallback)으로 만들어 두 테마에서 맞게 보인다. SLDS 1 Org 는 화면 시안(SLDS 2 Cosmos)과 운영 화면의 모서리·색이 다르게 보인다.

## 설치 패키지

| 패키지                                   | Namespace       | 버전      | 용도                                                      |
| ---------------------------------------- | --------------- | --------- | --------------------------------------------------------- |
| Declarative Lookup Rollup Summaries Tool | dlrs            | 2.23.0.12 | 롤업 요약 (Opportunity 에 `dlrs_OpportunityTrigger` 사용) |
| Time Warp                                | bmpyrckt        | 1.15.0.1  | 레코드 타임라인 표시                                      |
| CLVS Remember                            | (없음)          | 1.10.0.1  | 리멤버 명함 연동 (`zz_Clvs_RE_*` 클래스, Lead Trigger)    |
| Dn_HandsOnPackage                        | (없음)          | 2.2.0.1   | 확인 필요                                                 |
| Sales Insights                           | OIQ             | 1.0.0.1   | Salesforce 기본                                           |
| Salesforce Mobile Apps                   | sf_chttr_apps   | 1.26.0.1  | Salesforce 기본                                           |
| Salesforce Standard Data Model           | ssot            | 1.132.0.1 | Salesforce 기본 (Data Cloud 데이터 모델)                  |
| CDPAdvertising                           | cdpactvstrgptnr | 3.34.0.1  | Salesforce 기본 (Data Cloud)                              |
| GS_Sales_Reports_Dashboards              | (없음)          | 1.0.0.1   | 기본 보고서·대시보드                                      |
| Salesforce.com CRM Dashboards            | (없음)          | 1.0.0.1   | 기본 대시보드                                             |

## Custom Object

고객사 객체 22개 (패키지 객체 제외):

| 구분          | 객체                                                                                                                                                                                    |
| ------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 영업·프로젝트 | Project__c, Project_Status__c, Project_Keyman__c, Package__c, OpportunityLineDetail__c, QuoteLineDetail__c, OrderProduct__c, Target__c, Performance__c, Market_Share__c, MarketTrend__c |
| 활동·서비스   | Action_Item__c, Meeting__c, MeetingAttendee__c, Case_Remark__c, Report__c, FileUpload__c                                                                                                |
| 연동·설정     | FKSM_ACCESS_TOKEN__c, FKSM_API_KEY__c, RememberAccessInfo__c, In_App_Checklist_Settings__c, Company_Info__mdt                                                                           |
| 로그          | Log__c (Record Type: InboundAPI, Automation, OutboundAPI)                                                                                                                               |

- 표준 객체 Label 변경: Account = "거래처", Case = "Repair/AS", Asset = "Seal List".

## 주요 객체와 자동화

| 객체              | 유형(표준/커스텀) | Record Type                              | Trigger                                  | 활성 Record-Triggered Flow                                                             | 비고                                                     |
| ----------------- | ----------------- | ---------------------------------------- | ---------------------------------------- | -------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| Account (거래처)  | 표준              | 없음                                     | Tri_Account                              | Account_BeforeSave_RepCust_chk, Account_AfterSave_RepCust_chk, RepCust_SealList_Update | **혼재**. 필드 116 (커스텀 69), 필수 커스텀 필드 10개    |
| Opportunity       | 표준              | First_Fit, UnitPrice_Contract, AM_Market | Tri_Opportunity, dlrs_OpportunityTrigger | -                                                                                      | **Trigger 2개** (진입점 둘). 필드 106 (커스텀 56)        |
| Asset (Seal List) | 표준              | 없음                                     | Tri_SealList                             | SealList_RepCustNm_Update                                                              | **혼재**. 필드 135 (커스텀 94), 필수: BoM__c, Company__c |
| Task              | 표준              | 없음                                     | Tri_TaskTrigger                          | Task                                                                                   | **혼재**                                                 |
| Case (Repair/AS)  | 표준              | 없음                                     | Tri_Case                                 | -                                                                                      | 필드 134 (커스텀 98). ERP 동기화 (Que_CaseErpSync)       |
| Quote             | 표준              | Quote_Req, NonQuote_Req, Common          | Tri_Quote                                | -                                                                                      | 필드 184 (커스텀 109). ERP 견적 동기화                   |
| QuoteLineItem     | 표준              | 없음                                     | Tri_QuoteLineItem                        | -                                                                                      | ERP 삭제 동기화                                          |
| Lead              | 표준              | 없음                                     | zz_Clvs_RE_Trigger_Lead                  | -                                                                                      | CLVS Remember 패키지 연동                                |
| Event             | 표준              | 없음                                     | Tri_EventTrigger                         | -                                                                                      |                                                          |
| Product2          | 표준              | 없음                                     | Tri_Product                              | -                                                                                      |                                                          |
| ContentDocument   | 표준              | 없음                                     | Tri_ContentDocument                      | -                                                                                      |                                                          |
| Project__c        | 커스텀            | 없음                                     | Tri_Project                              | -                                                                                      | 필드 84 (커스텀 71). ERP 등록·수정 연동                  |
| Package__c        | 커스텀            | 없음                                     | Tri_Package                              | -                                                                                      |                                                          |
| Action_Item__c    | 커스텀            | 없음                                     | Tri_ActionItem                           | -                                                                                      |                                                          |
| OrderProduct__c   | 커스텀            | 없음                                     | Tri_OrderProduct                         | -                                                                                      |                                                          |
| Case_Remark__c    | 커스텀            | 없음                                     | Tri_CaseRemark                           | -                                                                                      | ERP 동기화                                               |

- Trigger 와 Record-Triggered Flow 가 함께 있는 객체는 비고에 "혼재" 로 표시한다 (Salesforce 권장: 객체당 진입점 하나).
- 고객사 Trigger 17개 (전부 Active, 패키지 Trigger `dlrs` 1개 별도). 고객사 활성 Flow 16개: Record-Triggered 6, Screen Flow 7 (Action_Item_Create_Screen_Flow, Action_Item_Create_Screen_Flow_Event, DataTable_ActionItem, QR_Job, ReInfo_Contact, ReInfo_Lead, create_case_to_erp), Autolaunched 3 (Create_Event, Create_Task, ERP_private). 그 밖의 활성 Flow 59개는 Salesforce 기본 namespace(standard_approvals, runtime_appointmentbooking 등) 이다.
- Scheduled Flow 없음 (고객사). 배치: Batch_MinorProjectOpportunity, Batch_Performance, Batch_PerformanceDelete, Batch_PackageStatusUpdate, Batch_CaseRemarkDelete — 스케줄 등록 상태는 확인 필요.

## 연동

| 시스템                     | 방향                                                                                                | Named Credential | 유형(신규/Legacy)                            | 방식                          | 호출 API 버전 (Inbound) | 비고                                                                                                                          |
| -------------------------- | --------------------------------------------------------------------------------------------------- | ---------------- | -------------------------------------------- | ----------------------------- | ----------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| FKSM ERP (CRMIF.ksm.co.kr) | Outbound (거래처·프로젝트 등록/수정, 단가·품목 조회, 주문, 견적·Case·Case Remark 동기화, 수리 조회) | 없음             | - (Remote Site `FKSM_Auth_Test` + 토큰 객체) | REST (HttpRequest, Queueable) | -                       | 엔드포인트·토큰을 `FKSM_ACCESS_TOKEN__c`·`FKSM_API_KEY__c` 에서 읽음 (Ctr_GetAccessToken). Remote Site 가 **http** (비암호화) |
| FKSM ERP                   | Inbound (Case Remark 등, `Server_CaseRemark`)                                                       | -                | -                                            | Apex REST 추정                | 확인 필요               | 로그 Log__c InboundAPI                                                                                                        |
| 리멤버 (rememberapp.co.kr) | Outbound                                                                                            | 없음             | - (Remote Site `rememberApi`, `cardImage`)   | REST                          | -                       | CLVS Remember 패키지, `RememberAccessInfo__c`                                                                                 |

- Legacy Named Credential 은 deprecated — 전환 대상으로 표시한다.
- 외부 시스템이 Salesforce를 호출하는 경우 API 31.0–40.0(Summer '27 deprecated, Summer '28 retire)이나 SOAP `login()`(31.0–64.0, Summer '27 retire)을 쓰는지 확인한다.

## 공유 · 권한 모델

| 객체                                                                                           | OWD (내부 / 외부)                     | 주요 Sharing Rule |
| ---------------------------------------------------------------------------------------------- | ------------------------------------- | ----------------- |
| Account                                                                                        | Public Read/Write / Private           | 확인 필요         |
| Contact                                                                                        | Public Read/Write / Private           |                   |
| Lead                                                                                           | Public Read/Write/Transfer / Private  |                   |
| Opportunity                                                                                    | Public Read/Write / Private           |                   |
| Quote                                                                                          | Public Read/Write / Private           |                   |
| Case                                                                                           | Public Read/Write/Transfer / Private  |                   |
| Asset                                                                                          | Public Read/Write / Public Read/Write |                   |
| Project__c, Package__c, Action_Item__c, Case_Remark__c, OrderProduct__c, Meeting__c, Target__c | Public Read/Write / Private           |                   |
| Performance__c                                                                                 | Controlled by Parent                  |                   |

| 항목                                     | 값                                                           |
| ---------------------------------------- | ------------------------------------------------------------ |
| 사용 중인 Profile 수 / 커스텀 Profile 수 | 30 / 확인 필요                                               |
| Permission Set / Permission Set Group 수 | 8 (고객사, Profile 소유 제외) / 14                           |
| Role 수                                  | 18                                                           |
| 권한 부여 방식                           | 확인 필요 (Profile 30개 대비 PS 8개 → Profile 중심으로 보임) |

## 플랫폼 점검 (Salesforce 권장 사항 기준)

| 항목                                           | 현황                                                                                                           | 조치                                             |
| ---------------------------------------------- | -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| Apex 클래스 apiVersion 분포 (67.0 미만 / 이상) | 164 / 0 (58.0: 1, 60.0: 1, 61.0: 15, 64.0: 79, 65.0: 14, 66.0: 54). 테스트 클래스 81. Trigger 17개도 61.0~66.0 | 67.0 이상은 기본 user mode — 상향 시 권한 테스트 |
| `WITH SECURITY_ENFORCED` 사용 클래스 수        | 0                                                                                                              | API 67.0+ 사용 불가 → `WITH USER_MODE`           |
| 활성 Workflow Rule / Process Builder 수        | 0 / 0                                                                                                          | 2025-12-31 지원 종료 → Migrate to Flow           |
| Legacy Named Credential 수                     | 0 (Named Credential 자체가 없음. Remote Site 3개로 호출)                                                       | Named Credential + External Credential 로 전환   |
| Security Health Check 점수                     | 확인 필요                                                                                                      | Setup > Health Check                             |

조회 예시 (읽기 전용, 결과 건수만 기록):

```bash
sf data query -q "SELECT COUNT() FROM ApexClass WHERE NamespacePrefix = null AND ApiVersion < 67.0" --target-org <alias>
sf data query -q "SELECT ApiName, Label FROM FlowDefinitionView WHERE ProcessType = 'Workflow' AND IsActive = true" --target-org <alias> --json   # 활성 Process Builder
```

## 특이사항 · 위험 신호

- **자동화 진입점 혼재**: Account (Trigger 1 + Record-Triggered Flow 3), Asset/Seal List (Trigger 1 + Flow 1), Task (Trigger 1 + Flow 1). Opportunity 는 고객사 Trigger 와 dlrs Trigger 2개. 이 객체를 건드리는 REQ 는 실행 순서를 먼저 확인한다.
- **연동 인증**: Named Credential 없이 Remote Site + 커스텀 객체(`FKSM_ACCESS_TOKEN__c`, `FKSM_API_KEY__c`)에 토큰·키를 저장한다. ERP Remote Site 가 `http://` (TLS 없음), 이름이 `FKSM_Auth_Test` 이다. 신규 연동은 Named Credential + External Credential 로 하고 기존 전환은 ADR 대상.
- **API 버전**: 모든 Apex 가 67.0 미만. 프로젝트 sourceApiVersion(68.0)으로 새로 만드는 클래스는 user mode 기본이라 기존 클래스와 동작이 다르다. 기존 클래스 상향은 기능 변경과 분리한다.
- **기존 공통 프레임워크**:
  - Trigger: `TriggerHandler` (virtual 클래스, loopCount·bypass 구조 — kevinohara80 계열) + 객체별 `TriggerHandler_<Object>` 13개 / `EventTriggerHandler`, `TaskTriggerHandler`. Trigger 17개 중 고객사 Trigger 16개가 이 프레임워크로 보임 (Lead 는 Remember 패키지). **CLVS Core 와 같은 이름 (`TriggerHandler`)**.
  - 로그: `Log` 클래스 + `Log__c` 객체 (Record Type InboundAPI/OutboundAPI/Automation), 연동·배치 클래스 30여 개가 사용. CLVS Core 의 `Logger`/`SystemLog__c` 와 이름은 다르지만 같은 역할.
  - 테스트 데이터: `TestDataFactory`, `TestAPIMockFactory`. **CLVS Core 와 같은 이름 (`TestDataFactory`)**.
  - 그 밖의 Core 구성요소(`Logger`, `BusinessException`, `ControllerErrorHandler`, `FlowLogAction`, `SystemLog__c`, `Common_AL_LogError`, `ldsUtils`, Core Custom Label·Permission Set) 이름 충돌 없음. fflib·Nebula Logger 없음.
- 레거시 이름: `zz_Clvs_RE_*` (CLVS Remember 관련 비패키지 클래스), `Ctr_UpdateProjectQueueableV2` 등 버전 접미어 클래스가 있다.
