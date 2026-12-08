/**
 * CLVS Core — 업무 예외
 * 설치·갱신: /clvs-salesforce:core-setup
 *
 * 사용자에게 그대로 보여줄 업무 오류(검증 실패, 상태 불일치, 권한 없는 단계 진행 등)에 쓴다. 메시지는 Custom Label 로 만든다.
 *   throw new BusinessException(System.Label.Quote_AlreadySubmitted);
 * 프로젝트에서 구분이 필요하면 상속한다 (이름은 Exception 으로 끝나야 한다):
 *   public inherited sharing class QuoteException extends BusinessException {}
 * ControllerErrorHandler 는 BusinessException 메시지를 화면에 그대로 보여주고 로그를 남기지 않는다 (예상된 업무 오류).
 * 예상하지 못한 오류(연동 실패, NullPointer 등)는 BusinessException 으로 감싸지 말고 Logger 로 남긴다.
 */
public inherited sharing virtual class BusinessException extends Exception {
}
