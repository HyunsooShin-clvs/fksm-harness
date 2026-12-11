public with sharing class Ctr_QuotePdfAttachment {
  /**
   * 옵션을 포함하여 VF 페이지를 서버에서 렌더링해 PDF로 저장
   * @param quoteId 견적서 ID
   * @param option 제품상세 출력 옵션
   * @param itemNameOption 품목명 출력 옵션
   * @return ContentDocument ID
   */
  @AuraEnabled
  public static String renderAndSavePdf(
    String quoteId,
    String option,
    String itemNameOption
  ) {
    try {
      Quote quote = [SELECT Id, Name FROM Quote WHERE Id = :quoteId LIMIT 1];

      PageReference pdfPage = Page.MakeQuotePdf;
      pdfPage.getParameters().put('id', quoteId);
      if (option != null) {
        pdfPage.getParameters().put('option', option);
      }
      if (itemNameOption != null) {
        pdfPage.getParameters().put('productNameOption', itemNameOption);
      }

      // 서버 측에서 직접 렌더링하여 Blob 획득
      Blob pdfBlob;
      if (Test.IsRunningTest()) {
        pdfBlob = Blob.valueOf('UNIT.TEST');
      } else {
        pdfBlob = pdfPage.getContent();
      }

      if (pdfBlob == null || pdfBlob.size() == 0) {
        throw new AuraHandledException(
          'PDF 생성에 실패했습니다. PDF Blob이 비어있습니다.'
        );
      }

      // ContentVersion 생성/저장
      ContentVersion cv = new ContentVersion();
      cv.Title = quote.Name;
      cv.PathOnClient = quote.Name + '.pdf';
      cv.VersionData = pdfBlob;
      cv.IsMajorVersion = true;
      insert cv;

      // ContentDocument ID 조회
      ContentVersion insertedCv = [
        SELECT ContentDocumentId
        FROM ContentVersion
        WHERE Id = :cv.Id
      ];
      String contentDocumentId = insertedCv.ContentDocumentId;

      // PDF 생성 시 FileUpload__c 자동 생성 (고객제출자료) 및 ContentDocument 링크
      FileUpload__c fu = new FileUpload__c();
      fu.Parent_Record_Id__c = quoteId;
      fu.Object__c = 'Quote';
      fu.Type__c = '고객제출자료';
      fu.Name = quote.Name + '.pdf';
      insert fu;

      ContentDocumentLink cdlFu = new ContentDocumentLink();
      cdlFu.LinkedEntityId = fu.Id;
      cdlFu.ContentDocumentId = contentDocumentId;
      cdlFu.ShareType = 'V';
      cdlFu.Visibility = 'AllUsers';
      insert cdlFu;

      return contentDocumentId;
    } catch (Exception e) {
      throw new AuraHandledException(
        'PDF 생성 및 저장 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }

  /**
   * 견적서의 견적제품(QuoteLineItem) 개수 조회
   * @param quoteId 견적서 ID
   * @return 견적제품 개수
   */
  @AuraEnabled(cacheable=true)
  public static Integer getQuoteLineItemsCount(String quoteId) {
    try {
      List<QuoteLineItem> items = [
        SELECT Id
        FROM QuoteLineItem
        WHERE QuoteId = :quoteId
      ];
      return items.size();
    } catch (Exception e) {
      throw new AuraHandledException(
        '견적제품 개수 조회 중 오류가 발생했습니다: ' + e.getMessage()
      );
    }
  }
}
