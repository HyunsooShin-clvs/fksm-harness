# IF-ERP-004 주문제품(수주품목) 수신 정의서

| 항목          | 내용                                                                                                       |
| ------------- | ---------------------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-004                                                                                                 |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                                |
| 방향          | Inbound (ERP → Salesforce)                                                                                 |
| 상대 시스템   | FKSM ERP (중계서버 경유 — 클래스 주석 "중계서버로부터 전달받은 수주정보") ({ERP 담당 부서·업체} 확인 필요) |
| 방식          | REST (Apex REST, JSON 배열)                                                                                |
| 실행          | 실시간 (ERP 호출)                                                                                          |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                                  |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                                 |

> 근거 소스: `force-app/main/default/classes/Ctr_UpdateOrderProduct.cls` (운영 Org retrieve 2026-12-08, commit 28db868). IF-ERP-004 는 기준 설계 v0.2 `automation.md` §5 에서 같은 인터페이스(`/order/update`, `Ctr_UpdateOrderProduct`)에 붙인 번호다. v0.3 부터는 1차 범위 밖이라 기준 설계 §5 에 없고, 2차(REQ-SAL-011)를 반영할 때 다시 올라간다.

## 1. 개요

ERP 에서 등록·변경·삭제된 수주(헤더)와 수주품목(라인)을 Salesforce 로 받아 `Order`(수주 마스터)와 `OrderProduct__c`(수주품목)에 반영한다. 한 요청은 수주품목 단위 배열이며, 헤더 정보는 라인마다 반복되어 오고 Salesforce 가 수주번호(`SoNo`)로 묶어 `Order` 를 upsert 한다. 반영된 수주품목에 Repair/AS(`Case`) 가 연결되면 Case 의 수주완료 플래그가 갱신된다. 업무 시점(ERP 저장 즉시/주기 전송)은 확인 필요.

## 2. 흐름

```mermaid
sequenceDiagram
  participant ERP as FKSM ERP (중계서버)
  participant SF as Salesforce (Ctr_UpdateOrderProduct)
  participant DB as Order / OrderProduct__c / Case
  ERP->>SF: POST /services/apexrest/order/update (수주품목 배열)
  SF->>SF: "Currency" 키 → "CurrencyCd" 치환, JSON 역직렬화
  SF->>DB: 참조 조회 (User·Account·Opportunity·Order·Project__c·Product2·Asset·Case)
  SF->>DB: Order upsert (Id 기준, 부분 성공)
  SF->>DB: OrderProduct__c upsert (Id 기준) / delete (ERPIFFlag=DELETE)
  DB-->>DB: Tri_OrderProduct → Case 수주완료 플래그 update
  SF->>DB: Log__c (InboundAPI) insert
  SF-->>ERP: 200 ApiResponse (라인별 success·errors) / 500 (예외)
```

