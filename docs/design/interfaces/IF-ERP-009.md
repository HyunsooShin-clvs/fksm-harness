# IF-ERP-009 Case Remark 수신 정의서

| 항목          | 내용                                                                                        |
| ------------- | ------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-009                                                                                  |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                 |
| 방향          | Inbound (ERP → Salesforce)                                                                  |
| 상대 시스템   | FKSM ERP ({ERP 담당 부서·업체} 확인 필요)                                                   |
| 방식          | REST (Apex REST, JSON 배열)                                                                 |
| 실행          | 실시간 (ERP 호출)                                                                           |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                   |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                  |

> 근거 소스: `force-app/main/default/classes/Server_CaseRemark.cls` (운영 Org retrieve 2026-12-08, commit 28db868). 반대 방향(Salesforce → ERP Remark 전송)은 `Que_CaseRemarkErpSync` 이다.

## 1. 개요

ERP 에서 입력·수정·삭제된 Repair/AS 비고(Remark, 구분 영업 `S`/생산 `W`)를 Salesforce `Case_Remark__c` 로 받아 등록·수정·삭제한다. 부모 Case 는 요청서번호(`RepairReqNo` → `Case.Repair_Req_No__c`)로 찾고, 기존 Remark 는 Salesforce Id(`CRMRemarkId`)로만 찾는다. 업무 시점(ERP 저장 즉시/주기 전송)은 확인 필요.

## 2. 흐름

```mermaid
sequenceDiagram
  participant ERP as FKSM ERP
  participant SF as Salesforce (Server_CaseRemark)
  participant DB as Case_Remark__c
  ERP->>SF: POST /services/apexrest/caseremark/update (Remark 배열)
  SF->>SF: JSON 역직렬화 (List<CaseRemarkDTO>)
  SF->>DB: 참조 조회 (User 전체, Case.Repair_Req_No__c)
  SF->>DB: Case_Remark__c upsert (Id 기준) / delete (ERPIFFlag=D)
  DB-->>DB: Tri_CaseRemark — ERP 재전송은 연동 사용자면 생략
  SF->>DB: Log__c (InboundAPI) insert
  SF-->>ERP: 200 ApiResponse (건별 success·errors) / 500 (예외)
```

