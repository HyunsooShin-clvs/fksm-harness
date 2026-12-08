@isTest
private class Que_CaseRemarkErpSync_Test {
    
    @testSetup
    static void setup() {
        insert new FKSM_API_KEY__c(
            Name             = 'Default',
        endpoint__c      = 'https://mock-erp.test',
        client_id__c     = 'test_client_id',
        client_secret__c = 'test_client_secret'
            );
        
        insert new FKSM_ACCESS_TOKEN__c(
            Name             = 'Default',
        access_token__c  = 'test_access_token'
            );
        
        Profile p = [SELECT Id FROM Profile WHERE Name = '시스템 관리자' LIMIT 1];
        User sm = new User(
            FirstName           = 'Test',
        LastName            = 'SM',
        Email               = 'test_sm_que_remark@testclvs.co.kr',
        Username            = 'test_sm_que_remark@testclvs.co.kr',
        EmailEncodingKey    = 'ks_c_5601-1987',
        Alias               = 'smqrk',
        TimeZoneSidKey      = 'Asia/Seoul',
        LocaleSidKey        = 'ko',
        LanguageLocaleKey   = 'ko',
        ProfileId           = p.Id,
        Emp_No__c           = '99005',
        IsActive            = true,
        Department__c       = '150110'
            );
        insert sm;
        
        TestDataFactory.createAccountsAndContacts();
        List<Account> accs = [
            SELECT Id
            FROM Account
            ORDER BY CreatedDate ASC
            LIMIT 2
        ];
        
        Case c = new Case(
            AccountId           = accs.get(0).Id,
        Use_Cust__c         = accs.get(1).Id,
        SalesManager__c     = sm.Id,
        Item_Req__c         = sm.Id,
        Subject             = '[Test] Que Remark Erp Sync Case',
        Status              = 'New',
        Origin              = 'Email',
        Sale_Item_Group__c  = 'U',
        Item_Cd__c          = 'ITEM01',
        Equip_Item_No__c    = 'EQP01',
        Analysys_Dept_Cd2__c = '150400',
        Dept_Cd__c          = '150100',
        Due_Dt__c           = Date.today().addDays(30),
        Delivery_Dt__c      = Date.today().addDays(14),
        Toxidade_Yn__c      = 'N',
        Inventory_Yn__c     = 'N',
        Req_Type__c         = 'G',
        Use_Dt__c           = '1',
        Repair_Req_No__c    = 'REQ-TEST-001',
        Confirm__c          = true
            );
        insert c;
        
        // F_Repair_Req_No__c를 null로 두어 afterInsert/afterDelete 트리거 enqueue를 방지
        insert new List<Case_Remark__c>{
            new Case_Remark__c(
                Case__c      = c.Id,
            Remark__c    = 'Test remark content 1',
            Div__c       = 'S',
            In_Dept_Cd__c = '150100'
                ),
            new Case_Remark__c(
                Case__c      = c.Id,
            Remark__c    = 'Test remark content 2',
            Div__c       = 'S',
            In_Dept_Cd__c = '150100'
                )
        };
    }
    
    // ── Mocks ──────────────────────────────────────────────────────────────────
    
