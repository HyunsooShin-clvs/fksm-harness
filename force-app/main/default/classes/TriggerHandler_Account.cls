public with sharing class TriggerHandler_Account extends TriggerHandler {
  /**
   * Account Insert/Update 시 API 호출을 위한 데이터 처리
   * 필드 매핑:
   * - 법인코드: Co_Cd__c → CoCd
   * - 거래처 ID: Id → CRMAccountID
   * - 거래처코드: Cust_Cd__c → CustCd
   * - PLM ID: PLM_Id__c → PLMID
   * - 거래처구분: Cust_Div__c → CustDiv
   * - 거래처유형: Cust_Type__c → CustType
   * - 거래처분류: Cust_Cat__c → CustCat
   * - 거래처상태: Cust_Status__c → CustStatus
   * - 거래처이름: Name → CustNm
   * - 대표거래처코드: Rep_Cust_Cd__c → RepCustCd
   * - 공식거래처명: Cust_Name_Official__c → CustNmOfficial
   * - 영문거래처명: Cust_Name_English__c → CustNmEn
   * - 대표자명: President_Nm__c → PresidentNm
   * - 업종유형: Ind_Type__c → IndType
   * - 업종유형상세: Ind_Type_Det__c → IndTypeDet
   * - 사업자등록번호: Biz_Reg_No__c → BizRegNo
   * - 거래처QR코드구분: Use_Cust_Qrc_Div__c → UseCustQrcDiv
   * - 화폐단위: Currency__c → Currency
   * - 부가세유형: Vat_Type__c → VatType
   * - 결제단위: Pay_Unit__c → PayUnit
   * - 결제조건코드: Pay_Cond_Cd__c → PayCondCd
   * - 영업담당자사번: OwnerId → SaleManId (User.Emp_No__c 조회)
   * - 영업부서코드: Sales_Dept_Cd__c → SaleDeptCd
   * - 주요거래처여부: Use_Main_Yn__c → UseMainYn
   * - 사용처사용여부: Use_Cust_Use_Yn__c → UseCustUseYn
   * - 업종명: Biz_Cat_Nm__c → BizCatNm
   * - 업태: Biz_Type__c → BizType
   * - 유통유형: Dist_Type__c → DistType
   * - 유통유형상세: Dist_Type_Det__c → DistTypeDet
   * - 국가코드: Country_Cd__c → CountryCd
   * - 지역코드: Region_Cd__c → RegionCd
   * - 우편번호: Zip_Cd__c → ZipCd
   * - 도로명주소: Road_Addr__c → RoadAddr
   * - 상세주소: Addr_Det__c → AddrDet
   * - 영문주소: En_Addr__c → EnAddr
   * - 사용여부: Assign_Yn__c → AssignYn
   * - 전화번호: Phone → PhoneNo
   * - 팩스번호: Fax → FaxNo
   * - 대표이메일: Rep_Email__c → RepEmail
   * - 웹사이트: Website → WebSiteUrl
   * - 비고: Description → Remark
   * - 생성일시: CreatedDate → InDt
   * - 수정일시: LastModifiedDate → UpDt
   * - 매출핵심거래처(80%) : BnMainCustYn ->Bn_Main_Cust_Yn__c
   */

  private Map<Id, Account> newMap;
  private Map<Id, Account> oldMap;
  private List<Account> newList;
  private List<Account> oldList;

  // API 응답으로 인한 업데이트를 방지하기 위한 플래그
  private static Boolean isUpdatingFromAPI = false;

  /**
   * API 응답으로 인한 업데이트를 나타내는 플래그 설정
   * Queueable 클래스에서 Cust_Cd__c 업데이트 전에 호출해야 함
   */
  public static void setUpdatingFromAPI(Boolean value) {
    isUpdatingFromAPI = value;
  }

  // Seal 카운트 집계로 인한 업데이트를 방지하기 위한 플래그
  private static Boolean isUpdatingFromSealCount = false;

  public static void setUpdatingFromSealCount(Boolean value) {
    isUpdatingFromSealCount = value;
  }

  public TriggerHandler_Account() {
    this.newMap = (Map<Id, Account>) Trigger.newMap;
    this.oldMap = (Map<Id, Account>) Trigger.oldMap;
    this.newList = (List<Account>) Trigger.new;
    this.oldList = (List<Account>) Trigger.old;
  }

  public override void afterInsert() {
    // Account Insert 시 중계서버로 insert 요청하는 QUEUABLE API 호출 (단건씩 처리)

    // 벌크 조회: User(생성자/Owner), Account (루프 내 SOQL 방지)
    Set<Id> userIds = new Set<Id>();
    for (Account a : this.newList) {
      userIds.add(a.CreatedById);
      if (a.OwnerId != null)
        userIds.add(a.OwnerId);
    }
    Map<Id, User> userMap = new Map<Id, User>(
      [SELECT Id, Profile.Name, Emp_No__c FROM User WHERE Id IN :userIds]
    );
    Map<Id, Account> accountMap = new Map<Id, Account>(
      [
        SELECT
          Id,
          Name,
          Co_Cd__c,
          Cust_Cd__c,
          PLM_Id__c,
          Cust_Div__c,
          Cust_Type__c,
          Cust_Cat__c,
          Cust_Status__c,
          Rep_Cust_Cd__c,
          Cust_Name_Official__c,
          Cust_Name_English__c,
          President_Nm__c,
          Ind_Type__c,
          Ind_Type_Det__c,
          Biz_Reg_No__c,
          Use_Cust_Qrc_Div__c,
          Currency__c,
          Vat_Type__c,
          Pay_Unit__c,
          Pay_Cond_Cd__c,
          OwnerId,
          Sales_Dept_Cd__c,
          Use_Main_Yn__c,
          Use_Cust_Use_Yn__c,
          Biz_Cat_Nm__c,
          Biz_Type__c,
          Dist_Type__c,
          Dist_Type_Det__c,
          Country_Cd__c,
          Region_Cd__c,
          Zip_Cd__c,
          Road_Addr__c,
          Addr_Det__c,
          En_Addr__c,
          Assign_Yn__c,
          Phone,
          Fax,
          Rep_Email__c,
          Website,
          Description,
          Bn_Main_Cust_Yn__c,
          CreatedById,
          LastModifiedById,
          CreatedDate,
          LastModifiedDate
        FROM Account
        WHERE Id IN :this.newMap.keySet()
      ]
    );

    // 각 Account에 대해 개별적으로 API 호출
    for (Id accountId : this.newMap.keySet()) {
      Account newAccount = this.newMap.get(accountId);

      // 1. API Only Integrations 사용자에 의한 업데이트인 경우 API 호출 제외
      User creator = userMap.get(newAccount.CreatedById);
      if (
        creator != null &&
        creator.Profile.Name == 'Minimum Access - API Only Integrations'
      ) {
        System.debug(
          'API Only Integrations 사용자에 의한 Insert - API 호출 제외: ' +
          accountId
        );
        continue;
      }

      // 2. Account 데이터 (벌크 조회 결과 사용)
      Account account = accountMap.get(accountId);
      if (account == null)
        continue;

      // 3. API 호출을 위한 JSON 데이터 생성
      Map<String, Object> accountData = new Map<String, Object>();

      // 모든 필드 매핑
      accountData.put('CoCd', account.Co_Cd__c);
      accountData.put('CRMAccountID', account.Id);
      accountData.put('CustCd', account.Cust_Cd__c);
      accountData.put('PLMID', account.PLM_Id__c);
      accountData.put('CustDiv', account.Cust_Div__c);
      accountData.put('CustType', account.Cust_Type__c);
      accountData.put('CustCat', account.Cust_Cat__c);
      accountData.put('CustStatus', account.Cust_Status__c);
      accountData.put('RepCustCd', account.Rep_Cust_Cd__c);
      accountData.put('CustNm', account.Name);
      accountData.put('CustNmOfficial', account.Cust_Name_Official__c);
      accountData.put('CustNmEn', account.Cust_Name_English__c);
      accountData.put('PresidentNm', account.President_Nm__c);
      accountData.put('IndType', account.Ind_Type__c);
      accountData.put('IndTypeDet', account.Ind_Type_Det__c);
      accountData.put('BizRegNo', account.Biz_Reg_No__c);
      accountData.put('UseCustQrcDiv', account.Use_Cust_Qrc_Div__c);
      accountData.put('Currency', account.Currency__c);
      accountData.put('VatType', account.Vat_Type__c);
      accountData.put('PayUnit', account.Pay_Unit__c);
      accountData.put('PayCondCd', account.Pay_Cond_Cd__c);
      accountData.put('AssignYn', account.Assign_Yn__c);
      accountData.put(
        'BnMainCustYn',
        account.Bn_Main_Cust_Yn__c != null ? account.Bn_Main_Cust_Yn__c : 'N'
      );

      // 영업담당자 사번 (벌크 조회한 userMap 사용)
      if (account.OwnerId != null) {
        User owner = userMap.get(account.OwnerId);
        if (owner != null && owner.Emp_No__c != null) {
          accountData.put('SaleManId', owner.Emp_No__c);
        }
      }

      accountData.put('SaleDeptCd', account.Sales_Dept_Cd__c);
      accountData.put('UseMainYn', account.Use_Main_Yn__c);
      accountData.put('UseCustUseYn', account.Use_Cust_Use_Yn__c);
      accountData.put('BizCatNm', account.Biz_Cat_Nm__c);
      accountData.put('BizType', account.Biz_Type__c);
      accountData.put('DistType', account.Dist_Type__c);
      accountData.put('DistTypeDet', account.Dist_Type_Det__c);
      accountData.put('CountryCd', account.Country_Cd__c);
      accountData.put('RegionCd', account.Region_Cd__c);
      accountData.put('ZipCd', account.Zip_Cd__c);
      accountData.put('RoadAddr', account.Road_Addr__c);
      accountData.put('AddrDet', account.Addr_Det__c);
      accountData.put('EnAddr', account.En_Addr__c);
      accountData.put('PhoneNo', account.Phone);
      accountData.put('FaxNo', account.Fax);
      accountData.put('RepEmail', account.Rep_Email__c);
      accountData.put('WebSiteUrl', account.Website);
      accountData.put('Remark', account.Description);

      if (account.CreatedDate != null) {
        accountData.put('InDt', account.CreatedDate);
      }
      if (account.LastModifiedDate != null) {
        accountData.put('UpDt', account.LastModifiedDate);
      }

      // 4. SFDC API 호출 (단건)
      Ctr_InsertAccountQueueable insertQueueable = new Ctr_InsertAccountQueueable(
        accountData
      );
      System.enqueueJob(insertQueueable);

      // System.debug('Account Insert Data for API: ' + JSON.serializePretty(accountData));
    }
  }

  public override void afterUpdate() {
    // Account 업데이트 시 중계서버로 update 요청하는 QUEUABLE API 호출 (단건씩 처리)
    // 단, Cust_Cd__c 필드 변경은 제외 (API 응답으로 인한 업데이트 방지)

    // 벌크 조회: User(수정자/Owner), Account (루프 내 SOQL 방지)
    Set<Id> userIds = new Set<Id>();
    for (Account a : this.newList) {
      userIds.add(a.LastModifiedById);
      if (a.OwnerId != null)
        userIds.add(a.OwnerId);
    }
    Map<Id, User> userMap = new Map<Id, User>(
      [SELECT Id, Profile.Name, Emp_No__c FROM User WHERE Id IN :userIds]
    );
    Map<Id, Account> accountMap = new Map<Id, Account>(
      [
        SELECT
          Id,
          Name,
          Co_Cd__c,
          Cust_Cd__c,
          PLM_Id__c,
          Cust_Div__c,
          Cust_Type__c,
          Cust_Cat__c,
          Cust_Status__c,
          Rep_Cust_Cd__c,
          Cust_Name_Official__c,
          Cust_Name_English__c,
          President_Nm__c,
          Ind_Type__c,
          Ind_Type_Det__c,
          Biz_Reg_No__c,
          Use_Cust_Qrc_Div__c,
          Currency__c,
          Vat_Type__c,
          Pay_Unit__c,
          Pay_Cond_Cd__c,
          OwnerId,
          Sales_Dept_Cd__c,
          Use_Main_Yn__c,
          Use_Cust_Use_Yn__c,
          Biz_Cat_Nm__c,
          Biz_Type__c,
          Dist_Type__c,
          Dist_Type_Det__c,
          Country_Cd__c,
          Region_Cd__c,
          Zip_Cd__c,
          Road_Addr__c,
          Addr_Det__c,
          En_Addr__c,
          Assign_Yn__c,
          Phone,
          Fax,
          Rep_Email__c,
          Website,
          Description,
          Bn_Main_Cust_Yn__c,
          CreatedById,
          LastModifiedById,
          CreatedDate,
          LastModifiedDate
        FROM Account
        WHERE Id IN :this.newMap.keySet()
      ]
    );

    // 업데이트된 각 Account에 대해 개별적으로 API 호출
    for (Id accountId : this.newMap.keySet()) {
      Account oldAccount = this.oldMap.get(accountId);
      Account newAccount = this.newMap.get(accountId);

      // 1. API Only Integrations 사용자에 의한 업데이트인 경우 API 호출 제외
      User modifier = userMap.get(newAccount.LastModifiedById);
      if (
        modifier != null &&
        modifier.Profile.Name == 'Minimum Access - API Only Integrations'
      ) {
        System.debug(
          'API Only Integrations 사용자에 의한 업데이트 - API 호출 제외: ' +
          accountId
        );
        continue;
      }

      // 2. API 응답으로 인한 업데이트인 경우 API 호출 제외 (플래그 체크)
      if (isUpdatingFromAPI) {
        System.debug(
          'API 응답으로 인한 업데이트 - API 호출 제외: ' + accountId
        );
        continue;
      }

      // 3. Seal 카운트 집계로 인한 업데이트인 경우 API 호출 제외
      if (isUpdatingFromSealCount) {
        continue;
      }

      // 4. Account 데이터 (벌크 조회 결과 사용)
      Account account = accountMap.get(accountId);
      if (account == null)
        continue;

      // 5. API 호출을 위한 JSON 데이터 생성
      Map<String, Object> accountData = new Map<String, Object>();

      // 모든 필드 매핑
      accountData.put('CoCd', account.Co_Cd__c);
      accountData.put('CRMAccountID', account.Id);
      accountData.put('CustCd', account.Cust_Cd__c);
      accountData.put('PLMID', account.PLM_Id__c);
      accountData.put('CustDiv', account.Cust_Div__c);
      accountData.put('CustType', account.Cust_Type__c);
      accountData.put('CustCat', account.Cust_Cat__c);
      accountData.put('CustStatus', account.Cust_Status__c);
      accountData.put('RepCustCd', account.Rep_Cust_Cd__c);
      accountData.put('CustNm', account.Name);
      accountData.put('CustNmOfficial', account.Cust_Name_Official__c);
      accountData.put('CustNmEn', account.Cust_Name_English__c);
      accountData.put('PresidentNm', account.President_Nm__c);
      accountData.put('IndType', account.Ind_Type__c);
      accountData.put('IndTypeDet', account.Ind_Type_Det__c);
      accountData.put('BizRegNo', account.Biz_Reg_No__c);
      accountData.put('UseCustQrcDiv', account.Use_Cust_Qrc_Div__c);
      accountData.put('Currency', account.Currency__c);
      accountData.put('VatType', account.Vat_Type__c);
      accountData.put('PayUnit', account.Pay_Unit__c);
      accountData.put('PayCondCd', account.Pay_Cond_Cd__c);
      accountData.put('AssignYn', account.Assign_Yn__c);
      accountData.put(
        'BnMainCustYn',
        account.Bn_Main_Cust_Yn__c != null ? account.Bn_Main_Cust_Yn__c : 'N'
      );

      // 영업담당자 사번 (벌크 조회한 userMap 사용)
      if (account.OwnerId != null) {
        User owner = userMap.get(account.OwnerId);
        if (owner != null && owner.Emp_No__c != null) {
          accountData.put('SaleManId', owner.Emp_No__c);
        }
      }

      accountData.put('SaleDeptCd', account.Sales_Dept_Cd__c);
      accountData.put('UseMainYn', account.Use_Main_Yn__c);
      accountData.put('UseCustUseYn', account.Use_Cust_Use_Yn__c);
      accountData.put('BizCatNm', account.Biz_Cat_Nm__c);
      accountData.put('BizType', account.Biz_Type__c);
      accountData.put('DistType', account.Dist_Type__c);
      accountData.put('DistTypeDet', account.Dist_Type_Det__c);
      accountData.put('CountryCd', account.Country_Cd__c);
      accountData.put('RegionCd', account.Region_Cd__c);
      accountData.put('ZipCd', account.Zip_Cd__c);
      accountData.put('RoadAddr', account.Road_Addr__c);
      accountData.put('AddrDet', account.Addr_Det__c);
      accountData.put('EnAddr', account.En_Addr__c);
      accountData.put('PhoneNo', account.Phone);
      accountData.put('FaxNo', account.Fax);
      accountData.put('RepEmail', account.Rep_Email__c);
      accountData.put('WebSiteUrl', account.Website);
      accountData.put('Remark', account.Description);

      if (account.CreatedDate != null) {
        accountData.put('InDt', account.CreatedDate);
      }
      if (account.LastModifiedDate != null) {
        accountData.put('UpDt', account.LastModifiedDate);
      }

      // 6. SFDC API 호출 (단건)
      Ctr_UpdateAccountQueueable updateQueueable = new Ctr_UpdateAccountQueueable(
        accountData
      );
      System.enqueueJob(updateQueueable);
      System.debug(
        'Account Update Data for API: ' + JSON.serializePretty(accountData)
      );
    }
  }
}
