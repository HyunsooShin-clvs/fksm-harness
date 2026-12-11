/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
*파일명: Ctr_UpdateOrderProduct
*작성자: hsshin
*생성일자: 2025-10-20
*파일설명: 수주정보 Update API Controller
*주요기능: 중계서버로부터 전달받은 수주정보 Update


*수정일자 : 
*수정자 :
*수정사항: 
***********************************************************************/
@RestResource(urlMapping='/order/update')
global with sharing class Ctr_UpdateOrderProduct {
  public static Datetime requestTime;
  public static Datetime responseTime;
  public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap(
      'Log__c'
    )
    .get('InboundAPI');
  public static final String CLASSNAME = 'Ctr_UpdateOrderProduct';

  @HttpPost
  global static ApiResponse doPost() {
    requestTime = Datetime.now();
    RestRequest req = RestContext.request;
    RestResponse res = RestContext.response;
    ApiResponse response = new ApiResponse();
    response.status = 200;
    response.message = 'Upsert processed';
    response.results = new List<ResultDetail>();
    response.timestamp = Datetime.now().format('yyyy-MM-dd HH:mm:ss');
    List<OrderProduct__c> liUpsertOrderProducts = new List<OrderProduct__c>();
    List<OrderProduct__c> liDeleteOrderProducts = new List<OrderProduct__c>();

    try {
      String requestBody = req.requestBody.toString();
      requestBody = requestBody.replace('"Currency"', '"CurrencyCd"');
      List<SalesOrderDTO> liSalesOrders = (List<SalesOrderDTO>) JSON.deserialize(
        requestBody,
        List<SalesOrderDTO>.class
      );

      /* SFDC 사용자정보 조회 */
      List<User> liUsers = [SELECT Id, Emp_No__c FROM User];
      Map<String, String> mExistingUsers = new Map<String, String>();
      for (User u : liUsers) {
        mExistingUsers.put(u.Emp_No__c, u.Id);
      }

      Set<String> sCustCd = new Set<String>();
      Set<String> sSoNo = new Set<String>();
      Set<String> sOppNo = new Set<String>();
      Set<String> sProjectCd = new Set<String>();
      Set<String> sItemCd = new Set<String>();
      Set<String> sEquipItemCd = new Set<String>();
      Set<String> sReqNo = new Set<String>();
      for (SalesOrderDTO dto : liSalesOrders) {
        if (String.isNotEmpty(dto.SoldCust))
          sCustCd.add(dto.SoldCust);
        if (String.isNotEmpty(dto.MidCust))
          sCustCd.add(dto.MidCust);
        if (String.isNotEmpty(dto.UseCust))
          sCustCd.add(dto.UseCust);
        if (String.isNotEmpty(dto.SoNo))
          sSoNo.add(dto.SoNo);
        if (String.isNotEmpty(dto.OpptyNo))
          sOppNo.add(dto.OpptyNo);
        if (String.isNotEmpty(dto.ProjectCd))
          sProjectCd.add(dto.ProjectCd);
        if (String.isNotEmpty(dto.ItemCd))
          sItemCd.add(dto.ItemCd);
        if (String.isNotEmpty(dto.EquipItemCd))
          sEquipItemCd.add(dto.EquipItemCd);
        if (String.isNotEmpty(dto.RepairReqNo))
          sReqNo.add(dto.RepairReqNo);
      }
      /* SFDC 거래처정보 쿼리 */
      Map<String, Account> mExistingAccount = new Map<String, Account>();
      for (Account a : [
        SELECT Id, Rep_Cust_Cd__c, Cust_Cd__c
        FROM Account
        WHERE Cust_Cd__c IN :sCustCd
      ]) {
        mExistingAccount.put(a.Cust_Cd__c, a);
      }

      /* SFDC 기회정보 쿼리 */
      Map<String, Id> mExistingOppty = new Map<String, Id>();
      for (Opportunity o : [
        SELECT Id, Opportunity_No__c
        FROM Opportunity
        WHERE Opportunity_No__c IN :sOppNo
      ]) {
        mExistingOppty.put(o.Opportunity_No__c, o.Id);
      }

      /* SFDC 수주정보 쿼리 */
      Map<String, Id> mExistingOrder = new Map<String, Id>();
      for (Order o : [
        SELECT Id, So_No__c
        FROM Order
        WHERE So_No__c IN :sSoNo
      ]) {
        mExistingOrder.put(o.So_No__c, o.Id);
      }

      /* SFDC 프로젝트 쿼리 */
      Map<String, Id> mExistingProject = new Map<String, Id>();
      for (Project__c p : [
        SELECT Id, Project_Cd__c, Project_No__c
        FROM Project__c
        WHERE Project_Cd__c IN :sProjectCd
      ]) {
        mExistingProject.put(p.Project_No__c, p.Id);
        // mExistingProject.put(p.Project_Cd__c, p.Id);
      }

      /* SFDC 품목 쿼리 */
      Map<String, Id> mExistingItem = new Map<String, Id>();
      for (Product2 p : [
        SELECT Id, Product_Code__c
        FROM Product2
        WHERE Product_Code__c IN :sItemCd
      ]) {
        mExistingItem.put(p.Product_Code__c, p.Id);
      }

      /* 자산정보 쿼리 */
      Map<String, Id> mExistingSeal = new Map<String, Id>();
      for (Asset ast : [
        SELECT Id, Item_No__c, dwg_No__c, Account.Cust_Cd__c
        FROM Asset
        WHERE Item_No__c IN :sEquipItemCd
      ]) {
        mExistingSeal.put(
          ast.Item_No__c + ast.dwg_No__c + ast.Account.Cust_Cd__c,
          ast.Id
        );
      }

      /* 고객불만 쿼리 */
      Map<String, Id> mExistingCase = new Map<String, Id>();
      for (Case c : [
        SELECT Id, Repair_Req_No__c
        FROM Case
        WHERE Repair_Req_No__c IN :sReqNo
      ]) {
        mExistingCase.put(c.Repair_Req_No__c, c.Id);
      }

      /* Request 수주(마스터) 데이터처리 */
      // 수주 Detail 정보로부터 Master 정보 추출
      // Map<수주ID, 수주마스터 정보> >> 수주ID를 Key로 맵핑
      List<Order> liUpsertOrder = new List<Order>();
      Map<Id, Order> mDuplicatedOrder = new Map<Id, Order>();
      for (SalesOrderDTO dto : liSalesOrders) {
        /* 관련 변수 할당 */
        Account soldCust = mExistingAccount.get(dto.SoldCust);
        Account midCust = mExistingAccount.get(dto.MidCust);
        Account useCust = mExistingAccount.get(dto.UseCust);
        Id soldCustId = soldCust != null ? soldCust.Id : null;
        Id midCustId = midCust != null ? midCust.Id : null;
        Id useCustId = useCust != null ? useCust.Id : null;
        Id soAdminId = mExistingUsers.get(dto.SoAdmin);
        Id saleDutyId = mExistingUsers.get(dto.SaleDuty);
        Id projectId = mExistingProject.get(dto.ProjectCd);
        Id opptyId = mExistingOppty.get(dto.OpptyNo);

        // 1. SFDC 수주 ID 있음 >> SFDC에서 등록한 수주
        // 2. SFDC 수주 ID 없음 && 수주번호 있음 >> ERP에서 등록한 수주
        // 3. 이외의 조건은 수주(마스터) 데이터 처리 안함
        if (
          String.isNotEmpty(dto.CRMSoID) ||
          (String.isEmpty(dto.CRMSoID) && String.isNotEmpty(dto.SoNo))
        ) {
          Order o = new Order();
          o.Co_Cd__c = dto.CoCd;

          /* 기회 ID 맵핑 */
          // 1. SFDC 기회 ID 있음 >> SFDC에서 등록한 수주
          // 2. SFDC 기회 ID 없음 && SFDC 기회 번호 있음 >> ERP에서 등록한 수주
          //      - 기회번호로 기회ID 조회 >> 있으면 맵핑
          if (String.isNotEmpty(dto.CRMOpptyID)) {
            o.OpportunityId = dto.CRMOpptyID;
          } else if (
            String.isEmpty(dto.CRMOpptyID) && String.isNotEmpty(dto.OpptyNo)
          ) {
            o.OpportunityId = opptyId;
          }
          o.So_No__c = dto.SoNo;
          o.So_Type__c = dto.SoType;
          if (soldCustId != null)
            o.AccountId = soldCustId;
          if (midCustId != null)
            o.Mid_Cust__c = midCustId;
          if (useCustId != null)
            o.Use_Cust__c = useCustId;
          if (String.isNotEmpty(projectId))
            o.Project__c = projectId;
          o.Ent_Cd__c = dto.EntCd;
          if (String.isNotEmpty(saleDutyId))
            o.Sale_Duty__c = saleDutyId;
          if (String.isNotEmpty(soAdminId))
            o.OwnerId = soAdminId;
          o.Sale_Div__c = dto.SaleDiv;
          o.QRC_Division__c = dto.QrcDiv;
          o.Exch_Rate__c = dto.ExchRate;
          o.Currency__c = dto.CurrencyCd;
          o.EffectiveDate = dto.SoDt;
          o.Status = 'Draft';
          o.MRev_Seq__c = dto.MRevSeq;
          o.MRev_Dt__c = dto.MRevDt;
          o.MRev_UserId__c = dto.MRevUserId;
          o.MRev_Status__c = dto.MRevStatus;
          o.MRev_Remark__c = dto.MRevRemark;

          /* 수주 ID 맵핑 */
          if (String.isEmpty(dto.CRMSoID) && String.isNotEmpty(dto.SoNo)) {
            if (String.isNotEmpty(mExistingOrder.get(dto.SoNo)))
              o.Id = mExistingOrder.get(dto.SoNo);
            o.Name = dto.SoNo;
            mDuplicatedOrder.put(o.Id, o);
            continue;
          }
          if (String.isNotEmpty(dto.CRMSoID)) {
            o.Id = dto.CRMSoID;
            mDuplicatedOrder.put(o.Id, o);
            continue;
          }
        }
      }

      for (String key : mDuplicatedOrder.keySet()) {
        liUpsertOrder.add(mDuplicatedOrder.get(key));
      }

      // 수주(마스터) 정보 Upsert
      if (!liUpsertOrder.isEmpty()) {
        List<Database.UpsertResult> results = Database.upsert(
          liUpsertOrder,
          false
        );
        for (Integer i = 0; i < results.size(); i++) {
          // 새로 생성된 수주(마스터) 레코드 Id 저장
          if (results[i].isSuccess()) {
            mExistingOrder.put(liUpsertOrder[i].So_No__c, results[i].getId());
          } else {
            System.debug(results[i]);
          }
        }
      }

      List<SalesOrderDTO> liFilterDTO = new List<SalesOrderDTO>();

      /* 수주품목 데이터 처리 */
      for (SalesOrderDTO dto : liSalesOrders) {
        /* 데이터 처리 */
        // 1. Delete 데이터
        if (dto.ERPIFFlag == 'DELETE') {
          if (String.isNotEmpty(dto.CRMSoProdID)) {
            liDeleteOrderProducts.add(
              new OrderProduct__c(
                Id = dto.CRMSoProdID,
                So_No__c = dto.SoNo,
                So_Seq__c = dto.SoSeq,
                Rev__c = dto.Rev
              )
            );
            continue;
          }

          ResultDetail fail = new ResultDetail();
          fail.SoNo = dto.SoNo;
          fail.SoSeq = dto.SoSeq;
          fail.CRMSoProdID = dto.CRMSoProdID;
          fail.success = false;
          fail.errors = new List<String>();
          fail.errors.add('CRMSoProdID is Not Null when ERPIFFlag is DELETE');
          response.results.add(fail);
          continue;
        }

        /* 관련 변수 할당 */
        Account soldCust = mExistingAccount.get(dto.SoldCust);
        Account midCust = mExistingAccount.get(dto.MidCust);
        Account useCust = mExistingAccount.get(dto.UseCust);
        Id soldCustId = soldCust != null ? soldCust.Id : null;
        Id midCustId = midCust != null ? midCust.Id : null;
        Id useCustId = null;
        String repCustCd = null;
        if (useCust != null) {
          useCustId = useCust.Id;
          repCustCd = useCust.Rep_Cust_Cd__c != null
            ? useCust.Rep_Cust_Cd__c
            : null;
        }
        Id soAdminId = mExistingUsers.get(dto.SoAdmin);
        Id saleDutyId = dto.SaleDuty != null
          ? mExistingUsers.get(dto.SaleDuty)
          : null;
        Id collectDutyId = dto.CollectDuty != null
          ? mExistingUsers.get(dto.CollectDuty)
          : null;
        Id projectId = mExistingProject.get(dto.ProjectCd);
        Id opptyId = mExistingOppty.get(dto.OpptyNo);
        Id orderId = mExistingOrder.get(dto.SoNo);
        Id caseId = mExistingCase.get(dto.RepairReqNo);
        Id productId = mExistingItem.get(dto.ItemCd);
        Id sealListId = mExistingSeal.get(
          dto.EquipItemCd + dto.DwgNo + repCustCd
        );
        String pk =
          dto.CRMSoProdID +
          '_' +
          dto.SoNo +
          '_' +
          String.valueOf(dto.SoSeq) +
          '_' +
          String.valueOf(dto.Rev);

        /* Validation */
        if (
          (dto.NoOppty != 'Y' &&
          ((String.isEmpty(dto.CRMOpptyID) && String.isEmpty(dto.OpptyNo)) ||
          (String.isEmpty(dto.CRMOpptyID) &&
          String.isNotEmpty(dto.OpptyNo) &&
          String.isEmpty(opptyId)))) ||
          (String.isNotEmpty(dto.SoldCust) && soldCust == null) ||
          (String.isNotEmpty(dto.MidCust) && midCust == null) ||
          (String.isNotEmpty(dto.UseCust) && useCust == null) ||
          (String.isNotEmpty(dto.SoAdmin) && String.isEmpty(soAdminId)) ||
          (String.isNotEmpty(dto.SaleDuty) && String.isEmpty(saleDutyId)) ||
          (String.isNotEmpty(dto.ProjectCd) && String.isEmpty(projectId)) ||
          dto.SoNo == null ||
          dto.SoDt == null ||
          dto.DeliveryDt == null ||
          dto.SoSeq == null ||
          dto.Rev == null ||
          String.isEmpty(dto.CoCd) ||
          String.isEmpty(dto.SoType) ||
          String.isEmpty(dto.SoldCust) ||
          String.isEmpty(dto.UseCust) ||
          String.isEmpty(dto.EntCd) ||
          String.isEmpty(dto.SoAdmin) ||
          String.isEmpty(dto.SaleDiv) ||
          String.isEmpty(dto.QrcDiv)
        ) {
          /* Validation Error Response 처리 */
          ResultDetail fail = new ResultDetail();
          fail.SoNo = dto.SoNo;
          fail.SoSeq = dto.SoSeq;
          fail.CRMSoProdID = dto.CRMSoProdID;
          fail.Rev = dto.Rev;
          fail.success = false;
          fail.errors = new List<String>();
          if (dto.NoOppty != 'Y') {
            if (String.isEmpty(dto.CRMOpptyID) && String.isEmpty(dto.OpptyNo))
              fail.errors.add(
                'Required Field: Both CRMOpptyID and OpptyNo are Not Null'
              );
            if (
              String.isEmpty(dto.CRMOpptyID) &&
              String.isNotEmpty(dto.OpptyNo) &&
              String.isEmpty(opptyId)
            )
              fail.errors.add(
                'Foreign key external ID: ' +
                  dto.OpptyNo +
                  ' not found for field Opportunity_No__c(OpptyNo) in entity Opportunity'
              );
          }
          if (String.isEmpty(dto.CoCd))
            fail.errors.add('Required Field: CoCd is Not Null');
          if (String.isNotEmpty(dto.SoldCust) && soldCust == null)
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.SoldCust +
                ' not found for field Cust_Cd__c(SoldCust) in entity Account'
            );
          if (String.isNotEmpty(dto.MidCust) && midCust == null)
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.MidCust +
                ' not found for field Cust_Cd__c(MidCust) in entity Account'
            );
          if (String.isNotEmpty(dto.UseCust) && useCust == null)
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.UseCust +
                ' not found for field Cust_Cd__c(UseCust) in entity Account'
            );
          if (String.isNotEmpty(dto.SoAdmin) && String.isEmpty(soAdminId))
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.SoAdmin +
                ' not found for field Emp_No__c(SoAdmin) in entity User'
            );
          if (String.isNotEmpty(dto.SaleDuty) && String.isEmpty(saleDutyId))
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.SaleDuty +
                ' not found for field Emp_No__c(SaleDuty) in entity User'
            );
          if (String.isNotEmpty(dto.ProjectCd) && String.isEmpty(projectId))
            fail.errors.add(
              'Foreign key external ID: ' +
                dto.ProjectCd +
                ' not found for field Project_No__c(ProjectCd) in entity Project__c'
            );
          if (dto.SoNo == null)
            fail.errors.add('Required Field: SoNo is Not Null');
          if (String.isEmpty(dto.SoType))
            fail.errors.add('Required Field: SoType is Not Null');
          if (String.isEmpty(dto.SoldCust))
            fail.errors.add('Required Field: SoldCust is Not Null');
          if (String.isEmpty(dto.UseCust))
            fail.errors.add('Required Field: UseCust is Not Null');
          if (String.isEmpty(dto.EntCd))
            fail.errors.add('Required Field: EntCd is Not Null');
          if (String.isEmpty(dto.SoAdmin))
            fail.errors.add('Required Field: SoAdmin is Not Null');
          if (String.isEmpty(dto.SaleDiv))
            fail.errors.add('Required Field: SaleDiv is Not Null');
          if (String.isEmpty(dto.QrcDiv))
            fail.errors.add('Required Field: QrcDiv is Not Null');
          if (dto.SoSeq == null)
            fail.errors.add('Required Field: SoSeq is Not Null');
          if (dto.SoDt == null)
            fail.errors.add('Required Field: SoDt is Not Null');
          if (dto.DeliveryDt == null)
            fail.errors.add('Required Field: DeliveryDt is Not Null');
          if (dto.Rev == null)
            fail.errors.add('Required Field: Rev is Not Null');
          response.results.add(fail);
          continue;
        }

        // 2. Insert || Update 데이터
        OrderProduct__c op = new OrderProduct__c();

        if (dto.NoOppty != 'Y') {
          if (String.isNotEmpty(dto.CRMOpptyID)) {
            op.Opportunity__c = dto.CRMOpptyID;
          } else if (
            String.isEmpty(dto.CRMOpptyID) && String.isNotEmpty(dto.OpptyNo)
          ) {
            op.Opportunity__c = opptyId;
          }
        }

        if (String.isNotEmpty(dto.CRMSoId)) {
          op.Order__c = dto.CRMSoId;
        } else if (String.isNotEmpty(dto.SoNo)) {
          op.Order__c = orderId;
        }
        if (String.isNotEmpty(dto.CRMSoProdID)) {
          op.Id = dto.CRMSoProdID;
        }

        op.So_No__c = dto.SoNo;
        op.So_Seq__c = dto.SoSeq;
        op.So_Type__c = dto.SoType;
        op.Account__c = soldCustId;
        op.Mid_Cust__c = midCustId;
        op.Use_Cust__c = useCustId;
        op.Product__c = productId;
        op.Item_Cd__c = dto.ItemCd;
        op.Cust_Item_Cd__c = dto.CustItemCd;
        op.Er_Job_No__c = dto.ErJobNo;
        op.Er_Job_Seq__c = dto.ErJobSeq;
        op.Dwg_No__c = dto.DwgNo;
        op.Dwg_Sheet__c = dto.DwgSheet;
        op.Dwg_Rev__c = dto.DwgRev;
        op.Project__c = projectId;
        op.Ent_Cd__c = dto.EntCd;
        op.Sale_Duty__c = saleDutyId;
        op.Sale_Dept_Cd__c = dto.SaleDeptCd;
        op.OwnerId = soAdminId;
        op.Sale_Div__c = dto.SaleDiv;
        op.QRC_Division__c = dto.QrcDiv;
        op.Exch_Rate__c = dto.ExchRate;
        op.Currency__c = dto.CurrencyCd;
        op.So_Dt__c = dto.SoDt;
        op.So_Qty__c = dto.SoQty;
        op.So_Status__c = dto.SoStatus;
        op.Delivery_Dt__c = dto.DeliveryDt;
        op.ADJ_Delivey_Dt__c = dto.ADJDeliveyDt;
        op.Confirm_Yn__c = dto.ConfirmYn;
        op.ConFirm_Dt__c = dto.ConFirmDt;
        op.Eng_Comp_Dt__c = dto.EngCompDt;
        op.Prod_End_Dt__c = dto.ProdEndDt;
        op.Prod_Qty__c = dto.ProdQty;
        op.Dn_Qty__c = dto.DnQty;
        op.Dn_Dt__c = dto.DnDt;
        op.Bn_Qty__c = dto.BnQty;
        op.Bn_Dt__c = dto.BnDt;
        op.SOPrice__c = dto.SOPrice;
        op.SOAmt__c = dto.SOAmt;
        op.SO_Amt_Loc__c = dto.SOAmtLoc;
        op.Vat_Amt__c = dto.VatAmt;
        op.Vat_Amt_Loc__c = dto.VatAmtLoc;
        op.VatType__c = dto.VatType;
        op.CustPoNo__c = dto.CustPoNo;
        op.CustPoSeq__c = dto.CustPoSeq;
        op.Dir_Cost__c = dto.DirCost;
        op.Discount_Rate__c = dto.DiscountRate;
        op.Commision__c = dto.Commision;
        op.Repair_Cd__c = dto.RepairCd;
        op.MRev_Seq__c = dto.MRevSeq;
        op.MRev_Dt__c = dto.MRevDt;
        op.MRev_UserId__c = dto.MRevUserId;
        op.MRev_Status__c = dto.MRevStatus;
        op.MRev_Remark__c = dto.MRevRemark;
        op.DRev_Seq__c = dto.DRevSeq;
        op.DRev_Dt__c = dto.DRevDt;
        op.DRev_UserId__c = dto.DRevUserId;
        op.DRev_Status__c = dto.DRevStatus;
        op.DRev_Remark__c = dto.DRevRemark;
        op.Bn_Confirm_Yn__c = dto.BnConfirmYn;
        op.Bn_Amt_Loc__c = dto.BnAmtLoc;
        op.Acct_Cd__c = dto.AcctCd;
        op.Ar_Bal_Amt_Loc__c = dto.ArBalAmtLoc;
        op.Rev__c = dto.Rev;
        op.Expiry_Dt__c = dto.ExpiryDt;
        op.EquipItem_Cd__c = dto.EquipItemCd;
        op.Seal_List__c = sealListId;
        op.Case__c = caseId;
        op.Collect_Duty__c = collectDutyId;
        op.PK__c = pk;
        op.Act_So_Amt_Loc__c = dto.ActSoAmtLoc;
        op.Repair_Req_No__c = dto.RepairReqNo;

        // 추가 연동 컬럼
        op.Indu_Kind_Type__c = dto.InduKindType;
        op.ATP__c = dto.ATP;
        op.Ref_Delivery_Dt__c = dto.RefDeliveryDt;
        op.Init_Delivery_Dt__c = dto.InitDeliveryDt;
        op.Eng_Dis_Dt__c = dto.EngDisDt;
        op.Eng_App_Dt__c = dto.EngAppDt;
        op.Wo_Dt__c = dto.WoDt;
        op.Eng_Duty_Nm__c = dto.EngDutyNm;
        op.Eng_Status__c = dto.EngStatus;
        op.Prod_Status__c = dto.ProdStatus;
        op.Sale_Status__c = dto.SaleStatus;
        op.So_Notes__c = dto.SoNotes;
        op.QRC_Make_Yn__c = dto.QRCAssyYn;

        liUpsertOrderProducts.add(op);
        liFilterDTO.add(dto);
      }
      liSalesOrders = liFilterDTO;

      /* 수주항목 Upsert */
      if (!liUpsertOrderProducts.isEmpty()) {
        List<Database.UpsertResult> liUpsertResult = Database.upsert(
          liUpsertOrderProducts,
          false
        );
        addResults(liUpsertResult, liSalesOrders, response.results);
      }

      /* 수주항목 Delete */
      if (!liDeleteOrderProducts.isEmpty()) {
        List<Database.DeleteResult> liDeleteResult = Database.delete(
          liDeleteOrderProducts,
          false
        );
        addDeleteResults(
          liDeleteResult,
          liDeleteOrderProducts,
          response.results
        );
      }

      /* Response Result Count */
      Integer successCount = 0;
      Integer failureCount = 0;
      for (ResultDetail r : response.results) {
        if (r.success)
          successCount++;
        else
          failureCount++;
      }
      response.successCount = successCount;
      response.failureCount = failureCount;

      /* Log 생성 */
      Log.LogWrapper lw = new Log.LogWrapper();
      lw.recordTypeId = recordTypeId;
      lw.method = req.httpMethod;
      lw.endpoint = req.requestURI;
      lw.requestBody = req.requestBody.toString();
      lw.requestTime = requestTime;
      lw.relatedObject = 'Order / OrderProduct__c';
      lw.className = CLASSNAME;
      lw.status = 'Success';
      lw.statusCode = String.valueOf(response.status);
      lw.responseBody = response.toString();
      lw.responseTime = Datetime.now();
      Log.createLog(lw);

      return response;

      /* 시스템 Exception */
    } catch (Exception e) {
      res.statusCode = 500;
      response.status = 500;
      response.message = 'Internal Server Error / ' + e.getMessage();
      response.timestamp = Datetime.now().format('yyyy-MM-dd HH:mm:ss');
      response.results = null;

      Log.LogWrapper lw = new Log.LogWrapper();
      lw.recordTypeId = recordTypeId;
      lw.method = req.httpMethod;
      lw.status = 'Error';
      lw.statusCode = String.valueOf(response.status);
      lw.endpoint = req.requestURI;
      lw.requestBody = req.requestBody.toString();
      lw.requestTime = requestTime;
      lw.responseBody = response.toString();
      lw.responseTime = Datetime.now();
      lw.relatedObject = 'Order / OrderProduct__c';
      lw.errorMessage = 'System Exception';
      lw.exceptionMessage = e.getMessage();
      lw.className = CLASSNAME;
      Log.createLog(lw);

      return response;
    }
  }

  private static void addResults(
    List<Database.UpsertResult> results,
    List<SalesOrderDTO> dtos,
    List<ResultDetail> responseList
  ) {
    for (Integer i = 0; i < results.size(); i++) {
      Database.UpsertResult res = results[i];
      ResultDetail rd = new ResultDetail();
      SalesOrderDTO dto = dtos[i];
      rd.SoNo = dto.SoNo;
      rd.SoSeq = dto.SoSeq;
      rd.Rev = dto.Rev;
      rd.errors = new List<String>();
      rd.operation = dto.CRMSoProdID == null ? 'insert' : 'update';
      if (res.isSuccess()) {
        rd.success = true;
        rd.CRMSoProdID = res.getId();
      } else {
        rd.success = false;
        rd.CRMSoProdID = dto.CRMSoProdID;
        for (Database.Error err : res.getErrors()) {
          rd.errors.add(err.getMessage());
        }
      }
      responseList.add(rd);
    }
  }

  private static void addDeleteResults(
    List<Database.DeleteResult> results,
    List<OrderProduct__c> records,
    List<ResultDetail> responseList
  ) {
    for (Integer i = 0; i < results.size(); i++) {
      Database.DeleteResult res = results[i];
      ResultDetail rd = new ResultDetail();
      rd.SoNo = records[i].So_No__c;
      rd.SoSeq = Integer.valueOf(records[i].So_Seq__c);
      rd.Rev = Integer.valueOf(records[i].Rev__c);
      rd.errors = new List<String>();
      rd.CRMSoProdID = records[i].Id;
      rd.operation = 'delete';

      if (res.isSuccess()) {
        rd.success = true;
      } else {
        rd.success = false;
        for (Database.Error err : res.getErrors()) {
          rd.errors.add(err.getMessage());
        }
      }
      responseList.add(rd);
    }
  }

  global class SalesOrderDTO {
    public String CoCd;
    public String CRMOpptyID;
    public String OpptyNo;
    public String CRMSoID;
    public String CRMSoProdID;
    public String CRMQRNo;
    public String SoNo;
    public Integer SoSeq;
    public String SoType;
    public String SoldCust;
    public String MidCust;
    public String UseCust;
    public String ItemCd;
    public String CustItemCd;
    public String ErJobNo;
    public Integer ErJobSeq;
    public String DwgNo;
    public String DwgSheet;
    public String DwgRev;
    public String ProjectCd;
    public String EntCd;
    public String SaleDuty;
    public String SaleDeptCd;
    public String SoAdmin;
    public String SaleDiv;
    public String QrcDiv;
    public Decimal ExchRate;
    public String CurrencyCd;
    public Date SoDt;
    public Integer MRevSeq;
    public Date MRevDt;
    public String MRevUserId;
    public String MRevStatus;
    public String MRevRemark;
    public Integer SoQty;
    public String SoStatus;
    public Date DeliveryDt;
    public Date ADJDeliveyDt;
    public String ConfirmYn;
    public Date ConFirmDt;
    public Date EngCompDt;
    public Date ProdEndDt;
    public Integer ProdQty;
    public Integer DnQty;
    public Date DnDt;
    public Integer BnQty;
    public Date BnDt;
    public Decimal SOPrice;
    public Decimal SOAmt;
    public Decimal SOAmtLoc;
    public Decimal VatAmt;
    public Decimal VatAmtLoc;
    public String VatType;
    public String CustPoNo;
    public String CustPoSeq;
    public Decimal DirCost;
    public Decimal DiscountRate;
    public Decimal Commision;
    public String RepairCd;
    public Integer DRevSeq;
    public Date DRevDt;
    public String DRevUserId;
    public String DRevStatus;
    public String DRevRemark;
    public String BnConfirmYn;
    public Decimal BnAmtLoc;
    public String AcctCd;
    public Decimal ArBalAmtLoc;
    public String ERPIFFlag;
    public String DetailGoal;
    public Integer Rev;
    public String EquipItemCd;
    public Date ExpiryDt;
    public String RepairReqNo;
    public String NoOppty;
    public String CollectDuty;
    public Decimal ActSoAmtLoc;

    public String InduKindType;
    public Date ATP;
    public Date RefDeliveryDt;
    public Date InitDeliveryDt;
    public Date EngDisDt;
    public Date EngAppDt;
    public Date WoDt;
    public String EngDutyNm;
    public String EngStatus;
    public String ProdStatus;
    public String SaleStatus;
    public String SoNotes;
    public String QRCAssyYn;
  }

  global class ApiResponse {
    public Integer status;
    public String message;
    public Long successCount;
    public Long failureCount;
    public List<ResultDetail> results;
    public String timestamp;
  }

  global class ResultDetail {
    public String SoNo;
    public Integer SoSeq;
    public Integer Rev;
    public Boolean success;
    public String CRMSoProdID;
    public String operation;
    public List<String> errors;
  }
}
