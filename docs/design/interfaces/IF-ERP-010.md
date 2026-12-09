# IF-ERP-010 Seal List(Asset) 수신 정의서

| 항목          | 내용                                                                                                        |
| ------------- | ----------------------------------------------------------------------------------------------------------- |
| 인터페이스 ID | IF-ERP-010                                                                                                  |
| 근거 요구사항 | AS-IS (기존 구축, REQ 없음)                                                                                 |
| 방향          | Inbound (ERP → Salesforce)                                                                                  |
| 상대 시스템   | FKSM ERP (중계서버 경유 — 클래스 주석 "중계서버로부터 전달받은 Seal 정보") ({ERP 담당 부서·업체} 확인 필요) |
| 방식          | REST (Apex REST, JSON 배열)                                                                                 |
| 실행          | 실시간 (ERP 호출)                                                                                           |
| 기준 설계     | `automation.md` §5 (기존 등록 ID 는 그대로) / AS-IS 목록 `docs/as-is/03_자동화정의서.md` §5                 |
| 작성 / 검토   | Claude (AS-IS 역작성) / {PL} · {ERP 담당}                                                                   |
| 버전 · 상태   | v0.1 (2026-12-09) · 검토중                                                                                  |

> 근거 소스: `force-app/main/default/classes/Ctr_UpdateSeal.cls` (운영 Org retrieve 2026-12-08, commit 28db868, 최종 수정 2026-05-19 — `EquipQty`·`SealQty` 이름 변경, 경쟁사 3필드 추가).

## 1. 개요

ERP 의 Seal 설치 정보(설비·도면·BOM·운전 조건·경쟁사 여부)를 Salesforce `Asset`("Seal List") 으로 받아 등록·수정한다. 기존 Seal 은 조합 키 `Asset.PK__c`(External ID, Unique) 로 upsert 하고, 새로 만든 Seal 은 상태를 `신규` 로 둔다. 사용거래처(`UseCust`)가 Asset 의 거래처(`AccountId`)가 되며, 대표거래처의 Seal 집계가 함께 갱신된다. 삭제는 이 인터페이스에 없다. 업무 시점은 확인 필요.

## 2. 흐름

```mermaid
sequenceDiagram
  participant ERP as FKSM ERP (중계서버)
  participant SF as Salesforce (Ctr_UpdateSeal)
  participant DB as Asset / Account
  ERP->>SF: POST /services/apexrest/seal/update (Seal 배열)
  SF->>SF: JSON 역직렬화 (List<SealDTO>)
  SF->>DB: 참조 조회 (Account.Cust_Cd__c, Product2.Product_Code__c)
  SF->>DB: Asset upsert (PK__c External ID, 부분 성공)
  DB-->>DB: Tri_SealList → 대표거래처 Seal 집계 Account update
  DB-->>DB: Flow SealList_RepCustNm_Update (대표거래처명)
  SF->>DB: 신규 Asset Status='신규' update
  SF->>DB: Log__c (InboundAPI) insert
  SF-->>ERP: 200 ApiResponse (건별 success·errors) / 500 (예외)
```

