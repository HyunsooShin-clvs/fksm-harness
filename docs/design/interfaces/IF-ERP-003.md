# IF-ERP-003 수주 등록 정의서

| 항목          | 내용                                                                                        |
| ------------- | ------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-003                                                                                  |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                 |
| 방향          | Outbound (Salesforce → ERP)                                                                 |
| 상대 시스템   | FKSM ERP (CRMIF.ksm.co.kr) (담당 확인 필요)                                                 |
| 방식          | REST (HttpRequest, JSON 배열)                                                               |
| 실행          | 화면 호출 (동기) — 기회 Quick Action `수주등록`                                             |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                   |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                  |

## 1. 개요

영업 담당자가 기회 화면의 `수주등록` 액션에서 수주(Order)·수주항목(`OrderProduct__c`)을 만들면, 같은 화면이 곧바로 ERP 수주등록 API 를 호출한다. ERP 가 성공을 돌려주면 기회에 `Is_Complete_Order__c = true` 를 표시하고, 실패하면 방금 만든 수주·수주항목을 삭제한다.

- IF-ERP-003 은 기준 설계 v0.2 `automation.md` §5 에서 같은 인터페이스(`/api/salesorder`, `Ctr_CreateOrder`)에 붙인 번호다 (ADR 0003 도 이 번호를 쓴다). 이 문서는 현행(AS-IS) 동작이고, 2차(REQ-SAL-011) 변경은 이 문서를 개정한다. ADR 0003 (삭제 플래그 행 단가 0) 은 TO-BE 사항으로 이 문서에 반영하지 않았다.

## 2. 흐름

```mermaid
sequenceDiagram
  participant U as 사용자 (LWC create_Order)
  participant SF as Salesforce (Ctr_CreateOrder)
  participant ERP as FKSM ERP
  U->>SF: getOpportunity(recordId)
  SF-->>U: 기회·기회제품·Case 매핑 정보
  U->>SF: createRecord(liDatas)
  SF->>SF: 검증 → Order·OrderProduct__c insert, OLI Is_Order_Completed__c = true
  SF-->>U: {Order, OrderProduct__c Ids}
  U->>SF: requestAPI(mData)
  SF->>ERP: POST /api/salesorder [수주항목 배열]
  ERP-->>SF: HTTP 상태
  alt 2xx
    SF->>SF: Opportunity.Is_Complete_Order__c = true
  else 그 밖
    SF->>SF: Order·OrderProduct__c delete
  end
  SF->>SF: Log__c (OutboundAPI)
  SF-->>U: {label, status, statusCode, message}
```

| 단계 | 처리                                                                                                                                                                  | 구현 위치 (Salesforce)                                                    |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| 1    | 화면 열기 (기회 레코드 페이지)                                                                                                                                        | Quick Action `Opportunity.Create_Order` (`수주등록`) → LWC `create_Order` |
| 2    | 기회·기회제품 조회, `Repair_No__c` 로 Case 자동 매핑                                                                                                                  | `Ctr_CreateOrder.getOpportunity`                                          |
| 3    | 거래처·사용처·담당자 사번·프로젝트 검증 후 Order·`OrderProduct__c` insert, 선택한 `OpportunityLineItem.Is_Order_Completed__c = true` update, 필수값(수식 포함) 재검증 | `Ctr_CreateOrder.createRecord` (별도 Apex 트랜잭션)                       |
| 4    | 요청 body 생성 (수주항목 1건당 1개, 항목 없으면 헤더 1개) 후 POST                                                                                                     | `Ctr_CreateOrder.requestAPI` → `buildOrderRequestBody`                    |
| 5    | 2xx → `Opportunity.Is_Complete_Order__c = true` / 그 밖 → Order·`OrderProduct__c` delete                                                                              | `Ctr_CreateOrder.requestAPI`                                              |
| 6    | 401 → 토큰 재발급 시도                                                                                                                                                | `Ctr_GetAccessToken.getAccessToken`                                       |
| 7    | 로그                                                                                                                                                                  | `Log.createLog` → `Log__c` (Record Type `OutboundAPI`)                    |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                           |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | 코드 상수 `http://CRMIF.ksm.co.kr:8080/api/salesorder` (`Ctr_CreateOrder.ENDPOINT`). `FKSM_API_KEY__c` 를 쓰지 않음 → Sandbox 에서도 같은 주소 호출                          |
| HTTP 메서드        | POST                                                                                                                                                                         |
| 헤더               | `Content-Type: application/json`, `Authorization: Bearer <FKSM_ACCESS_TOKEN__c.access_token__c>` (토큰 조회 `WITH USER_MODE`, 없으면 `Bearer null`)                          |
| 인증               | Named Credential 없음. Custom Setting `FKSM_ACCESS_TOKEN__c` 토큰 (발급·갱신 `Ctr_GetAccessToken`, `Scheduler_AccessToken`). 비밀값은 문서에 적지 않음                       |
| 타임아웃           | 지정 안 함 (Apex 기본 10초)                                                                                                                                                  |
| 연동 사용자 · 권한 | 화면을 쓴 사용자 본인 (`with sharing`, SOQL `WITH USER_MODE`). 토큰 Custom Setting 을 USER_MODE 로 읽으므로 사용자에게 Custom Setting 읽기 권한이 필요할 수 있음 (확인 필요) |
| 네트워크           | Remote Site `FKSM_Auth_Test` (`http://`, 평문)                                                                                                                               |

