# IF-ERP-008 Repair/AS(Case) 수신 정의서

| 항목          | 내용                                                                                                            |
| ------------- | --------------------------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-008                                                                                                      |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                                     |
| 방향          | Inbound (ERP → Salesforce)                                                                                      |
| 상대 시스템   | FKSM ERP (중계서버 경유 — 클래스 주석 "중계서버로부터 전달받은 고객불만 정보") ({ERP 담당 부서·업체} 확인 필요) |
| 방식          | REST (Apex REST, JSON 배열)                                                                                     |
| 실행          | 실시간 (ERP 호출)                                                                                               |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                     |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                                       |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                                      |

> 근거 소스: `force-app/main/default/classes/Ctr_UpdateCase.cls` (운영 Org retrieve 2026-12-08, commit 28db868). 반대 방향(Salesforce → ERP Case 전송)은 `IF-ERP-005` (`Client_Case`)·`Que_CaseErpSync` 이다.

## 1. 개요

ERP 에서 등록·진행된 Repair/AS 요청(고객불만) 정보를 Salesforce `Case`("Repair/AS") 로 받아 등록·수정한다. 요청서번호(`RepairReqNo` → `Case.Repair_Req_No__c`) 또는 Salesforce Case Id(`CRMCustClaimId`)로 기존 Case 를 찾고, 없으면 새로 만든다. 받은 Case 는 `syncStatus__c = '연동 성공'` 으로 표시된다. 삭제는 이 인터페이스에 없다. 업무 시점(ERP 저장 즉시/주기 전송)은 확인 필요.

## 2. 흐름

```mermaid
sequenceDiagram
  participant ERP as FKSM ERP (중계서버)
  participant SF as Salesforce (Ctr_UpdateCase)
  participant DB as Case
  ERP->>SF: POST /services/apexrest/case/update (Case 배열)
  SF->>SF: JSON 역직렬화 (List<CaseDTO>)
  SF->>DB: 참조 조회 (User·Account·OrderProduct__c·Asset·Case)
  SF->>DB: Case upsert (Id 기준, 부분 성공)
  DB-->>DB: Tri_Case (before/after) — ERP 재전송은 연동 사용자면 생략
  SF->>DB: Log__c (InboundAPI) insert
  SF-->>ERP: 200 ApiResponse (건별 success·errors) / 500 (예외)
```

