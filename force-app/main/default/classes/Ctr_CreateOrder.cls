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
*파일명: Ctr_CreateOrder
*작성자: hsshin
*생성일자: 2025-09-23
*파일설명: 수주 등록 화면 Controller
*주요기능: 수주등록에 필요한 데이터 처리
            1. 현재페이지의 기회정보 조회
            2. 수주/수주항목 생성 & 수주등록 API 요청

*수정일자 : 2026-05-21
*수정자 : hsshin
*수정사항: 리팩토링
            - 전체 SOQL에 WITH USER_MODE 추가 (보안)
            - requestAPI Content-Type 헤더 중복 제거
            - request body 빌드 로직 헬퍼 메서드로 추출
            - 미사용 메서드 제거 (getAccountCode, getUser)

*수정일자 : 2026-05-22
*수정자 : hsshin
*수정사항: Case 레코드 자동 맵핑 로직 추가
            - getOpportunity: SyncedQuote.Co_Cd__c + Repair_No__c 기준 Case 벌크 조회 및 자동 맵핑
            - getOpportunity: 맵핑된 Case의 Analysys_Dept_Cd2__c 반환 (QRC_Make_Yn__c 계산용)
            - getCaseByRepairNo: 수기 입력 시 Case 단건 조회 메서드 추가