## 4. 필드 매핑

요청 배열의 원소 1개 = `OrderProduct__c` 1건 (헤더 필드는 원소마다 반복). 수주항목이 없으면 헤더만 담은 원소 1개(`CRMSoProdID = ""`).

| #   | 상대 필드                | 유형·길이 | 필수        | Salesforce 필드 (API Name)                                                             | 유형·길이                                  | 변환 규칙                                                                                 | 기준 |
| --- | ------------------------ | --------- | ----------- | -------------------------------------------------------------------------------------- | ------------------------------------------ | ----------------------------------------------------------------------------------------- | ---- |
| 1   | `CoCd`                   | 확인 필요 | 확인 필요   | `Order.Co_Cd__c`                                                                       | Picklist (전역 `Co_Cd`)                    | 그대로                                                                                    | 운영 |
| 2   | `CRMOpptyID`             | 확인 필요 | 확인 필요   | `Order.OpportunityId`                                                                  | Id(18)                                     | 그대로                                                                                    | 운영 |
| 3   | `OpptyNo`                | 확인 필요 | 확인 필요   | `Opportunity.Opportunity_No__c`                                                        | AutoNumber                                 | 그대로                                                                                    | 운영 |
| 4   | `CRMSoID`                | 확인 필요 | 확인 필요   | `Order.Id`                                                                             | Id(18)                                     | 그대로                                                                                    | 운영 |
| 5   | `SoType`                 | 확인 필요 | Y (SF 검증) | `Order.So_Type__c`                                                                     | Picklist (전역 `So_Type`)                  | 그대로                                                                                    | 운영 |
| 6   | `SoldCust`               | 확인 필요 | Y (SF 검증) | `Order.F_Cust_Cd__c`                                                                   | Formula(Text) = `Account.Cust_Cd__c`       | 그대로                                                                                    | 운영 |
| 7   | `MidCust`                | 확인 필요 | 확인 필요   | `Order.F_Mid_Cust_Cd__c`                                                               | Formula(Text) = `Mid_Cust__r.Cust_Cd__c`   | 그대로                                                                                    | 운영 |
| 8   | `UseCust`                | 확인 필요 | Y (SF 검증) | `Order.F_Use_Cust_Cd__c`                                                               | Formula(Text) = `Use_Cust__r.Cust_Cd__c`   | 그대로                                                                                    | 운영 |
| 9   | `ProjectCd`              | 확인 필요 | 확인 필요   | `Order.F_Project_Cd__c`                                                                | Formula(Text) = `Project__r.Project_Cd__c` | 그대로                                                                                    | 운영 |
| 10  | `EntCd`                  | 확인 필요 | Y (SF 검증) | `Order.Ent_Cd__c`                                                                      | Picklist (전역 `Demand_Code`)              | 그대로                                                                                    | 운영 |
| 11  | `SoAdmin`                | 확인 필요 | Y (SF 검증) | `Order.F_SoAdmin_EmpNo__c`                                                             | Formula(Text) = `Owner:User.Emp_No__c`     | 그대로                                                                                    | 운영 |
| 12  | `SaleDiv`                | 확인 필요 | Y (SF 검증) | `Order.Sale_Div__c`                                                                    | Picklist (전역 `Unit_Price_Division`)      | 그대로                                                                                    | 운영 |
| 13  | `QrcDiv`                 | 확인 필요 | Y (SF 검증) | `Order.QRC_Division__c`                                                                | Picklist (전역 `QRC_Division`)             | 화면 기본값은 사용처 `Account.Use_Cust_Qrc_Div__c` Label 로 찾은 값                       | 운영 |
| 14  | `ExchRate`               | 확인 필요 | 확인 필요   | `Order.Exch_Rate__c`                                                                   | Number(8,4)                                | 그대로                                                                                    | 운영 |
| 15  | `Currency`               | 확인 필요 | 확인 필요   | `Order.Currency__c`                                                                    | Picklist (전역 `Base_Currency_Unit`)       | 그대로                                                                                    | 운영 |
| 16  | `SoDt`                   | 확인 필요 | Y (SF 검증) | `Order.EffectiveDate`                                                                  | Date                                       | JSON 직렬화 (`yyyy-MM-dd`)                                                                | 운영 |
| 17  | `DeliveryDt`             | 확인 필요 | Y (SF 검증) | `Order.Delivery_Dt__c`                                                                 | Date                                       | 동일                                                                                      | 운영 |
| 18  | `InDt`                   | 확인 필요 | 확인 필요   | (계산)                                                                                 | —                                          | `Date.today()`                                                                            | 운영 |
| 19  | `UpDt`                   | 확인 필요 | 확인 필요   | (계산)                                                                                 | —                                          | `Date.today()`                                                                            | 운영 |
| 20  | `SoNo` / `SoSeq` / `Rev` | 확인 필요 | 확인 필요   | (상수)                                                                                 | —                                          | `""` 고정                                                                                 | 운영 |
| 21  | `VatType`                | 확인 필요 | 확인 필요   | `Order.Account.Vat_Type__c`                                                            | Picklist (전역 `Vat_Type`, 필수)           | 그대로. 수주항목이 없을 때는 보내지 않음                                                  | 운영 |
| 22  | `CRMSoProdID`            | 확인 필요 | 확인 필요   | `OrderProduct__c.Id`                                                                   | Id(18)                                     | 항목 없으면 `""`                                                                          | 운영 |
| 23  | `Itemcd`                 | 확인 필요 | 확인 필요   | `OrderProduct__c.Item_Cd__c`                                                           | Text(50)                                   | 그대로 (키 철자 `Itemcd`)                                                                 | 운영 |
| 24  | `CustItemCd`             | 확인 필요 | 확인 필요   | `OrderProduct__c.Cust_Item_Cd__c`                                                      | Text(50)                                   | 그대로                                                                                    | 운영 |
| 25  | `SoQty`                  | 확인 필요 | 확인 필요   | `OrderProduct__c.So_Qty__c`                                                            | Number(18,0)                               | 그대로                                                                                    | 운영 |
| 26  | `SoPrice`                | 확인 필요 | 확인 필요   | `OrderProduct__c.SOPrice__c`                                                           | Number(18,2)                               | 그대로. 화면 기본값: 기회 통화 KRW 면 OLI `Unit_Price__c`, 아니면 `Unit_Price_Foreign__c` | 운영 |
| 27  | `SoAmt`                  | 확인 필요 | 확인 필요   | `OrderProduct__c.SOAmt__c`                                                             | Number(18,2)                               | 동일 (`Total_Price__c` / `Total_Price_Foreign__c`)                                        | 운영 |
| 28  | `EquipItemCd`            | 확인 필요 | 확인 필요   | `OrderProduct__c.EquipItem_Cd__c`                                                      | Text(255)                                  | 그대로                                                                                    | 운영 |
| 29  | `RepairReqNo`            | 확인 필요 | 확인 필요   | `OrderProduct__c.Case__r.Repair_Req_No__c` → 없으면 `OrderProduct__c.Repair_Req_No__c` | Text(255) / Text(255)                      | Case 매핑 우선, 미매핑 시 텍스트                                                          | 운영 |
| 30  | `QRCAssyYn`              | 확인 필요 | 확인 필요   | `OrderProduct__c.QRC_Make_Yn__c`                                                       | Picklist (전역 `Y_N`)                      | 그대로                                                                                    | 운영 |