| 단계 | 처리                                                                                                                                                                                                                                                                                                                                                                                                                                                             | 구현 위치 (Salesforce)                                                     |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| 1    | 요청 본문을 `List<CaseDTO>` 로 역직렬화                                                                                                                                                                                                                                                                                                                                                                                                                          | `Ctr_UpdateCase.doPost`                                                    |
| 2    | 참조 조회: `User`(전체, `Emp_No__c`), `Account`(`Cust_Cd__c`), `OrderProduct__c`(`PK_Repair__c` = `So_No__c + TEXT(So_Seq__c)` 수식), `Asset`(`Item_No__c` — 결과는 쓰지 않음), `Case`(`Repair_Req_No__c`)                                                                                                                                                                                                                                                       | `Ctr_UpdateCase.doPost`                                                    |
| 3    | 필수값·참조 검증 → 실패 건은 응답에 넣고 제외                                                                                                                                                                                                                                                                                                                                                                                                                    | `Ctr_UpdateCase.doPost`                                                    |
| 4    | `Case` 구성: Id = `CRMCustClaimId` 우선, 없으면 `Repair_Req_No__c` 조회 결과. `syncStatus__c = '연동 성공'`                                                                                                                                                                                                                                                                                                                                                      | `Ctr_UpdateCase.doPost`                                                    |
| 5    | `Database.upsert(liUpsertCase, false)` (Id 기준) → 건별 결과 응답                                                                                                                                                                                                                                                                                                                                                                                                | `Ctr_UpdateCase.doPost`                                                    |
| 6    | 후속 자동화 `Tri_Case` → `TriggerHandler_Case`: before insert — `Req_Type__c = 'G'` 이면 `Status = '분석'`, `AsAssignYn__c = 'Y'`, `Item_Req__c = OwnerId`(연동 사용자). before update — 사용거래처 변경 시 `Use_Cust_Qrc_Div__c`, 영업담당 변경 시 `Dept_Cd__c`(담당자 `Department__c` 로 덮어씀), 기수주 변경 시 `Pre_*`·`Warranty_Flag__c` 계산, 자동 완료(`autoCompleteStatus`), 폐기종결 검증, `Bom_In_Dt__c` 값이 있으면 `Status = '협의'`(협의·완료 제외) | `TriggerHandler_Case.beforeInsert/beforeUpdate`                            |
| 7    | after insert/update 의 ERP 재전송(`Que_CaseErpSync`)은 실행 사용자 Profile 이 `Minimum Access - API Only Integrations` 이면 건너뛴다 (되돌이 전송 방지)                                                                                                                                                                                                                                                                                                          | `TriggerHandler_Case.afterInsert/afterUpdate`, `isCalledByIntegrationUser` |
| 8    | Case 에 활성 Record-Triggered Flow 없음 (`create_case_to_erp` 는 Screen Flow)                                                                                                                                                                                                                                                                                                                                                                                    | —                                                                          |
| 9    | 요청·응답 전문을 `Log__c` (Record Type InboundAPI, `RelatedObject__c = 'Case'`) 로 저장                                                                                                                                                                                                                                                                                                                                                                          | `Log.createLog`                                                            |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                                                                                                                                                                                                               |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 엔드포인트         | `/services/apexrest/case/update` (`@RestResource(urlMapping='/case/update')`)                                                                                                                                                                                                                                                                                                                    |
| HTTP 메서드        | POST (`@HttpPost doPost`)                                                                                                                                                                                                                                                                                                                                                                        |
| 클래스 실행 모드   | `global with sharing`, apiVersion 64.0 (`Ctr_UpdateCase.cls-meta.xml`). SOQL·DML 에 `USER_MODE` 지정 없음                                                                                                                                                                                                                                                                                        |
| 인증               | Inbound: OAuth 2.0 (Connected App / External Client App) + 연동 사용자 — force-app 에 Connected App 메타데이터 없음. **Connected App · 연동 사용자 확인 필요**                                                                                                                                                                                                                                   |
| 연동 사용자 · 권한 | Profile `Minimum Access - API Only Integrations` 이어야 ERP 재전송이 생략된다 (`TriggerHandler_Case.API_PROFILE`). Permission Set `API_Permission_Set` (License `SalesforceAPIIntegrationPsl`) — `Case`·`Account`·`OrderProduct__c`·`Log__c` 등 CRUD + Modify All, 시스템 권한 `ModifyAllData`·`ViewAllData`·`ModifyMetadata`. PS 에 `classAccesses` 없음 → Apex 클래스 접근 부여 위치 확인 필요 |
| 네트워크           | Inbound 라 Remote Site 불필요. 연동 사용자·Connected App 의 IP 제한 확인 필요                                                                                                                                                                                                                                                                                                                    |

비밀값(Client Secret, 인증서, 비밀번호)은 문서에 적지 않는다.

## 4. 필드 매핑

- 상대 유형은 Apex DTO(`CaseDTO`) 역직렬화 형식 (Date 는 `yyyy-MM-dd`). ERP 원본 유형·길이는 확인 필요. 기준 = 운영(AS-IS).
- 매칭(멱등성): **Id 기준 upsert** — `CRMCustClaimId` 가 있으면 그 Id, 없으면 `Case.Repair_Req_No__c = RepairReqNo` 조회 결과, 둘 다 없으면 insert. `Repair_Req_No__c` 는 Text(255) 이고 External ID·Unique 가 아니다.

