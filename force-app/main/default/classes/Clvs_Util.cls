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

/*****************************************
*파일명: Clvs_Util.cls
*작성자: GS
*생성일자: 2025-06-25
*파일설명: Clovis 개발 패키지 - Util Class 
*주요기능: Validation 체크, 날짜 형식 변환, 개체 및 필드 정보 조회, 사용자정의 알람전송
*****************************************/

/*
========================================================================

* 목록 (메서드별 기능 분류)

[P] 휴대전화/일반전화 유효성 검사
  - P01. isValidMobilePhonePattern(...)         - 휴대전화 번호 형식 검사 (A/B/C/D)
  - P02. isValidPhonePattern(...)               - 일반전화 번호 형식 검사 (A/B/C/D)
  - P03. getDigitCountFromText(...)             - 문자열에서 숫자 추출 후 자릿수 반환

[V] 정규식 유효성 검사
  - V01. isValidEmailPattern(...)               - 이메일 형식 유효성 검사
  - V02. isValidBusinessNumber(...)             - 사업자등록번호 형식 검사
  - V03. isValidResidentRegistrationNumber(...) - 주민등록번호 형식 검사

[F] 파일 검사
  - F01. isValidFileExtension(...)              - 파일 확장자 유효성 검사

[T] 문자열 및 숫자 검사
  - T01. isValidTextLength(...)                 - 문자열 최소/최대 길이 검사
  - T02. isValidIntegerLength(...)              - 숫자   최소/최대 길이 검사
  - T03. isValidNumberOnly(...)                 - 숫자만으로 구성된 문자열인지 검사
  - T04. isValidAlphabetOnly(...)               - 영어로만 구성되어 있는지 검사
  - T05. isValidAlphanumeric(...)               - 영숫자로만 구성되어 있는지 검사
  
[D] 날짜/시간 변환 및 파싱
  - D01. parseDatetimeFromString(...)           - ISO 8601 문자열 → Datetime
  - D02. parseDateFromString(...)               - 다양한 날짜 형식 → Date

[O] SObject 정보 조회
  - O01. getSObjectInfoMapByRecordId(...)       - 레코드 ID로 개체 정보 조회
  - O02. getRecordTypeLabelValueMap(...)        - 레코드타입 Label → API
  - O03. getPicklistLabelValueMap(...)          - Picklist Label → Value 매핑

[A] 알림 전송
  - A01. sendCustomNotification(...)            - 사용자 정의 알림 전송
  - A02. sendEmailAlert(...)                    - 이메일 알림 전송

========================================================================
*/