### 응답 매핑

응답 body 는 파싱하지 않는다 (HTTP 상태만 사용, 4xx·5xx 는 body 를 사용자 메시지에 붙임). 2xx 이면 `Opportunity.Is_Complete_Order__c` (Checkbox "수주등록 완료") = true. ERP 수주번호(`SoNo` 등)를 받아 저장하는 처리 없음.

### 4.1 코드 매핑

코드 변환 없음. Picklist 는 전역 값 집합의 API 값을 그대로 보낸다 (`So_Type`, `Demand_Code`, `Unit_Price_Division`, `QRC_Division`, `Base_Currency_Unit`, `Vat_Type`, `Y_N`). ERP 코드와 같은지 확인 필요.

## 5. 페이로드 예시 (가상 데이터)

요청

```json
[
  {
    "CoCd": "1000",
    "CRMOpptyID": "006xx0000000001AAA",
    "OpptyNo": "OPP-000001",
    "CRMSoID": "801xx0000000001AAA",
    "SoType": "10",
    "SoldCust": "C900001",
    "MidCust": null,
    "UseCust": "C900002",
    "ProjectCd": null,
    "EntCd": "D01",
    "SoAdmin": "E0001",
    "SaleDiv": "01",
    "QrcDiv": "Q1",
    "ExchRate": 1.0,
    "Currency": "KRW",
    "SoDt": "2026-01-10",
    "DeliveryDt": "2026-02-10",
    "InDt": "2026-01-10",
    "UpDt": "2026-01-10",
    "SoNo": "",
    "SoSeq": "",
    "Rev": "",
    "VatType": "V1",
    "CRMSoProdID": "a0Axx0000000001AAA",
    "Itemcd": "TEST-ITEM-0001",
    "CustItemCd": "CM-0001",
    "SoQty": 2,
    "SoPrice": 1000000.0,
    "SoAmt": 2000000.0,
    "EquipItemCd": "EQ-TEST-01",
    "RepairReqNo": null,
    "QRCAssyYn": "N"
  }
]
```