| #   | 상대 필드                         | 유형·길이        | 필수 | Salesforce 필드 (API Name)                             | 유형·길이                                        | 변환 규칙                                                                         | 기준 |
| --- | --------------------------------- | ---------------- | ---- | ------------------------------------------------------ | ------------------------------------------------ | --------------------------------------------------------------------------------- | ---- |
| 1   | `CRMCustClaimId`                  | String           | N    | `Case.Id`                                              | Id                                               | 있으면 그 Id 로 update                                                            | 운영 |
| 2   | `RepairReqNo`                     | String           | Y    | `Case.Repair_Req_No__c`                                | Text(255)                                        | 그대로. Id 가 없을 때 매칭 키                                                     | 운영 |
| 3   | `CoCd`                            | String           | Y    | `Case.Co_Cd__c`                                        | Picklist (GVS `Co_Cd`)                           | 그대로                                                                            | 운영 |
| 4   | `SaleStatus`                      | String           | Y    | `Case.Sale_Status__c`                                  | Picklist (GVS `SV27`)                            | 그대로                                                                            | 운영 |
| 5   | `RepairStatus`                    | String           | Y    | `Case.Repair_Status__c`                                | Picklist (GVS `SV27_Analyze`)                    | 그대로                                                                            | 운영 |
| 6   | `SaleItemGroup`                   | String           | Y    | `Case.Sale_Item_Group__c`                              | Picklist (GVS `B039`)                            | 그대로                                                                            | 운영 |
| 7   | `ItemCd`                          | String           | Y    | `Case.Item_Cd__c`                                      | Text(255)                                        | 그대로                                                                            | 운영 |
| 8   | `EquipItemNo`                     | String           | N    | `Case.Equip_Item_No__c`                                | Text(255)                                        | 그대로 (`AssetId` 매핑은 주석 처리되어 안 함)                                     | 운영 |
| 9   | `ReqQty`                          | Integer          | Y    | `Case.Req_Qty__c`                                      | Number(18,0)                                     | 그대로                                                                            | 운영 |
| 10  | `ReqType`                         | String           | Y    | `Case.Req_Type__c`                                     | Picklist (제한, G·A)                             | 그대로                                                                            | 운영 |
| 11  | `AsDuty`                          | String           | N    | `Case.SalesManager__c`                                 | Lookup(User)                                     | `User.Emp_No__c` 조회, 값이 있는데 실패 시 건 실패                                | 운영 |
| 12  | `CustCd`                          | String           | N    | `Case.AccountId`                                       | Lookup(Account)                                  | `Account.Cust_Cd__c` 조회, 값이 있는데 실패 시 건 실패. 값 없으면 null 로 덮어씀  | 운영 |
| 13  | `UseCustCd`                       | String           | N    | `Case.Use_Cust__c`                                     | Lookup(Account)                                  | `Cust_Cd__c` 조회, 값이 있는데 실패 시 건 실패. 값 없으면 null                    | 운영 |
| 14  | `ReqDt`·`DueDt`·`SendDt`·`RcptDt` | Date             | N    | `Req_Dt__c`·`Due_Dt__c`·`Send_Dt__c`·`Rcpt_Dt__c`      | Date                                             | 그대로                                                                            | 운영 |
| 15  | `DisasmDt`·`DisasmNm`             | Date·String      | N    | `Disasm_Dt__c`·`Disasm_Nm__c`                          | Date·Text(255)                                   | 그대로                                                                            | 운영 |
| 16  | `ItemCleanDt`·`ItemCleanNm`       | Date·String      | N    | `Item_Clean_Dt__c`·`Item_Clean_Nm__c`                  | Date·Text(255)                                   | 그대로                                                                            | 운영 |
| 17  | `BomPlanDt`·`BomInDt`·`BomInNm`   | Date·Date·String | N    | `Bom_Plan_Dt__c`·`Bom_In_Dt__c`·`Bom_In_Nm__c`         | Date·Date·Text(255)                              | 그대로 (`Bom_In_Dt__c` 값이 있으면 트리거가 Status 를 `협의` 로)                  | 운영 |
| 18  | `PreSoNo`·`PreSoSeq`              | String·Integer   | N    | `Pre_So_No__c`·`Pre_So_Seq__c` / `Pre_OrderProduct__c` | Text(255)·Number(18,0) / Lookup(OrderProduct__c) | 그대로 / `OrderProduct__c.PK_Repair__c = PreSoNo + PreSoSeq` 조회 (실패해도 진행) | 운영 |
| 19  | `ReportYn`                        | String           | N    | `Report_Yn2__c`                                        | Picklist (제한, T·F·N)                           | 그대로                                                                            | 운영 |
| 20  | `ReportDueDt`·`ReportAttachDt`    | Date             | N    | `Report_Due_Dt__c`·`Report_Attach_Dt__c`               | Date                                             | 그대로                                                                            | 운영 |
| 21  | `ClaimContents`                   | String           | N    | `Claim_Contents__c`                                    | LongText(131072)                                 | 문자 그대로의 `\r\n` 을 줄바꿈으로 치환, null 이면 빈 문자열                      | 운영 |
| 22  | `FailDept`                        | String           | N    | `Fail_Dept__c`                                         | Text(255)                                        | 그대로                                                                            | 운영 |
| 23  | `FailReasonNotes`·`FailComments`  | String           | N    | `Fail_Reason_Notes__c`·`Fail_Comments__c`              | LongText(131072)                                 | 그대로                                                                            | 운영 |
| 24  | `FinalAsType`                     | String           | N    | `Final_As_Type__c`                                     | Text(255)                                        | 그대로                                                                            | 운영 |
| 25  | `Improvement`·`ImproveResultDt`   | String·Date      | N    | `Improvement__c`·`Improve_Result_Dt__c`                | LongText(131072)·Date                            | 그대로                                                                            | 운영 |
| 26  | `SalesRemark`                     | String           | N    | `Sales_Remark__c`                                      | LongText(131072)                                 | `\r\n` 치환, null 이면 빈 문자열                                                  | 운영 |
| 27  | `AnalysysDeptCd`                  | String           | N    | `Analysys_Dept_Cd2__c`                                 | Picklist (GVS `Analysys_Dept_Cd`)                | 그대로                                                                            | 운영 |
| 28  | `DeptCd`                          | String           | N    | `Dept_Cd__c`                                           | Picklist (GVS `Department`)                      | 그대로 (update 때 영업담당이 바뀌면 트리거가 담당자 부서로 덮어씀)                | 운영 |
| 29  | `RefDeliveryDt`                   | Date             | N    | `Ref_Delivery_Dt__c`                                   | Date                                             | 그대로                                                                            | 운영 |
| 30  | `AsEndAssignYn`                   | String           | N    | `As_End_Assign_Yn__c`                                  | Picklist (GVS `Y_N`)                             | 그대로                                                                            | 운영 |
| 31  | —                                 | —                | —    | `syncStatus__c`                                        | Picklist (제한)                                  | 항상 `연동 성공`                                                                  | 운영 |
| 32  | `DeptNm`                          | String           | N    | —                                                      | —                                                | DTO 에 있으나 매핑 없음                                                           | 운영 |

