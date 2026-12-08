@isTest
private class Server_CaseRemark_Test {

    @testSetup
    static void setup() {
        // Setup 객체(User, PermissionSet 등)는 Non-Setup 객체와 같은 트랜잭션에서
        // DML 불가(MIXED_DML_OPERATION) → System.runAs로 트랜잭션 분리
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Profile p = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - API Only Integrations' LIMIT 1];
            User integUser = new User(
                FirstName = 'Integration',
                LastName = 'TestUser',
                Email = 'integ_caseremark_test@testclvs.co.kr',
                Username = 'integ_caseremark_test@testclvs.co.kr',
                EmailEncodingKey = 'ks_c_5601-1987',
                Alias = 'IntegU',
                TimeZoneSidKey = 'Asia/Seoul',
                LocaleSidKey = 'ko',
                LanguageLocaleKey = 'ko',
                ProfileId = p.Id,
                IsActive = true,
                Emp_No__c = 'INTEG_TEST'
            );
            insert integUser;

            PermissionSet ps = new PermissionSet(
                Name = 'CaseRemark_IntegTest',
                Label = 'CaseRemark Integration Test'
            );
            insert ps;

            insert new List<ObjectPermissions>{
                new ObjectPermissions(
                    ParentId = ps.Id,
                    SObjectType = 'Case_Remark__c',
                    PermissionsRead = true,
                    PermissionsCreate = true,
                    PermissionsEdit = true,
                    PermissionsDelete = true,
                    PermissionsViewAllRecords = true,
                    PermissionsModifyAllRecords = true
                )
            };

            insert new PermissionSetAssignment(
                AssigneeId = integUser.Id,
                PermissionSetId = ps.Id
            );
        }

        // Non-Setup 객체 DML은 runAs 블록 바깥에서 실행
        TestDataFactory.createAccountsAndContacts();
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Case c = new Case(
            AccountId = acc.Id,
            Subject = '[Test] Server_CaseRemark',
            Status = 'New',
            Origin = 'Email',
            Repair_Req_No__c = 'REQ-SVR-001',
            CurrencyIsoCode = 'KRW'
        );
        insert c;

        // with sharing 클래스에서 integUser가 Case를 조회할 수 있도록 소유자로 지정
        // (OWD Private 환경에서 소유자는 공유 규칙 없이도 자신의 레코드를 항상 볼 수 있음)
        User integUser = [SELECT Id FROM User WHERE Username = 'integ_caseremark_test@testclvs.co.kr' LIMIT 1];
        c.OwnerId = integUser.Id;
        update c;