    // 요청 본문의 CRMRemarkId를 그대로 응답에 echo — 다중 remark 체이닝 테스트용
    private class MockSuccess implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            Map<String, Object> reqBody = (Map<String, Object>) JSON.deserializeUntyped(req.getBody());
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(
            JSON.serialize(new Map<String, Object>{
                'status'      => '200',
                'message'     => '연동 성공',
                'CRMRemarkId' => reqBody.get('CRMRemarkId'),
                'RepairReqNo' => 'REQ-TEST-001',
                'RemarkSeq'   => '1',
                'timestamp'   => '2025-01-01T00:00:00Z'
            })
            );
            return res;
        }
    }
    
    // 401 첫 응답 → Ctr_GetAccessToken 토큰 갱신 두 번째 응답 200
    private class Mock401 implements HttpCalloutMock {
        private Integer callCount = 0;
        public HttpResponse respond(HttpRequest req) {
            callCount++;
            HttpResponse res = new HttpResponse();
            if (callCount == 1) {
                res.setStatusCode(401);
                res.setBody(
                JSON.serialize(new Map<String, Object>{
                    'status'      => '401',
                    'message'     => 'Unauthorized',
                    'RepairReqNo' => 'REQ-TEST-001',
                    'RemarkSeq'   => '1',
                    'timestamp'   => '2025-01-01T00:00:00Z'
                })
                );
            } else {
                res.setStatusCode(200);
                res.setBody('{"access_token":"new_token"}');
            }
            return res;
        }
    }
    
    private class MockStatus implements HttpCalloutMock {
        private Integer code;
        MockStatus(Integer code) {
            this.code = code;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(
            JSON.serialize(new Map<String, Object>{
                'status'      => String.valueOf(code),
                'message'     => 'Error',
                'RepairReqNo' => 'REQ-TEST-001',
                'RemarkSeq'   => '1',
                'timestamp'   => '2025-01-01T00:00:00Z'
            })
            );
            return res;
        }
    }
    
    // ── 성공 케이스 ────────────────────────────────────────────────────────────
    
    // 3-인수 생성자 + 200 → syncStatus__c='연동 성공', RemarkSeq__c 업데이트
    @isTest
    static void testExecute_Success_SingleRemark() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        Test.setMock(HttpCalloutMock.class, new MockSuccess());
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'C'));
        Test.stopTest();
        
        Case_Remark__c updated = [
            SELECT syncStatus__c, RemarkSeq__c
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual('연동 성공', updated.syncStatus__c, '성공 시 syncStatus__c가 연동 성공이어야 합니다.');
        Assert.areEqual(1, Integer.valueOf(updated.RemarkSeq__c), '성공 시 RemarkSeq__c가 1이어야 합니다.');
    }
    
    // ── 재시도 케이스 ──────────────────────────────────────────────────────────
    
    // 5-인수 생성자 + 401 오류, retryCount=0(<MAX_RETRY) → 재시도 분기 진입하지만 테스트 컨텍스트라 재enqueue는 생략됨
    @isTest
    static void testExecute_Retryable_401() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        Test.setMock(HttpCalloutMock.class, new Mock401());
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'C', 0, false));
        Test.stopTest();
        
        Case_Remark__c updated = [
            SELECT syncStatus__c
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual('연동 실패', updated.syncStatus__c, '401 오류 시 syncStatus__c가 연동 실패여야 합니다.');
    }
    
    // 5-인수 생성자 + 401 오류, retryCount=MAX_RETRY → 재시도 분기 불충족
    @isTest
    static void testExecute_MaxRetry_401() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        Test.setMock(HttpCalloutMock.class, new Mock401());
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'C', 1, false));
        Test.stopTest();
        
        Case_Remark__c updated = [
            SELECT syncStatus__c
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual('연동 실패', updated.syncStatus__c, '최종 실패 시 syncStatus__c가 연동 실패여야 합니다.');
    }
    
    // 500 오류, retryCount=MAX_RETRY → 재시도 분기 불충족
    @isTest
    static void testExecute_MaxRetry_500() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        Test.setMock(HttpCalloutMock.class, new MockStatus(500));
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'C', 1, false));
        Test.stopTest();
        
        Case_Remark__c updated = [
            SELECT syncStatus__c
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual('연동 실패', updated.syncStatus__c, '최종 실패 시 syncStatus__c가 연동 실패여야 합니다.');
    }
    
    // ── Delete + isRestorable 케이스 ──────────────────────────────────────────
    
    // 4-인수 생성자(afterDelete용) + 삭제된 remark + isRestorable=true
    // → Mock 미설정으로 콜아웃 예외 발생(error) → 재시도 조건 불충족 → 복원 조건 충족 → undelete
    @isTest
    static void testExecute_Delete_Restorable() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        delete remark;
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'D', true));
        Test.stopTest();
        
        List<Case_Remark__c> restored = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual(1, restored.size(), 'isRestorable=true 시 레코드가 복원되어야 합니다.');
    }
    
    // flag='D' + isRestorable=true + 삭제되지 않은 remark → undelete 대상이 아니라 undeleteResults[0].isSuccess()가 false
    // → 복원 실패 Log__c 생성
    @isTest
    static void testExecute_Delete_Restorable_UndeleteFail() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'D', true));
        Test.stopTest();
        
        List<Log__c> failLogs = [
            SELECT Id
            FROM Log__c
            WHERE ClassName__c    = 'Que_CaseRemarkErpSync'
        ];
        Assert.areEqual(1, failLogs.size(), '삭제되지 않은 레코드에 대한 undelete 실패 시 Log__c가 생성되어야 합니다.');
    }
    
    // flag='D' + isRestorable=false → 복원하지 않음
    @isTest
    static void testExecute_Delete_NotRestorable() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        delete remark;
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'D', false));
        Test.stopTest();
        
        List<Case_Remark__c> restored = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual(0, restored.size(), 'isRestorable=false 시 레코드가 복원되면 안 됩니다.');
    }
    
    // ── 400 오류 (재시도 불필요, 비복원) ──────────────────────────────────────
    
    // 400 오류 → 재시도 조건 불충족, flag≠D → 아무 동작 없음
    @isTest
    static void testExecute_NonRetryable_400() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        Case_Remark__c remark = [
            SELECT Id
            FROM Case_Remark__c
            WHERE Case__c = :c.Id
            ORDER BY CreatedDate ASC
            LIMIT 1
        ];
        
        Test.setMock(HttpCalloutMock.class, new MockStatus(400));
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>{ remark.Id }, 'C'));
        Test.stopTest();
        
        Case_Remark__c updated = [
            SELECT syncStatus__c
            FROM Case_Remark__c
            WHERE Id = :remark.Id
        ];
        Assert.areEqual('연동 실패', updated.syncStatus__c, '400 오류 시 syncStatus__c가 연동 실패여야 합니다.');
    }
    
    // remarkIds가 빈 리스트인 경우 → 아무 콜아웃도 발생하지 않고 즉시 종료
    @isTest
    static void testExecute_EmptyRemarkIds_NoOp() {
        Case c = [
            SELECT Id
            FROM Case
            WHERE Subject = '[Test] Que Remark Erp Sync Case'
            LIMIT 1
            ];
        
        Test.startTest();
        System.enqueueJob(new Que_CaseRemarkErpSync(c.Id, new List<Id>(), 'C'));
        Test.stopTest();
        
        Assert.areEqual(0, Limits.getCallouts(), '빈 remarkIds일 때는 콜아웃이 발생하지 않아야 합니다.');
    }
}