| 단계 | 처리                                                                                                                                                                                                                                                                                                                                              | 구현 위치 (Salesforce)      |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------- |
| 1    | 요청 본문을 `List<CaseRemarkDTO>` 로 역직렬화                                                                                                                                                                                                                                                                                                     | `Server_CaseRemark.doPost`  |
| 2    | 참조 조회: `User`(전체, `Emp_No__c` — 결과는 쓰지 않음), `Case`(`Repair_Req_No__c IN :sRepairReqNo`)                                                                                                                                                                                                                                              | `Server_CaseRemark.doPost`  |
| 3    | 검증: `CoCd`·`RemarkDiv` 필수, `RepairReqNo` 가 있는데 Case 가 없으면 실패                                                                                                                                                                                                                                                                        | `Server_CaseRemark.doPost`  |
| 4    | `ERPIFFlag = 'D'` → `Case_Remark__c(Id = CRMRemarkId)` 삭제 목록. 그 밖 → `Case_Remark__c` 구성 (Id = `CRMRemarkId` 있으면)                                                                                                                                                                                                                       | `Server_CaseRemark.doPost`  |
| 5    | `Database.upsert(liUpsertCaseRemarks, false)` (Id 기준), `Database.delete(liDeleteCaseRemarks, false)` → 건별 결과                                                                                                                                                                                                                                | `Server_CaseRemark.doPost`  |
| 6    | 후속 자동화 `Tri_CaseRemark` → `TriggerHandler_CaseRemark`: before insert/update — `In_Dept_Cd__c` 가 비면 Owner(연동 사용자)의 `Department__c` 로 채움. after insert/update/delete 의 ERP 재전송(`Que_CaseRemarkErpSync`)과 before delete 의 생산(`W`) 삭제 차단은 실행 사용자 Profile 이 `Minimum Access - API Only Integrations` 이면 건너뛴다 | `TriggerHandler_CaseRemark` |
| 7    | `Case_Remark__c` 에 Record-Triggered Flow 없음                                                                                                                                                                                                                                                                                                    | —                           |
| 8    | 요청·응답 전문을 `Log__c` (Record Type InboundAPI, `RelatedObject__c = 'Case_Remark__c'`) 로 저장                                                                                                                                                                                                                                                 | `Log.createLog`             |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `/services/apexrest/caseremark/update` (`@RestResource(urlMapping='/caseremark/update')`)                                                                                                                                                                                                                                                                                                                                                                              |
| HTTP 메서드        | POST (`@HttpPost doPost`)                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| 클래스 실행 모드   | `global with sharing`, apiVersion 66.0 (`Server_CaseRemark.cls-meta.xml`). SOQL·DML 에 `USER_MODE` 지정 없음                                                                                                                                                                                                                                                                                                                                                           |
| 인증               | Inbound: OAuth 2.0 (Connected App / External Client App) + 연동 사용자 — force-app 에 Connected App 메타데이터 없음. **Connected App · 연동 사용자 확인 필요**                                                                                                                                                                                                                                                                                                         |
| 연동 사용자 · 권한 | Profile `Minimum Access - API Only Integrations` 이어야 ERP 재전송이 생략된다 (`TriggerHandler_CaseRemark.API_PROFILE`, 테스트도 이 Profile 로 `runAs`). Permission Set `API_Permission_Set` (License `SalesforceAPIIntegrationPsl`) — `Case_Remark__c`·`Case`·`Log__c` CRUD + Modify All, 시스템 권한 `ModifyAllData`·`ViewAllData`·`ModifyMetadata`. `Case_Remark__c` 필드 권한(FLS)은 PS 에 없음. PS 에 `classAccesses` 없음 → Apex 클래스 접근 부여 위치 확인 필요 |
| 네트워크           | Inbound 라 Remote Site 불필요. IP 제한 확인 필요                                                                                                                                                                                                                                                                                                                                                                                                                       |

비밀값(Client Secret, 인증서, 비밀번호)은 문서에 적지 않는다.

## 4. 필드 매핑

- 상대 유형은 Apex DTO(`CaseRemarkDTO`) 역직렬화 형식. ERP 원본 유형·길이는 확인 필요. 기준 = 운영(AS-IS).
- 매칭(멱등성): **Id(`CRMRemarkId`) 기준 upsert만** 한다. `RemarkSeq` 나 `RepairReqNo + RemarkSeq` 로 기존 Remark 를 찾지 않으므로, `CRMRemarkId` 없이 다시 보내면 매번 새 Remark 가 생긴다. External ID 필드 없음.

| #   | 상대 필드                 | 유형·길이 | 필수                            | Salesforce 필드 (API Name)     | 유형·길이                   | 변환 규칙                                                                                  | 기준 |
| --- | ------------------------- | --------- | ------------------------------- | ------------------------------ | --------------------------- | ------------------------------------------------------------------------------------------ | ---- |
| 1   | `CRMRemarkId`             | String    | 수정·삭제 시 Y (코드 검증 없음) | `Case_Remark__c.Id`            | Id                          | 있으면 update/delete, 없으면 insert                                                        | 운영 |
| 2   | `CoCd`                    | String    | Y                               | `Case_Remark__c.CoCd__c`       | Picklist (GVS `Co_Cd`)      | 그대로                                                                                     | 운영 |
| 3   | `RepairReqNo`             | String    | N                               | `Case_Remark__c.Case__c`       | Lookup(Case)                | `Case.Repair_Req_No__c` 조회. 값이 있는데 Case 없으면 실패. **값이 없으면 Case 없이 저장** | 운영 |
| 4   | `RemarkSeq`               | Integer   | N                               | `Case_Remark__c.RemarkSeq__c`  | Number(18,0)                | 그대로                                                                                     | 운영 |
| 5   | `RemarkDiv`               | String    | Y                               | `Case_Remark__c.Div__c`        | Picklist (GVS `Case_Div`)   | 그대로                                                                                     | 운영 |
| 6   | `Remark`                  | String    | N                               | `Case_Remark__c.Remark__c`     | LongText(131072)            | 그대로                                                                                     | 운영 |
| 7   | `InDeptCd`                | String    | N                               | `Case_Remark__c.In_Dept_Cd__c` | Picklist (GVS `Department`) | 그대로. 비면 트리거가 Owner 부서로 채움                                                    | 운영 |
| 8   | `ERPIFFlag`               | String    | N                               | —                              | —                           | `D` 이면 삭제, 그 밖(테스트는 `I`·`U` 사용) 은 upsert                                      | 운영 |
| 9   | `InId`·`UpId`·`CRMIFFlag` | String    | N                               | —                              | —                           | 받지만 쓰지 않음 (`InId` 는 사용자 조회만 하고 매핑 안 함)                                 | 운영 |