| 단계 | 처리                                                                                                                                                                                                                                                                                                                                      | 구현 위치 (Salesforce)                                            |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| 1    | 요청 본문의 `"Currency"` 문자열을 `"CurrencyCd"` 로 치환한 뒤 `List<SalesOrderDTO>` 로 역직렬화                                                                                                                                                                                                                                           | `Ctr_UpdateOrderProduct.doPost`                                   |
| 2    | 참조 조회: `User`(전체, `Emp_No__c`), `Account`(`Cust_Cd__c`), `Opportunity`(`Opportunity_No__c`), `Order`(`So_No__c`), `Project__c`(`Project_Cd__c` 로 조회, `Project_No__c` 로 매핑), `Product2`(`Product_Code__c`), `Asset`(`Item_No__c`), `Case`(`Repair_Req_No__c`)                                                                  | `Ctr_UpdateOrderProduct.doPost`                                   |
| 3    | 수주 마스터: `CRMSoID` 가 있거나 `SoNo` 가 있는 라인으로 `Order` 를 만들고 같은 Id(또는 신규) 끼리 중복 제거 후 `Database.upsert(liUpsertOrder, false)` (Id 기준). 신규는 `Name = SoNo`, 항상 `Status = 'Draft'`                                                                                                                          | `Ctr_UpdateOrderProduct.doPost`                                   |
| 4    | 라인 분기: `ERPIFFlag = 'DELETE'` 이면 `CRMSoProdID` 로 삭제 목록, 없으면 실패 응답. 그 밖은 필수값·참조 검증 후 `OrderProduct__c` 를 구성                                                                                                                                                                                                | `Ctr_UpdateOrderProduct.doPost`                                   |
| 5    | `Database.upsert(liUpsertOrderProducts, false)` (Id 기준) → `addResults` / `Database.delete(..., false)` → `addDeleteResults`                                                                                                                                                                                                             | `Ctr_UpdateOrderProduct.addResults`, `addDeleteResults`           |
| 6    | 후속 자동화: `Tri_OrderProduct` (after insert/update/delete) → `TriggerHandler_OrderProduct` — `Case__c` 가 있는 라인이면 `Case.Is_Order_Completed__c = true`, `Final_Charge_Yn__c` (So_Type `ASY`/`ASYG` → Y, 그 외 N) update. 라인 삭제·Case 해제 시 남은 수주품목이 없으면 `Is_Order_Completed__c = false`, `Final_Charge_Yn__c = 'N'` | `TriggerHandler_OrderProduct.afterInsert/afterUpdate/afterDelete` |
| 7    | 6 의 Case update 로 `Tri_Case` 실행: before update 의 자동 완료(`autoCompleteStatus`)·폐기종결·상태 전환이 돈다. after update 의 ERP 재전송(`Que_CaseErpSync`)은 실행 사용자 Profile 이 `Minimum Access - API Only Integrations` 이면 건너뛴다                                                                                            | `TriggerHandler_Case.beforeUpdate`, `afterUpdate`                 |
| 8    | `Order` 에는 Trigger·Record-Triggered Flow 없음 (force-app 기준)                                                                                                                                                                                                                                                                          | —                                                                 |
| 9    | 요청·응답 전문을 `Log__c` (Record Type InboundAPI, `RelatedObject__c = 'Order / OrderProduct__c'`) 로 저장                                                                                                                                                                                                                                | `Log.createLog`                                                   |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `/services/apexrest/order/update` (`@RestResource(urlMapping='/order/update')`)                                                                                                                                                                                                                                                                                                                                                                                                                |
| HTTP 메서드        | POST (`@HttpPost doPost`)                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 클래스 실행 모드   | `global with sharing`, apiVersion 64.0 (`Ctr_UpdateOrderProduct.cls-meta.xml`). SOQL·DML 에 `USER_MODE` 지정 없음                                                                                                                                                                                                                                                                                                                                                                              |
| 인증               | Inbound: OAuth 2.0 (Connected App / External Client App) + 연동 사용자 — force-app 에 Connected App 메타데이터 없음. **Connected App · 연동 사용자 확인 필요**                                                                                                                                                                                                                                                                                                                                 |
| 연동 사용자 · 권한 | 추정: Profile `Minimum Access - API Only Integrations` (`TriggerHandler_Case`·`TriggerHandler_CaseRemark` 가 이 Profile 이름으로 연동 호출을 판별) + Permission Set `API_Permission_Set` (License `SalesforceAPIIntegrationPsl`). 이 PS 는 `Order`·`OrderProduct__c`·`Case`·`Account`·`Opportunity`·`Project__c`·`Log__c` 등 CRUD + Modify All, 시스템 권한 `ModifyAllData`·`ViewAllData`·`ModifyMetadata` 를 준다. PS 에 `classAccesses` 없음 → 이 Apex 클래스 접근을 어디서 주는지 확인 필요 |
| 네트워크           | Inbound 라 Remote Site 불필요. 연동 사용자·Connected App 의 IP 제한 확인 필요                                                                                                                                                                                                                                                                                                                                                                                                                  |

비밀값(Client Secret, 인증서, 비밀번호)은 문서에 적지 않는다.

## 4. 필드 매핑

- 유형 열의 "상대" 쪽은 Apex DTO(`SalesOrderDTO`) 역직렬화 형식이다 (Date 는 `yyyy-MM-dd`). ERP 원본 컬럼 유형·길이는 확인 필요.
- 필수 = 코드 검증(`/* Validation */`)에서 비어 있으면 실패 처리하는 항목. 기준 = 운영(AS-IS).
- 매칭(멱등성): `OrderProduct__c` 는 **Id(`CRMSoProdID`) 기준 upsert** — 값이 없으면 항상 insert. `PK__c`(External ID, Unique) 에 `CRMSoProdID_SoNo_SoSeq_Rev` 를 저장하므로 같은 라인을 `CRMSoProdID` 없이 다시 보내면 Unique 위반으로 실패한다(사실상 중복 방지). `Order` 는 `CRMSoID` 또는 `So_No__c` 조회 결과 Id 로 upsert.

**A. 수주 마스터 (`Order`)** — `CRMSoID` 또는 `SoNo` 가 있는 라인에서 만든다

