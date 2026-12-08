/**
 * CLVS Core — LWC·Aura Controller 예외 변환
 * 설치·갱신: /clvs-salesforce:core-setup
 *
 * 사용
 *   @AuraEnabled
 *   public static void submit(Id quoteId) {
 *       try {
 *           QuoteService.submit(quoteId);
 *       } catch (Exception e) {
 *           throw ControllerErrorHandler.toAuraException('QuoteApprovalController.submit', e);
 *       }
 *   }
 *
 * 변환 규칙
 *   - AuraHandledException                          : 그대로 돌려준다
 *   - BusinessException (상속 포함)                  : 메시지를 그대로 보여준다. 로그 없음
 *   - Validation Rule 오류 (FIELD_CUSTOM_VALIDATION) : Validation Rule 메시지를 보여준다. 로그 없음
 *   - 권한 부족 (NoAccessException, INSUFFICIENT_ACCESS_*) : Core_NoAccess 문구. Logger.warn
 *   - 그 밖의 예외                                   : Core_UnexpectedError 문구만 보여주고(내부 정보 노출 방지) Logger.error
 * 화면에서는 c/ldsUtils 의 reduceErrors / showErrorToast 로 메시지를 꺼낸다.
 */
public inherited sharing class ControllerErrorHandler {
    private static final Set<StatusCode> ACCESS_CODES = new Set<StatusCode>{
        StatusCode.INSUFFICIENT_ACCESS_OR_READONLY,
        StatusCode.INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY
    };

    public static AuraHandledException toAuraException(String source, Exception e) {
        if (e instanceof AuraHandledException) {
            return (AuraHandledException) e;
        }
        String message;
        if (e instanceof BusinessException) {
            message = e.getMessage();
        } else if (e instanceof DmlException && isValidationError((DmlException) e)) {
            message = ((DmlException) e).getDmlMessage(0);
        } else if (e instanceof NoAccessException || (e instanceof DmlException && isAccessError((DmlException) e))) {
            Logger.warn(source, '권한 부족: ' + e.getTypeName() + ': ' + e.getMessage());
            message = System.Label.Core_NoAccess;
        } else {
            Logger.error(source, e);
            message = System.Label.Core_UnexpectedError;
        }
        AuraHandledException auraException = new AuraHandledException(message);
        auraException.setMessage(message); // Apex 에서 getMessage() 로도 같은 문구가 나오게 한다 (테스트·로그)
        return auraException;
    }

    private static Boolean isValidationError(DmlException e) {
        return e.getNumDml() > 0 && e.getDmlType(0) == StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION;
    }

    private static Boolean isAccessError(DmlException e) {
        return e.getNumDml() > 0 && ACCESS_CODES.contains(e.getDmlType(0));
    }
}
