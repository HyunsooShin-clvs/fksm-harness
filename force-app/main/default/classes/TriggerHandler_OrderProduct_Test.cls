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
 *파일명: TriggerHandler_OrderProduct_Test
 *작성자: hsshin
 *생성일자: 2026-06-17
 *파일설명: TriggerHandler_OrderProduct 테스트 클래스
 *주요기능:
1. afterInsert: 수주 등록 시 Case에 Is_Order_Completed__c 설정 및 Final_Charge_Yn__c 세팅
2. afterUpdate: 수주 수정 시 Case 플래그 갱신 / Case__c 제거 시 플래그 해제
3. afterDelete: 수주 삭제 시 남은 수주 없으면 Case 플래그 해제

 *수정일자 :
 *수정자 :
 *수정사항:
 ***********************************************************************/
@isTest
private class TriggerHandler_OrderProduct_Test {

    @TestSetup
    static void makeData() {
        Account acc = new Account(
            Name = 'Test Account',
            President_Nm__c = '테스트',
            Cust_Div__c = 'C',
            Biz_Type__c = 'A',
            Cust_Name_Official__c = '테스트',
            Biz_Cat_Nm__c = '테',
            Cust_Cat__c = '1',
            Region_Cd__c = '00',
            Cust_Cd__c = 'T10001',
            Vat_Type__c = 'J',
            Pay_Unit__c = 'A',
            Pay_Cond_Cd__c = '0',
            Road_Addr__c = '서울시 강남구 테스트로 123',
            Zip_Cd__c = '12345'
        );
        insert acc;

        Order ord = new Order(
            AccountId = acc.Id,
            Pricebook2Id = Test.getStandardPricebookId(),
            Status = 'Draft',
            EffectiveDate = Date.today(),
            CurrencyIsoCode = 'KRW'
        );
        insert ord;

        insert new List<Case>{
            new Case(Subject = 'case_target', Status = '접수'),
            new Case(Subject = 'case_multi', Status = '접수')
        };
    }

    private static OrderProduct__c buildOp(Id ordId, Id caseId, String soType) {
        return new OrderProduct__c(
            Order__c = ordId,
            Case__c = caseId,
            So_Type__c = soType,
            Item_Cd__c = 'ITEM001',
            Cust_Item_Cd__c = 'CITEM001',
            So_Qty__c = 1
        );
    }


    // =========================================================================
    // 1. afterInsert — 수주 등록 시 고객불만에 수주등록완료 플래그 설정
    // =========================================================================

