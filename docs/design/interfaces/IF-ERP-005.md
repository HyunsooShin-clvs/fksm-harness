# IF-ERP-005 Repair/AS(Case) 전송 정의서

| 항목          | 내용                                                                                                                                   |
| ------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-005                                                                                                                             |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                                                            |
| 방향          | Outbound (Salesforce → ERP)                                                                                                            |
| 상대 시스템   | FKSM ERP (CRMIF.ksm.co.kr) (담당 확인 필요)                                                                                            |
| 방식          | REST (HttpRequest, JSON 단건)                                                                                                          |
| 실행          | 실시간(이벤트) — Case Trigger → Queueable (`Que_CaseErpSync`) / 화면 호출 — Case Quick Action `재연동` (Screen Flow → Invocable, 동기) |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                                            |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                                                              |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                                                             |

## 1. 개요

Repair/AS(Case) 를 생성·수정·삭제하면 ERP 고객불만(custclaim)으로 보낸다 (`CRMIFFlag` `C` 생성·수정 / `D` 삭제). 최초 전송 성공 시 ERP 가 돌려준 요청서번호(`RepairReqNo`)를 `Case.Repair_Req_No__c` 에 저장하고, 그때 이미 있던 Case Remark 를 IF-ERP-007 로 이어서 보낸다.

- `automation.md` §5 는 주기를 "최종 승인 시" 로 적었으나, 코드는 **Case insert 마다**, 그리고 **연동 대상 필드(약 50개) 중 하나라도 바뀐 update 마다** 전송한다. 승인 최종 액션(`Case_ApprovalProcess4` 의 Field Update `AsAssignYn2` 등)이 `AsAssignYn__c` 를 바꾸면 그 update 로도 전송된다 (Field Update 내용은 `Workflow:Case` 미retrieve 로 확인 필요).
- 1차 REQ-SVC-001 은 이 인터페이스를 바꾸지 않는다 (영업팀장 의견 3필드가 이미 실림).

## 2. 흐름

```mermaid
sequenceDiagram
  participant T as Tri_Case / 재연동 Flow
  participant Q as Que_CaseErpSync
  participant C as Client_Case
  participant ERP as FKSM ERP
  T->>Q: enqueueJob(caseIds, 'C' 또는 'D')
  loop caseId 마다
    Q->>C: requestApi(caseId, flag)
    C->>C: Case 조회(ALL ROWS)·DTO 변환·필수값 검증(C 만)
    C->>ERP: POST {endpoint__c}/api/custclaim
    ERP-->>C: {status, message, Case, CRMCustClaimId, RepairReqNo, timestamp}
    C->>C: 성공: Repair_Req_No__c(최초)·Confirm__c·syncStatus__c 갱신 / 실패: syncStatus__c = 연동 실패
    C->>C: Log__c (Outbound API)
  end
  Q->>Q: 401·5xx 1회 재시도 Queueable / 삭제 최종 실패 → undelete + 알림
```

