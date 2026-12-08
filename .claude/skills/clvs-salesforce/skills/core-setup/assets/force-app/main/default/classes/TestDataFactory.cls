/**
 * CLVS Core — 테스트 데이터 생성 (프로젝트당 1개, 설치 후 프로젝트 소유)
 * 설치: /clvs-salesforce:core-setup — 이후 갱신 때 이 파일은 덮어쓰지 않는다.
 *
 * 설치 후 할 일: DEFAULTS 를 이 Org 의 필수 필드·Validation Rule·Record Type 에 맞게 고치고,
 * 자주 쓰는 객체는 createAccounts 처럼 형식이 있는 메서드를 추가한다. TestDataFactoryTest 가 통과하면 기본값이 맞는 것이다.
 *
 * 사용
 *   List<Account> accounts = TestDataFactory.createAccounts(200);                        // Bulk 시나리오
 *   Opportunity opp = (Opportunity) TestDataFactory.create(Opportunity.SObjectType,
 *       new Map<SObjectField, Object>{ Opportunity.AccountId => accounts[0].Id });
 *   User salesUser = TestDataFactory.createUser(null, new List<String>{ 'PSG_SalesRep' });  // 권한 시나리오
 *   System.runAs(salesUser) { ... }
 *
 * 테스트 데이터 준비는 권한 검증 대상이 아니므로 system mode 로 넣는다. 권한 동작은 System.runAs 안에서 검증한다.
 */
@IsTest
public class TestDataFactory {
    /**
     * createUser 의 기본 Profile 이름. null 이면 테스트 실행 사용자의 Profile 을 쓴다.
     * 표준 Profile 이름은 Org 언어마다 다르다 (예: 'Minimum Access - Salesforce' / '최소 액세스 - Salesforce'). 이 Org 의 이름으로 바꾼다.
     */
    public static String defaultProfileName;

    private static Integer userCounter = 0;

    /** 객체별 기본값 — 이 Org 의 필수 필드·Validation Rule 에 맞게 추가·수정한다 */
    private static final Map<SObjectType, Map<SObjectField, Object>> DEFAULTS = new Map<SObjectType, Map<SObjectField, Object>>{
        Account.SObjectType => new Map<SObjectField, Object>{ Account.Name => 'Test Account' },
        Contact.SObjectType => new Map<SObjectField, Object>{ Contact.LastName => 'Test Contact' },
        Opportunity.SObjectType => new Map<SObjectField, Object>{
            Opportunity.Name => 'Test Opportunity',
            Opportunity.StageName => firstActiveValue(Opportunity.StageName),
            Opportunity.CloseDate => Date.today().addDays(30)
        }
    };

    // ------------------------------------------------------------------ 범용

    /** 저장하지 않은 레코드 1건 (기본값 + overrides) */
    public static SObject build(SObjectType type, Map<SObjectField, Object> overrides) {
        return buildList(type, 1, overrides)[0];
    }

    /** 저장하지 않은 레코드 count 건. 이름 필드(Name 등)에는 ' 1', ' 2' … 를 붙여 구분한다 */
    public static List<SObject> buildList(SObjectType type, Integer count, Map<SObjectField, Object> overrides) {
        Map<SObjectField, Object> defaults = DEFAULTS.containsKey(type) ? DEFAULTS.get(type) : new Map<SObjectField, Object>();
        // List<SObject> 가 아니라 List<Account> 처럼 만들어야 호출부에서 (List<Account>) 로 바꿀 수 있다
        List<SObject> records = (List<SObject>) Type.forName('List<' + type.getDescribe(SObjectDescribeOptions.DEFERRED).getName() + '>').newInstance();
        for (Integer i = 0; i < count; i++) {
            SObject record = type.newSObject(null, true);
            for (SObjectField field : defaults.keySet()) {
                Object value = defaults.get(field);
                if (count > 1 && value instanceof String && field.getDescribe().isNameField()) {
                    value = (String) value + ' ' + (i + 1);
                }
                record.put(field, value);
            }
            if (overrides != null) {
                for (SObjectField field : overrides.keySet()) {
                    record.put(field, overrides.get(field));
                }
            }
            records.add(record);
        }
        return records;
    }

    public static SObject create(SObjectType type, Map<SObjectField, Object> overrides) {
        return createList(type, 1, overrides)[0];
    }

    public static List<SObject> createList(SObjectType type, Integer count, Map<SObjectField, Object> overrides) {
        List<SObject> records = buildList(type, count, overrides);
        insertRecords(records);
        return records;
    }

