/*
=======================================================================
 Copyright 2025. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

/**********************************************************************
 *파일명: Tri_ContentDocument
 *작성자: hsshin
 *생성일자: 2026-06-15
 *파일설명: ContentDocument 삭제 시 Case.MSDS__c 공개 링크 제거
 ***********************************************************************/

trigger Tri_ContentDocument on ContentDocument(before delete) {
  new TriggerHandler_ContentDocument().run();
}