응답 — 코드가 body 를 읽지 않아 구조 확인 필요. 화면에 돌려주는 값은 아래 형태다.

```json
{
  "label": "성공",
  "status": "success",
  "statusCode": 200,
  "message": "수주등록을 성공했습니다"
}
```

## 6. 건수 · 주기 · 한도

| 항목                 | 값                                                        | 근거         |
| -------------------- | --------------------------------------------------------- | ------------ |
| 1회 건수             | 수주 1건 + 선택한 수주항목 수만큼 배열 원소 (1회 callout) | `requestAPI` |
| 1일 건수 / 피크      | 확인 필요 (`Log__c` ClassName=`Ctr_CreateOrder` 집계)     |              |
| 응답 시간 · 타임아웃 | 타임아웃 미지정 (기본 10초)                               |              |
| 대량 처리            | 없음 (화면 1건)                                           |              |

## 7. 오류 처리 · 재처리

| 상황                                                                          | 감지                            | 처리                                      | 재시도                    | 기록                              | 사용자·운영 알림                                 |
| ----------------------------------------------------------------------------- | ------------------------------- | ----------------------------------------- | ------------------------- | --------------------------------- | ------------------------------------------------ |
| 생성 전 검증 실패 (거래처코드·사용여부·UNKNOWN·사번·Major 프로젝트 코드/승인) | `createRecord` 검증             | `AuraHandledException`, 레코드 생성 안 함 | —                         | 없음                              | 오류 토스트 (사유 문구)                          |
| 수식 필수값 누락                                                              | `createRecord` insert 후 재조회 | 예외 → 트랜잭션 롤백                      | —                         | 없음                              | "필수값이 누락되었습니다: …"                     |
| 2xx                                                                           | HTTP 상태                       | `Opportunity.Is_Complete_Order__c = true` | —                         | `Log__c` Success                  | 성공 토스트, 기회 화면 이동                      |
| 401                                                                           | HTTP 상태                       | Order·수주항목 delete 후 토큰 재발급 호출 | 없음 — 사용자가 다시 등록 | `Log__c` Error                    | "수주등록을 실패하였습니다. 다시 시도해 주세요." |
| 400                                                                           | HTTP 상태                       | Order·수주항목 delete                     | 없음                      | `Log__c` Error "Validation Error" | 필수값 안내 문구                                 |
| 기타 4xx / 5xx                                                                | HTTP 상태                       | Order·수주항목 delete                     | 없음                      | `Log__c` Error                    | 응답 body 를 붙인 오류 문구                      |
| 1xx·3xx 등 그 밖                                                              | HTTP 상태                       | Order·수주항목 delete, 빈 응답 반환       | 없음                      | 로그 없음                         | 화면 토스트 값 없음 (확인 필요)                  |
| 타임아웃·연결 실패                                                            | `Exception`                     | **Order·수주항목을 지우지 않음**          | 없음                      | `Log__c` Error "API Exception"    | 오류 토스트                                      |