public with sharing class Clvs_Util {
    /**
     * @method     휴대전화 번호가 지정된 패턴 유형과 일치하는지 검사 (A, B, C, D 타입)
     * @signature  isValidMobilePhonePattern(String mobilePhoneNumber, String patternType)
     * @param      mobilePhoneNumber (필수) 사용자 입력 휴대전화 번호
     * @param      patternType       (필수) ['A', 'B', 'C', 'D'] 중 하나
     * @return     지정한 패턴 유형과 일치하면 true, 아니면 false
     *
     * 패턴 정의:
     *   - A: 010-1234-5678
     *   - B: 010)1234-5678
     *   - C: 010)12345678
     *   - D: 01012345678
     */
    public static Boolean isValidMobilePhonePattern(String mobilePhoneNumber, String patternType) {

        if (String.isBlank(mobilePhoneNumber) || String.isBlank(patternType)) return false;

        // 패턴 정의
        Map<String, String> patternMap = new Map<String, String>{
            'A' => '^01[016789]-\\d{4}-\\d{4}$', 
            'B' => '^01[016789]\\)\\d{4}-\\d{4}$', 
            'C' => '^01[016789]\\)\\d{8}$',      
            'D' => '^01[016789]\\d{8}$'    
        };

        String normalizedType = patternType.trim().toUpperCase();

        if (!patternMap.containsKey(normalizedType)) {
            return false;
        }

        String regex = patternMap.get(normalizedType);
        return Pattern.matches(regex, mobilePhoneNumber);

    }

    /**
     * @method    일반전화 번호가 지정된 패턴 유형과 일치하는지 검사 (A, B, C, D 타입)
     * @signature  isValidPhonePattern(String phoneNumber, String patternType)
     * @param      phoneNumber  (필수) 검사할 전화번호 문자열 
     * @param      patternType  (필수) ['A', 'B', 'C', 'D'] 중 하나
     * @return     해당 패턴과 일치하고 숫자 길이가 적절하면 true, 아니면 false
     * 
     * 패턴 정의
     * - A : 02-123-4567 or 031-123-4567
     * - B : 02)123-4567 or 031)123-4567
     * - C : (02)123-4567 or (031)123-4567
     * - D : 021234567 or 0331234567
     */
    public static Boolean isValidPhonePattern(String phoneNumber, String patternType) {

        if (String.isBlank(phoneNumber) || String.isBlank(patternType)) return false;

        Map<String, String> patternMap = new Map<String, String>{
            'A' => '^0\\d{1,2}-\\d{3}-\\d{4}$',
            'B' => '^0\\d{1,2}\\)\\d{3}-\\d{4}$',
            'C' => '^\\(0\\d{1,2}\\)\\d{3}-\\d{4}$',
            'D' => '^0\\d{1,2}\\d{3}\\d{4}$'
        };

        String normalizedType = patternType.trim().toUpperCase();
        if (!patternMap.containsKey(normalizedType)) return false;

        String regex = patternMap.get(normalizedType);
        Boolean patternMatch = Pattern.matches(regex, phoneNumber);
        if (!patternMatch) return false;

        // 숫자만 남기고 길이와 시작번호 검사
        String onlyDigits = phoneNumber.replaceAll('\\D', '');
        return onlyDigits.length() >= 9 && onlyDigits.length() <= 11 && onlyDigits.startsWith('0');

    }

    /**
     * @method     문자열에서 숫자만 추출하여 자릿수 반환
     * @signature  getDigitCountFromText(String checkText)
     * @param      checkText  (필수) 검사할 문자열 (예: "(010)1234-5678", "02-123-4567")
     * @return     숫자로 이루어진 자릿수 (예: "01012345678" → 11), 유효하지 않거나 빈 값이면 0 반환
     */
    public static Integer getDigitCountFromText(String checkText) {

        if (String.isBlank(checkText)) return 0;

        String onlyDigits = checkText.replaceAll('\\D', '');
        return onlyDigits.length();

    }

    /**
     * @method    이메일 정규식 검사
     * @signature isValidEmailPattern(String email)
     * @param     email (필수) 검사할 이메일 문자열
     * @return    이메일 형식이 유효하면 True, 그렇지 않으면 False
     * 
     * 유효 조건:
     *      - [로컬 부분]@[도메인 부분] 형식
     *      - 로컬 부분:
     *          - 영문 대소문자, 숫자
     *          - 특수문자는 점(.), 밑줄(_), 하이픈(-)만 허용
     *          - 점(.)은 연속 불가, 처음/끝 위치 불가
     *      - 도메인 부분:
     *          - 영문 대소문자, 숫자, 하이픈(-) 허용
     *          - 반드시 문자/숫자로 시작
     *
     * 예시:
     *     - "user.name@example.com"        : true
     *     - "user_name@example-domain.com" : true
     *     - "user..name@example.com"       : false (연속된 점)
     *     - ".username@example.com"        : false (점으로 시작)
     *     - "username@-domain.com"         : false (하이픈 시작 도메인)
     */
    public static Boolean isValidEmailPattern(String email) {

        if (String.isBlank(email)) {
            return false;
        }

        String regexPattern = '^[a-zA-Z0-9]+([._-]?[a-zA-Z0-9]+)*@[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\\.[a-zA-Z]{2,})+$';
        return Pattern.matches(regexPattern, email);

    }

     /**
     * @method    허용된 파일 확장자명 검사
     * @signature isValidFileExtension(String fileName, List<String> allowedExtensions)
     * @param     fileName          (필수) 검사할 파일 이름 (예: example.jpg)
     * @param     allowedExtensions (필수) 허용 확장자 목록 (예: new List<String>{'jpg', 'png'})
     * @return    파일 확장자가 지정된 형식(.확장자)이고 영문자이며 허용된 확장자이면 True, 그렇지않으면 False
     */
    public static Boolean isValidFileExtension(String fileName, List<String> allowedExtensions) {

        if (String.isBlank(fileName)) return false;

        // 확장자 추출
        List<String> parts = fileName.toLowerCase().split('\\.');
        if (parts.size() < 2) return false;
        String extension = parts[parts.size() - 1];

        // 영문자 확장자인지 검사
        if (!Pattern.matches('^[a-zA-Z]+$', extension)) return false;

        // 허용된 확장자인지 검사
        for (String allowed : allowedExtensions) {
            if (extension == allowed.toLowerCase()) {
                return true;
            }
        }

        return false;

    }


    /**
     * @method    사업자등록번호 형식 검사
     * @signature isValidBusinessNumber(String businessNumber)
     * @param     businessNumber (필수) 사업자 등록번호 문자열
     * @return    사업자등록번호 형식(###-##-#####) 유효하면 True, 그렇지않으면 False
     */
    public static Boolean isValidBusinessNumber(String businessNumber) {

        if (String.isBlank(businessNumber)) return false;
        return Pattern.matches('^\\d{3}-\\d{2}-\\d{5}$', businessNumber);

    }

    /**
     * @method    주민등록번호 형식 검사
     * @signature isValidResidentRegistrationNumber(String RRN)
     * @param     RRN (필수) 주민등록번호 문자열
     * @return    주민등록번호 형식(######-#######) 유효하면 True, 그렇지않으면 False
     */
    public static Boolean isValidResidentRegistrationNumber(String RRN) {

        if (String.isBlank(RRN)) return false;
        return Pattern.matches('^\\d{6}-\\d{7}$', RRN);

    }

    /**
     * @method       문자열(String) 최소/최대 길이 검사
     * @signature    isValidTextLength(String checkText, Integer minLength, Integer maxLength)
     * @param        checkText (필수) 검사대상 문자열
     * @param        minLength (선택) 최소 문자 수 
     * @param        maxLength (선택) 최대 문자 수 
     * @return       문자열의 길이가 최소/최대 기준 유효하면 true, 그렇지않으면 false
     * 
     * 예시:
     *    - minLength=3,    maxLength=null => checkText가 3자리 이상인지 검사
     *    - minLength=null, maxLength=5    => checkText가 5자리 이하인지 검사
     *    - minLength=null, maxLength=null => 검사 조건 없으므로 false 반환
     */
    public static Boolean isValidTextLength(String checkText, Integer minLength, Integer maxLength) {

        if (checkText == null) return false;

        if (minLength != null && maxLength != null && minLength >= maxLength) return false;
    
        String lengthPart = '';
        if (minLength != null && maxLength != null) {
            lengthPart = '{' + minLength + ',' + maxLength + '}';
        } else if (minLength != null) {
            lengthPart = '{' + minLength + ',}';
        } else if (maxLength != null) {
            lengthPart = '{0,' + maxLength + '}';
        } else {
            return false; 
        }
    
        // 한글, 영문, 숫자 조합만 허용
        String regex = '^[가-힣a-zA-Z0-9]' + lengthPart + '$';
        return Pattern.matches(regex, checkText);

    }

    /**
     * @method    숫자(Integer) 길이 검사
     * @signature isValidIntegerLength(Integer checkNum, Integer minLength, Integer maxLength)
     * @param     checkNum      (필수) 검사대상 숫자
     * @param     minLength     (선택) 최소 자릿 수 
     * @param     maxLength     (선택) 최대 자릿 수 
     * @return    숫자의 길이가 최소/최대 기준 유효하면 true, 그렇지않으면 false
     */
    public static Boolean isValidIntegerLength(Integer checkNum, Integer minLength, Integer maxLength) {

        if (checkNum == null) return false;
        return isValidTextLength(String.valueOf(checkNum), minLength, maxLength);

    }

    /**
     * @method    숫자 문자열 정규식 검사
     * @signature isValidNumberOnly(String checkText)
     * @param     checkText (필수) 검사할 문자열
     * @return    공백 제거 후 전체가 숫자로만 구성되어 있으면 true, 그렇지않으면 false
     *
     * 예시:
     *     - "123456"     → true
     *     - "  123  "    → true
     *     - "12a34"      → false
     *     - "12.34"      → false
     *     - ""           → false
     */
    public static Boolean isValidNumberOnly(String checkText) {

        if (String.isBlank(checkText)) {
            return false;
        }

        String trimmed = checkText.replaceAll('\\s+', '');
        return Pattern.matches('^\\d+$', trimmed);

    }

    /**
     * @method    영문 알파벳 문자로만 구성되어 있는지 검사
     * @signature  isValidAlphabetOnly(String value)
     * @param      checkText (필수) 입력 문자열
     * @return     영문자만 존재하면 true, 아니면 false
     */
    public static Boolean isValidAlphabetOnly(String checkText) {

        if (String.isBlank(checkText)) return false;
        return Pattern.matches('^[a-zA-Z]+$', checkText.trim());

    }

    /**
     * @method    영문자 또는 숫자로만 이루어져 있는지 검사
     * @signature  isValidAlphanumeric(String value)
     * @param      checkText (필수) 입력 문자열
     * @return     영숫자 조합이면 true, 아니면 false
     */
    public static Boolean isValidAlphanumeric(String checkText) {

        if (String.isBlank(checkText)) return false;
        return Pattern.matches('^[a-zA-Z0-9]+$', checkText.trim());

    }

    /**
     * @method       ISO 8601 포맷의 문자열을 Datetime으로 변환
     * @signature    parseDatetimeFromString(String dateTimeValue)
     * @param        dateTimeValue (필수) ISO 8601 형식 문자열 (예: 2025-06-24T19:00:00.000Z)
     * @return       Datetime 값, 변환 실패 시 null
     */
    public static Datetime parseDatetimeFromString(String dateTimeValue) {

        if (String.isBlank(dateTimeValue)) return null;

        try {
            String cleaned = dateTimeValue.replace('T', ' ').replace('Z', ''); // T → 공백, Z → 제거
            return Datetime.valueOfGmt(cleaned);
        } catch (Exception e) {
            return null;
        }

    }

    /**
     * @method      다양한 형식의 문자열을 Date로 변환
     * @signature   parseDateFromString(String dateValue)
     * @param       dateValue   (필수) 날짜 문자열 (예: 2025-07-12, 7/12/2025)
     * @return      Date 값, 변환 실패 시 null
     */
    public static Date parseDateFromString(String dateValue) {

        if (String.isBlank(dateValue)) return null;

        // 지원 포맷 리스트
        List<String> formats = new List<String>{
            'yyyy-MM-dd',
            'MM/dd/yyyy',
            'dd/MM/yyyy',
            'yyyyMMdd',
            'MM-dd-yyyy'
        };

        for (String fmt : formats) {
            Date parsed = tryParseDate(dateValue, fmt);
            if (parsed != null) return parsed;
        }

        return null;

    }

    private static Date tryParseDate(String input, String format) {

        try {

            if (format == 'yyyy-MM-dd') {
                return Date.valueOf(input);
            }

            List<String> parts;
            Integer year, month, day;

            if (format == 'MM/dd/yyyy' || format == 'dd/MM/yyyy') {
                parts = input.split('/');
                if (parts.size() != 3) return null;

                if (format == 'MM/dd/yyyy') {
                    month = Integer.valueOf(parts[0]);
                    day = Integer.valueOf(parts[1]);
                    year = Integer.valueOf(parts[2]);
                } else {
                    day = Integer.valueOf(parts[0]);
                    month = Integer.valueOf(parts[1]);
                    year = Integer.valueOf(parts[2]);
                }

            } else if (format == 'MM-dd-yyyy') {

                parts = input.split('-');
                if (parts.size() != 3) return null;

                month = Integer.valueOf(parts[0]);
                day = Integer.valueOf(parts[1]);
                year = Integer.valueOf(parts[2]);

            } else if (format == 'yyyyMMdd') {

                if (input.length() != 8) return null;
                year = Integer.valueOf(input.substring(0, 4));
                month = Integer.valueOf(input.substring(4, 6));
                day = Integer.valueOf(input.substring(6, 8));

            } else {
                return null;
            }

            return Date.newInstance(year, month, day);

        } catch (Exception e) {
            return null;
        }

    }

    /**
     * @method      레코드 ID로 Object 정보 조회 
     * @signature   getSObjectInfoMapByRecordId(String recordId)
     * @param       recordId  (필수) Salesforce 레코드 ID
     * @return      Map<String, Object> 형태의 SObject 정보, 조회 실패 시 null
     */
    public static Map<String, Object> getSObjectInfoMapByRecordId(String recordId) {

        if (String.isBlank(recordId) || recordId.length() < 3) return null;

        String prefix = recordId.substring(0, 3);
        Map<String, Schema.SObjectType> globalDescribe = Schema.getGlobalDescribe();

        for (Schema.SObjectType sObjType : globalDescribe.values()) {
            Schema.DescribeSObjectResult describe = sObjType.getDescribe();
            if (describe.getKeyPrefix() == prefix) {
                Map<String, Object> info = new Map<String, Object>{
                    'apiName'      => describe.getName(),
                    'label'        => describe.getLabel(),
                    'labelPlural'  => describe.getLabelPlural(),
                    'keyPrefix'    => describe.getKeyPrefix(),
                    'isCustom'     => describe.isCustom(),
                    'isQueryable'  => describe.isQueryable(),
                    'isCreateable' => describe.isCreateable(),
                    'isUpdateable' => describe.isUpdateable(),
                    'isDeletable'  => describe.isDeletable(),
                    'isSearchable' => describe.isSearchable()
                };
                return info;
            }
        }

        return null;

    }

    /**
     * @method    개체의 레코드유형 정보 가져오기 Map<Label, Api>
     * @signature getRecordTypeLabelValueMap(String objectApiName)
     * @param     objectApiName  (필수) 조회 대상 SObject의 API 이름 (예: Account, Contact)
     * @return    Map<String, String> 형태의 레코드타입 정보 (Label, DeveloperName), 실패 시 null
     */
    public static Map<String, String> getRecordTypeLabelValueMap(String objectApiName) {

        if (String.isBlank(objectApiName)) return null;
        
        Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(objectApiName);
        if (sObjectType == null) return null;
        
        Map<String, String> result = new Map<String, String>();
        Schema.DescribeSObjectResult objDescribe = sObjectType.getDescribe();
        for (Schema.RecordTypeInfo rtInfo : objDescribe.getRecordTypeInfos()) {
            result.put(rtInfo.getDeveloperName(), rtInfo.getRecordTypeId());
        }

        return result.size() > 0 ? result : null;

    }

    /**
     * @method     선택목록 Option 값 가져오기
     * @signature  getPicklistLabelValueMap(String objectApiName, String fieldApiName)   
     * @param      objectApiName  (필수) 대상 SObject API 이름 (예: Account, Contact)
     * @param      fieldApiName   (필수) Picklist 필드의 API 이름 (예: Industry, Type)
     * @return     Map<String, String> 형태의 Picklist 값 (Label, API Value), 오류 시 빈 Map
     */
    public static Map<String, String> getPicklistLabelValueMap(String objectApiName, String fieldApiName) {

        if (String.isBlank(objectApiName) || String.isBlank(fieldApiName)) return null;
        
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectApiName);
        if (objType == null) return null;

        Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
        Schema.DescribeFieldResult fieldDescribe = objDescribe.fields.getMap().get(fieldApiName).getDescribe();
        
        Map<String, String> result = new Map<String, String>();
        // Picklist 타입 필드인지 확인
        if (fieldDescribe.getType() == Schema.DisplayType.Picklist||
                fieldDescribe.getType() == Schema.DisplayType.MultiPicklist) {
            for (Schema.PicklistEntry entry : fieldDescribe.getPicklistValues()) {
                if (entry.isActive()) {
                    result.put(entry.getLabel(), entry.getValue());
                }
            }
        }

        return result.size() > 0 ? result : null;

    }

    /** 2025-10-22 추가 
     * 기존 라벨, 값 Map 형태를 값, 라벨 형태의 Map으로 반환
     * @method     선택목록 Option 값 가져오기
     * @signature  getPicklistLabelValueMap(String objectApiName, String fieldApiName)   
     * @param      objectApiName  (필수) 대상 SObject API 이름 (예: Account, Contact)
     * @param      fieldApiName   (필수) Picklist 필드의 API 이름 (예: Industry, Type)
     * @return     Map<String, String> 형태의 Picklist 값 (API Value, Label), 오류 시 빈 Map
     */
    public static Map<String, String> getPicklistValueLabelMap(String objectApiName, String fieldApiName) {

        if (String.isBlank(objectApiName) || String.isBlank(fieldApiName)) return null;
        
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectApiName);
        if (objType == null) return null;

        Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
        Schema.DescribeFieldResult fieldDescribe = objDescribe.fields.getMap().get(fieldApiName).getDescribe();
        
        Map<String, String> result = new Map<String, String>();
        // Picklist 타입 필드인지 확인
        if (fieldDescribe.getType() == Schema.DisplayType.Picklist||
                fieldDescribe.getType() == Schema.DisplayType.MultiPicklist) {
            for (Schema.PicklistEntry entry : fieldDescribe.getPicklistValues()) {
                if (entry.isActive()) {
                    result.put(entry.getValue(), entry.getLabel());
                }
            }
        }

        return result.size() > 0 ? result : null;

    }

    /**
     * @method     사용자 정의 알림 전송 
     * @signature  sendCustomNotification(String alertApiName, Set<String> recipientIds, String targetId, String title, String body)
     * @param      alertApiName   (필수) 알림 유형 alertApiName (예: 'Custom_Notification')
     * @param      recipientIds   (필수) 수신 대상 ID 리스트 (Set<UserId 등>)
     * @param      targetId       (선택) 클릭 시 이동할 레코드 ID
     * @param      title          (선택) 알림 제목
     * @param      body           (선택) 알림 본문 메시지
     * @return     알림 전송 성공 시 true, 실패 시 false
     */
    /* public static Boolean sendCustomNotification(String alertApiName, Set<String> recipientIds, String targetId, String title, String body) {
        
        if (String.isBlank(alertApiName) || recipientIds == null || recipientIds.isEmpty()) {
            System.debug('필수 입력 누락 - alertApiName 또는 대상자');
            return false;
        }
        try {

            // 알림 유형 조회
            CustomNotificationType notificationType = [
                                                        SELECT Id
                                                        FROM CustomNotificationType
                                                        WHERE DeveloperName = :alertApiName
                                                        LIMIT 1
                                                    ];

            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setNotificationTypeId(notificationType.Id);
            notification.setTitle(String.isNotBlank(title) ? title : '알림');
            notification.setBody(String.isNotBlank(body) ? body : '새로운 알림이 도착했습니다.');
            notification.setTargetId(String.isNotBlank(targetId) ? targetId : '');

            notification.send(recipientIds);
            System.debug('알림 전송 성공');
            return true;

        } catch (Exception e) {

            System.debug('알림 전송 실패: ' + e.getMessage());
            return false;

        }

    } */

    /**
     * @method     이메일 알림 전송
     * @signature  sendEmailAlert(List<String> toEmails, String subject, String htmlBody)
     * @param      toEmails     (필수) 수신자 이메일 주소 리스트
     * @param      subject      (필수) 이메일 제목
     * @param      htmlBody     (필수) 이메일 본문 (HTML 형식)
     * @return     Boolean      이메일 전송 성공 시 true, 실패 시 false
     */
    public static Boolean sendEmailAlert(List<String> toEmails, String subject, String htmlBody) {
        
        if (toEmails == null || toEmails.isEmpty() || String.isBlank(subject) || String.isBlank(htmlBody)) {
            System.debug('필수 정보 누락 - 수신자/제목/본문 확인');
            return false;
        }

        try {

            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(toEmails);
            email.setSubject(subject);
            email.setHtmlBody(htmlBody);

            Messaging.sendEmail(new Messaging.Email[] { email });
            System.debug('이메일 전송 성공');
            return true;

        } catch (Exception e) {
            System.debug('이메일 전송 실패: ' + e.getMessage());
            return false;
        }

    }


    /**
    * @method     사용자 정의 알림 유형 가져오기
    * @signature  getCustomNotificationTypeUsingDeveloperName(String alertApiName)
    * @param      String alertApiName   (필수) 알림 유형 DeveloperName
    */
    public static String getCustomNotificationTypeIdUsingDeveloperName(String alertApiName){
        CustomNotificationType notificationType = [
                                                            SELECT Id
                                                            FROM CustomNotificationType
                                                            WHERE DeveloperName = :alertApiName
                                                            LIMIT 1
                                                        ];

                                                        return notificationType.Id;
    }

    /**
     * @method     사용자 정의 알림 전송 
     * @signature  sendCustomNotification(CustomNotificationType notificationType, Set<String> recipientIds, String targetId, String title, String body)
     * @param      notificationType   (필수) 알림 유형 Type
     * @param      recipientIds   (필수) 수신 대상 ID 리스트 (Set<UserId 등>)
     * @param      targetId       (선택) 클릭 시 이동할 레코드 ID
     * @param      title          (선택) 알림 제목
     * @param      body           (선택) 알림 본문 메시지
     * @return     알림 전송 성공 시 true, 실패 시 false
     */
    public static Boolean sendCustomNotification(String notificationTypeId, Set<String> recipientIds, String targetId, String title, String body) {
        
        if (String.isBlank(notificationTypeId) || recipientIds == null || recipientIds.isEmpty()) {
            System.debug('필수 입력 누락 - notificationTypeId 또는 대상자');
            return false;
        }
        try {

            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setNotificationTypeId(notificationTypeId);
            notification.setTitle(String.isNotBlank(title) ? title : '알림');
            notification.setBody(String.isNotBlank(body) ? body : '새로운 알림이 도착했습니다.');
            notification.setTargetId(String.isNotBlank(targetId) ? targetId : '');

            notification.send(recipientIds);
            System.debug('알림 전송 성공');
            return true;

        } catch (Exception e) {

            System.debug('알림 전송 실패: ' + e.getMessage());
            return false;

        }

    }

    /* 
        2025-11-27 추가
    */
    public static String formatPhoneNumber(String phoneNumber) {        
        // 1. 전화번호에서 숫자만 추출합니다.        
        String digits = phoneNumber.replaceAll('\\D', '');         
        // 2. 추출한 숫자의 길이에 따라 조건 분기 처리        
        if (digits.length() == 10) {            
        // 10자리 전화번호의 경우            
        // 예) 서울지역번호인 경우 '02-1234-5678'            
            if (digits.startsWith('02')) {                
                return digits.replaceFirst('(\\d{2})(\\d{4})(\\d{4})', '$1-$2-$3');            
            } else { 
            // 기타 지역의 경우 '031-123-4567' 형태 (지역번호 3자리, 나머지 3-4 자리)
                return digits.replaceFirst('(\\d{3})(\\d{3})(\\d{4})', '$1-$2-$3');         
            }        
        } else if (digits.length() == 11) {            
            // 11자리 전화번호의 경우 '010-1234-5678'            
            return digits.replaceFirst('(\\d{3})(\\d{4})(\\d{4})', '$1-$2-$3');       
            }       
            // 위 조건에 해당하지 않으면 원본 문자열 반환        
        return phoneNumber;    
    }


        
      public static Integer getStringByteSize(String str){

        Integer size = 0;
        String[] letters = str.split('');  // 한 글자씩 나누기

        for(Integer i = 0; i < letters.size(); i++){
            String s = letters[i];

            if(Blob.valueOf(s).size() >= 3){
                size += 2;  // 글자 Blob 사이즈가 3이상인 경우(한글), 2byte로 
            } else {
                size += 1;  // 글자 Blob 사이즈가 2이하인 경우(영어, 숫자 등), 1byte로
            }
        }
        
        System.debug('Letter size is : ' + size);
        return size;
    }

}