| 단계 | 처리                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | 구현 위치 (Salesforce)                        |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------- |
| 1    | 요청 본문을 `List<SealDTO>` 로 역직렬화                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | `Ctr_UpdateSeal.doPost`                       |
| 2    | 참조 조회: `Account`(`Cust_Cd__c IN` CustCd·UseCust·OEM), `Product2`(`Product_Code__c IN` BOM)                                                                                                                                                                                                                                                                                                                                                                                                                        | `Ctr_UpdateSeal.doPost`                       |
| 3    | 검증: `CustCd`·`UseCust` 거래처 존재, `CoCd`·`ItemNo`·`DwgNo`·`UseCust` 필수                                                                                                                                                                                                                                                                                                                                                                                                                                          | `Ctr_UpdateSeal.doPost`                       |
| 4    | `Asset` 구성, `PK__c = deleteWhitespace(ItemNo(줄바꿈→공백) + DwgNo(줄바꿈→공백) + UseCust + BOM + Company)`                                                                                                                                                                                                                                                                                                                                                                                                          | `Ctr_UpdateSeal.doPost`                       |
| 5    | `Database.upsert(liUpsertAsset, Asset.PK__c, false)` → 건별 결과. 새로 만든 건은 `update new Asset(Id, Status = '신규')` (**전체 성공·실패 DML**)                                                                                                                                                                                                                                                                                                                                                                     | `Ctr_UpdateSeal.doPost`                       |
| 6    | 후속 자동화 `Tri_SealList` → `TriggerHandler_Seal`: before insert/update — `Status = '활성'` 전환 시 `Activated_Date__c`, `Est_Equip_Type__c` 가 있거나 바뀌면 `Equip_Type__c` 재계산. after insert — `F_Account_Cust_Cd__c` 없으면 오류, `PK__c` 비어 있으면 채움(이 인터페이스는 이미 채움), 대표거래처(`Is_RepCust__c = true`) 의 `Cnt_Seal__c`·`Cnt_New_Seal__c`·`Cnt_Active_Seal__c`·`Cnt_FKSM_Seal__c`·`Cnt_Competitor_Seal__c` 재집계 후 Account update. after update — `Status`·`Company__c` 가 바뀌면 재집계 | `TriggerHandler_Seal`                         |
| 7    | 6 의 Account update 로 `Tri_Account` 와 Account Flow(`Account_BeforeSave_RepCust_chk`, `Account_AfterSave_RepCust_chk`, `RepCust_SealList_Update`) 가 돈다. Account DML 실패 시 해당 Asset 들에 `먼저 거래처의 정보를 업데이트 해주세요 : …` 오류                                                                                                                                                                                                                                                                     | `TriggerHandler_Seal.updateRepCustSealCounts` |
| 8    | Record-Triggered Flow `SealList_RepCustNm_Update` (Asset, after save, 생성·수정, `AccountId` 있음): 대표거래처(`Cust_Cd__c = Account.Rep_Cust_Cd__c`) 이름을 `F_Account_Rep_Cust_Nm__c` 에 기록                                                                                                                                                                                                                                                                                                                       | Flow                                          |
| 9    | 요청·응답 전문을 `Log__c` (Record Type InboundAPI, `RelatedObject__c = 'Asset'`) 로 저장                                                                                                                                                                                                                                                                                                                                                                                                                              | `Log.createLog`                               |

## 3. 엔드포인트 · 인증

| 항목               | 값                                                                                                                                                                                                                                                                                                               |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 엔드포인트         | `/services/apexrest/seal/update` (`@RestResource(urlMapping='/seal/update')`)                                                                                                                                                                                                                                    |
| HTTP 메서드        | POST (`@HttpPost doPost`)                                                                                                                                                                                                                                                                                        |
| 클래스 실행 모드   | `global with sharing`, apiVersion 64.0 (`Ctr_UpdateSeal.cls-meta.xml`). SOQL·DML 에 `USER_MODE` 지정 없음 (트리거 집계 SOQL 은 `WITH USER_MODE`)                                                                                                                                                                 |
| 인증               | Inbound: OAuth 2.0 (Connected App / External Client App) + 연동 사용자 — force-app 에 Connected App 메타데이터 없음. **Connected App · 연동 사용자 확인 필요**                                                                                                                                                   |
| 연동 사용자 · 권한 | 추정: Profile `Minimum Access - API Only Integrations` + Permission Set `API_Permission_Set` (License `SalesforceAPIIntegrationPsl`) — `Asset`·`Account`·`Product2`·`Log__c` 권한, 시스템 권한 `ModifyAllData`·`ViewAllData`·`ModifyMetadata`. PS 에 `classAccesses` 없음 → Apex 클래스 접근 부여 위치 확인 필요 |
| 네트워크           | Inbound 라 Remote Site 불필요. IP 제한 확인 필요                                                                                                                                                                                                                                                                 |

비밀값(Client Secret, 인증서, 비밀번호)은 문서에 적지 않는다.

## 4. 필드 매핑

- 상대 유형은 Apex DTO(`SealDTO`) 역직렬화 형식. ERP 원본 유형·길이는 확인 필요. 기준 = 운영(AS-IS).
- 매칭(멱등성): **`Asset.PK__c` External ID upsert** (Text(255), Unique). 키 = `ItemNo + DwgNo + UseCust + BOM + Company` 에서 공백 제거. 다섯 값 중 하나라도 바뀌면 다른 Seal 로 보고 새로 만든다. DTO 의 `CRMSealId` 는 쓰지 않는다.
- `Asset` 필드 필수: `Name`(표준), `BoM__c`·`Dwg_No__c`·`Company__c` 가 필드 수준 필수(required) — 코드 검증에는 `BOM`·`Company`·`SealListName` 이 없어 DML 오류로 실패한다.