| 단계 | 처리                                                                                                                           | 구현 위치 (Salesforce)                                                                                                                                  |
| ---- | ------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1a   | Case insert → 전체 Id enqueue (`C`). 연동 사용자 Profile `Minimum Access - API Only Integrations` 는 제외                      | `Tri_Case` → `TriggerHandler_Case.afterInsert`                                                                                                          |
| 1b   | Case update → `isPassIntegration` 의 필드 중 하나라도 바뀐 건만 enqueue (`C`). `bypassErpSync` true 면 제외                    | `TriggerHandler_Case.afterUpdate`                                                                                                                       |
| 1c   | Case delete → 연결 `FileUpload__c`·파일 삭제 후 enqueue (`D`). 연동 사용자·Profile `시스템 관리자` 는 제외                     | `TriggerHandler_Case.afterDelete`                                                                                                                       |
| 1d   | 사용자 수동 재연동 (동기)                                                                                                      | Quick Action `Case.retry_sync` (`재연동`) → Screen Flow `create_case_to_erp` → Subflow `ERP_private` → Invocable `Ctr_SyncCaseErp.caseToErp` (`C` 고정) |
| 2    | Case 별 순차 호출, 결과 분류                                                                                                   | `Que_CaseErpSync.execute`                                                                                                                               |
| 3    | Case 조회(`WITH USER_MODE ALL ROWS`), DTO 변환, 필수값 검증                                                                    | `Client_Case.requestApi` → `findCase`, `CaseRequestDto.fromRecord`, `validateRequest`                                                                   |
| 4    | 엔드포인트·토큰 조회, POST                                                                                                     | `Client_Case.getApiKey`, `getAccessToken`, `requestApi`                                                                                                 |
| 5    | 성공 → Case update (bypass) / 최초 전송이고 Remark 있으면 `Que_CaseRemarkErpSync(caseId, remarkIds, 'C')` enqueue (IF-ERP-007) | `Client_Case.requestApi`                                                                                                                                |
| 6    | 401 → 토큰 재발급                                                                                                              | `Ctr_GetAccessToken.getAccessToken`                                                                                                                     |
| 7    | 401·5xx 는 1회 재시도, 삭제 최종 실패는 `Database.undelete` + 소유자에게 Custom Notification `Common_Notification`             | `Que_CaseErpSync.execute`                                                                                                                               |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                                    |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `FKSM_API_KEY__c.endpoint__c` + `/api/custclaim` (Hierarchy Custom Setting, `LIMIT 1`). 예외 로그에는 코드 상수 `http://CRMIF.ksm.co.kr:8080/api/custclaim` 을 적음 → endpoint__c 값도 같은 호스트로 추정 (확인 필요) |
| HTTP 메서드        | POST (생성·수정·삭제 모두. 구분은 body `CRMIFFlag`)                                                                                                                                                                   |
| 헤더               | `Content-Type: application/json`, `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>`                                                                                                                      |
| 인증               | Named Credential 없음. Custom Setting 토큰 (발급·갱신 `Ctr_GetAccessToken`, `Scheduler_AccessToken`). 비밀값은 문서에 적지 않음                                                                                       |
| 타임아웃           | 지정 안 함 (Apex 기본 10초)                                                                                                                                                                                           |
| 연동 사용자 · 권한 | Trigger 를 일으킨 사용자 / 재연동 버튼을 누른 사용자 (`with sharing`, Case 조회 `WITH USER_MODE`). 전용 연동 사용자 없음. Profile 이름 `Minimum Access - API Only Integrations` 사용자의 변경은 보내지 않음           |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, 평문). 고객 담당자명·전화번호가 평문 전송됨                                                                                                                                  |

## 4. 필드 매핑

요청 = `Case` 1건. 필수 = `Client_Case.validateRequest` 기준 (`D` 는 검증 안 함).

