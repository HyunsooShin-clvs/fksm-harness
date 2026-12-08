global with sharing class zz_Clvs_RE_Card_ImageBatch implements Database.Batchable<sObject>, Database.Stateful, Database.AllowsCallouts {

    private String query;
    private String CLVS_BATCH_ID;    

    public zz_Clvs_RE_Card_ImageBatch(String CLVS_BATCH_ID) {
        this.CLVS_BATCH_ID = CLVS_BATCH_ID;
        this.query = 'SELECT Id, LastName, RE_CardFront__c, RE_CardFront_Url__c, RE_CardBack__c, RE_CardBack_Url__c, RE_CLVS_Batch_Id__c FROM Contact WHERE RE_CLVS_Batch_Id__c = :CLVS_BATCH_ID AND RE_CardFront_Url__c != null';
    }

    global database.querylocator start(Database.BatchableContext BC) {
        System.debug('============== zz_Clvs_RE_Card_ImageBatch start =============  ');
        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<sObject> scope) {
        System.debug('============== zz_Clvs_RE_Card_ImageBatch execute =============  ');
        // 명함 이미지는 공개링크(ContentDistribution) 생성 대상이 아니므로 ContentVersion 트리거 핸들러 우회
        // (비동기 컨텍스트 enqueueJob 1회 제한으로 인한 LimitException 방지)
        TriggerHandler.bypass('TriggerHandler_ContentVersion');
        try{

            
            for(Contact c : (List<Contact>) scope){

                Blob frontFile;
                Blob backFile;
                String frontFileUrl;
                String backFileUrl;
                if(c.RE_CardFront_Url__c != null){
                    //parseImageFile(c.RE_CardFront_Url__c, 'Front', c);
                    frontFile = calloutAndGetBlob(c.RE_CardFront_Url__c);
                }
                
                if(c.RE_CardBack_Url__c != null){
                    //parseImageFile(c.RE_CardBack_Url__c, 'Back', c);
                    backFile = calloutAndGetBlob(c.RE_CardBack_Url__c);
                }   

                if(frontFile != null){
                    frontFileUrl = saveFile(c.Id, frontFile,  c.LastName + '_Front');
                }
                if(backFile != null){
                    backFileUrl = saveFile(c.Id, backFile,  c.LastName + '_Back');
                }


                if(frontFileUrl != null){
                    c.RE_CardFront__c = changeHtmlImgTag(frontFileUrl);                
                }
                if(backFileUrl != null){
                    c.RE_CardBack__c = changeHtmlImgTag(backFileUrl);
                }
            
            }

            update scope;
        } catch (Exception e){
            System.debug('========== Exception : ' + e.getMessage());
        } finally {
            TriggerHandler.clearBypass('TriggerHandler_ContentVersion');
        }

    }


  global void finish(Database.BatchableContext bc) {
    System.debug('============== zz_Clvs_RE_Card_ImageBatch finish =============');
   

  }


  public Blob calloutAndGetBlob(String imgUrl){
    Http http = new Http();
    Blob imageBlob;
    HttpRequest request = new HttpRequest();
    request.setEndpoint(imgUrl);
    request.setMethod('GET');
    HttpResponse response = http.send(request);
    if (response.getStatusCode() == 200) {
        return response.getBodyAsBlob();
    } else {
        System.debug('Callout failed with status code: ' + response.getStatusCode());
        return null;
    }
    
  }

  public String saveFile(String contactId, Blob fileBody, String fileName){
        
        ContentVersion contentVersion = new ContentVersion();
        contentVersion.Title = fileName;  
        contentVersion.PathOnClient = fileName + '.jpg';  
        contentVersion.VersionData = fileBody;  
        contentVersion.IsMajorVersion = true;
        
        insert contentVersion;

        //ContentDocumentId를 가져오기 위해 ContentVersion에서 쿼리
        ContentVersion insertedContentVersion = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :contentVersion.Id LIMIT 1];
    
        //ContentDocumentLink 생성
        ContentDocumentLink contentDocLink = new ContentDocumentLink();
        contentDocLink.ContentDocumentId = insertedContentVersion.ContentDocumentId; 
        contentDocLink.LinkedEntityId = contactId;
        contentDocLink.ShareType = 'V'; 
        contentDocLink.Visibility = 'AllUsers';
        insert contentDocLink;
            
        // 파일 ID 가져오기
        String orgBaseUrl = URL.getOrgDomainUrl().toExternalForm();
        String fileURL = orgBaseUrl + '/sfc/servlet.shepherd/document/download/' + insertedContentVersion.ContentDocumentId;

        // System.debug('저장된 이미지 파일 링크: ' + fileURL);
        // String htmlParshingUrl = '<img src="' + fileURL + '" alt="Image" style="width:100%;"/>';
        // c.RE_CardFront__c = cardType == 'Front' ? htmlParshingUrl : c.RE_CardFront__c;
        // c.RE_CardBack__c  = cardType == 'Back' ? htmlParshingUrl  : c.RE_CardBack__c;

    return fileURL;
  }

  public String changeHtmlImgTag(String url ){
    String htmlParshingUrl = '<img src="' + url + '" alt="Image" style="width:100%;"/>';
    return htmlParshingUrl;
  }


}