***********************************************************************/
public with sharing class Ctr_CreateOrder {

    public static Datetime requestTime;
    public static Datetime responseTime;
    public static String recordTypeId = Clvs_Util.getRecordTypeLabelValueMap('Log__c').get('OutboundAPI');
    public static Final String ENDPOINT = 'http://CRMIF.ksm.co.kr:8080/api/salesorder';
    public static Final String CLASSNAME = 'Ctr_CreateOrder';

    // 기회정보 조회
    @AuraEnabled
    public static Map<String, Object> getOpportunity(Id recordId) {
        try {
            Map<String, Object> result = new Map<String, Object>();
            if (recordId != null) {
                Opportunity opp =
                    [SELECT Id, Name, Type, SyncedQuoteId, SyncedQuote__c, Currency__c, Exch_Rate__c, Project__c, Project__r.Name, Project__r.Project_Cd__c, Project__r.Project_No__c, Project__r.Project_Type__c, Project__r.Use_Yn__c, Project__r.IsErpCode_Yn__c, AccountId, Account.Name, Account.Cust_Cd__c, Account.Assign_Yn__c, Use_Cust__c, Use_Cust__r.Name, Use_Cust__r.Cust_Cd__c, Use_Cust__r.Use_Cust_Qrc_Div__c, Use_Cust__r.Is_Exception_Project_Integration__c, OwnerId, Owner.Name, Owner.Emp_No__c, Owner.Department__c, RecordTypeId, RecordType.DeveloperName,
                        (SELECT Id, Name, Quantity__c, Unit_Price_Foreign__c, Total_Price_Foreign__c, Unit_Price__c, Total_Price__c, Product2Id, Product2.Name, Product_Name__c, Is_Order_Completed__c, F_Equipment_Item_No__c, Item_No_SurveySheet__c, Equipment_Item_No__c, Equipment_Item_No__r.Item_No__c, Case__c, Product_Code__c, Repair_No__c
                        FROM OpportunityLineItems)
                    FROM Opportunity
                    WHERE Id =: recordId
                    WITH USER_MODE];

                /* 선택목록 값 조회 - 수주의 사용처관할지 */
                List<Schema.PicklistEntry> orderProductEntries = OrderProduct__c.QRC_Division__c.getDescribe().getPicklistValues();
                Map<String, String> mOrderProductQRC = new Map<String, String>();
                for (Schema.PicklistEntry entry : orderProductEntries) {
                    mOrderProductQRC.put(entry.getLabel(), entry.getValue());
                }

                /* 선택목록 값 조회 - 거래처의 사용처관할지 */
                List<Schema.PicklistEntry> accountEntries = Account.Use_Cust_Qrc_Div__c.getDescribe().getPicklistValues();
                Map<String, String> mAccountQRC = new Map<String, String>();
                for (Schema.PicklistEntry entry : accountEntries) {
                    mAccountQRC.put(entry.getValue(), entry.getLabel());
                }

                /* -------------------------------------------------------
                 * Case 레코드 자동 맵핑
                 * - 기회의 SyncedQuote__c(커스텀 견적) Co_Cd__c와
                 *   OLI의 Repair_No__c 값을 기준으로 Case 레코드 벌크 조회
                 * - 루프 내 SOQL 방지를 위해 Set 수집 후 IN 쿼리 사용
                 * ------------------------------------------------------- */
                String quoteCoCd = null;
                if (opp.SyncedQuote__c != null) {
                    List<Quote> quotes = [SELECT Id, Co_Cd__c FROM Quote WHERE Id = :opp.SyncedQuote__c WITH USER_MODE LIMIT 1];
                    if (!quotes.isEmpty()) quoteCoCd = quotes[0].Co_Cd__c;
                }

                Set<String> sRepairNos = new Set<String>();
                for (OpportunityLineItem oli : opp.OpportunityLineItems) {
                    if (String.isNotBlank(oli.Repair_No__c)) sRepairNos.add(oli.Repair_No__c);
                }

                // Co_Cd__c + Repair_Req_No__c 기준으로 Case 조회 (벌크)
                Map<String, Case> mCaseByRepairNo = new Map<String, Case>();
                if (quoteCoCd != null && !sRepairNos.isEmpty()) {
                    for (Case c : [
                        SELECT Id, Repair_Req_No__c, Analysys_Dept_Cd2__c
                        FROM Case
                        WHERE Co_Cd__c = :quoteCoCd
                        AND Repair_Req_No__c IN :sRepairNos
                        WITH USER_MODE
                    ]) {
                        mCaseByRepairNo.put(c.Repair_Req_No__c, c);
                    }
                }
                /* ------------------------------------------------------- */

                List<Object> liOli = new List<Object>();
                for (OpportunityLineItem oli : opp.OpportunityLineItems) {

                    Map<String, Object> mOli = new Map<String, Object>();
                    mOli.put('OpportunityLineItem__c', oli.Id);
                    mOli.put('Cust_Item_Cd__c', oli.Item_No_SurveySheet__c);
                    mOli.put('Name', oli.Product_Name__c);
                    mOli.put('Product_Name__c', oli.Product2.Name);
                    mOli.put('Product__c', oli.Product2Id);
                    mOli.put('EquipItem_Cd__c', oli.F_Equipment_Item_No__c);
                    mOli.put('Item_Cd__c', oli.Product_Code__c);
                    mOli.put('So_Qty__c', oli.Quantity__c);
                    mOli.put('Is_Order_Completed__c', oli.Is_Order_Completed__c);
                    mOli.put('Seal_List__c', oli.Equipment_Item_No__c);
                    mOli.put('Repair_Req_No__c', oli.Repair_No__c);

                    // Case 맵핑 결과 설정: 조회 성공 시 Case Id·분석부서코드 반환, 실패 시 오류 플래그
                    Case mappedCase = mCaseByRepairNo.get(oli.Repair_No__c);
                    if (mappedCase != null) {
                        mOli.put('Case__c', mappedCase.Id);
                        mOli.put('CaseAnalysisDeptCd', mappedCase.Analysys_Dept_Cd2__c);
                        mOli.put('CaseMappingError', false);
                    } else {
                        mOli.put('Case__c', oli.Case__c); // 기존 Case__c 값 유지
                        mOli.put('CaseAnalysisDeptCd', null);
                        // Repair_No__c 값이 있는데 매칭 Case가 없는 경우만 오류 처리
                        mOli.put('CaseMappingError', String.isNotBlank(oli.Repair_No__c));
                    }

                    if (opp.Currency__c == 'KRW') {
                        mOli.put('SOPrice__c', oli.Unit_Price__c);
                        mOli.put('SOAmt__c', oli.Total_Price__c);
                    } else {
                        mOli.put('SOPrice__c', oli.Unit_Price_Foreign__c);
                        mOli.put('SOAmt__c', oli.Total_Price_Foreign__c);
                    }
                    liOli.add(mOli);
                }

                String accountQRCLabel = mAccountQRC.get(opp.Use_Cust__r.Use_Cust_Qrc_Div__c);

                result.put('OpportunityId', opp.Id);
                result.put('RecordTypeId', opp.RecordTypeId);
                result.put('RecordTypeName', opp.RecordType.DeveloperName);
                result.put('Project', opp.Project__c);
                result.put('ProjectName', opp.Project__r.Name);
                result.put('ProjectCode', opp.Project__r.Project_Cd__c);
                result.put('ProjectType', opp.Project__r.Project_Type__c);
                result.put('ProjectUse', opp.Project__r.Use_Yn__c);
                result.put('ProjectIsErpCode', opp.Project__r.IsErpCode_Yn__c);
                result.put('AccountId', opp.AccountId);
                result.put('AccountName', opp.Account.Name);
                result.put('AccountUse', opp.Account.Assign_Yn__c);
                result.put('CustCode', opp.Account.Cust_Cd__c);
                result.put('UseCust', opp.Use_Cust__c);
                result.put('UseCustName', opp.Use_Cust__r.Name);
                result.put('UseCustCode', opp.Use_Cust__r.Cust_Cd__c);
                result.put('UseCustUnknown', opp.Use_Cust__r.Is_Exception_Project_Integration__c);
                result.put('QRCDivision', mOrderProductQRC.get(accountQRCLabel));
                result.put('QuoteId', opp.SyncedQuote__c);   // SyncedQuote__c(커스텀 견적) Id
                result.put('QuoteCoCd', quoteCoCd);           // Case 필터링용 Co_Cd__c
                result.put('OwnerId', opp.OwnerId);
                result.put('OwnerName', opp.Owner.Name);
                result.put('OwnerEmpNo', opp.Owner.Emp_No__c);
                result.put('OwnerDepartmentCode', opp.Owner.Department__c);
                result.put('Currency', opp.Currency__c);
                result.put('CurrencyRate', opp.Exch_Rate__c);
                result.put('OpportunityLineItems', liOli);

            } else {
                result = null;
            }
            return result;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    // 수주 및 수주정보 생성
    @AuraEnabled
    public static Map<String, Object> createRecord(List<Map<String, Object>> liDatas) {
        try {

            /* Validation */
            Order ord = new Order();
            for (Map<String, Object> data : liDatas) {
                if (String.valueOf(data.get('apiName')) == 'Order') {
                    ord = (Order) JSON.deserialize(JSON.serialize(data.get('fields')), Order.class);
                }
            }
            Project__c ordProject = null;
            Account ordAccount = [SELECT Id, Name, Cust_Cd__c, Assign_Yn__c FROM Account WHERE Id =: ord.AccountId WITH USER_MODE LIMIT 1];
            Account ordUseCust = [SELECT Id, Name, Cust_Cd__c, Assign_Yn__c, Use_Cust_Use_Yn__c FROM Account WHERE Id =: ord.Use_Cust__c WITH USER_MODE LIMIT 1];
            User ordUser = [SELECT Id, Name, Emp_No__c FROM User WHERE Id =: ord.OwnerId WITH USER_MODE LIMIT 1];
            if (String.isNotEmpty(ord.Project__c)) {
                ordProject = [SELECT Id, Name, Project_No__c, Project_Cd__c, Use_Yn__c, Project_Type__c FROM Project__c WHERE Id =: ord.Project__c WITH USER_MODE LIMIT 1];
            }

            if (String.isEmpty(ordAccount.Cust_Cd__c) ||
                ordAccount.Assign_Yn__c != 'Y' ||
                String.isEmpty(ordUseCust.Cust_Cd__c) ||
                String.isEmpty(ordUser.Emp_No__c) ||
                ordProject != null
            ) {
                if (String.isEmpty(ordAccount.Cust_Cd__c)) throw new CalloutException('등록된 거래처의 ERP 거래처코드가 없습니다. / 거래처이름: ' + ordAccount.Name);
                if (ordAccount.Assign_Yn__c != 'Y') throw new CalloutException('등록된 거래처의 사용여부가 N입니다.  / 거래처이름: ' + ordAccount.Name);
                if (ordAccount.Name == 'UNKNOWN') throw new CalloutException('UNKNOWN 거래처는 수주등록을 할 수 없습니다. / 거래처이름: ' + ordAccount.Name);
                if (String.isEmpty(ordUseCust.Cust_Cd__c)) throw new CalloutException('등록된 사용처의 ERP 거래처코드가 없습니다. / 사용처이름: ' + ordUseCust.Name);
                if (ordUseCust.Assign_Yn__c != 'Y') throw new CalloutException('등록된 사용처의 사용여부가 N입니다. / 사용처이름: ' + ordUseCust.Name);
                if (ordUseCust.Use_Cust_Use_Yn__c != 'Y') throw new CalloutException('등록된 사용처의 사용처사용여부가 N입니다. / 사용처이름: ' + ordUseCust.Name);
                if (ordUseCust.Name == 'UNKNOWN') throw new CalloutException('UNKNOWN 사용처는 수주등록을 할 수 없습니다. / 사용처이름: ' + ordUseCust.Name);
                if (String.isEmpty(ordUser.Emp_No__c)) throw new CalloutException('등록된 수주관리담당의 사번이 없습니다. / 담당자이름 : ' + ordUser.Name);
                if (ordProject != null) {
                    if (ordProject.Project_Type__c == 'Major') {
                        if (String.isEmpty(ordProject.Project_No__c)) throw new CalloutException('등록된 프로젝트의 프로젝트코드가 없습니다. 사업지원팀에 문의하세요. / 프로젝트 : ' + ordProject.Name);
                        if (ordProject.Use_Yn__c != 'Y') throw new CalloutException('등록된 프로젝트가 승인되지 않았습니다. 사업지원팀에 문의하세요. / 프로젝트 : ' + ordProject.Name);
                    }
                }
            }

            /* 수주 & 수주항목 생성 */
            Order newOd = new Order();
            List<OrderProduct__c> liNewOp = new List<OrderProduct__c>();
            List<OpportunityLineItem> liUpdateOli = new List<OpportunityLineItem>();
            for (Map<String, Object> data : liDatas) {
                if (String.valueOf(data.get('apiName')) == 'Order') newOd = (Order) JSON.deserialize(JSON.serialize(data.get('fields')), Order.class);
                if (String.valueOf(data.get('apiName')) == 'OrderProduct__c') {
                    List<Object> liOrderProducts = (List<Object>) data.get('orderItems');
                    for (Object obj : liOrderProducts) {
                        OrderProduct__c newOrderProduct = (OrderProduct__c) JSON.deserialize(JSON.serialize(obj), OrderProduct__c.class);
                        liNewOp.add(newOrderProduct);
                    }
                }
                if (String.valueOf(data.get('apiName')) == 'OpportunityLineItem') {
                    List<Object> liOpptyItems = (List<Object>) data.get('opptyItems');
                    for (Object obj : liOpptyItems) {
                        OpportunityLineItem updateOli = (OpportunityLineItem) JSON.deserialize(JSON.serialize(obj), OpportunityLineItem.class);
                        updateOli.Is_Order_Completed__c = true;
                        liUpdateOli.add(updateOli);
                    }
                }
            }

            Map<String, Object> mResults = new Map<String, Object>();
            if (newOd != null) {
                insert newOd;

                Order insertedOrder = [SELECT Id, F_Cust_Cd__c, F_Use_Cust_Cd__c, So_Type__c, Sale_Div__c, Ent_Cd__c, QRC_Division__c, EffectiveDate, Delivery_Dt__c, F_SoAdmin_EmpNo__c FROM Order WHERE Id =: newOd.Id WITH USER_MODE];

                /* Validation - 필수값 */
                String errorMessage = '';
                if (String.isEmpty(insertedOrder.F_Cust_Cd__c)) errorMessage += '거래처코드 / ';
                if (String.isEmpty(insertedOrder.F_Use_Cust_Cd__c)) errorMessage += '사용처코드 / ';
                if (String.isEmpty(insertedOrder.So_Type__c)) errorMessage += '수주형태 / ';
                if (String.isEmpty(insertedOrder.Sale_Div__c)) errorMessage += '단가구분 / ';
                if (String.isEmpty(insertedOrder.Ent_Cd__c)) errorMessage += '수요코드 / ';
                if (String.isEmpty(insertedOrder.QRC_Division__c)) errorMessage += '사용처관할지 / ';
                if (String.isEmpty(String.valueOf(insertedOrder.EffectiveDate))) errorMessage += '수주일자 / ';
                if (String.isEmpty(String.valueOf(insertedOrder.Delivery_Dt__c))) errorMessage += '요구납기일 / ';
                if (String.isEmpty(insertedOrder.F_SoAdmin_EmpNo__c)) errorMessage += '수주관리담당 사번';

                if (errorMessage != '') {
                    throw new CalloutException('필수값이 누락되었습니다: ' + errorMessage);
                }

                mResults.put('Order', newOd.Id);
            }
            if (liNewOp.size() > 0) {
                for (OrderProduct__c op : liNewOp) { op.Order__c = newOd.Id; }
                insert liNewOp;
                Set<Id> sNewOpId = new Set<Id>();
                for (OrderProduct__c op : liNewOp) {
                    sNewOpId.add(op.Id);
                }
                mResults.put('OrderProduct__c', sNewOpId);
            }
            if (liUpdateOli.size() > 0) update liUpdateOli;

            return mResults;

        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static Map<String, Object> requestAPI(Map<String, Object> mData) {

        Map<String, Object> mResponse = new Map<String, Object>();
        String newOdId = (String) mData.get('Order');
        List<Object> liOrderProductId = (List<Object>) mData.get('OrderProduct__c');
        Set<String> sNewOpId = new Set<String>();
        if (liOrderProductId != null) {
            for (Object obj : liOrderProductId) {
                sNewOpId.add((String) obj);
            }
        }

        Order newOd =
            [SELECT
                Id,
                Co_Cd__c,
                OpportunityId,
                Opportunity.Opportunity_No__c,
                So_Type__c,
                F_Cust_Cd__c,
                F_Mid_Cust_Cd__c,
                F_Use_Cust_Cd__c,
                F_Project_Cd__c,
                Ent_Cd__c,
                F_SoAdmin_EmpNo__c,
                Sale_Div__c,
                QRC_Division__c,
                Exch_Rate__c,
                Currency__c,
                EffectiveDate,
                Delivery_Dt__c,
                Account.Vat_Type__c
            FROM Order WHERE Id =: newOdId
            WITH USER_MODE];

        List<OrderProduct__c> liNewOp = new List<OrderProduct__c>();
        if (sNewOpId != null) {
            liNewOp =
                [SELECT
                    Id,
                    Item_Cd__c,
                    Cust_Item_Cd__c,
                    So_Qty__c,
                    Seal_List__c,
                    Seal_List__r.Item_No__c,
                    Case__c,
                    Case__r.Repair_Req_No__c,
                    EquipItem_Cd__c,
                    SOPrice__c,
                    SOAmt__c,
                    Repair_Req_No__c,
                    QRC_Make_Yn__c
                FROM OrderProduct__c WHERE Id IN: sNewOpId
                WITH USER_MODE];
        }

        List<Map<String, Object>> liReqBody = new List<Map<String, Object>>();
        if (liNewOp.size() > 0) {
            for (OrderProduct__c op : liNewOp) {
                Map<String, Object> requestBody = buildOrderRequestBody(newOd);
                requestBody.put('VatType', newOd.Account.Vat_Type__c);
                requestBody.put('CRMSoProdID', op.Id);
                requestBody.put('Itemcd', op.Item_Cd__c);
                requestBody.put('CustItemCd', op.Cust_Item_Cd__c);
                requestBody.put('SoQty', op.So_Qty__c);
                requestBody.put('SoPrice', op.SOPrice__c);
                requestBody.put('SoAmt', op.SOAmt__c);
                requestBody.put('EquipItemCd', op.EquipItem_Cd__c);
                // Case가 맵핑된 경우 Case.Repair_Req_No__c 사용, 미맵핑 시 Repair_No__c 텍스트 fallback
                requestBody.put('RepairReqNo', op.Case__c != null ? op.Case__r.Repair_Req_No__c : op.Repair_Req_No__c);
                requestBody.put('QRCAssyYn', op.QRC_Make_Yn__c);
                liReqBody.add(requestBody);
            }
        } else {
            Map<String, Object> requestBody = buildOrderRequestBody(newOd);
            requestBody.put('CRMSoProdID', '');
            liReqBody.add(requestBody);
        }

        /* 수주등록 API 실행 */
        HttpResponse res;
        Integer statusCode;
        Log.LogWrapper lw = new Log.LogWrapper();

        try {

            List<FKSM_ACCESS_TOKEN__c> accessTokenList = [SELECT Id, access_token__c FROM FKSM_ACCESS_TOKEN__c WITH USER_MODE LIMIT 1];
            String accessToken = null;
            if (accessTokenList.size() > 0) {
                accessToken = accessTokenList[0].access_token__c;
            }

            // Request
            Http http = new Http();
            HttpRequest req = new HttpRequest();
            req.setEndpoint(ENDPOINT);
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setMethod('POST');
            req.setBody(JSON.serialize(liReqBody));
            requestTime = Datetime.now();

            // Response
            res = http.send(req);
            responseTime = Datetime.now();
            statusCode = res.getStatusCode();

            lw.recordTypeId = recordTypeId;
            lw.method = 'POST';
            lw.statusCode = String.valueOf(res.getStatusCode());
            lw.endpoint = ENDPOINT;
            lw.requestBody = JSON.serialize(liReqBody);
            lw.requestTime = requestTime;
            lw.responseBody = res.getBody();
            lw.responseTime = responseTime;
            lw.relatedObject = 'Opportunity / Order / OrderProduct__c';
            lw.relatedRecordId = new List<String>{ newOd.OpportunityId };
            lw.className = CLASSNAME;

            if (statusCode >= 200 && statusCode < 300) {
                lw.status = 'Success';
                Log.createLog(lw);
                mResponse = apiResponse('success', statusCode, '수주등록을 성공했습니다');

                Opportunity updateOpp = new Opportunity(Id = newOd.OpportunityId, Is_Complete_Order__c = true);
                update updateOpp;

            } else {

                /* 생성된 수주(마스터) & 수주항목 삭제 */
                delete newOd;
                if (liNewOp.size() > 0) delete liNewOp;

                /* 에러 응답 처리 */
                if (statusCode == 401) {
                    Ctr_GetAccessToken.getAccessToken();
                    lw.status = 'Error';
                    lw.errorMessage = '401 Unauthorized - Access Token 갱신';
                    Log.createLog(lw);
                    mResponse = apiResponse('error', statusCode, '수주등록을 실패하였습니다. 다시 시도해 주세요.');

                } else if (statusCode == 400) {
                    lw.status = 'Error';
                    lw.errorMessage = 'Validation Error';
                    Log.createLog(lw);
                    mResponse = apiResponse('error', statusCode,
                        '필수값이 누락되었습니다. 필수값을 확인해주세요. (' +
                        '수주형태, 거래처코드, 사용처코드, 수요코드, 수주관리담당, 단가구분, 사용처관할지, 수주일자, 요구납기일)'
                    );

                } else if (statusCode > 400 && statusCode < 500) {
                    lw.status = 'Error';
                    lw.errorMessage = 'Client Error';
                    Log.createLog(lw);
                    mResponse = apiResponse('error', statusCode,
                        '시스템 에러가 발생하였습니다. 관리자에게 문의해주세요. Error = ' +
                        res.getBody()
                    );

                } else if (statusCode >= 500 && statusCode < 600) {
                    lw.status = 'Error';
                    lw.errorMessage = 'Server Error';
                    Log.createLog(lw);
                    mResponse = apiResponse('error', statusCode,
                        '서버 에러가 발생하였습니다. 관리자에게 문의하세요. Error = ' +
                        res.getBody()
                    );
                }
            }

            return mResponse;

        } catch (Exception e) {
            lw.recordTypeId = recordTypeId;
            lw.method = 'POST';
            lw.status = 'Error';
            lw.requestBody = JSON.serialize(liReqBody);
            lw.requestTime = requestTime;
            lw.responseTime = responseTime;
            lw.relatedObject = 'Opportunity / Order / OrderProduct__c';
            lw.relatedRecordId = new List<String>{ newOd.OpportunityId };
            lw.className = CLASSNAME;
            lw.errorMessage = 'API Exception';
            lw.exceptionMessage = e.getMessage();
            Log.createLog(lw);
            throw new AuraHandledException('서버 에러가 발생하였습니다. 관리자에게 문의해주세요. Error = ' + e.getMessage());
        }
    }

    /**
     * 수기 Repair No 입력 시 Case 단건 조회
     * - SyncedQuote__c의 Co_Cd__c + 입력된 repairNo(=Case.Repair_Req_No__c) 기준 조회
     * - 조회 성공: caseId, analysisDeptCd 반환 / 조회 실패: null 반환
     */
    @AuraEnabled
    public static Map<String, Object> getCaseByRepairNo(String repairNo, String quoteId) {
        try {
            if (String.isBlank(repairNo) || String.isBlank(quoteId)) return null;

            // SyncedQuote__c(커스텀 견적)의 Co_Cd__c 조회
            List<Quote> quotes = [SELECT Id, Co_Cd__c FROM Quote WHERE Id = :quoteId WITH USER_MODE LIMIT 1];
            if (quotes.isEmpty() || String.isBlank(quotes[0].Co_Cd__c)) return null;
            String coCd = quotes[0].Co_Cd__c;

            // Co_Cd__c + Repair_Req_No__c 기준 Case 단건 조회
            List<Case> cases = [
                SELECT Id, Repair_Req_No__c, Analysys_Dept_Cd2__c
                FROM Case
                WHERE Co_Cd__c = :coCd
                AND Repair_Req_No__c = :repairNo
                WITH USER_MODE
                LIMIT 1
            ];

            if (cases.isEmpty()) return null;

            return new Map<String, Object>{
                'caseId'         => cases[0].Id,
                'analysisDeptCd' => cases[0].Analysys_Dept_Cd2__c
            };
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * Case Id로 Analysys_Dept_Cd2__c 조회
     * - record-picker에서 Case 직접 선택 시 QRC_Make_Yn__c 자동 계산에 사용
     */
    @AuraEnabled
    public static String getCaseAnalysisDept(Id caseId) {
        try {
            if (caseId == null) return null;
            List<Case> cases = [SELECT Id, Analysys_Dept_Cd2__c FROM Case WHERE Id = :caseId WITH USER_MODE LIMIT 1];
            return cases.isEmpty() ? null : cases[0].Analysys_Dept_Cd2__c;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    // 수주등록 API request body 공통 필드 빌드
    private static Map<String, Object> buildOrderRequestBody(Order ord) {
        return new Map<String, Object>{
            'CoCd'       => ord.Co_Cd__c,
            'CRMOpptyID' => ord.OpportunityId,
            'OpptyNo'    => ord.Opportunity.Opportunity_No__c,
            'CRMSoID'    => ord.Id,
            'SoType'     => ord.So_Type__c,
            'SoldCust'   => ord.F_Cust_Cd__c,
            'MidCust'    => ord.F_Mid_Cust_Cd__c,
            'UseCust'    => ord.F_Use_Cust_Cd__c,
            'ProjectCd'  => ord.F_Project_Cd__c,
            'EntCd'      => ord.Ent_Cd__c,
            'SoAdmin'    => ord.F_SoAdmin_EmpNo__c,
            'SaleDiv'    => ord.Sale_Div__c,
            'QrcDiv'     => ord.QRC_Division__c,
            'ExchRate'   => ord.Exch_Rate__c,
            'Currency'   => ord.Currency__c,
            'SoDt'       => ord.EffectiveDate,
            'DeliveryDt' => ord.Delivery_Dt__c,
            'InDt'       => Date.today(),
            'UpDt'       => Date.today(),
            'SoNo'       => '',
            'SoSeq'      => '',
            'Rev'        => ''
        };
    }

    public static Map<String, Object> apiResponse(String status, Integer statusCode, String message) {
        return new Map<String, Object>{
            'label'      => status == 'success' ? '성공' : '실패',
            'status'     => status,
            'statusCode' => statusCode,
            'message'    => message
        };
    }
}