DTO 와 매핑에 주석으로 남아 있는 항목(`ItemReqId`·`PreJobNo`·`DeliveryDt`·`ToxidadeYn`·`InventoryYn`·`UseDt`·`WarrantyFlag`·`Claim*`·`Trip*`·`Cust*`·`SalesMgr*` 등)은 받지 않는다. ERP 가 보내도 무시된다 (JSON 역직렬화는 모르는 키를 무시).

**응답 (`ApiResponse` / `ResultDetail`)**

| 응답 키                                   | 값                                                                                                                |
| ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| `status` / `message`                      | 200 `Upsert processed` / 500 `Internal Server Error / <예외 메시지>`                                              |
| `successCount`·`failureCount`·`timestamp` | 건수, `yyyy-MM-dd HH:mm:ss`                                                                                       |
| `results[].RepairReqNo`                   | 요청 값                                                                                                           |
| `results[].CRMCustClaimId`                | 성공 시 `Case.Id`, 실패 시 요청 값                                                                                |
| `results[].operation`                     | `update` (요청 `CRMCustClaimId` 가 null 이 아니거나 요청서번호로 기존 Case 찾음) / `insert` — 검증 실패 건은 없음 |
| `results[].success`·`errors[]`            | 성공 여부, 검증 메시지 또는 DML 오류                                                                              |

결과 순서: 검증 실패 건 → upsert 결과 순. `RepairReqNo` 로 대조한다.

### 4.1 코드 매핑

코드값은 변환 없이 넣는다. 제한 선택목록·GVS 에 없는 값은 그 건이 DML 오류로 실패한다.