    // ------------------------------------------------------------------ 객체별 (프로젝트에서 추가)

    public static List<Account> createAccounts(Integer count) {
        return (List<Account>) createList(Account.SObjectType, count, null);
    }

    public static List<Contact> createContacts(List<Account> accounts, Integer perAccount) {
        List<Contact> contacts = new List<Contact>();
        for (Account parent : accounts) {
            contacts.addAll((List<Contact>) buildList(Contact.SObjectType, perAccount, new Map<SObjectField, Object>{ Contact.AccountId => parent.Id }));
        }
        insertRecords(contacts);
        return contacts;
    }

    // ------------------------------------------------------------------ 사용자·권한

    /** 저장하지 않은 사용자. profileName 이 null 이면 defaultProfileName, 그것도 없으면 실행 사용자 Profile */
    public static User buildUser(String profileName) {
        userCounter++;
        return new User(
            ProfileId = profileIdOf(profileName != null ? profileName : defaultProfileName),
            LastName = 'Test User ' + userCounter,
            Email = 'clvs.test.user@example.com',
            Username = UserInfo.getOrganizationId() + '.' + System.currentTimeMillis() + '.' + userCounter + '@clvs-test.example.com',
            Alias = 'tusr' + userCounter,
            TimeZoneSidKey = UserInfo.getTimeZone().getID(),
            LocaleSidKey = UserInfo.getLocale(),
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = UserInfo.getLanguage()
        );
    }

    /**
     * 사용자를 만들고 Permission Set / Permission Set Group 을 할당한다 (이름은 PermissionSet.Name 또는 PermissionSetGroup.DeveloperName).
     * User·PermissionSetAssignment 는 Setup 객체라 다른 테스트 데이터와 같은 컨텍스트에서 넣으면 MIXED_DML_OPERATION 이 나므로
     * 실행 사용자 System.runAs 로 분리한다.
     */
    public static User createUser(String profileName, List<String> permissionSetNames) {
        User newUser = buildUser(profileName);
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insertRecords(new List<User>{ newUser });
            assignPermissionSets(newUser.Id, permissionSetNames);
        }
        return newUser;
    }

    public static void assignPermissionSets(Id userId, List<String> names) {
        if (names == null || names.isEmpty()) {
            return;
        }
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        Set<String> found = new Set<String>();
        for (PermissionSet ps : [SELECT Id, Name FROM PermissionSet WHERE Name IN :names AND IsOwnedByProfile = FALSE]) {
            assignments.add(new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = ps.Id));
            found.add(ps.Name);
        }
        List<Id> groupIds = new List<Id>();
        for (PermissionSetGroup psg : [SELECT Id, DeveloperName FROM PermissionSetGroup WHERE DeveloperName IN :names]) {
            groupIds.add(psg.Id);
            assignments.add(new PermissionSetAssignment(AssigneeId = userId, PermissionSetGroupId = psg.Id));
            found.add(psg.DeveloperName);
        }
        Set<String> missing = new Set<String>(names);
        missing.removeAll(found);
        if (!missing.isEmpty()) {
            throw new IllegalArgumentException('Permission Set / Permission Set Group 을 찾을 수 없습니다: ' + String.join(new List<String>(missing), ', '));
        }
        if (!groupIds.isEmpty()) {
            // 테스트에서는 PSG 권한 집계를 직접 계산해야 할당한 권한이 반영된다
            Test.calculatePermissionSetGroup(groupIds);
        }
        insertRecords(assignments);
    }

    // ------------------------------------------------------------------ 내부

    private static void insertRecords(List<SObject> records) {
        // 테스트 데이터 준비는 권한 검증 대상이 아니므로 system mode 로 넣는다
        Database.insert(records, true, AccessLevel.SYSTEM_MODE);
    }

    private static Id profileIdOf(String profileName) {
        if (String.isBlank(profileName)) {
            return UserInfo.getProfileId();
        }
        List<Profile> profiles = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        if (profiles.isEmpty()) {
            throw new IllegalArgumentException('Profile 을 찾을 수 없습니다: ' + profileName + ' (Org 언어에 따라 표준 Profile 이름이 다르다)');
        }
        return profiles[0].Id;
    }

    private static String firstActiveValue(SObjectField field) {
        for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
            if (entry.isActive()) {
                return entry.getValue();
            }
        }
        return null;
    }
}
