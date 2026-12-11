@isTest
private class Ctr_ContactManagement_Test {
  @TestSetup
  static void makeData() {
    TestDataFactory.createAccountsAndContacts();
  }
  // 1) 기존 Account를 사용하는 케이스
  @isTest
  static void testCreateContactWithExistingAccount() {
    // 기존 Account 준비
    Account acc = [SELECT Id, Name FROM Account LIMIT 1];

    Map<String, Object> contactData = new Map<String, Object>();
    contactData.put('lastName', 'PARK');
    contactData.put('accountId', acc.Id);
    contactData.put('englishName', 'HYOSHIN');
    contactData.put('email', 'test@test.com');
    contactData.put('phone', '010-0000-0000');

    Test.startTest();
    String contactId = Ctr_ContactManagement.createContact(contactData);
    Test.stopTest();
  }
}