| #   | 상대 필드                                                 | 유형·길이                         | 필수 | Salesforce 필드 (API Name)                                                          | 유형·길이                                                                    | 변환 규칙                                                                                     | 기준 |
| --- | --------------------------------------------------------- | --------------------------------- | ---- | ----------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- | ---- |
| 1   | `CRMSoID`                                                 | String                            | N    | `Order.Id`                                                                          | Id                                                                           | 있으면 그 Id 로 update                                                                        | 운영 |
| 2   | `SoNo`                                                    | String                            | Y    | `Order.So_No__c` (External ID, Unique) / `Order.Name`                               | Text(255)                                                                    | `CRMSoID` 없을 때 `So_No__c` 로 기존 Order 조회 → 있으면 update, 없으면 insert(`Name = SoNo`) | 운영 |
| 3   | `CoCd`                                                    | String                            | Y    | `Order.Co_Cd__c`                                                                    | Picklist (GVS `Co_Cd`)                                                       | 그대로                                                                                        | 운영 |
| 4   | `CRMOpptyID` / `OpptyNo`                                  | String                            | 조건 | `Order.OpportunityId`                                                               | Lookup(Opportunity)                                                          | `CRMOpptyID` 우선, 없으면 `Opportunity_No__c = OpptyNo` 조회                                  | 운영 |
| 5   | `SoType`                                                  | String                            | Y    | `Order.So_Type__c`                                                                  | Picklist (GVS `So_Type`)                                                     | 그대로                                                                                        | 운영 |
| 6   | `SoldCust`                                                | String                            | Y    | `Order.AccountId`                                                                   | Lookup(Account)                                                              | `Account.Cust_Cd__c` 조회, 찾으면 설정                                                        | 운영 |
| 7   | `MidCust`                                                 | String                            | N    | `Order.Mid_Cust__c`                                                                 | Lookup(Account)                                                              | `Cust_Cd__c` 조회                                                                             | 운영 |
| 8   | `UseCust`                                                 | String                            | Y    | `Order.Use_Cust__c`                                                                 | Lookup(Account)                                                              | `Cust_Cd__c` 조회                                                                             | 운영 |
| 9   | `ProjectCd`                                               | String                            | N    | `Order.Project__c`                                                                  | Lookup(Project__c)                                                           | §2 단계 2 조회 (Project_Cd__c 로 조회, Project_No__c 로 매핑)                                 | 운영 |
| 10  | `EntCd`                                                   | String                            | Y    | `Order.Ent_Cd__c`                                                                   | Picklist (GVS `Demand_Code`)                                                 | 그대로                                                                                        | 운영 |
| 11  | `SaleDuty`                                                | String                            | N    | `Order.Sale_Duty__c`                                                                | Lookup(User)                                                                 | `User.Emp_No__c` 조회                                                                         | 운영 |
| 12  | `SoAdmin`                                                 | String                            | Y    | `Order.OwnerId`                                                                     | Lookup(User)                                                                 | `User.Emp_No__c` 조회                                                                         | 운영 |
| 13  | `SaleDiv`                                                 | String                            | Y    | `Order.Sale_Div__c`                                                                 | Picklist (GVS `Unit_Price_Division`)                                         | 그대로                                                                                        | 운영 |
| 14  | `QrcDiv`                                                  | String                            | Y    | `Order.QRC_Division__c`                                                             | Picklist (GVS `QRC_Division`)                                                | 그대로                                                                                        | 운영 |
| 15  | `ExchRate`                                                | Decimal                           | N    | `Order.Exch_Rate__c`                                                                | Number(8,4)                                                                  | 그대로                                                                                        | 운영 |
| 16  | `Currency` → `CurrencyCd`                                 | String                            | N    | `Order.Currency__c`                                                                 | Picklist (GVS `Base_Currency_Unit`)                                          | 본문 문자열 치환 후 그대로                                                                    | 운영 |
| 17  | `SoDt`                                                    | Date                              | Y    | `Order.EffectiveDate`                                                               | Date                                                                         | 그대로                                                                                        | 운영 |
| 18  | —                                                         | —                                 | —    | `Order.Status`                                                                      | Picklist                                                                     | 항상 `Draft`                                                                                  | 운영 |
| 19  | `MRevSeq`·`MRevDt`·`MRevUserId`·`MRevStatus`·`MRevRemark` | Integer·Date·String·String·String | N    | `Order.MRev_Seq__c`·`MRev_Dt__c`·`MRev_UserId__c`·`MRev_Status__c`·`MRev_Remark__c` | Number(18,0)·Date·Text(255)·Picklist(GVS `Revision_Status`)·LongText(131072) | 그대로                                                                                        | 운영 |

**B. 수주품목 (`OrderProduct__c`)**