| #   | 상대 필드                                                                                 | 유형·길이      | 필수          | Salesforce 필드 (API Name)                                                           | 유형·길이                                           | 변환 규칙                                                  | 기준 |
| --- | ----------------------------------------------------------------------------------------- | -------------- | ------------- | ------------------------------------------------------------------------------------ | --------------------------------------------------- | ---------------------------------------------------------- | ---- |
| 1   | (조합)                                                                                    | —              | —             | `Asset.PK__c` (External ID, Unique)                                                  | Text(255)                                           | 위 키 규칙                                                 | 운영 |
| 2   | `SealListName`                                                                            | String         | Y (필드 필수) | `Asset.Name`                                                                         | Text(255)                                           | 그대로 (2026-03-05 `ItemNo` → `SealListName` 변경)         | 운영 |
| 3   | `CoCd`                                                                                    | String         | Y             | `Co_Cd__c`                                                                           | Picklist (GVS `Co_Cd`)                              | 그대로                                                     | 운영 |
| 4   | `ItemNo`                                                                                  | String         | Y             | `Item_No__c`                                                                         | Text(255)                                           | 그대로 (PK 에는 줄바꿈→공백, 공백 제거)                    | 운영 |
| 5   | `DwgNo`                                                                                   | String         | Y             | `Dwg_No__c`                                                                          | Text(255), 필수                                     | 그대로                                                     | 운영 |
| 6   | `UseCust`                                                                                 | String         | Y             | `AccountId`                                                                          | Lookup(Account)                                     | `Account.Cust_Cd__c` 조회, 없으면 실패                     | 운영 |
| 7   | `CustCd`                                                                                  | String         | N             | `Related_Cust__c`                                                                    | Lookup(Account)                                     | `Cust_Cd__c` 조회, 값이 있는데 없으면 실패                 | 운영 |
| 8   | `BOM`                                                                                     | String         | Y (필드 필수) | `BoM__c` / `Product2Id`                                                              | Text(255) / Lookup(Product2)                        | 그대로 / `Product2.Product_Code__c` 조회 (실패해도 진행)   | 운영 |
| 9   | `Company`                                                                                 | String         | Y (필드 필수) | `Company__c`                                                                         | Text(255), 필수                                     | 그대로 (`FKSM` 이면 자사, 그 밖은 경쟁사로 집계)           | 운영 |
| 10  | `Plant`·`Unit`                                                                            | String         | N             | `Plant__c`·`Unit__c`                                                                 | Text(255)                                           | 그대로                                                     | 운영 |
| 11  | `Dende`                                                                                   | String         | N             | `DE_NDE__c`                                                                          | Text(255)                                           | 그대로                                                     | 운영 |
| 12  | `EquipQty`·`SealQty`                                                                      | Integer        | N             | `Equipment_Qty_1__c`·`Equipment_Qty_2__c`                                            | Number(18,0)                                        | 그대로 (2026-05-19 이름 변경: 구 `EquipQty1`·`EquipQty2`)  | 운영 |
| 13  | `PumpQty`·`MixerQty`                                                                      | Integer        | N             | `Seal_Qty_Pump__c`·`Seal_Qty_Mixer__c`                                               | Number(18,0)                                        | 그대로                                                     | 운영 |
| 14  | `OEM`                                                                                     | String         | N             | `OEM_Text__c`                                                                        | Text(255)                                           | 그대로 (거래처 조회 대상에 넣지만 Lookup 매핑 없음)        | 운영 |
| 15  | `PumpType`·`Model`                                                                        | String         | N             | `Equipment_Type__c`·`Model__c`                                                       | Text(255)                                           | 그대로                                                     | 운영 |
| 16  | `DwgRev`                                                                                  | String         | N             | `Dwg_Rev__c`                                                                         | Text(255)                                           | 그대로                                                     | 운영 |
| 17  | `InnerSealType`·`OuterSealType`                                                           | String         | N             | `Inner_Seal_Type__c`·`Outer_Seal_Type__c`                                            | Text(255)                                           | 그대로                                                     | 운영 |
| 18  | `InnerSealSize`·`OuterSealSize`                                                           | Decimal        | N             | `Inner_Seal_Size__c`·`Outer_Seal_Size__c`                                            | Number(18,3)                                        | 그대로                                                     | 운영 |
| 19  | `InnerSealSizeUnit`·`OuterSealSizeUnit`·`ShaftSizeUnit`                                   | String         | N             | `Inner_Seal_Size_Unit__c`·`Outer_Seal_Size_Unit__c`·`Shaft_Size_Unit__c`             | Picklist (GVS `Unit_Product`)                       | 그대로                                                     | 운영 |
| 20  | `InnerSealMatl`·`OuterSealMatl`                                                           | String         | N             | `Inner_Seal_Material__c`·`Outer_Seal_Material__c`                                    | Text(255)                                           | 그대로                                                     | 운영 |
| 21  | `PipePlan`·`Service`·`SG`·`RPM`·`Rotation`                                                | String         | N             | `Pipe_Plan__c`·`Service__c`·`S_G__c`·`RPM__c`·`Rotation__c`                          | Text(255)                                           | 그대로                                                     | 운영 |
| 22  | `Product`                                                                                 | String         | N             | `Product__c`                                                                         | LongText(131072)                                    | 그대로                                                     | 운영 |
| 23  | `Viscosty`·`CviscostyUnit`                                                                | String         | N             | `Viscosity__c`·`Viscosity_Unit__c`                                                   | Text(255)·Picklist (GVS `Unit_VISCOSITY`)           | 그대로                                                     | 운영 |
| 24  | `TempRtd`·`TempMin`·`TempMax`·`TempUnit`                                                  | String         | N             | `Temperature_Rtd__c`·`Temperature_Min__c`·`Temperature_Max__c`·`Temperature_Unit__c` | Text(255)·Picklist (GVS `Unit_TEMP`)                | 그대로                                                     | 운영 |
| 25  | `VaporPressure`·`VaporPressureUnit`                                                       | String         | N             | `Vapor_Pressure__c`·`Vapor_Pressure_Unit__c`                                         | Text(255)·Picklist (GVS `Unit_PRESSURE`)            | 그대로                                                     | 운영 |
| 26  | `SuctionPressure`·`SuctionPressureMin`·`SuctionPressureMax`·`SuctionPressureUnit`         | String         | N             | `Suction_Pressure_Rtd__c`·`_Min__c`·`_Max__c`·`Suction_Pressure_Unit__c`             | Text(255)·Picklist (GVS `Unit_PRESSURE`)            | 그대로                                                     | 운영 |
| 27  | `DischargePressure`·`DischargePressureMin`·`DischargePressureMax`·`DischargePressureUnit` | String         | N             | `Discharge_Pressure_Rtd__c`·`_Min__c`·`_Max__c`·`Discharge_Pressure_Unit__c`         | Text(255)·Picklist (GVS `Unit_PRESSURE`)            | 그대로                                                     | 운영 |
| 28  | `ChamberPressureRtd`·`ChamberPressureMin`·`ChamberPressureMax`·`ChamberPressureUnit`      | String         | N             | `Seal_Chamber_Pressure_Rtd__c`·`_Min__c`·`_Max__c`·`Chamber_Pressure_Unit__c`        | Text(255)·Picklist (GVS `Unit_PRESSURE`)            | 그대로                                                     | 운영 |
| 29  | `ShaftSize`                                                                               | Decimal        | N             | `Shaft_Size__c`                                                                      | Number(18,4)                                        | 그대로                                                     | 운영 |
| 30  | `CustRemark`                                                                              | String         | N             | `Cust_Remark__c`                                                                     | LongText(32768)                                     | 그대로                                                     | 운영 |
| 31  | `ERJobNo`·`ERJobSeq`                                                                      | String·Integer | N             | `ER_Job_No__c`·`ER_Job_Seq__c`                                                       | Text(255)·Number(18,0)                              | 그대로                                                     | 운영 |
| 32  | `SoNo`·`SoSeq`                                                                            | String·Integer | N             | `So_No__c`·`So_Seq__c`                                                               | Text(255)·Number(18,0)                              | 그대로                                                     | 운영 |
| 33  | `EquipType`                                                                               | String         | N             | `Equip_Type__c`                                                                      | Picklist (GVS `Equip_Type`)                         | 그대로. `Est_Equip_Type__c` 가 있고 바뀌면 트리거가 덮어씀 | 운영 |
| 34  | `CompetitorYn`                                                                            | String         | N             | `IsCompetitorProduct`                                                                | Checkbox (표준)                                     | `Y` 이면 true, 그 밖은 false                               | 운영 |
| 35  | `Competitor`·`CompetitorEtcDetail`                                                        | String         | N             | `Competitor__c`·`Competitor_ETC_Detail__c`                                           | Picklist (GVS `Competitor`·`Competitor_ETC_Detail`) | 그대로                                                     | 운영 |
| 36  | —                                                                                         | —              | —             | `Status`                                                                             | Picklist (`AssetStatus`: 신규·활성·비활성)          | 신규 생성 시에만 `신규`. update 시 바꾸지 않음             | 운영 |
| 37  | `CRMSealId`                                                                               | String         | N             | —                                                                                    | —                                                   | DTO 에 있으나 쓰지 않음                                    | 운영 |

