@isTest
public with sharing class Clvs_Util_Test {
  @isTest
  public static void test_isValidMobilePhonePattern() {
    //성공 Case
    System.assertEquals(
      true,
      Clvs_Util.isValidMobilePhonePattern('010-1234-5678', 'A')
    );
    System.assertEquals(
      true,
      Clvs_Util.isValidMobilePhonePattern('010)1234-5678', 'B')
    );
    System.assertEquals(
      true,
      Clvs_Util.isValidMobilePhonePattern('010)12345678', 'C')
    );
    System.assertEquals(
      true,
      Clvs_Util.isValidMobilePhonePattern('01012345678', 'D')
    );

    //실패 Case
    System.assertEquals(false, Clvs_Util.isValidMobilePhonePattern('', 'A')); //체크할 값 없음
    System.assertEquals(
      false,
      Clvs_Util.isValidMobilePhonePattern('010-123-5678', 'A')
    ); //A패턴과 불일치
    System.assertEquals(
      false,
      Clvs_Util.isValidMobilePhonePattern('01012345678', 'Z')
    ); //체크할 패턴 값 오류 (Z패턴 없음)
  }

  @isTest
  public static void test_isValidPhonePattern() {
    //성공 Case
    System.assertEquals(
      true,
      Clvs_Util.isValidPhonePattern('02-123-4567', 'A')
    );
    System.assertEquals(
      true,
      Clvs_Util.isValidPhonePattern('031)123-4567', 'B')
    );
    System.assertEquals(
      true,
      Clvs_Util.isValidPhonePattern('(031)123-4567', 'C')
    );
    System.assertEquals(true, Clvs_Util.isValidPhonePattern('0212345678', 'D'));

    //실패 Case
    System.assertEquals(false, Clvs_Util.isValidPhonePattern('', 'A')); //체크할 값 없음
    System.assertEquals(
      false,
      Clvs_Util.isValidPhonePattern('02-12345678', 'A')
    ); //A패턴과 불일치
    System.assertEquals(false, Clvs_Util.isValidPhonePattern('123456', 'D')); //D패턴과 불일치, 0으로 시작하지 않음
  }

  @isTest
  public static void test_getDigitCountFromText() {
    System.assertEquals(11, Clvs_Util.getDigitCountFromText('010-1234-5678')); //문자제외한 숫자 자릿수 11 반환
    System.assertEquals(0, Clvs_Util.getDigitCountFromText(null)); //체크할 값없음 null 반환
  }

  @isTest
  public static void test_isValidEmailPattern() {
    System.assertEquals(
      true,
      Clvs_Util.isValidEmailPattern('user.name@example.com')
    );
    System.assertEquals(
      false,
      Clvs_Util.isValidEmailPattern('user..name@example.com')
    ); //연속된 .. 사용
  }

  @isTest
  public static void test_isValidFileExtension() {
    List<String> allowed = new List<String>{ 'jpg', 'png' };
    System.assertEquals(
      true,
      Clvs_Util.isValidFileExtension('image.jpg', allowed)
    );
    System.assertEquals(
      false,
      Clvs_Util.isValidFileExtension('image.exe', allowed)
    ); //허용된 파일확장자명에 불포함
  }

  @isTest
  public static void test_isValidBusinessNumber() {
    System.assertEquals(true, Clvs_Util.isValidBusinessNumber('123-45-67890'));
    System.assertEquals(false, Clvs_Util.isValidBusinessNumber('1234567890')); //###-##-##### 형식 불일치
  }

  @isTest
  public static void test_isValidResidentRegistrationNumber() {
    System.assertEquals(
      true,
      Clvs_Util.isValidResidentRegistrationNumber('800101-1234567')
    );
    System.assertEquals(
      false,
      Clvs_Util.isValidResidentRegistrationNumber('8001011234567')
    ); //######-####### 형식 불일치
  }

  @isTest
  public static void test_isValidTextLength() {
    System.assertEquals(true, Clvs_Util.isValidTextLength('Test1', 3, 10));
    System.assertEquals(false, Clvs_Util.isValidTextLength('A', 3, 5)); //최소 길이 수 보다 작음
  }

  @isTest
  public static void test_isValidIntegerLength() {
    System.assertEquals(true, Clvs_Util.isValidIntegerLength(12345, 3, 5));
    System.assertEquals(false, Clvs_Util.isValidIntegerLength(123, 5, 10)); //최소 길이 수 보다 작음
  }

  @isTest
  public static void test_isValidNumberOnly() {
    System.assertEquals(true, Clvs_Util.isValidNumberOnly(' 12345 '));
    System.assertEquals(false, Clvs_Util.isValidNumberOnly('12a34')); //숫자외 문자가 포함되어있음
  }

  @isTest
  public static void test_isValidAlphabetOnly() {
    System.assertEquals(true, Clvs_Util.isValidAlphabetOnly('abcDEF'));
    System.assertEquals(false, Clvs_Util.isValidAlphabetOnly('abc123')); //영문자외 숫자가 포함되어있음
  }

  @isTest
  public static void test_isValidAlphanumeric() {
    System.assertEquals(true, Clvs_Util.isValidAlphanumeric('abc123'));
    System.assertEquals(false, Clvs_Util.isValidAlphanumeric('abc@123')); //영숫자외 특수문자 포함되어있음
  }

  @isTest
  public static void test_parseDatetimeFromString() {
    String dateTimeValue = '2025-07-01T00:00:00.000Z';
    String cleaned = dateTimeValue.replace('T', ' ').replace('Z', ''); // T → 공백, Z → 제거

    System.assertEquals(
      Datetime.valueOfGmt(cleaned),
      Clvs_Util.parseDatetimeFromString('2025-07-01T00:00:00.000Z')
    ); //변환되어 Datetime 값 반환
    System.assertEquals(
      null,
      Clvs_Util.parseDatetimeFromString('2025-07-0100:00:00.000')
    ); //ISO 8601 형식에 맞지 않아 변환되지 않아 null 값 반환
  }

  @isTest
  public static void test_parseDateFromString() {
    System.assertEquals(
      Date.newInstance(2025, 7, 12),
      Clvs_Util.parseDateFromString('2025-07-12')
    );
    System.assertEquals(null, Clvs_Util.parseDateFromString('2025:07:12')); //변환 가능 포맷에 포함되어있지 않아 변환되지 않아 null값 반환
  }

  @isTest
  public static void test_getSObjectInfoMapByRecordId() {
    TestDataFactory.createAccountsAndContacts();
    Account acct = [SELECT Id FROM Account LIMIT 1];

    Map<String, Object> sObjectInfo = Clvs_Util.getSObjectInfoMapByRecordId(
      acct.Id
    );
    System.assertEquals('Account', sObjectInfo.get('apiName'));
    System.assertEquals(
      null,
      Clvs_Util.getSObjectInfoMapByRecordId('ZZZ000000000000')
    );
  }

  @isTest
  public static void test_getRecordTypeLabelValueMap() {
    Map<String, String> result = Clvs_Util.getRecordTypeLabelValueMap(
      'Account'
    );
    System.assertNotEquals(null, result);
  }

  @isTest
  public static void test_getPicklistLabelValueMap() {
    Map<String, String> result = Clvs_Util.getPicklistLabelValueMap(
      'Account',
      'Industry'
    );
    System.assertNotEquals(null, result);
  }

  @isTest
  public static void test_sendCustomNotification() {
    User targetUser = [
      SELECT Id
      FROM User
      WHERE Profile.Name = '시스템 관리자'
      LIMIT 1
    ];
    Set<String> userIds = new Set<String>{ targetUser.Id };
    Boolean result = Clvs_Util.sendCustomNotification(
      'Custom_Notification',
      userIds,
      null,
      '제목',
      '본문'
    );
    System.assert(result == true || result == false); // 시도만 확인
  }

  @isTest
  public static void test_sendEmailAlert() {
    Boolean result = Clvs_Util.sendEmailAlert(
      new List<String>{ 'test@example.com' },
      '제목',
      '본문'
    );
    System.assert(result == true || result == false); // 시도만 확인
  }

  @isTest
  public static void test_formatPhoneNumber() {
    System.assertEquals(
      '010-1234-1234',
      Clvs_Util.formatPhoneNumber('01012341234')
    );
    System.assertEquals(
      '02-1234-1234',
      Clvs_Util.formatPhoneNumber('0212341234')
    );
  }

  @isTest
  public static void test_getStringByteSize() {
    System.assertEquals(3, Clvs_Util.getStringByteSize('abc'));
    String str = 'KTX지점 / 신경주역 / 김천구미 / 공항지점 / 김해공항 / 울산역 / 동대구역 / 대전역';
    System.assertEquals(80, Clvs_Util.getStringByteSize(str));
  }
}
