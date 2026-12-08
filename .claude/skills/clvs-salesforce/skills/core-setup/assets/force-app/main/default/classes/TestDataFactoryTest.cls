/**
 * CLVS Core — TestDataFactory 점검 (설치 후 프로젝트 소유)
 * defaultsFitThisOrg 가 실패하면 이 Org 의 필수 필드·Validation Rule 에 맞게 TestDataFactory.DEFAULTS 를 고친다.
 */
@IsTest
private class TestDataFactoryTest {
    @IsTest
    static void buildsRecordsWithDefaultsAndUniqueNames() {
        List<Account> accounts = (List<Account>) TestDataFactory.buildList(Account.SObjectType, 3, null);
        Assert.areEqual(3, accounts.size());
        Assert.areEqual('Test Account 2', accounts[1].Name, '이름 필드에는 순번을 붙인다');
        Assert.isNull(accounts[0].Id, 'build 는 저장하지 않는다');

        Account single = (Account) TestDataFactory.build(Account.SObjectType, new Map<SObjectField, Object>{ Account.Name => '지정한 이름' });
        Assert.areEqual('지정한 이름', single.Name, 'overrides 가 기본값보다 우선한다');
    }

    @IsTest
    static void defaultsFitThisOrg() {
        List<Account> accounts = TestDataFactory.createAccounts(2);
        List<Contact> contacts = TestDataFactory.createContacts(accounts, 2);
        Opportunity opp = (Opportunity) TestDataFactory.create(
            Opportunity.SObjectType,
            new Map<SObjectField, Object>{ Opportunity.AccountId => accounts[0].Id }
        );
        Assert.isNotNull(accounts[1].Id);
        Assert.areEqual(4, contacts.size());
        Assert.isNotNull(contacts[3].Id);
        Assert.isNotNull(opp.Id);
    }

    @IsTest
    static void createsUserWithPermissionSet() {
        PermissionSet testPermissionSet = new PermissionSet(Name = 'ClvsCoreFactoryTest', Label = 'CLVS Core Factory Test');
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert testPermissionSet;
        }

        User testUser = TestDataFactory.createUser(null, new List<String>{ 'ClvsCoreFactoryTest' });

        Assert.isNotNull(testUser.Id);
        Assert.areEqual(1, [SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :testUser.Id AND PermissionSetId = :testPermissionSet.Id]);
    }

    @IsTest
    static void unknownPermissionSetIsReported() {
        try {
            TestDataFactory.assignPermissionSets(UserInfo.getUserId(), new List<String>{ 'NoSuchPermissionSet' });
            Assert.fail('없는 Permission Set 이면 예외가 나야 한다');
        } catch (IllegalArgumentException e) {
            Assert.isTrue(e.getMessage().contains('NoSuchPermissionSet'), e.getMessage());
        }
    }
}