`UseCustQrcDiv` 는 2026-05-14 부터 받지 않는다 (`Use_Cust_Qrc_Div__c` → 수식 `F_Use_Cust_Qrc_Div__c` 로 대체).

**응답 (`ApiResponse` / `ResultDetail`)**

| 응답 키                                              | 값                                                                                    |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------- |
| `status` / `message`                                 | 200 `Upsert processed` / 500 `Internal Server Error / <예외 메시지>`                  |
| `successCount`·`failureCount`·`timestamp`            | 건수, `yyyy-MM-dd HH:mm:ss`                                                           |
| `results[].ItemNo`·`DwgNo`·`UseCust`·`BOM`·`Company` | 요청 값 (PK 구성 요소)                                                                |
| `results[].operation`                                | `insert` (새로 생성) / `update` — DML 실패 건도 `update` 로 표시, 검증 실패 건은 없음 |
| `results[].success`·`errors[]`                       | 성공 여부, 검증 메시지 또는 DML 오류                                                  |
| (없음)                                               | **Salesforce Asset Id 를 돌려주지 않는다**                                            |

결과 순서: 검증 실패 건 → upsert 결과 순. ERP 는 PK 구성 요소로 대조한다.

### 4.1 코드 매핑

코드값은 변환 없이 넣는다 (`CompetitorYn` 만 변환). GVS 에 없는 값은 그 건이 DML 오류로 실패한다.

