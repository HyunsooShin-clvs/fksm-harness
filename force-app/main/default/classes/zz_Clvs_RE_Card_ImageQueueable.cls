/*
=======================================================================
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀    
⠀⠀⠀⠀⠀⠀⠀⢀⢀⢀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⡐⡅⢆⢕⢕⢕⠄⠀⠀⠀⠀⠀⠀⡠⡰⠸⠰⠱⠀⢨⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀  ⠯⠂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠐⡜⡜⡬⡪⡲⠑⠁⣠⢖⡦⡀⠀⠀⢐⢜⠀⠀⠀⠀⠀⢸⠨⠀⢠⠒⠒⡢⣂⠀⢗⡄⠀⢰⠕⠀⣞⠄⢠⣪⠲⠱⠂⠀⠀⠀
⠀⠀⠀⡔⡄⠈⠈⠊⠈⢀⡠⣞⡵⣫⣞⠧⠀⠀⠨⡢⠀⠀⠀⠀⠀⢰⢑⠀⡇⡁⠀⠀⢎⠄⠘⣖⠠⣫⠂⠀⣗⠅⠀⠓⢦⡢⡀⠀⠀⠀
⠀⠀⠀⠸⡸⡹⣒⢆⢯⡺⣪⢗⡽⣕⠗⠃⠀⠀⠀⠑⠕⡄⡆⡔⠄⢨⠢⠀⠑⢆⢤⠸⠘⠀⠀⢱⡫⠆⠀⠀⡧⡃⢠⡢⣄⢼⠕⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

 Copyright 2024. Clovis all rights reserved. <developer@clvs.co.kr>
 무단 사용/배포/수정을 금지합니다.
=======================================================================
*/

//명함 앞,뒤 이미지 저장 후 명함 앞,뒤 필드 값으로 update
public with sharing class zz_Clvs_RE_Card_ImageQueueable implements Queueable, Database.AllowsCallouts {
  public String frontImgUrl;
  public String backImgUrl;
  public String imgType;
  public String cardName;
  public String cardRecordId;
  public String objType;

  public zz_Clvs_RE_Card_ImageQueueable(
    String frontImgUrl,
    String backImgUrl,
    String imgType,
    String cardName,
    String cardRecordId,
    String objType
  ) {
    this.frontImgUrl = frontImgUrl;
    this.backImgUrl = backImgUrl;
    this.imgType = imgType;
    this.cardName = cardName;
    this.cardRecordId = cardRecordId;
    this.objType = objType;
  }

  public void execute(QueueableContext context) {
    try {
      if (imgType == 'Front' && frontImgUrl != null) {
        // frontImgUrl 처리
        parseImageFile(frontImgUrl, cardName, 'Front', cardRecordId, objType);

        // front 작업이 완료된 후 back 작업을 호출
        if (backImgUrl != null) {
          System.enqueueJob(
            new zz_Clvs_RE_Card_ImageQueueable(
              null,
              backImgUrl,
              'Back',
              cardName,
              cardRecordId,
              objType
            )
          );
        }
      } else if (imgType == 'Back' && backImgUrl != null) {
        // backImgUrl 처리
        parseImageFile(backImgUrl, cardName, 'Back', cardRecordId, objType);
      }
    } catch (Exception e) {
      System.debug('Queueable 작업 중 오류 발생: ' + e.getMessage());
    }
  }

  public void parseImageFile(
    String imgUrl,
    String cardName,
    String cardType,
    String cardRecordId,
    String objType
  ) {
    Http http = new Http();
    HttpRequest request = new HttpRequest();
    request.setEndpoint(imgUrl);
    request.setMethod('GET');

    HttpResponse response = http.send(request);

    if (response.getStatusCode() == 200) {
      Blob imageBlob = response.getBodyAsBlob(); // 이미지 데이터를 Blob 형식으로 가져오기

      ContentVersion contentVersion = new ContentVersion();
      contentVersion.Title = cardName + '_' + cardType;
      contentVersion.PathOnClient = cardName + '_' + cardType + '.jpg';
      contentVersion.VersionData = imageBlob; // 이미지 데이터를 파일로 설정
      contentVersion.IsMajorVersion = true;

      insert contentVersion;

      //ContentDocumentId를 가져오기 위해 ContentVersion에서 쿼리
      ContentVersion insertedContentVersion = [
        SELECT ContentDocumentId
        FROM ContentVersion
        WHERE Id = :contentVersion.Id
        LIMIT 1
      ];

      //ContentDocumentLink 생성
      ContentDocumentLink contentDocLink = new ContentDocumentLink();
      contentDocLink.ContentDocumentId = insertedContentVersion.ContentDocumentId;
      contentDocLink.LinkedEntityId = cardRecordId;
      contentDocLink.ShareType = 'V';
      contentDocLink.Visibility = 'AllUsers';
      insert contentDocLink;

      // 파일 ID 가져오기
      String orgBaseUrl = URL.getOrgDomainUrl().toExternalForm();
      String fileURL =
        orgBaseUrl +
        '/sfc/servlet.shepherd/document/download/' +
        insertedContentVersion.ContentDocumentId;

      System.debug('저장된 이미지 파일 링크: ' + fileURL);

      String htmlParshingUrl =
        '<img src="' +
        fileURL +
        '" alt="Image" style="width:100%;"/>';
      if (objType == 'Contact') {
        Contact cardRecord = [
          SELECT Id, RE_CardFront__c, RE_CardBack__c
          FROM Contact
          WHERE Id = :cardRecordId
          LIMIT 1
        ];
        cardRecord.RE_CardFront__c = cardType == 'Front'
          ? htmlParshingUrl
          : cardRecord.RE_CardFront__c;
        cardRecord.RE_CardBack__c = cardType == 'Back'
          ? htmlParshingUrl
          : cardRecord.RE_CardBack__c;
        update cardRecord;
      } else if (objType == 'Lead') {
        Lead cardRecord = [
          SELECT Id, RE_CardFront__c, RE_CardBack__c
          FROM Lead
          WHERE Id = :cardRecordId
          LIMIT 1
        ];
        cardRecord.RE_CardFront__c = cardType == 'Front'
          ? htmlParshingUrl
          : cardRecord.RE_CardFront__c;
        cardRecord.RE_CardBack__c = cardType == 'Back'
          ? htmlParshingUrl
          : cardRecord.RE_CardBack__c;
        update cardRecord;
      }
    } else {
      System.debug(
        '이미지 다운로드 실패. 상태 코드: ' + response.getStatusCode()
      );
    }
  }
}