| 상대 코드                                                                                                            | 의미                                          | Salesforce 값 (API)  | 비고                                                        |
| -------------------------------------------------------------------------------------------------------------------- | --------------------------------------------- | -------------------- | ----------------------------------------------------------- |
| `ReqType = G`                                                                                                        | 일반 (Repair)                                 | `G`                  | insert 시 트리거가 `Status = '분석'`, `AsAssignYn__c = 'Y'` |
| `ReqType = A`                                                                                                        | AS                                            | `A`                  |                                                             |
| `ReportYn = T / F / N`                                                                                               | Trouble Report / Finding / 불필요             | `T` / `F` / `N`      | T·F 는 `Report_Attach_Dt__c` 가 있어야 자동 완료            |
| `SaleStatus` 110·120·130·199                                                                                         | 현품 미전달·MSDS 미첨부·고객 미반납·영업 완료 | 같은 값 (GVS `SV27`) |                                                             |
| `CoCd` 1000                                                                                                          | 법인                                          | `1000`               |                                                             |
| (그 밖: RepairStatus `SV27_Analyze`, SaleItemGroup `B039`, AnalysysDeptCd, DeptCd `Department`, AsEndAssignYn `Y_N`) |                                               | 같은 값              | 값 목록은 각 GVS 파일. ERP 코드표 대조 확인 필요            |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
[
  {
    "CoCd": "1000",
    "CRMCustClaimId": "",
    "RepairReqNo": "RR-2099-0001",
    "SaleStatus": "110",
    "RepairStatus": "100",
    "SaleItemGroup": "A",
    "ItemCd": "ITEM-0001",
    "EquipItemNo": "P-101A",
    "ReqQty": 1,
    "ReqType": "G",
    "AsDuty": "E0001",
    "CustCd": "C0000001",
    "UseCustCd": "C0000002",
    "ReqDt": "2099-01-01",
    "DueDt": "2099-01-31",
    "PreSoNo": "SO209801010001",
    "PreSoSeq": 1,
    "ReportYn": "N",
    "ClaimContents": "테스트 누설 현상\\r\\n2차 확인 필요",
    "DeptCd": "D100",
    "AsEndAssignYn": "N"
  }
]
```

응답

```json
{
  "status": 200,
  "message": "Upsert processed",
  "successCount": 1,
  "failureCount": 0,
  "results": [
    {
      "RepairReqNo": "RR-2099-0001",
      "success": true,
      "CRMCustClaimId": "500xx000000AAAAAAA",
      "operation": "update",
      "errors": []
    }
  ],
  "timestamp": "2099-01-01 10:00:00"
}
```

검증 실패 예

```json
{
  "RepairReqNo": "RR-2099-0002",
  "success": false,
  "CRMCustClaimId": null,
  "operation": null,
  "errors": [
    "Foreign key external ID: C9999999 not found for field Cust_Cd__c(CustCd) in entity Account",
    "Required Field: ReqQty is Not Null"
  ]
}
```

위 예에서 `CRMCustClaimId` 를 빈 문자열(`""`)로 보내면 신규 insert 여도 `operation` 이 `update` 로 표시된다 (코드가 `!= null` 로 판정). 코드값(`RepairStatus`·`SaleItemGroup`·`DeptCd`)은 예시이다.

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                           | 근거                                                                 |
| -------------------------- | ---------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| 1회 건수 / 1일 건수 / 피크 | 확인 필요 (코드상 1회 건수 제한 없음)                                        | `Ctr_UpdateCase` — 배열 전체를 한 트랜잭션에서 처리                  |
| 호출 수 (일)               | 확인 필요                                                                    | `Log__c` InboundAPI (`ClassName__c = 'Ctr_UpdateCase'`) 로 산정 가능 |
| 응답 시간 · 타임아웃       | 확인 필요                                                                    | 동기 Apex CPU 10초                                                   |
| 대량 처리                  | 한 요청 = 한 트랜잭션. 요청당 SOQL 5회 + 트리거(before update 에서 SOQL 4회) | `User` 전체 조회(필터 없음), DML 10,000행·Heap 6MB                   |

## 7. 오류 처리 · 재처리

| 상황                                                                                                                          | 감지                                          | 처리                                   | 재시도                 | 기록                                  | 사용자·운영 알림 |
| ----------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------- | -------------------------------------- | ---------------------- | ------------------------------------- | ---------------- |
| JSON 형식·유형 오류                                                                                                           | 역직렬화 예외 → `catch`                       | 전체 실패, HTTP 500, `results = null`  | ERP 재전송 (확인 필요) | `Log__c` Error, `ExceptionMessage__c` | 없음             |
| 필수값 누락(`RepairReqNo`·`SaleStatus`·`RepairStatus`·`SaleItemGroup`·`ItemCd`·`CoCd`·`ReqType`·`ReqQty`), 거래처·사번 미존재 | 코드 검증                                     | 해당 건만 실패, 나머지 처리. HTTP 200  | ERP 수정 후 재전송     | 응답 `errors[]`, `Log__c` 전문        | 없음             |
| DML 실패 (선택목록 값, 유효성 규칙, 트리거 `addError` — 예: 폐기종결 사유 없음)                                               | `Database.upsert(..., false)`                 | 건별 실패, 나머지 커밋                 | ERP 재전송             | 응답                                  | 없음             |
| 그 밖 예외                                                                                                                    | `catch (Exception e)`                         | HTTP 500. 예외 전 DML 은 롤백되지 않음 | ERP 재전송             | `Log__c` Error                        | 없음             |
| 중복 수신                                                                                                                     | `CRMCustClaimId` 또는 `Repair_Req_No__c` 조회 | 기존 Case 가 있으면 update (같은 결과) | —                      |                                       |                  |
| 같은 요청 안에 같은 `RepairReqNo` 신규 2건                                                                                    | 없음                                          | 두 건 모두 insert → Case 중복          | —                      |                                       |                  |

- 멱등성 키: `Case.Id`(`CRMCustClaimId`) → `Case.Repair_Req_No__c`(Unique 아님, 같은 번호가 여러 건이면 조회 맵의 마지막 건).
- 되돌이 전송 방지: 연동 사용자 Profile 이름(`Minimum Access - API Only Integrations`) 비교. Profile 이 다르면 수신 직후 `Que_CaseErpSync` 가 ERP 로 다시 보낸다.
- 재처리: Salesforce 쪽 재처리 기능 없음, ERP 재전송.
- 로그: 요청·응답 전문이 `Log__c` 에 저장된다 (`ClaimContents` 등 자유 입력 텍스트 포함).

## 8. 테스트

| 구분             | 내용                                                                                                                               | 위치                                    |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------- |
| 단위             | `RestContext` 설정 후 `doPost`: insert, update, 예외, 검증 실패 4개 메서드. **Assert 없음** (커버리지용), 연동 사용자 `runAs` 없음 | `Ctr_UpdateCase_Test` (apiVersion 64.0) |
| 단위 (미작성)    | 연동 사용자로 실행 시 `Que_CaseErpSync` 미등록 확인, `\r\n` 치환, 부분 실패, 200건                                                 | —                                       |
| SIT 연동         | 확인 필요                                                                                                                          | `docs/test/` 미작성                     |
| 상대 테스트 환경 | 확인 필요                                                                                                                          |                                         |

## 9. 전환 (오픈)

AS-IS 운영 중이라 현재 운영에 필요한 설정을 적는다.

| 순서 | 작업                                                                                                              | 담당      | 시점      |
| ---- | ----------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Connected App(또는 External Client App) — OAuth 흐름·IP 정책                                    | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): 연동 사용자 Profile = `Minimum Access - API Only Integrations` (이름이 바뀌면 되돌이 전송 발생) | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `API_Permission_Set` 할당, `Ctr_UpdateCase` 클래스 접근 부여 위치                               | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): 참조 키 — `User.Emp_No__c`(사번), `Account.Cust_Cd__c`(거래처코드)                              | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                          | 상대              | 담당       | 기한 |
| --- | ----------------------------------------------------------------------------------------------------------------------------- | ----------------- | ---------- | ---- |
| 1   | Connected App·연동 사용자·Apex 클래스 접근 부여 위치 (force-app 에 없음)                                                      | Salesforce 관리자 | {PL}       |      |
| 2   | 연동 사용자 PS 의 `ModifyAllData`·`ViewAllData`·`ModifyMetadata` — 최소 권한과 다름                                           | Salesforce 관리자 | {PL}       |      |
| 3   | 되돌이 전송 방지가 Profile 이름 문자열에 의존 — Profile 이름·사용자 변경 시 무한 왕복 가능성                                  | 개발              | {PL}       |      |
| 4   | `Repair_Req_No__c` 가 Unique·External ID 아님 — 중복 Case 가능                                                                | 업무              | {PL}       |      |
| 5   | `CustCd`·`UseCustCd`·`AsDuty` 를 비워 보내면 기존 값이 null 로 지워짐 — ERP 가 항상 전체 값을 보내는지                        | ERP               | {ERP 담당} |      |
| 6   | `Bom_In_Dt__c` 값이 있는 update 는 매번 `Status = '협의'`(협의·완료 제외) — ERP 수신이 Salesforce 상태를 바꾸는 것이 의도인지 | 업무              | {PL}       |      |
| 7   | insert 시 Owner·`Item_Req__c` 가 연동 사용자 — 담당자 지정 방식                                                               | 업무              | {PL}       |      |
| 8   | `EquipItemNo` 로 Asset 을 조회하지만 `AssetId` 매핑은 주석 처리됨                                                             | 업무              | {PL}       |      |
| 9   | 호출 빈도·1회 건수·타임아웃·재전송 정책, ERP 원본 유형·코드표                                                                 | ERP               | {ERP 담당} |      |
| 10  | `Log__c` 에 요청 전문(자유 텍스트 포함) 저장 — 보관 기간·개인정보 포함 여부                                                   | Salesforce 관리자 | {PL}       |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