**응답 (`ApiResponse` / `ResultDetail`)**

| 응답 키                                   | 값                                                                             |
| ----------------------------------------- | ------------------------------------------------------------------------------ |
| `status` / `message`                      | 200 `Upsert processed` / 500 `Internal Server Error / <예외 메시지>`           |
| `successCount`·`failureCount`·`timestamp` | 건수, `yyyy-MM-dd HH:mm:ss`                                                    |
| `results[].RepairReqNo`·`RemarkSeq`       | 요청 값 (검증 실패 건은 `RemarkSeq` 없음)                                      |
| `results[].CRMRemarkId`                   | 성공 시 `Case_Remark__c.Id`, 실패 시 요청 값                                   |
| `results[].operation`                     | `insert` (요청 `CRMRemarkId` null) / `update` / `delete` — 검증 실패 건은 없음 |
| `results[].success`·`errors[]`            | 성공 여부, 검증 메시지 또는 DML 오류                                           |

결과 순서: 검증 실패 건 → upsert 결과 → delete 결과 순.

### 4.1 코드 매핑

| 상대 코드                      | 의미      | Salesforce 값 (API)        | 비고                                                                    |
| ------------------------------ | --------- | -------------------------- | ----------------------------------------------------------------------- |
| `RemarkDiv = S`                | 영업      | `S` (GVS `Case_Div`)       |                                                                         |
| `RemarkDiv = W`                | 생산      | `W`                        | Salesforce 화면에서는 생성·삭제가 막혀 있고(트리거), 연동 사용자만 가능 |
| (그 밖 RemarkDiv)              |           | 거부 (DML 오류)            | GVS 제한 선택목록                                                       |
| `ERPIFFlag = D`                | 삭제      | delete                     |                                                                         |
| `ERPIFFlag` (그 밖, null 포함) | 등록·수정 | upsert                     |                                                                         |
| `CoCd` 1000                    | 법인      | `1000`                     |                                                                         |
| `InDeptCd`                     | 입력부서  | 같은 값 (GVS `Department`) | ERP 부서코드와 대조 확인 필요                                           |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
[
  {
    "CoCd": "1000",
    "CRMRemarkId": "",
    "RepairReqNo": "RR-2099-0001",
    "RemarkSeq": 1,
    "RemarkDiv": "W",
    "Remark": "테스트 분해 결과 기록",
    "InDeptCd": "D200",
    "InId": "E0003",
    "ERPIFFlag": "I"
  },
  {
    "CoCd": "1000",
    "CRMRemarkId": "a0Cxx0000000001AAA",
    "RepairReqNo": "RR-2099-0001",
    "RemarkSeq": 2,
    "RemarkDiv": "S",
    "Remark": "테스트 회신 수정",
    "ERPIFFlag": "U"
  },
  {
    "CoCd": "1000",
    "CRMRemarkId": "a0Cxx0000000002AAA",
    "RepairReqNo": "RR-2099-0001",
    "RemarkSeq": 3,
    "RemarkDiv": "S",
    "ERPIFFlag": "D"
  }
]
```

응답

```json
{
  "status": 200,
  "message": "Upsert processed",
  "successCount": 3,
  "failureCount": 0,
  "results": [
    {
      "RepairReqNo": "RR-2099-0001",
      "RemarkSeq": 1,
      "success": true,
      "CRMRemarkId": "a0Cxx0000000003AAA",
      "operation": "update",
      "errors": []
    },
    {
      "RepairReqNo": "RR-2099-0001",
      "RemarkSeq": 2,
      "success": true,
      "CRMRemarkId": "a0Cxx0000000001AAA",
      "operation": "update",
      "errors": []
    },
    {
      "RepairReqNo": "RR-2099-0001",
      "RemarkSeq": 3,
      "success": true,
      "CRMRemarkId": "a0Cxx0000000002AAA",
      "operation": "delete",
      "errors": []
    }
  ],
  "timestamp": "2099-01-01 10:00:00"
}
```

첫 건처럼 `CRMRemarkId` 를 빈 문자열로 보내면 신규 insert 여도 `operation` 이 `update` 로 표시된다 (코드가 `== null` 로 판정). null 로 보내면 `insert`.

검증 실패 예 (요청서번호에 해당하는 Case 없음)

```json
{
  "RepairReqNo": "RR-NOTEXIST",
  "success": false,
  "CRMRemarkId": null,
  "errors": ["Required Field: RepairReqNo is Not Null"]
}
```

## 6. 건수 · 주기 · 한도

| 항목                       | 값                                                                                         | 근거                                                                    |
| -------------------------- | ------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------- |
| 1회 건수 / 1일 건수 / 피크 | 확인 필요 (코드상 제한 없음). 테스트는 200건 insert·200건 delete 통과                      | `Server_CaseRemark_Test.testBulk200Inserts`, `testBulk200Deletes`       |
| 호출 수 (일)               | 확인 필요                                                                                  | `Log__c` InboundAPI (`ClassName__c = 'Server_CaseRemark'`) 로 산정 가능 |
| 응답 시간 · 타임아웃       | 확인 필요                                                                                  | 동기 Apex CPU 10초                                                      |
| 대량 처리                  | 한 요청 = 한 트랜잭션. 요청당 SOQL 2회 + 트리거 before insert/update 마다 `User` 전체 조회 | DML 10,000행                                                            |

## 7. 오류 처리 · 재처리

| 상황                                      | 감지                                 | 처리                                                                                | 재시도                          | 기록            | 사용자·운영 알림 |
| ----------------------------------------- | ------------------------------------ | ----------------------------------------------------------------------------------- | ------------------------------- | --------------- | ---------------- |
| JSON 형식·유형 오류                       | 역직렬화 예외 → `catch`              | 전체 실패, HTTP 500, `results = null` (테스트 `testInvalidJson`)                    | ERP 재전송 (확인 필요)          | `Log__c` Error  | 없음             |
| `CoCd`·`RemarkDiv` 누락                   | 코드 검증                            | 해당 건만 실패, HTTP 200                                                            | ERP 수정 후 재전송              | 응답 `errors[]` | 없음             |
| `RepairReqNo` 에 해당하는 Case 없음       | 코드 검증                            | 해당 건 실패. 메시지는 `Required Field: RepairReqNo is Not Null` (실제 원인과 다름) | Case 수신(IF-ERP-008) 후 재전송 | 응답            | 없음             |
| `ERPIFFlag = D` 인데 `CRMRemarkId` 없음   | 검증 없음                            | Id 없는 삭제 시도 — 동작 확인 필요 (DML 오류 응답 또는 500)                         |                                 |                 |                  |
| DML 실패 (선택목록 값, 이미 삭제된 Id 등) | `Database.upsert/delete(..., false)` | 건별 실패, 나머지 커밋 (테스트 `testMixedSuccessAndFailure`)                        | ERP 재전송                      | 응답            | 없음             |
| 그 밖 예외                                | `catch (Exception e)`                | HTTP 500. 예외 전 DML 은 롤백되지 않음                                              | ERP 재전송                      | `Log__c` Error  | 없음             |
| 중복 수신                                 | `CRMRemarkId`                        | Id 가 있으면 같은 결과로 update. **Id 없으면 중복 insert**                          | —                               |                 |                  |

- 멱등성 키: `Case_Remark__c.Id`(`CRMRemarkId`) 만. ERP 가 응답의 `CRMRemarkId` 를 저장해야 한다.
- 되돌이 전송 방지: 연동 사용자 Profile 이름 비교 (`isCalledByIntegrationUser`).
- 재처리: Salesforce 쪽 재처리 기능 없음, ERP 재전송.
- 로그: 요청·응답 전문(`Remark` 자유 텍스트 포함)이 `Log__c` 에 저장된다.

## 8. 테스트

| 구분             | 내용                                                                                                                                                                                                                                                                                                                   | 위치                                       |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------ |
| 단위             | 연동 사용자(Profile `Minimum Access - API Only Integrations` + 테스트용 PS)로 `runAs`, `RestContext` 설정. 13개 메서드·Assert 49개: Case 없는 insert, update, delete, `CoCd` 누락, `CRMRemarkId` 없음(insert 성공), Case 없음, `RemarkDiv` 누락, 성공·실패 혼합, 잘못된 JSON(500), 빈 배열, 200건 insert, 200건 delete | `Server_CaseRemark_Test` (apiVersion 66.0) |
| 단위 (미작성)    | `ERPIFFlag = D` + `CRMRemarkId` 없음, 연동 사용자일 때 `Que_CaseRemarkErpSync` 미등록 확인                                                                                                                                                                                                                             | —                                          |
| SIT 연동         | 확인 필요                                                                                                                                                                                                                                                                                                              | `docs/test/` 미작성                        |
| 상대 테스트 환경 | 확인 필요                                                                                                                                                                                                                                                                                                              |                                            |

## 9. 전환 (오픈)

AS-IS 운영 중이라 현재 운영에 필요한 설정을 적는다.

| 순서 | 작업                                                                                   | 담당      | 시점      |
| ---- | -------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Connected App(또는 External Client App) — OAuth 흐름·IP 정책         | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): 연동 사용자 Profile = `Minimum Access - API Only Integrations`       | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): `API_Permission_Set` 할당, `Server_CaseRemark` 클래스 접근 부여 위치 | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): 선행 — Case 가 IF-ERP-008 로 먼저 들어와 있어야 Remark 가 연결됨     | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                              | 상대              | 담당       | 기한 |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- | ---------- | ---- |
| 1   | Connected App·연동 사용자·Apex 클래스 접근 부여 위치 (force-app 에 없음)                                                                          | Salesforce 관리자 | {PL}       |      |
| 2   | 연동 사용자 PS 의 `ModifyAllData`·`ViewAllData`·`ModifyMetadata` — 최소 권한과 다름                                                               | Salesforce 관리자 | {PL}       |      |
| 3   | `RepairReqNo` 없이 오면 Case 없는 Remark 가 저장됨 — 허용하는 것이 의도인지                                                                       | 업무              | {PL}       |      |
| 4   | `CRMRemarkId` 없는 재전송은 중복 insert — ERP 가 응답 Id 를 저장·재사용하는지                                                                     | ERP               | {ERP 담당} |      |
| 5   | Case 미존재 오류 메시지가 `RepairReqNo is Not Null` 로 나가 ERP 쪽 원인 파악이 어려움                                                             | 개발              | {PL}       |      |
| 6   | `ERPIFFlag = D` + `CRMRemarkId` 없음일 때 동작                                                                                                    | 개발              | {PL}       |      |
| 7   | ERP 수신 Remark 는 `syncStatus__c` 가 비어 있음 — Salesforce 사용자가 삭제하면 `TriggerHandler_CaseRemark.afterDelete` 가 "복원 불가" 쪽으로 분류 | 개발              | {PL}       |      |
| 8   | 되돌이 전송 방지가 Profile 이름 문자열에 의존                                                                                                     | 개발              | {PL}       |      |
| 9   | 호출 빈도·1회 건수·타임아웃·재전송 정책, `InId`(입력자) 매핑 필요 여부                                                                            | ERP               | {ERP 담당} |      |
| 10  | `Log__c` 전문 저장 — 보관 기간·개인정보 포함 여부                                                                                                 | Salesforce 관리자 | {PL}       |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