        Case_Remark__c cr = new Case_Remark__c(
            Case__c = c.Id,
            CoCd__c = '1000',
            Div__c = 'S',
            Remark__c = 'Existing Remark'
        );
        insert cr;
    }

    private static User getIntegrationUser() {
        return [SELECT Id FROM User WHERE Username = 'integ_caseremark_test@testclvs.co.kr' LIMIT 1];
    }

    private static void setRestContext(String body) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/caseremark/update';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    // ─── 성공: 신규 Insert (RepairReqNo 없음) ──────────────────────────

    @isTest
    static void testInsertWithoutCase() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => '',
                'RepairReqNo' => '',
                'RemarkSeq' => 1,
                'RemarkDiv' => 'S',
                'Remark' => 'Insert Test Remark',
                'ERPIFFlag' => 'I'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual('Upsert processed', response.message);
            Assert.areEqual(1, response.results.size());
            Assert.areEqual(true, response.results[0].success);
            Assert.areEqual(1, response.successCount);
            Assert.areEqual(0, response.failureCount);
        }
    }

    // ─── 성공: Update (기존 Case_Remark Id 사용) ───────────────────────

    @isTest
    static void testUpdateExistingRecord() {
        Case_Remark__c cr = [SELECT Id FROM Case_Remark__c LIMIT 1];

        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => (String) cr.Id,
                'RepairReqNo' => 'REQ-SVR-001',
                'RemarkSeq' => 2,
                'RemarkDiv' => 'W',
                'Remark' => 'Updated Remark',
                'ERPIFFlag' => 'U'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(1, response.results.size());
            Assert.areEqual(true, response.results[0].success);
            Assert.areEqual('update', response.results[0].operation);
            Assert.areEqual('REQ-SVR-001', response.results[0].RepairReqNo);
        }
    }

    // ─── 성공: Delete ──────────────────────────────────────────────────

    @isTest
    static void testDeleteRecord() {
        Case_Remark__c cr = [SELECT Id FROM Case_Remark__c LIMIT 1];

        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => (String) cr.Id,
                'RepairReqNo' => 'REQ-SVR-001',
                'RemarkDiv' => 'S',
                'ERPIFFlag' => 'D'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(1, response.results.size());
            Assert.areEqual(true, response.results[0].success);
            Assert.areEqual('delete', response.results[0].operation);
        }

        Assert.areEqual(0, [SELECT COUNT() FROM Case_Remark__c WHERE Id = :cr.Id]);
    }

    // ─── Validation: CoCd 누락 ────────────────────────────────────────

    @isTest
    static void testValidationMissingCoCd() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '',
                'CRMRemarkId' => 'ERP-001',
                'RepairReqNo' => '',
                'RemarkDiv' => 'S'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(1, response.results.size());
            Assert.areEqual(false, response.results[0].success);
            Assert.isTrue(response.results[0].errors.contains('Required Field: CoCd is Not Null'));
            Assert.areEqual(0, response.successCount);
            Assert.areEqual(1, response.failureCount);
        }
    }

    // ─── CRMRemarkId 빈값: 서버에서 별도 검증 없이 신규 insert로 처리됨 ─────

    @isTest
    static void testValidationMissingCRMRemarkId() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => '',
                'RepairReqNo' => '',
                'RemarkDiv' => 'S'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(1, response.results.size());
            Assert.areEqual(true, response.results[0].success);
        }
    }

    // ─── Validation: RepairReqNo 존재하나 해당 Case 없음 ─────────────

    @isTest
    static void testValidationRepairReqNoNotFound() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => 'ERP-001',
                'RepairReqNo' => 'REQ-NOTEXIST',
                'RemarkDiv' => 'S'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(false, response.results[0].success);
            Assert.isTrue(response.results[0].errors.contains('Required Field: RepairReqNo is Not Null'));
        }
    }

    // ─── Validation: RemarkDiv 누락 ───────────────────────────────────

    @isTest
    static void testValidationMissingRemarkDiv() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => 'ERP-001',
                'RepairReqNo' => '',
                'RemarkDiv' => ''
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(false, response.results[0].success);
            Assert.isTrue(response.results[0].errors.contains('Required Field: RemarkDiv is Not Null'));
        }
    }

    // ─── 복합: 성공/실패 혼합 ─────────────────────────────────────────

    @isTest
    static void testMixedSuccessAndFailure() {
        Case_Remark__c cr = [SELECT Id FROM Case_Remark__c LIMIT 1];

        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => (String) cr.Id,
                'RepairReqNo' => 'REQ-SVR-001',
                'RemarkDiv' => 'S',
                'ERPIFFlag' => 'U'
            },
            new Map<String, Object>{
                'CoCd' => '',
                'CRMRemarkId' => 'ERP-002',
                'RepairReqNo' => '',
                'RemarkDiv' => 'S'
            }
        };

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(2, response.results.size());
            Assert.areEqual(1, response.successCount);
            Assert.areEqual(1, response.failureCount);
        }
    }

    // ─── 예외: 잘못된 JSON → 500 응답 ────────────────────────────────

    @isTest
    static void testInvalidJson() {
        System.runAs(getIntegrationUser()) {
            setRestContext('INVALID_JSON_BODY');

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(500, response.status);
            Assert.areEqual(500, RestContext.response.statusCode);
            Assert.isTrue(response.message.startsWith('Internal Server Error'));
            Assert.isNull(response.results);
        }
    }

    // ─── 빈 페이로드 ──────────────────────────────────────────────────

    @isTest
    static void testEmptyPayload() {
        System.runAs(getIntegrationUser()) {
            setRestContext('[]');

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(0, response.results.size());
            Assert.areEqual(0, response.successCount);
            Assert.areEqual(0, response.failureCount);
        }
    }

    // ─── 벌크: 200건 신규 Insert ──────────────────────────────────────

    @isTest
    static void testBulk200Inserts() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>();
        for (Integer i = 0; i < 200; i++) {
            payload.add(new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => '',
                'RepairReqNo' => '',
                'RemarkSeq' => i,
                'RemarkDiv' => 'S',
                'Remark' => 'Bulk Remark ' + i
            });
        }

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(200, response.results.size());
            Assert.areEqual(200, response.successCount);
            Assert.areEqual(0, response.failureCount);
        }
    }

    // ─── 벌크: 200건 Delete ───────────────────────────────────────────

    @isTest
    static void testBulk200Deletes() {
        Case c = [SELECT Id FROM Case LIMIT 1];
        List<Case_Remark__c> bulkRemarks = new List<Case_Remark__c>();
        for (Integer i = 0; i < 200; i++) {
            bulkRemarks.add(new Case_Remark__c(
                Case__c = c.Id,
                CoCd__c = '1000',
                Div__c = 'S',
                Remark__c = 'Bulk Delete ' + i
            ));
        }
        insert bulkRemarks;

        List<Map<String, Object>> payload = new List<Map<String, Object>>();
        for (Case_Remark__c cr : bulkRemarks) {
            payload.add(new Map<String, Object>{
                'CoCd' => '1000',
                'CRMRemarkId' => (String) cr.Id,
                'RepairReqNo' => 'REQ-SVR-001',
                'RemarkDiv' => 'S',
                'ERPIFFlag' => 'D'
            });
        }

        System.runAs(getIntegrationUser()) {
            setRestContext(JSON.serialize(payload));

            Test.startTest();
            Server_CaseRemark.ApiResponse response = Server_CaseRemark.doPost();
            Test.stopTest();

            Assert.areEqual(200, response.status);
            Assert.areEqual(200, response.results.size());
            Assert.areEqual(200, response.successCount);
            Assert.areEqual(0, response.failureCount);
        }
    }
}