| #   | 상대 필드                                                           | 유형·길이              | 필수                          | Salesforce 필드 (API Name)                                                                     | 유형·길이                                                                    | 변환 규칙                                                                                                                                   | 기준 |
| --- | ------------------------------------------------------------------- | ---------------------- | ----------------------------- | ---------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | ---- |
| 1   | `CRMSoProdID`                                                       | String                 | DELETE 시 Y                   | `OrderProduct__c.Id`                                                                           | Id                                                                           | 있으면 update/delete, 없으면 insert                                                                                                         | 운영 |
| 2   | `ERPIFFlag`                                                         | String                 | N                             | —                                                                                              | —                                                                            | `DELETE` 이면 삭제, 그 밖 값은 upsert                                                                                                       | 운영 |
| 3   | `NoOppty`                                                           | String                 | N                             | —                                                                                              | —                                                                            | `Y` 이면 기회 검증·매핑 생략                                                                                                                | 운영 |
| 4   | `CRMOpptyID` / `OpptyNo`                                            | String                 | `NoOppty≠Y` 이면 둘 중 하나 Y | `Opportunity__c`                                                                               | Lookup(Opportunity)                                                          | `CRMOpptyID` 우선, 없으면 `Opportunity_No__c` 조회. 조회 실패 시 라인 실패                                                                  | 운영 |
| 5   | `CRMSoID` / `SoNo`                                                  | String                 | `SoNo` Y                      | `Order__c`                                                                                     | Lookup(Order)                                                                | `CRMSoID` 우선, 없으면 A 단계에서 upsert 된 Order Id                                                                                        | 운영 |
| 6   | `SoNo`                                                              | String                 | Y                             | `So_No__c`                                                                                     | Text(255)                                                                    | 그대로                                                                                                                                      | 운영 |
| 7   | `SoSeq`                                                             | Integer                | Y                             | `So_Seq__c`                                                                                    | Number(18,0)                                                                 | 그대로                                                                                                                                      | 운영 |
| 8   | `Rev`                                                               | Integer                | Y                             | `Rev__c`                                                                                       | Number(18,0)                                                                 | 그대로                                                                                                                                      | 운영 |
| 9   | (조합)                                                              | —                      | —                             | `PK__c` (External ID, Unique)                                                                  | Text(255)                                                                    | `CRMSoProdID + '_' + SoNo + '_' + SoSeq + '_' + Rev` (CRMSoProdID 없으면 문자열 `null`)                                                     | 운영 |
| 10  | `SoType`                                                            | String                 | Y                             | `So_Type__c`                                                                                   | Picklist (GVS `So_Type`)                                                     | 그대로                                                                                                                                      | 운영 |
| 11  | `SoldCust`                                                          | String                 | Y                             | `Account__c`                                                                                   | Lookup(Account)                                                              | `Cust_Cd__c` 조회, 실패 시 라인 실패                                                                                                        | 운영 |
| 12  | `MidCust`                                                           | String                 | N                             | `Mid_Cust__c`                                                                                  | Lookup(Account)                                                              | 값이 있는데 조회 실패 시 라인 실패                                                                                                          | 운영 |
| 13  | `UseCust`                                                           | String                 | Y                             | `Use_Cust__c`                                                                                  | Lookup(Account)                                                              | `Cust_Cd__c` 조회, 실패 시 라인 실패                                                                                                        | 운영 |
| 14  | `ItemCd`                                                            | String                 | N                             | `Product__c` / `Item_Cd__c`                                                                    | Lookup(Product2) / Text(50)                                                  | `Product2.Product_Code__c` 조회(실패해도 진행) / 그대로                                                                                     | 운영 |
| 15  | `CustItemCd`                                                        | String                 | N                             | `Cust_Item_Cd__c`                                                                              | Text(50)                                                                     | 그대로                                                                                                                                      | 운영 |
| 16  | `ErJobNo`·`ErJobSeq`                                                | String·Integer         | N                             | `Er_Job_No__c`·`Er_Job_Seq__c`                                                                 | Text(255)·Number(18,0)                                                       | 그대로                                                                                                                                      | 운영 |
| 17  | `DwgNo`·`DwgSheet`·`DwgRev`                                         | String                 | N                             | `Dwg_No__c`·`Dwg_Sheet__c`·`Dwg_Rev__c`                                                        | Text(255)                                                                    | 그대로                                                                                                                                      | 운영 |
| 18  | `ProjectCd`                                                         | String                 | N                             | `Project__c`                                                                                   | Lookup(Project__c)                                                           | 값이 있는데 조회 실패 시 라인 실패                                                                                                          | 운영 |
| 19  | `EntCd`                                                             | String                 | Y                             | `Ent_Cd__c`                                                                                    | Picklist (GVS `Demand_Code`)                                                 | 그대로                                                                                                                                      | 운영 |
| 20  | `SaleDuty`                                                          | String                 | N                             | `Sale_Duty__c`                                                                                 | Lookup(User)                                                                 | `Emp_No__c` 조회, 값이 있는데 실패 시 라인 실패                                                                                             | 운영 |
| 21  | `SaleDeptCd`                                                        | String                 | N                             | `Sale_Dept_Cd__c`                                                                              | Picklist (GVS `Department`)                                                  | 그대로                                                                                                                                      | 운영 |
| 22  | `SoAdmin`                                                           | String                 | Y                             | `OwnerId`                                                                                      | Lookup(User)                                                                 | `Emp_No__c` 조회, 실패 시 라인 실패                                                                                                         | 운영 |
| 23  | `CollectDuty`                                                       | String                 | N                             | `Collect_Duty__c`                                                                              | Lookup(User)                                                                 | `Emp_No__c` 조회 (실패해도 진행)                                                                                                            | 운영 |
| 24  | `SaleDiv`                                                           | String                 | Y                             | `Sale_Div__c`                                                                                  | Picklist (GVS `Unit_Price_Division`)                                         | 그대로                                                                                                                                      | 운영 |
| 25  | `QrcDiv`                                                            | String                 | Y                             | `QRC_Division__c`                                                                              | Picklist (GVS `QRC_Division`)                                                | 그대로                                                                                                                                      | 운영 |
| 26  | `ExchRate`                                                          | Decimal                | N                             | `Exch_Rate__c`                                                                                 | Number(18,4)                                                                 | 그대로                                                                                                                                      | 운영 |
| 27  | `Currency` → `CurrencyCd`                                           | String                 | N                             | `Currency__c`                                                                                  | Picklist (GVS `Base_Currency_Unit`)                                          | 본문 치환 후 그대로                                                                                                                         | 운영 |
| 28  | `SoDt`                                                              | Date                   | Y                             | `So_Dt__c`                                                                                     | Date                                                                         | 그대로                                                                                                                                      | 운영 |
| 29  | `SoQty`                                                             | Integer                | N                             | `So_Qty__c`                                                                                    | Number(18,0)                                                                 | 그대로                                                                                                                                      | 운영 |
| 30  | `SoStatus`                                                          | String                 | N                             | `So_Status__c`                                                                                 | Picklist (GVS `So_Status`)                                                   | 그대로                                                                                                                                      | 운영 |
| 31  | `DeliveryDt`                                                        | Date                   | Y                             | `Delivery_Dt__c`                                                                               | Date                                                                         | 그대로                                                                                                                                      | 운영 |
| 32  | `ADJDeliveyDt`                                                      | Date                   | N                             | `ADJ_Delivey_Dt__c`                                                                            | Date                                                                         | 그대로                                                                                                                                      | 운영 |
| 33  | `ConfirmYn`·`ConFirmDt`                                             | String·Date            | N                             | `Confirm_Yn__c`·`ConFirm_Dt__c`                                                                | Picklist(GVS `Y_N`)·Date                                                     | 그대로                                                                                                                                      | 운영 |
| 34  | `EngCompDt`·`ProdEndDt`·`ProdQty`                                   | Date·Date·Integer      | N                             | `Eng_Comp_Dt__c`·`Prod_End_Dt__c`·`Prod_Qty__c`                                                | Date·Date·Number(18,0)                                                       | 그대로                                                                                                                                      | 운영 |
| 35  | `DnQty`·`DnDt`·`BnQty`·`BnDt`                                       | Integer·Date           | N                             | `Dn_Qty__c`·`Dn_Dt__c`·`Bn_Qty__c`·`Bn_Dt__c`                                                  | Number(18,0)·Date                                                            | 그대로                                                                                                                                      | 운영 |
| 36  | `SOPrice`·`SOAmt`·`SOAmtLoc`                                        | Decimal                | N                             | `SOPrice__c`·`SOAmt__c`·`SO_Amt_Loc__c`                                                        | Number(18,2)                                                                 | 그대로                                                                                                                                      | 운영 |
| 37  | `VatAmt`·`VatAmtLoc`·`VatType`                                      | Decimal·Decimal·String | N                             | `Vat_Amt__c`·`Vat_Amt_Loc__c`·`VatType__c`                                                     | Number(18,2)·Number(18,2)·Picklist(GVS `Vat_Type`)                           | 그대로                                                                                                                                      | 운영 |
| 38  | `CustPoNo`·`CustPoSeq`                                              | String                 | N                             | `CustPoNo__c`·`CustPoSeq__c`                                                                   | Text(255)                                                                    | 그대로                                                                                                                                      | 운영 |
| 39  | `DirCost`·`DiscountRate`·`Commision`                                | Decimal                | N                             | `Dir_Cost__c`·`Discount_Rate__c`·`Commision__c`                                                | Number(18,2)                                                                 | 그대로                                                                                                                                      | 운영 |
| 40  | `RepairCd`                                                          | String                 | N                             | `Repair_Cd__c`                                                                                 | Picklist (GVS `Repair_Code`)                                                 | 그대로                                                                                                                                      | 운영 |
| 41  | `MRevSeq`·`MRevDt`·`MRevUserId`·`MRevStatus`·`MRevRemark`           | Integer·Date·String    | N                             | `MRev_Seq__c`·`MRev_Dt__c`·`MRev_UserId__c`·`MRev_Status__c`·`MRev_Remark__c`                  | Number(18,0)·Date·Text(255)·Picklist(GVS `Revision_Status`)·LongText(131072) | 그대로                                                                                                                                      | 운영 |
| 42  | `DRevSeq`·`DRevDt`·`DRevUserId`·`DRevStatus`·`DRevRemark`           | Integer·Date·String    | N                             | `DRev_Seq__c`·`DRev_Dt__c`·`DRev_UserId__c`·`DRev_Status__c`·`DRev_Remark__c`                  | Number(18,0)·Date·Text(255)·Picklist(GVS `Revision_Status`)·LongText(32768)  | 그대로                                                                                                                                      | 운영 |
| 43  | `BnConfirmYn`·`BnAmtLoc`                                            | String·Decimal         | N                             | `Bn_Confirm_Yn__c`·`Bn_Amt_Loc__c`                                                             | Picklist(GVS `Y_N`)·Number(18,2)                                             | 그대로                                                                                                                                      | 운영 |
| 44  | `AcctCd`·`ArBalAmtLoc`                                              | String·Decimal         | N                             | `Acct_Cd__c`·`Ar_Bal_Amt_Loc__c`                                                               | Picklist(GVS `Account_Code`)·Number(18,2)                                    | 그대로                                                                                                                                      | 운영 |
| 45  | `ExpiryDt`                                                          | Date                   | N                             | `Expiry_Dt__c`                                                                                 | Date                                                                         | 그대로                                                                                                                                      | 운영 |
| 46  | `EquipItemCd`                                                       | String                 | N                             | `EquipItem_Cd__c` / `Seal_List__c`                                                             | Text(255) / Lookup(Asset)                                                    | 그대로 / `Asset` 키 `Item_No__c + Dwg_No__c + Account.Cust_Cd__c` 와 `EquipItemCd + DwgNo + UseCust 의 Rep_Cust_Cd__c` 비교 (실패해도 진행) | 운영 |
| 47  | `RepairReqNo`                                                       | String                 | N                             | `Repair_Req_No__c` / `Case__c`                                                                 | Text(255) / Lookup(Case)                                                     | 그대로 / `Case.Repair_Req_No__c` 조회 (실패해도 진행)                                                                                       | 운영 |
| 48  | `ActSoAmtLoc`                                                       | Decimal                | N                             | `Act_So_Amt_Loc__c`                                                                            | Number(18,2)                                                                 | 그대로                                                                                                                                      | 운영 |
| 49  | `InduKindType`                                                      | String                 | N                             | `Indu_Kind_Type__c`                                                                            | Picklist (GVS `Biz_Type`)                                                    | 그대로                                                                                                                                      | 운영 |
| 50  | `ATP`·`RefDeliveryDt`·`InitDeliveryDt`·`EngDisDt`·`EngAppDt`·`WoDt` | Date                   | N                             | `ATP__c`·`Ref_Delivery_Dt__c`·`Init_Delivery_Dt__c`·`Eng_Dis_Dt__c`·`Eng_App_Dt__c`·`Wo_Dt__c` | Date                                                                         | 그대로                                                                                                                                      | 운영 |
| 51  | `EngDutyNm`                                                         | String                 | N                             | `Eng_Duty_Nm__c`                                                                               | Text(100)                                                                    | 그대로                                                                                                                                      | 운영 |
| 52  | `EngStatus`·`ProdStatus`·`SaleStatus`                               | String                 | N                             | `Eng_Status__c`·`Prod_Status__c`·`Sale_Status__c`                                              | Picklist (GVS `S043`)                                                        | 그대로                                                                                                                                      | 운영 |
| 53  | `SoNotes`                                                           | String                 | N                             | `So_Notes__c`                                                                                  | LongText(131072)                                                             | 그대로                                                                                                                                      | 운영 |
| 54  | `QRCAssyYn`                                                         | String                 | N                             | `QRC_Make_Yn__c`                                                                               | Picklist (GVS `Y_N`)                                                         | 그대로                                                                                                                                      | 운영 |
| 55  | `CRMQRNo`·`DetailGoal`                                              | String                 | N                             | —                                                                                              | —                                                                            | DTO 에 있으나 매핑 없음 (무시)                                                                                                              | 운영 |