| #   | 상대 필드                 | 유형·길이 | 필수      | Salesforce 필드 (API Name)          | 유형·길이                          | 변환 규칙                       | 기준 |
| --- | ------------------------- | --------- | --------- | ----------------------------------- | ---------------------------------- | ------------------------------- | ---- |
| 1   | `CoCd`                    | 확인 필요 | Y         | (상수)                              | —                                  | `"1000"` 고정                   | 운영 |
| 2   | `CRMCustClaimId`          | 확인 필요 | Y         | `Case.Id`                           | Id(18)                             | 그대로                          | 운영 |
| 3   | `CRMIFFlag`               | 확인 필요 | —         | (호출 인자)                         | —                                  | `C` / `D`                       | 운영 |
| 4   | `SaleItemGroup`           | 확인 필요 | Y         | `Case.Sale_Item_Group__c`           | Picklist                           | 그대로                          | 운영 |
| 5   | `ItemCd`                  | 확인 필요 | Y         | `Case.Item_Cd__c`                   | Text(255)                          | 그대로                          | 운영 |
| 6   | `EquipItemNo`             | 확인 필요 | Y         | `Case.Equip_Item_No__c`             | Text(255)                          | 그대로                          | 운영 |
| 7   | `AnalysysDeptCd`          | 확인 필요 | Y         | `Case.Analysys_Dept_Cd2__c`         | Picklist (전역 `Analysys_Dept_Cd`) | 그대로                          | 운영 |
| 8   | `DeptCd`                  | 확인 필요 | Y         | `Case.Dept_Cd__c`                   | Picklist                           | 그대로                          | 운영 |
| 9   | `AsDuty`                  | 확인 필요 | Y         | `Case.SalesManager__r.Emp_No__c`    | Text(10)                           | 영업담당 사번                   | 운영 |
| 10  | `CustCd`                  | 확인 필요 | Y         | `Case.Account.Cust_Cd__c`           | Text(255)                          | 그대로                          | 운영 |
| 11  | `UseCustCd`               | 확인 필요 | Y         | `Case.Use_Cust__r.Cust_Cd__c`       | Text(255)                          | 그대로                          | 운영 |
| 12  | `DueDt`                   | 확인 필요 | Y         | `Case.Due_Dt__c`                    | Date                               | `String.valueOf` → `yyyy-MM-dd` | 운영 |
| 13  | `DeliveryDt`              | 확인 필요 | Y         | `Case.Delivery_Dt__c`               | Date                               | 동일                            | 운영 |
| 14  | `ToxidadeYn`              | 확인 필요 | Y         | `Case.Toxidade_Yn__c`               | Picklist                           | 그대로                          | 운영 |
| 15  | `InventoryYn`             | 확인 필요 | Y         | `Case.Inventory_Yn__c`              | Picklist                           | 그대로                          | 운영 |
| 16  | `UseDt`                   | 확인 필요 | Y         | `Case.Use_Dt__c`                    | Picklist                           | 그대로                          | 운영 |
| 17  | `ReqQty`                  | 확인 필요 | 확인 필요 | `Case.Req_Qty__c`                   | Number(18,0)                       | 문자열                          | 운영 |
| 18  | `ReportYn`                | 확인 필요 | 확인 필요 | `Case.Report_Yn2__c`                | Picklist (T/F/N)                   | 그대로                          | 운영 |
| 19  | `RepairReturnYn`          | 확인 필요 | 확인 필요 | `Case.Repair_Return_Yn__c`          | Picklist                           | 그대로                          | 운영 |
| 20  | `PhotoYn`                 | 확인 필요 | 확인 필요 | `Case.Photo_Yn__c`                  | Picklist                           | 그대로                          | 운영 |
| 21  | `ReqType`                 | 확인 필요 | N         | `Case.Req_Type__c`                  | Picklist (G/A)                     | 그대로 (§4.1)                   | 운영 |
| 22  | `PreSoNo`                 | 확인 필요 | N         | `Case.Pre_So_No__c`                 | Text(255)                          | 그대로                          | 운영 |
| 23  | `PreSoSeq`                | 확인 필요 | N         | `Case.Pre_So_Seq__c`                | Number(18,0)                       | 문자열 (§10 #11)                | 운영 |
| 24  | `ReqDt`                   | 확인 필요 | N         | `Case.Req_Dt__c`                    | Date                               | `yyyy-MM-dd`                    | 운영 |
| 25  | `ItemReqRcptDt`           | 확인 필요 | N         | `Case.Item_Req_Rcpt_Dt__c`          | Date                               | `yyyy-MM-dd`                    | 운영 |
| 26  | `ItemReqId`               | 확인 필요 | N         | `Case.Item_Req__r.Emp_No__c`        | Text(10)                           | 접수자 사번                     | 운영 |
| 27  | `PreJobNo`                | 확인 필요 | N         | `Case.Pre_Job_No__c`                | Text(255)                          | 그대로                          | 운영 |
| 28  | `PreJobSeq`               | 확인 필요 | N         | `Case.Pre_Job_Seq__c`               | Number(18,0)                       | 문자열                          | 운영 |
| 29  | `ReportDueDt`             | 확인 필요 | N         | `Case.Report_Due_Dt__c`             | Date                               | `yyyy-MM-dd`                    | 운영 |
| 30  | `RefDeliveryDt`           | 확인 필요 | N         | `Case.Ref_Delivery_Dt__c`           | Date                               | `yyyy-MM-dd`                    | 운영 |
| 31  | `RequalificationTestYn`   | 확인 필요 | N         | `Case.Requalification_Test_Yn__c`   | Picklist                           | 그대로                          | 운영 |
| 32  | `RequalificationTestCost` | 확인 필요 | N         | `Case.Requalification_Test_Cost__c` | Number(18,4)                       | 문자열                          | 운영 |
| 33  | `PreDnDt`                 | 확인 필요 | N         | `Case.Pre_Dn_Dt__c`                 | Date                               | `yyyy-MM-dd`                    | 운영 |
| 34  | `WarrantyFlag`            | 확인 필요 | N         | `Case.Warranty_Flag__c`             | Picklist                           | 그대로                          | 운영 |
| 35  | `FluidName`               | 확인 필요 | N         | `Case.Fluid_Name__c`                | Text(100)                          | 그대로                          | 운영 |
| 36  | `AsAssignYn`              | 확인 필요 | N         | `Case.AsAssignYn__c`                | Picklist                           | 그대로                          | 운영 |
| 37  | `CopyCRMCustClaimId`      | 확인 필요 | N         | `Case.CopyCRMCustClaimId__c`        | Text(255)                          | 그대로                          | 운영 |
| 38  | `AttachLink`              | 확인 필요 | N         | `Case.MSDS__c`                      | LongTextArea(2000)                 | 그대로                          | 운영 |
| 39  | `AnalysisRequiredYn`      | 확인 필요 | N         | `Case.AnalysisRequiredYn__c`        | Picklist                           | 그대로                          | 운영 |
| 40  | `ClaimContents`           | 확인 필요 | Y (A)     | `Case.Claim_Contents__c`            | LongTextArea(131072)               | `ReqType = A` 일 때만           | 운영 |
| 41  | `ClaimType`               | 확인 필요 | Y (A)     | `Case.Claim_Type__c`                | Picklist                           | A 만                            | 운영 |
| 42  | `ClaimRcptFrom`           | 확인 필요 | Y (A)     | `Case.Claim_Rcpt_From__c`           | Picklist                           | A 만                            | 운영 |
| 43  | `ClaimIssueTime`          | 확인 필요 | Y (A)     | `Case.Claim_Issue_Time__c`          | Picklist                           | A 만                            | 운영 |
| 44  | `ClaimSeriousDegree`      | 확인 필요 | Y (A)     | `Case.Claim_Serious_Degree__c`      | Picklist                           | A 만                            | 운영 |
| 45  | `CustVisitReq`            | 확인 필요 | Y (A)     | `Case.Cust_Visit_Req__c`            | Picklist                           | A 만                            | 운영 |
| 46  | `ChargeYn`                | 확인 필요 | Y (A)     | `Case.Charge_Yn__c`                 | Picklist                           | A 만                            | 운영 |
| 47  | `ClaimRemark`             | 확인 필요 | N         | `Case.Claim_Remark__c`              | LongTextArea(131072)               | A 만                            | 운영 |
| 48  | `TripPersonNum`           | 확인 필요 | N         | `Case.Trip_Person_Num__c`           | Number(18,0)                       | Integer, A 만                   | 운영 |
| 49  | `TripDay`                 | 확인 필요 | N         | `Case.Trip_Day__c`                  | Number(18,0)                       | Integer, A 만                   | 운영 |
| 50  | `OfficeJobYn`             | 확인 필요 | N         | `Case.Office_Job_Yn__c`             | Picklist                           | A 만                            | 운영 |
| 51  | `TripType`                | 확인 필요 | N         | `Case.Trip_Type__c`                 | Picklist                           | A 만                            | 운영 |
| 52  | `CustTel`                 | 확인 필요 | N         | `Case.Cust_Tel__c`                  | Phone                              | A 만 (개인정보)                 | 운영 |
| 53  | `CustDeptNm`              | 확인 필요 | N         | `Case.Cust_Dept_Nm__c`              | Text(100)                          | A 만                            | 운영 |
| 54  | `CustDuty`                | 확인 필요 | N         | `Case.Cust_Duty__c`                 | Text(100)                          | A 만 (개인정보)                 | 운영 |
| 55  | `CustEtcRemark`           | 확인 필요 | N         | `Case.Cust_Etc_Remark__c`           | LongTextArea(131072)               | A 만                            | 운영 |
| 56  | `SalesMgrComment`         | 확인 필요 | N         | `Case.Sales_Mgr_Comment__c`         | LongTextArea(131072)               | A 만                            | 운영 |
| 57  | `SalesMgrCommentDt`       | 확인 필요 | N         | `Case.Sales_Mgr_Comment_Dt__c`      | Date                               | `yyyy-MM-dd`, A 만              | 운영 |
| 58  | `SalesMgrCommentId`       | 확인 필요 | N         | `Case.Sales_Mgr__r.Emp_No__c`       | Text(10)                           | 의견등록자 사번, A 만           | 운영 |

### 응답 매핑

| #   | 응답 키                                         | Salesforce 필드 (API Name) | 유형·길이                              | 변환 규칙                                                      | 기준 |
| --- | ----------------------------------------------- | -------------------------- | -------------------------------------- | -------------------------------------------------------------- | ---- |
| 1   | `RepairReqNo`                                   | `Case.Repair_Req_No__c`    | Text(255)                              | 최초 전송(`Repair_Req_No__c` 가 null)일 때만 저장              | 운영 |
| 2   | `Case`                                          | —                          | —                                      | 예약어라 `caseResult` 로 바꿔 파싱 (INSERT/UPDATE), 저장 안 함 | 운영 |
| 3   | `status`·`message`·`CRMCustClaimId`·`timestamp` | —                          | —                                      | 파싱만, 저장 안 함                                             | 운영 |
| 4   | (HTTP 2xx, `C`)                                 | `Case.Confirm__c`          | Checkbox                               | `true`                                                         | 운영 |
| 5   | (HTTP 2xx / 그 밖, `C`)                         | `Case.syncStatus__c`       | Picklist (연동 전/연동 성공/연동 실패) | 2xx `연동 성공`, 그 밖·예외 `연동 실패`                        | 운영 |

갱신은 `TriggerHandler_Case.bypassErpSync = true` 로 다시 전송되지 않게 한다. `D` 는 Case 를 갱신하지 않는다.

### 4.1 코드 매핑

| 상대 코드         | 의미                                      | Salesforce 값 (API)      | 비고                                                                                       |
| ----------------- | ----------------------------------------- | ------------------------ | ------------------------------------------------------------------------------------------ |
| `CRMIFFlag` = `C` | 생성·수정                                 | insert / update / 재연동 |                                                                                            |
| `CRMIFFlag` = `D` | 삭제                                      | delete                   | 필수값 검증 생략                                                                           |
| `ReqType` = `G`   | 일반(Repair)                              | `Req_Type__c = G`        | insert 시 `Status = 분석`, `AsAssignYn__c = Y`, 접수자 = 소유자 자동 설정 (`beforeInsert`) |
| `ReqType` = `A`   | AS                                        | `Req_Type__c = A`        | AS 항목(40~58)을 추가로 보냄                                                               |
| (그 밖)           | Picklist 는 API 값 그대로, 코드 변환 없음 |                          | ERP 코드와 일치 여부 확인 필요                                                             |

## 5. 페이로드 예시 (가상 데이터)

요청 (`ReqType = A`)

```json
{
  "CoCd": "1000",
  "CRMCustClaimId": "500xx0000000001AAA",
  "CRMIFFlag": "C",
  "SaleItemGroup": "SG1",
  "ItemCd": "TEST-ITEM-0001",
  "EquipItemNo": "EQ-TEST-01",
  "AnalysysDeptCd": "AD1",
  "DeptCd": "D100",
  "AsDuty": "E0001",
  "CustCd": "C900001",
  "UseCustCd": "C900002",
  "DueDt": "2026-02-01",
  "DeliveryDt": "2026-01-20",
  "ToxidadeYn": "N",
  "InventoryYn": "Y",
  "UseDt": "1Y",
  "ReqQty": "1",
  "ReportYn": "N",
  "RepairReturnYn": "N",
  "PhotoYn": "N",
  "ReqType": "A",
  "PreSoNo": null,
  "PreSoSeq": null,
  "ReqDt": "2026-01-05",
  "ItemReqRcptDt": null,
  "ItemReqId": "E0002",
  "PreJobNo": null,
  "PreJobSeq": null,
  "ReportDueDt": null,
  "RefDeliveryDt": null,
  "RequalificationTestYn": null,
  "RequalificationTestCost": null,
  "PreDnDt": null,
  "WarrantyFlag": "N",
  "FluidName": "WATER",
  "CopyCRMCustClaimId": null,
  "AttachLink": null,
  "AsAssignYn": "N",
  "AnalysisRequiredYn": "Y",
  "ClaimContents": "가상 불만 내용",
  "ClaimType": "CT1",
  "ClaimRcptFrom": "CR1",
  "ClaimIssueTime": "CI1",
  "ClaimSeriousDegree": "S1",
  "CustVisitReq": "N",
  "ChargeYn": "N",
  "ClaimRemark": null,
  "TripPersonNum": null,
  "TripDay": null,
  "OfficeJobYn": null,
  "TripType": null,
  "CustTel": "010-0000-0000",
  "CustDeptNm": "테스트팀",
  "CustDuty": "홍길동",
  "CustEtcRemark": null,
  "SalesMgrComment": null,
  "SalesMgrCommentDt": null,
  "SalesMgrCommentId": null
}
```

응답 (`CaseResponseDto` 기준)

```json
{
  "status": "200",
  "message": "OK",
  "Case": "INSERT",
  "CRMCustClaimId": "500xx0000000001AAA",
  "RepairReqNo": "RQ-TEST-0001",
  "timestamp": "2026-01-05T10:00:00"
}
```

## 6. 건수 · 주기 · 한도

| 항목                 | 값                                                                                                                                                                                                                                        | 근거                               |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- |
| 1회 건수             | Case 1건당 callout 1회. Queueable 1건이 트랜잭션의 Case 전체를 순차 처리                                                                                                                                                                  | `Que_CaseErpSync.execute`          |
| 1일 건수 / 피크      | 확인 필요 (`Log__c` ClassName=`Client_Case` 집계)                                                                                                                                                                                         |                                    |
| 응답 시간 · 타임아웃 | 타임아웃 미지정 (기본 10초)                                                                                                                                                                                                               |                                    |
| 대량 처리            | 분할 없음. 한 Queueable 안에서 Case 마다 callout 후 DML(Case update·`Log__c` insert)을 하므로 **두 번째 Case 부터 callout 이 "uncommitted work pending" 예외로 실패할 것으로 보임** (확인 필요). 100건 초과 시 callout 한도(100)에도 걸림 | `Client_Case.requestApi` 228·243행 |

## 7. 오류 처리 · 재처리

| 상황                    | 감지                | 처리                                                                                                                                          | 재시도                                      | 기록                                                                      | 사용자·운영 알림                               |
| ----------------------- | ------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------- | ------------------------------------------------------------------------- | ---------------------------------------------- |
| 필수값 누락 (`C`)       | `validateRequest`   | 예외 → `syncStatus__c = 연동 실패`, status 400 반환                                                                                           | 없음                                        | `Log__c` Error "API Exception" + 누락 필드명                              | 재연동 화면은 메시지 표시, Trigger 경로는 없음 |
| Endpoint/토큰 설정 없음 | 0건 조회            | 예외 → 연동 실패 처리                                                                                                                         | 없음                                        | `Log__c` Error                                                            | 동일                                           |
| 2xx                     | HTTP 상태           | §4 응답 매핑대로 Case 갱신, 최초면 Remark 전송 enqueue                                                                                        | —                                           | `Log__c` Success (요청·응답 body 전체)                                    | 재연동 화면 "ERP 연동에 성공했습니다"          |
| 401                     | HTTP 상태           | `연동 실패` update 후 토큰 재발급 호출                                                                                                        | Queueable 경로 1회 재시도 (`MAX_RETRY = 1`) | `Log__c` Error                                                            | 재연동 화면 실패 메시지                        |
| 400 / 기타 4xx          | HTTP 상태           | `연동 실패`                                                                                                                                   | 없음                                        | `Log__c` Error                                                            | 재연동 화면 실패 메시지 + body                 |
| 5xx                     | HTTP 상태           | `연동 실패`                                                                                                                                   | 1회 재시도                                  | `Log__c` Error                                                            | 동일                                           |
| 타임아웃·연결 실패      | `Exception`         | `연동 실패` update, status **400** 으로 반환 → 재시도 대상 아님                                                                               | 없음                                        | `Log__c` Error "API Exception"                                            | 동일                                           |
| 삭제(`D`) 최종 실패     | 결과 status `error` | `Database.undelete` 로 Case 복원, 소유자에게 Custom Notification `Common_Notification` ("Repair/AS 삭제에 실패하여 레코드가 복원되었습니다.") | —                                           | 복원 실패 시 `Log__c` (Automation) "ERP 연동 실패 후 복원(undelete) 실패" | 인앱 알림                                      |

- 멱등성 키: `CRMCustClaimId`(Case Id). ERP 응답 `Case` 가 INSERT/UPDATE 를 구분하므로 ERP 가 Case Id 기준 upsert 하는 것으로 보임 (확인 필요).
- 재처리 방법: Case 화면 Quick Action `재연동` (동기, 1건). 연동 상태는 `Case.syncStatus__c` 로 확인.
- 관찰 사항 (코드 기준):
  - 401 분기에서 `연동 실패` update(DML) 뒤 `Ctr_GetAccessToken.getAccessToken()` callout 을 하므로 토큰 재발급이 예외로 실패할 것으로 보이고, 1회 재시도도 같은 토큰으로 나간다 (`Client_Case` 249~259행, 확인 필요). `D` 경로는 DML 이 없어 재발급된다.
  - 삭제를 `시스템 관리자` Profile 이 하면 ERP 에 삭제가 전송되지 않는다 (`TriggerHandler_Case.afterDelete`).
  - 요청 body 전체(고객 담당자명·전화번호 포함)가 `Log__c.RequestBody__c` 에 남는다.

## 8. 테스트

| 구분             | 내용                                                                                                                                                                                | 위치                   |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------- |
| 단위             | 내부 `MockStatus`·`MultiMock` — 신규/기존/AS 성공, 삭제 플래그, 최초 전송 시 Remark enqueue, 401, 400, 4xx, 5xx, Case 없음, API KEY·토큰 없음, 필수값 누락 (17개 메서드, Assert 52) | `Client_Case_Test`     |
| 단위 (Queueable) | 성공, 401·500 재시도 초과, 400 비재시도, 삭제 실패 복원·복원 실패 (7개, Assert 9). **모두 Case 1건** — 여러 건 순차 처리는 검증하지 않음                                            | `Que_CaseErpSync_Test` |
| 단위 (Invocable) | null/빈 요청, 200, 400, 404, 500, Case 없음, 설정 없음 (10개, Assert 31)                                                                                                            | `Ctr_SyncCaseErp_Test` |
| SIT 연동         | 확인 필요                                                                                                                                                                           | `docs/test/`           |
| 상대 테스트 환경 | 확인 필요                                                                                                                                                                           |                        |

## 9. 전환 (오픈)

AS-IS 운영 중이므로 현행 운영 설정을 적는다.

| 순서 | 작업                                                                                                                                              | 담당      | 시점      |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                                                               | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): `FKSM_API_KEY__c` (endpoint__c 등)·`FKSM_ACCESS_TOKEN__c` 레코드                                                                | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `Scheduler_AccessToken` 스케줄 등록                                                                                             | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): Flow `create_case_to_erp`·`ERP_private` Active, Case 페이지에 Quick Action `retry_sync` 배치                                    | 확인 필요 | 확인 필요 |
| 5    | 운영 설정 (현행): Custom Notification Type `Common_Notification` 존재                                                                             | 확인 필요 | 확인 필요 |
| 6    | 운영 설정 (현행): ERP 가 Salesforce 를 호출할 때 쓰는 연동 사용자 Profile 이름이 `Minimum Access - API Only Integrations` 인지 (아니면 핑퐁 전송) | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                                                      | 상대   | 담당      | 기한 |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ | --------- | ---- |
| 1   | ERP 쪽 필드 유형·길이·필수, 응답 전체 구조                                                                                                                                | ERP    | 확인 필요 |      |
| 2   | 전송 시점 — 기준 설계 "최종 승인 시" 와 코드(insert·필드 변경마다) 차이. 승인 Field Update 내용 (`Workflow:Case` retrieve 필요)                                           | PL     | 확인 필요 |      |
| 3   | 여러 Case 를 한 트랜잭션에서 바꿀 때 두 번째 Case 부터 실패하는지 (`Log__c` 의 "uncommitted work pending" 예외 확인)                                                      | PL     | 확인 필요 |      |
| 4   | 401 시 토큰 재발급 실패 여부 (`Log__c` ClassName=`Ctr_GetAccessToken`)                                                                                                    | PL     | 확인 필요 |      |
| 5   | 관리자 삭제가 ERP 에 전송되지 않는 것이 의도인지                                                                                                                          | PL·ERP | 확인 필요 |      |
| 6   | Profile 이름 비교 (`시스템 관리자`, `Minimum Access - API Only Integrations`) 가 운영 Profile 이름과 일치하는지                                                           | PL     | 확인 필요 |      |
| 7   | 고객 담당자명·전화번호가 `http://` 평문 전송되고 `Log__c` 에 저장됨 — 로그 보관·열람 권한                                                                                 | PL     | 확인 필요 |      |
| 8   | 타임아웃·예외를 status 400 으로 돌려 재시도하지 않음 — 일시 장애 누락 처리 방법                                                                                           | PL     | 확인 필요 |      |
| 9   | ERP 가 `CRMCustClaimId` 기준 upsert 하는지, `D` 의 ERP 처리(삭제/취소)                                                                                                    | ERP    | 확인 필요 |      |
| 10  | 1일 전송 건수                                                                                                                                                             | PL     | 확인 필요 |      |
| 11  | 숫자·날짜를 `String.valueOf` 로 바꾸는 항목(`ReqQty`, `PreSoSeq`, 날짜 등)이 값이 없을 때 JSON null 로 가는지 문자열 `"null"` 로 가는지 (`Log__c.RequestBody__c` 로 확인) | 개발   | 확인 필요 |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