    @isTest
    static void test_afterInsert_withCase_setsIsOrderCompleted() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];

        Test.startTest();
        insert buildOp(ordId, c.Id, null);
        Test.stopTest();

        Case result = [SELECT Is_Order_Completed__c, Final_Charge_Yn__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual(true, result.Is_Order_Completed__c,
            '수주 등록 시 Is_Order_Completed__c 가 true 이어야 함');
        Assert.areEqual('N', result.Final_Charge_Yn__c,
            'So_Type__c 미설정 시 Final_Charge_Yn__c 는 N 이어야 함');
    }

    @isTest
    static void test_afterInsert_soTypeAsy_finalChargeY() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];

        Test.startTest();
        insert buildOp(ordId, c.Id, 'ASY');
        Test.stopTest();

        Assert.areEqual('Y', [SELECT Final_Charge_Yn__c FROM Case WHERE Id = :c.Id].Final_Charge_Yn__c,
            'So_Type__c = ASY 이면 Final_Charge_Yn__c 는 Y 이어야 함');
    }

    @isTest
    static void test_afterInsert_soTypeAsyg_finalChargeY() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];

        Test.startTest();
        insert buildOp(ordId, c.Id, 'ASYG');
        Test.stopTest();

        Assert.areEqual('Y', [SELECT Final_Charge_Yn__c FROM Case WHERE Id = :c.Id].Final_Charge_Yn__c,
            'So_Type__c = ASYG 이면 Final_Charge_Yn__c 는 Y 이어야 함');
    }

    @isTest
    static void test_afterInsert_soTypeOther_finalChargeN() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];

        Test.startTest();
        insert buildOp(ordId, c.Id, 'ESO');
        Test.stopTest();

        Assert.areEqual('N', [SELECT Final_Charge_Yn__c FROM Case WHERE Id = :c.Id].Final_Charge_Yn__c,
            'So_Type__c 가 ASY/ASYG 가 아니면 Final_Charge_Yn__c 는 N 이어야 함');
    }

    @isTest
    static void test_afterInsert_noCase_noError() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;

        Test.startTest();
        Boolean threw = false;
        try {
            insert buildOp(ordId, null, null);
        } catch (Exception e) {
            threw = true;
        }
        Test.stopTest();

        Assert.isFalse(threw, 'Case__c 없는 수주 등록 시 오류가 발생하지 않아야 함');
    }


    // =========================================================================
    // 2. afterUpdate — 수주 수정 시 Case 플래그 갱신 및 Case__c 제거 처리
    // =========================================================================

    @isTest
    static void test_afterUpdate_soTypeChanged_updatesCase() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];
        OrderProduct__c op = buildOp(ordId, c.Id, null);
        insert op;

        Test.startTest();
        update new OrderProduct__c(Id = op.Id, So_Type__c = 'ASY');
        Test.stopTest();

        Case result = [SELECT Is_Order_Completed__c, Final_Charge_Yn__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual(true, result.Is_Order_Completed__c,
            '수주 수정 시 Is_Order_Completed__c 가 true 이어야 함');
        Assert.areEqual('Y', result.Final_Charge_Yn__c,
            'So_Type__c = ASY 로 수정 시 Final_Charge_Yn__c 가 Y 로 갱신되어야 함');
    }

    @isTest
    static void test_afterUpdate_caseClearedNoOtherOrders_resetsFlag() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];
        OrderProduct__c op = buildOp(ordId, c.Id, null);
        insert op;

        Test.startTest();
        update new OrderProduct__c(Id = op.Id, Case__c = null);
        Test.stopTest();

        Case result = [SELECT Is_Order_Completed__c, Final_Charge_Yn__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual(false, result.Is_Order_Completed__c,
            'Case__c 제거 후 남은 수주 없으면 Is_Order_Completed__c 는 false 이어야 함');
        Assert.areEqual('N', result.Final_Charge_Yn__c,
            'Case__c 제거 후 남은 수주 없으면 Final_Charge_Yn__c 는 N 이어야 함');
    }

    @isTest
    static void test_afterUpdate_caseClearedOtherOrdersRemain_keepsFlagTrue() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];

        OrderProduct__c op1 = buildOp(ordId, c.Id, null);
        OrderProduct__c op2 = buildOp(ordId, c.Id, null);
        insert op1;
        insert op2;

        Test.startTest();
        update new OrderProduct__c(Id = op1.Id, Case__c = null);
        Test.stopTest();

        Assert.areEqual(true, [SELECT Is_Order_Completed__c FROM Case WHERE Id = :c.Id].Is_Order_Completed__c,
            '다른 수주가 Case에 남아있으면 Is_Order_Completed__c 는 여전히 true 이어야 함');
    }


    // =========================================================================
    // 3. afterDelete — 수주 삭제 시 남은 수주 없으면 Case 플래그 해제
    // =========================================================================

    @isTest
    static void test_afterDelete_noOtherOrders_resetsFlag() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];
        OrderProduct__c op = buildOp(ordId, c.Id, null);
        insert op;

        Test.startTest();
        delete op;
        Test.stopTest();

        Case result = [SELECT Is_Order_Completed__c, Final_Charge_Yn__c FROM Case WHERE Id = :c.Id];
        Assert.areEqual(false, result.Is_Order_Completed__c,
            '수주 삭제 후 남은 수주 없으면 Is_Order_Completed__c 는 false 이어야 함');
        Assert.areEqual('N', result.Final_Charge_Yn__c,
            '수주 삭제 후 남은 수주 없으면 Final_Charge_Yn__c 는 N 이어야 함');
    }

    @isTest
    static void test_afterDelete_otherOrdersRemain_keepsFlagTrue() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        Case c = [SELECT Id FROM Case WHERE Subject = 'case_target' LIMIT 1];

        OrderProduct__c op1 = buildOp(ordId, c.Id, null);
        OrderProduct__c op2 = buildOp(ordId, c.Id, null);
        insert op1;
        insert op2;

        Test.startTest();
        delete op1;
        Test.stopTest();

        Assert.areEqual(true, [SELECT Is_Order_Completed__c FROM Case WHERE Id = :c.Id].Is_Order_Completed__c,
            '삭제 후 다른 수주가 Case에 남아있으면 Is_Order_Completed__c 는 여전히 true 이어야 함');
    }

    @isTest
    static void test_afterDelete_noCase_noError() {
        Id ordId = [SELECT Id FROM Order LIMIT 1].Id;
        OrderProduct__c op = buildOp(ordId, null, null);
        insert op;

        Test.startTest();
        Boolean threw = false;
        try {
            delete op;
        } catch (Exception e) {
            threw = true;
        }
        Test.stopTest();

        Assert.isFalse(threw, 'Case__c 없는 수주 삭제 시 오류가 발생하지 않아야 함');
    }
}