**C. 응답 (`ApiResponse` / `ResultDetail`)**

| 응답 키                        | 값                                                                                  |
| ------------------------------ | ----------------------------------------------------------------------------------- |
| `status`                       | 200 (정상 처리, 일부 실패 포함) / 500 (예외)                                        |
| `message`                      | `Upsert processed` / `Internal Server Error / <예외 메시지>`                        |
| `successCount`·`failureCount`  | `results` 의 success 개수                                                           |
| `timestamp`                    | `yyyy-MM-dd HH:mm:ss` (Org 시간대)                                                  |
| `results[].SoNo`·`SoSeq`·`Rev` | 요청 값 그대로                                                                      |
| `results[].CRMSoProdID`        | 성공 시 `OrderProduct__c.Id`, 실패 시 요청 값                                       |
| `results[].operation`          | `insert` (요청 `CRMSoProdID` 가 null) / `update` / `delete` — 검증 실패 라인은 없음 |
| `results[].success`·`errors[]` | 성공 여부, 검증 메시지 또는 DML 오류 메시지                                         |

결과 순서는 요청 순서가 아니다: 검증 실패 라인 → upsert 결과 → delete 결과 순으로 쌓인다. ERP 는 `SoNo`·`SoSeq`·`Rev` 로 대조해야 한다.