| 상대 코드                                                               | 의미                                                                                          | Salesforce 값 (API)          | 비고                                                                    |
| ----------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- | ---------------------------- | ----------------------------------------------------------------------- |
| `CompetitorYn = Y`                                                      | 경쟁사 제품                                                                                   | `IsCompetitorProduct = true` |                                                                         |
| `CompetitorYn` (그 밖, null 포함)                                       | 자사                                                                                          | `false`                      |                                                                         |
| `EquipType` P·M·B·A·O·G·V·S                                             | Pump Seal·Mixer Seal·Gaspac·Aux. System·Other·General Engineering·Aux. System(미사용)·Semicon | 같은 값 (GVS `Equip_Type`)   |                                                                         |
| `Company = FKSM`                                                        | 자사                                                                                          | 그대로                       | 대표거래처 `Cnt_FKSM_Seal__c` 집계, 그 밖 값은 `Cnt_Competitor_Seal__c` |
| `Competitor`·`CompetitorEtcDetail`                                      | 경쟁사·경쟁사 상세                                                                            | 같은 값                      | 값 목록은 GVS 파일                                                      |
| 단위 코드 (`Unit_Product`·`Unit_VISCOSITY`·`Unit_TEMP`·`Unit_PRESSURE`) |                                                                                               | 같은 값                      | ERP 코드표 대조 확인 필요                                               |
| `CoCd` 1000                                                             | 법인                                                                                          | `1000`                       |                                                                         |

## 5. 페이로드 예시 (가상 데이터)

요청

