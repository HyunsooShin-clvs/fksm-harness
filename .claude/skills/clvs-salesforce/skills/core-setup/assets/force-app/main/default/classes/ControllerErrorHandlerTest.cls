/**
 * CLVS Core — ControllerErrorHandler 테스트
 */
@IsTest
private class ControllerErrorHandlerTest {
    private class SampleException extends Exception {
    }

    @IsTest
    static void businessExceptionMessageIsShownWithoutLog() {
        AuraHandledException result = ControllerErrorHandler.toAuraException('Test.business', new BusinessException('이미 제출된 견적입니다.'));
        Assert.areEqual('이미 제출된 견적입니다.', result.getMessage());
        Assert.areEqual(0, Logger.publishCount, '예상된 업무 오류는 로그를 남기지 않는다');
    }

    @IsTest
    static void unexpectedExceptionIsLoggedAndHidden() {
        AuraHandledException result = ControllerErrorHandler.toAuraException('Test.unexpected', new SampleException('내부 구현 정보'));
        Assert.areEqual(System.Label.Core_UnexpectedError, result.getMessage(), '내부 메시지를 화면에 보이지 않는다');
        Assert.areEqual(1, Logger.publishCount, '예상하지 못한 오류는 Logger.error 로 남긴다');
    }

    @IsTest
    static void auraHandledExceptionPassesThrough() {
        AuraHandledException original = new AuraHandledException('원래 메시지');
        Assert.areEqual(original, ControllerErrorHandler.toAuraException('Test.aura', original));
        Assert.areEqual(0, Logger.publishCount);
    }

    @IsTest
    static void dmlErrorWithoutUserMessageIsLogged() {
        SystemLog__c invalid = new SystemLog__c(Level__c = 'NotALevel');
        try {
            // 제한 Picklist 에 없는 값으로 DmlException 을 만든다 (필드 권한과 무관하게 실행)
            insert as system invalid;
            Assert.fail('DmlException 이 나야 한다');
        } catch (DmlException e) {
            AuraHandledException result = ControllerErrorHandler.toAuraException('Test.dml', e);
            Assert.areEqual(System.Label.Core_UnexpectedError, result.getMessage());
            Assert.areEqual(1, Logger.publishCount);
        }
    }

    @IsTest
    static void noAccessExceptionShowsAccessMessage() {
        AuraHandledException result = ControllerErrorHandler.toAuraException('Test.access', new NoAccessException());
        Assert.areEqual(System.Label.Core_NoAccess, result.getMessage());
        Assert.areEqual(1, Logger.publishCount, '권한 부족은 Logger.warn 으로 남긴다');
    }
}