- 멱등성 키: 명시적 키 없음. `CRMSoID`(Order Id)·`CRMSoProdID` 가 식별자로 가며, ERP 쪽 중복 처리 방식 확인 필요. 실패 후 재등록하면 새 Order Id 로 다시 보낸다.
- 재처리 방법: 사용자가 `수주등록` 을 다시 실행. 자동 재처리 없음.
- 관찰 사항 (코드 기준):
  - 실패 시 Order·수주항목만 삭제하고, `createRecord` 에서 바꾼 `OpportunityLineItem.Is_Order_Completed__c = true` 는 되돌리지 않는다.
  - 401 분기는 delete(DML) 뒤에 `Ctr_GetAccessToken.getAccessToken()` 의 callout 을 하므로 "uncommitted work pending" 예외가 나고 `Ctr_GetAccessToken` 안에서 잡혀 **토큰이 갱신되지 않는 것으로 보인다** (확인 필요, `Ctr_CreateOrder.requestAPI` 416~421행).
  - 예외(타임아웃 등) 시 ERP 는 받았을 수도 있는데 Salesforce 에는 Order 가 남고 기회 플래그는 false 인 상태가 된다.

## 8. 테스트

| 구분             | 내용                                                                                                                                               | 위치                   |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------- |
| 단위             | 내부 `MockHttpCallout` — 기회 조회, 레코드 생성(항목 있음/없음/bulk), API 200(v1·v2), 400, 4xx, 500, 401, bulk, Case 조회 (21개 메서드, Assert 47) | `Ctr_CreateOrder_Test` |
| SIT 연동         | 확인 필요                                                                                                                                          | `docs/test/`           |
| 상대 테스트 환경 | 확인 필요 (코드 상수가 운영 주소 하나뿐)                                                                                                           |                        |

## 9. 전환 (오픈)

AS-IS 운영 중이므로 현행 운영 설정을 적는다.

| 순서 | 작업                                                                                                                                     | 담당      | 시점      |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Remote Site `FKSM_Auth_Test` (`http://CRMIF.ksm.co.kr:8080`) 활성                                                      | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): `FKSM_ACCESS_TOKEN__c` 레코드 (토큰), `FKSM_API_KEY__c` 레코드 (재발급용)                                              | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `Scheduler_AccessToken` 스케줄 등록                                                                                    | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): 기회 페이지 레이아웃·Lightning 페이지에 Quick Action `Create_Order` 배치, 사용자에게 Order·`OrderProduct__c` 생성 권한 | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                | 상대   | 담당      | 기한 |
| --- | ------------------------------------------------------------------------------------------------------------------- | ------ | --------- | ---- |
| 1   | ERP 쪽 필드 유형·길이·필수, 응답 구조 (수주번호 회신 여부)                                                          | ERP    | 확인 필요 |      |
| 2   | 같은 `CRMSoID`/`CRMSoProdID` 재전송·실패 후 재등록 시 ERP 중복 처리                                                 | ERP    | 확인 필요 |      |
| 3   | 실패 시 `OpportunityLineItem.Is_Order_Completed__c` 가 true 로 남는 문제 (재등록 화면에서 해당 품목 선택 가능 여부) | PL     | 확인 필요 |      |
| 4   | 401 시 토큰 재발급이 실제로 되는지 (`Log__c` ClassName=`Ctr_GetAccessToken` 의 예외 기록 확인)                      | PL     | 확인 필요 |      |
| 5   | 타임아웃(기본 10초) 시 ERP 처리 여부와 Salesforce Order 잔존 데이터 정리 방법                                       | ERP·PL | 확인 필요 |      |
| 6   | 엔드포인트 코드 상수 — Sandbox 에서 운영 ERP 호출                                                                   | PL     | 확인 필요 |      |
| 7   | `http://` 평문 전송                                                                                                 | ERP    | 확인 필요 |      |
| 8   | 전역 값 집합 API 값과 ERP 코드 일치 여부                                                                            | ERP    | 확인 필요 |      |
| 9   | 2차 REQ-SAL-011 에서 이 정의서를 개정할 때 ADR 0003(삭제 플래그 행 단가 0) 반영 범위                                | PL     | 확인 필요 |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