```json
[
  {
    "CRMSealId": "",
    "CoCd": "1000",
    "SealListName": "P-101A 테스트 펌프",
    "ItemNo": "P-101A",
    "DwgNo": "DWG-TEST-01",
    "DwgRev": "0",
    "UseCust": "C0000002",
    "CustCd": "C0000001",
    "BOM": "BOM-TEST-001",
    "Company": "FKSM",
    "Plant": "테스트공장",
    "Unit": "U1",
    "EquipQty": 1,
    "SealQty": 2,
    "PumpType": "Centrifugal",
    "ShaftSize": 50.0,
    "ShaftSizeUnit": "mm",
    "TempRtd": "80",
    "TempUnit": "C",
    "EquipType": "P",
    "CompetitorYn": "N"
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
      "ItemNo": "P-101A",
      "DwgNo": "DWG-TEST-01",
      "UseCust": "C0000002",
      "BOM": "BOM-TEST-001",
      "Company": "FKSM",
      "success": true,
      "operation": "insert",
      "errors": []
    }
  ],
  "timestamp": "2099-01-01 10:00:00"
}
```

위 건의 `PK__c` 는 `P-101ADWG-TEST-01C0000002BOM-TEST-001FKSM`. 단위·설비 코드값은 예시이다.

## 6. 건수 · 주기 · 한도

| 항목                       | 값                           | 근거                                                                                                            |
| -------------------------- | ---------------------------- | --------------------------------------------------------------------------------------------------------------- |
| 1회 건수 / 1일 건수 / 피크 | 확인 필요 (코드상 제한 없음) | `Ctr_UpdateSeal` — 배열 전체를 한 트랜잭션에서 처리                                                             |
| 호출 수 (일)               | 확인 필요                    | `Log__c` InboundAPI (`ClassName__c = 'Ctr_UpdateSeal'`) 로 산정 가능                                            |
| 응답 시간 · 타임아웃       | 확인 필요                    | 동기 Apex CPU 10초. 신규 건은 Asset DML 2회 + 트리거 집계 2회 + Account update·Flow 가 함께 돈다                |
| 대량 처리                  | 한 요청 = 한 트랜잭션        | 대표거래처 집계 SOQL 이 대표거래처의 Asset 전체를 읽음 — 대표거래처당 Seal 이 많으면 조회 행 50,000 한도에 영향 |

## 7. 오류 처리 · 재처리

| 상황                                                                                  | 감지                                   | 처리                                                                                           | 재시도                                                         | 기록            | 사용자·운영 알림 |
| ------------------------------------------------------------------------------------- | -------------------------------------- | ---------------------------------------------------------------------------------------------- | -------------------------------------------------------------- | --------------- | ---------------- |
| JSON 형식·유형 오류                                                                   | 역직렬화 예외 → `catch`                | 전체 실패, HTTP 500, `results = null`                                                          | ERP 재전송 (확인 필요)                                         | `Log__c` Error  | 없음             |
| 필수값 누락(`CoCd`·`ItemNo`·`DwgNo`·`UseCust`), 거래처 미존재(`CustCd`·`UseCust`)     | 코드 검증                              | 해당 건만 실패, HTTP 200                                                                       | ERP 수정 후 재전송                                             | 응답 `errors[]` | 없음             |
| `SealListName`·`BOM`·`Company` 누락, 선택목록 값 오류, 대표거래처 Account update 실패 | `Database.upsert(..., false)`          | 건별 실패 (`operation` 은 `update` 로 표시), 나머지 커밋                                       | ERP 재전송                                                     | 응답            | 없음             |
| 신규 건 `Status = '신규'` update 실패                                                 | `update liUpdateStatus` 예외 → `catch` | HTTP 500, `results = null`. **이미 upsert 된 Asset 은 커밋된 채 남음** (예외를 잡고 정상 반환) | ERP 재전송 → 같은 PK 로 update 되어 `Status` 는 계속 비어 있음 | `Log__c` Error  | 없음             |
| 그 밖 예외                                                                            | `catch (Exception e)`                  | HTTP 500                                                                                       | ERP 재전송                                                     | `Log__c` Error  | 없음             |
| 중복 수신                                                                             | `PK__c` External ID                    | 같은 PK 면 update (같은 결과)                                                                  | —                                                              |                 |                  |

- 멱등성 키: `Asset.PK__c` (External ID, Unique).
- 재처리: Salesforce 쪽 재처리 기능 없음, ERP 재전송.
- 로그: 요청·응답 전문이 `Log__c` 에 저장된다.
- 되돌이 전송: Asset → ERP 전송 로직은 `TriggerHandler_Seal` 에 없음 (단방향).

## 8. 테스트

