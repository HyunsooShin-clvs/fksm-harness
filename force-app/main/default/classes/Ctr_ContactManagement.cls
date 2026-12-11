/**
 *
 */
public with sharing class Ctr_ContactManagement {
  /**
   * 새 연락처 생성
   * @param contactData 연락처 생성 데이터 (lastName, accountName, email, phone)
   * @return 생성된 연락처 ID
   */
  @AuraEnabled
  public static String createContact(Map<String, Object> contactData) {
    try {
      System.debug('createContact 실행');
      System.debug('연락처 데이터: ' + JSON.serializePretty(contactData));

      // 연락처 레코드 생성
      Contact newContact = new Contact();

      if (contactData.get('lastName') != null) {
        newContact.LastName = (String) contactData.get('lastName');
      }
      if (contactData.get('accountId') != null) {
        newContact.AccountId = (String) contactData.get('accountId');
      }

      if (contactData.get('englishName') != null) {
        newContact.Eng_Name__c = (String) contactData.get('englishName');
      }
      if (contactData.get('email') != null) {
        newContact.Email = (String) contactData.get('email');
      }
      if (contactData.get('phone') != null) {
        newContact.Phone = (String) contactData.get('phone');
      }

      // 연락처 생성
      insert newContact;
      System.debug('새 연락처 생성 완료: ' + newContact.Id);

      return newContact.Id;
    } catch (Exception e) {
      System.debug('연락처 생성 중 오류: ' + e.getMessage());
      System.debug('연락처 생성 중 오류: ' + e.getStackTraceString());
      throw new AuraHandledException(
        '연락처 생성 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