### 4.1 코드 매핑

코드값은 변환 없이 그대로 넣는다. 대상 필드가 Global Value Set 선택목록이라 목록에 없는 값은 그 라인이 DML 오류로 실패한다 (`force-app/main/default/globalValueSets/<이름>`).

| 상대 코드                                                                                                          | 의미                                                                                                              | Salesforce 값 (API)      | 비고                                                    |
| ------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------- | ------------------------ | ------------------------------------------------------- |
| `ERPIFFlag = DELETE`                                                                                               | 수주품목 삭제                                                                                                     | `OrderProduct__c` delete | `CRMSoProdID` 필수                                      |
| `ERPIFFlag` (그 밖, null 포함)                                                                                     | 등록·수정                                                                                                         | upsert                   |                                                         |
| `NoOppty = Y`                                                                                                      | 기회 없는 수주                                                                                                    | 기회 검증·매핑 생략      |                                                         |
| `SoType` DMO·GMO·ASY·ASYG·ASN·ASNG·CSO·ASO·ESO·FSO                                                                 | 국내수주·국외수주·국내유상A/S·국외유상A/S·국내무상A/S·국외무상A/S·국내무상Sample·국외무상Sample·개발 JOB·선행수주 | 같은 값 (GVS `So_Type`)  | `ASY`·`ASYG` 는 연결 Case 의 `Final_Charge_Yn__c = 'Y'` |
| `CoCd` 1000                                                                                                        | 법인                                                                                                              | `1000` (GVS `Co_Cd`)     | 현재 값 1개                                             |
| (그 밖 코드: EntCd·SaleDiv·QrcDiv·Currency·SoStatus·VatType·RepairCd·AcctCd·Revision·S043·Y_N·Department·Biz_Type) |                                                                                                                   | 같은 값                  | 값 목록은 각 GVS 파일. ERP 코드표와 대조 확인 필요      |

## 5. 페이로드 예시 (가상 데이터)

요청 (JSON 배열, 라인 1건 = 수주품목 1건)