| 구분             | 내용                                                                                                                                                                                                     | 위치                                    |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------- |
| 단위             | `RestContext` 설정 후 `doPost`: 정상, 예외, 검증 실패 3개 메서드. **Assert 없음** (커버리지용). 메서드 이름이 다른 클래스에서 복사됨 (`test_updateOrderProduct_exception`, `test_updateCase_validation`) | `Ctr_UpdateSeal_Test` (apiVersion 64.0) |
| 단위 (미작성)    | 신규 생성 시 `Status = '신규'`, PK 일치 update, `CompetitorYn` 변환, 대표거래처 집계, 부분 실패, 200건                                                                                                   | —                                       |
| SIT 연동         | 확인 필요                                                                                                                                                                                                | `docs/test/` 미작성                     |
| 상대 테스트 환경 | 확인 필요                                                                                                                                                                                                |                                         |

## 9. 전환 (오픈)

AS-IS 운영 중이라 현재 운영에 필요한 설정을 적는다.

| 순서 | 작업                                                                                                       | 담당      | 시점      |
| ---- | ---------------------------------------------------------------------------------------------------------- | --------- | --------- |
| 1    | 운영 설정 (현행): Connected App(또는 External Client App) — OAuth 흐름·IP 정책                             | 확인 필요 | 확인 필요 |
| 2    | 운영 설정 (현행): 연동 사용자 활성, `API_Permission_Set` 할당, `Ctr_UpdateSeal` 클래스 접근 부여 위치      | 확인 필요 | 확인 필요 |
| 3    | 운영 설정 (현행): 참조 키 — `Account.Cust_Cd__c`(거래처코드), `Product2.Product_Code__c`(BOM)              | 확인 필요 | 확인 필요 |
| 4    | 운영 설정 (현행): 대표거래처 정보(`Rep_Cust_Cd__c`, `Is_RepCust__c`) 가 맞아야 집계·대표거래처명 갱신이 됨 | 확인 필요 | 확인 필요 |

## 10. 확인 필요

| #   | 내용                                                                                                                                                                                                  | 상대              | 담당       | 기한 |
| --- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- | ---------- | ---- |
| 1   | Connected App·연동 사용자·Apex 클래스 접근 부여 위치 (force-app 에 없음)                                                                                                                              | Salesforce 관리자 | {PL}       |      |
| 2   | 연동 사용자 PS 의 `ModifyAllData`·`ViewAllData`·`ModifyMetadata` — 최소 권한과 다름                                                                                                                   | Salesforce 관리자 | {PL}       |      |
| 3   | PK 규칙 불일치: 수신은 `ItemNo` 그대로(공백만 제거), Salesforce 에서 만든 Seal 은 트리거가 `Name` 에서 `-/.,;` 를 지운 값 + `F_Account_Cust_Cd__c` 로 PK 를 만든다 — 같은 Seal 이 중복 생성될 수 있음 | 개발              | {PL}       |      |
| 4   | 키 구성 요소(`ItemNo`·`DwgNo`·`UseCust`·`BOM`·`Company`) 가 ERP 에서 바뀌면 기존 Seal 은 남고 새 Seal 이 생김                                                                                         | ERP·업무          | {ERP 담당} |      |
| 5   | 응답에 Salesforce Asset Id 가 없음, DML 실패 건의 `operation` 이 `update` 로 표시됨                                                                                                                   | ERP               | {ERP 담당} |      |
| 6   | `Status = '신규'` update 실패 시 500 응답이지만 Asset 은 커밋됨 — 재전송해도 Status 가 채워지지 않음                                                                                                  | 개발              | {PL}       |      |
| 7   | `SealListName`·`BOM`·`Company` 가 코드 검증에 없어 필드 필수 오류 메시지로 실패                                                                                                                       | ERP               | {ERP 담당} |      |
| 8   | `OEM` 을 거래처 조회에 넣지만 Lookup 매핑 없음 (`OEM_Text__c` 만)                                                                                                                                     | 업무              | {PL}       |      |
| 9   | 호출 빈도·1회 건수·타임아웃·재전송 정책, ERP 원본 유형·단위 코드표                                                                                                                                    | ERP               | {ERP 담당} |      |
| 10  | `Log__c` 전문 저장 — 보관 기간                                                                                                                                                                        | Salesforce 관리자 | {PL}       |      |

## 11. 변경 이력

| 버전 | 일자       | 내용                            | 작성   |
| ---- | ---------- | ------------------------------- | ------ |
| v0.1 | 2026-12-09 | AS-IS 소스(28db868) 기준 역작성 | Claude |