```json
[
  {
    "CoCd": "1000",
    "CRMOpptyID": "",
    "OpptyNo": "OPP-000123",
    "CRMSoID": "",
    "CRMSoProdID": "",
    "SoNo": "SO209901010001",
    "SoSeq": 1,
    "Rev": 0,
    "SoType": "DMO",
    "SoldCust": "C0000001",
    "MidCust": "",
    "UseCust": "C0000002",
    "ItemCd": "ITEM-0001",
    "DwgNo": "DWG-TEST-01",
    "ProjectCd": "",
    "EntCd": "10",
    "SaleDuty": "E0001",
    "SoAdmin": "E0002",
    "SaleDiv": "1",
    "QrcDiv": "Q",
    "ExchRate": 1.0,
    "Currency": "KRW",
    "SoDt": "2099-01-01",
    "SoQty": 2,
    "DeliveryDt": "2099-02-01",
    "SOPrice": 1000.0,
    "SOAmt": 2000.0,
    "RepairReqNo": "",
    "ERPIFFlag": "INSERT",
    "NoOppty": "N"
  },
  {
    "CoCd": "1000",
    "CRMSoProdID": "a0Bxx0000000001AAA",
    "SoNo": "SO209901010002",
    "SoSeq": 1,
    "Rev": 1,
    "ERPIFFlag": "DELETE"
  }
]
```

응답

```json
{
  "status": 200,
  "message": "Upsert processed",
  "successCount": 2,
  "failureCount": 0,
  "results": [
    {
      "SoNo": "SO209901010001",
      "SoSeq": 1,
      "Rev": 0,
      "success": true,
      "CRMSoProdID": "a0Bxx0000000002AAA",
      "operation": "insert",
      "errors": []
    },
    {
      "SoNo": "SO209901010002",
      "SoSeq": 1,
      "Rev": 1,
      "success": true,
      "CRMSoProdID": "a0Bxx0000000001AAA",
      "operation": "delete",
      "errors": []
    }
  ],
  "timestamp": "2099-01-01 10:00:00"
}
```

예외 응답 (HTTP 500)

```json
{
  "status": 500,
  "message": "Internal Server Error / <예외 메시지>",
  "successCount": null,
  "failureCount": null,
  "results": null,
  "timestamp": "2099-01-01 10:00:00"
}
```

코드값(`EntCd`·`SaleDiv`·`QrcDiv` 등)은 예시이며 실제 GVS 값으로 바꿔야 한다.

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                                                                        | 근거                                                                             |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| 1회 건수 / 1일 건수 / 피크 | 확인 필요 (코드상 1회 건수 제한 없음)                                                                                     | `Ctr_UpdateOrderProduct` — 배열 전체를 한 트랜잭션에서 처리                      |
| 호출 수 (일)               | 확인 필요                                                                                                                 | `Log__c` InboundAPI 건수로 산정 가능 (`ClassName__c = 'Ctr_UpdateOrderProduct'`) |
| 응답 시간 · 타임아웃       | 확인 필요 (ERP 쪽 타임아웃)                                                                                               | 동기 Apex 트랜잭션 CPU 10초                                                      |
| 대량 처리                  | 한 요청 = 한 트랜잭션. 요청당 SOQL 8회 + 트리거 SOQL, DML: Order upsert·OrderProduct upsert·delete·Case update·Log insert | DML 10,000행·SOQL 100회·Heap 6MB 한도. `User` 는 전체 조회(필터 없음)            |

## 7. 오류 처리 · 재처리

| 상황                                                                       | 감지                                       | 처리                                                                                                  | 재시도                      | 기록                                               | 사용자·운영 알림        |
| -------------------------------------------------------------------------- | ------------------------------------------ | ----------------------------------------------------------------------------------------------------- | --------------------------- | -------------------------------------------------- | ----------------------- |
| JSON 형식·유형 오류 (예: 정수 자리에 소수, 날짜 형식 다름)                 | 역직렬화 예외 → `catch (Exception e)`      | 전체 요청 실패, HTTP 500, `results = null`                                                            | ERP 재전송 (방식 확인 필요) | `Log__c` Status=Error, `ExceptionMessage__c`       | 없음 (코드상 알림 없음) |
| 필수값 누락·참조 키 미존재 (계정·사번·기회·프로젝트)                       | 코드 검증                                  | 해당 라인만 `success=false`, 나머지 처리. HTTP 200                                                    | ERP 가 수정 후 재전송       | 응답 `errors[]`, 요청·응답 전문이 `Log__c` 에 남음 | 없음                    |
| `DELETE` 인데 `CRMSoProdID` 없음                                           | 코드 검증                                  | 라인 실패 (메시지 `CRMSoProdID is Not Null when ERPIFFlag is DELETE`)                                 | ERP 재전송                  | 응답                                               | 없음                    |
| DML 실패 (선택목록 값 없음, Unique `PK__c` 중복, 유효성 규칙, 트리거 오류) | `Database.upsert/delete(..., false)` 결과  | 라인별 실패 응답, 나머지 커밋 (부분 성공)                                                             | ERP 재전송                  | 응답 `errors[]`                                    | 없음                    |
| `Order` upsert 실패                                                        | `Database.upsert(liUpsertOrder, false)`    | **`System.debug` 만 하고 응답에 넣지 않음.** 해당 라인의 `Order__c` 는 비거나(신규) 요청 `CRMSoID` 값 | 없음                        | 없음 (디버그 로그뿐)                               | 없음                    |
| 그 밖 예외 (트리거에서 처리 안 된 예외 등)                                 | `catch (Exception e)`                      | HTTP 500. 예외 전 커밋된 DML 은 롤백되지 않음 (예외를 잡고 정상 반환)                                 | ERP 재전송                  | `Log__c` Error                                     | 없음                    |
| 중복 수신                                                                  | `CRMSoProdID` (Id upsert) + `PK__c` Unique | `CRMSoProdID` 가 있으면 같은 결과로 update. 없으면 insert 시도 → `PK__c` 중복으로 실패                | —                           | 응답                                               |                         |

- 멱등성 키: `OrderProduct__c.Id`(`CRMSoProdID`, ERP 가 응답에서 받아 저장해야 함) + `OrderProduct__c.PK__c`(Unique). `Order` 는 `So_No__c`(External ID, Unique).
- 재처리 방법: Salesforce 쪽 재처리 기능 없음. ERP(중계서버) 재전송 — ERP 쪽 재전송 절차 확인 필요.
- 로그: `Log.createLog` 가 요청·응답 **전문**을 `Log__c.RequestBody__c`·`ResponseBody__c` 에 저장한다 (키만 남기는 기준과 다름). `Log.createLog` 는 자체 예외를 삼킨다.

## 8. 테스트

| 구분             | 내용                                                                                                                                             | 위치                                            |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------- |
| 단위             | `RestContext` 직접 설정 후 `doPost` 호출: 정상(update 2건), 예외, 검증 실패. **Assert 없음** (커버리지용) — 응답 내용·DML 결과를 확인하지 않는다 | `Ctr_UpdateOrderProduct_Test` (apiVersion 64.0) |
| 단위 (미작성)    | 신규 insert·DELETE·`NoOppty=Y`·`Currency` 키 치환·Order 신규 생성·PK 중복·200건                                                                  | —                                               |
| SIT 연동         | 확인 필요                                                                                                                                        | `docs/test/` 미작성                             |
| 상대 테스트 환경 | 확인 필요 (ERP 개발계·중계서버 → Sandbox 연결 여부)                                                                                              |                                                 |

## 9. 전환 (오픈)

AS-IS 운영 중이라 오픈 작업 대신 현재 운영에 필요한 설정을 적는다.

| 순서 | 작업                                                                                                            | 담당      | 시점      |
| ---- | --------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Connected App(또는 External Client App) — OAuth 흐름·IP 정책                                  | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): 연동 사용자 (Profile `Minimum Access - API Only Integrations` 로 추정) 활성                   | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `API_Permission_Set` 할당, `Ctr_UpdateOrderProduct` Apex 클래스 접근 부여 위치                | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): ERP 사번이 `User.Emp_No__c` 에, 거래처코드가 `Account.Cust_Cd__c` 에 들어 있어야 함 (참조 키) | 확인 필요 | 확인 필요 |
| 5    | 운영 설정 (현행): Sandbox 갱신 후 ERP 테스트 연결 대상 전환                                                     | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                                                              | 상대              | 담당       | 기한 |
| --- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- | ---------- | ---- |
| 1   | Connected App·연동 사용자·Apex 클래스 접근 권한 부여 위치 (force-app 에 없음, `API_Permission_Set` 에 classAccesses 없음)                                                         | Salesforce 관리자 | {PL}       |      |
| 2   | 연동 사용자 PS 에 `ModifyAllData`·`ViewAllData`·`ModifyMetadata` — 최소 권한 원칙과 다름. `with sharing` 이 실질적으로 효과 없음                                                  | Salesforce 관리자 | {PL}       |      |
| 3   | 프로젝트 매핑: `Project_Cd__c IN :sProjectCd` 로 조회하고 맵 키는 `Project_No__c`(AutoNumber) — 두 값이 같은 레코드만 매핑된다. ERP 가 보내는 `ProjectCd` 가 어느 값인지          | ERP               | {ERP 담당} |      |
| 4   | Seal List 매핑 키: Asset 은 `Item_No__c + Dwg_No__c + Account.Cust_Cd__c`, 요청은 `EquipItemCd + DwgNo + UseCust 거래처의 Rep_Cust_Cd__c` — Asset 거래처가 대표거래처일 때만 일치 | 업무              | {PL}       |      |
| 5   | `Order` upsert 실패가 응답·로그에 남지 않음                                                                                                                                       | 개발              | {PL}       |      |
| 6   | `User.Emp_No__c` 는 Unique 아님, 비활성 사용자 포함 전체 조회 — 중복 사번·비활성 소유자 지정 가능성                                                                               | 업무              | {PL}       |      |
| 7   | 결과 순서가 요청 순서와 다름 — ERP 가 `SoNo`·`SoSeq`·`Rev` 로 대조하는지                                                                                                          | ERP               | {ERP 담당} |      |
| 8   | 호출 빈도·1회 건수·ERP 타임아웃·재전송 정책                                                                                                                                       | ERP               | {ERP 담당} |      |
| 9   | ERP 원본 컬럼 유형·길이, 코드표와 GVS 값 일치 여부                                                                                                                                | ERP               | {ERP 담당} |      |
| 10  | (관찰) `TriggerHandler_OrderProduct.buildCompletedCases` 의 `op.So_Type__c != '\tFSO'` (탭 문자 포함) — 항상 참이라 FSO 도 `Final_Charge_Yn__c` 를 덮어씀                         | 개발              | {PL}       |      |
| 11  | `Log__c` 에 요청 전문 저장 — 보관 기간·정리 배치, 개인정보 포함 여부                                                                                                              | Salesforce 관리자 | {PL}       |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
