public without sharing class Batch_MigrateQuoteFiles implements Database.Batchable<SObject>, Database.Stateful {

    private Integer      totalProcessed = 0;
    private Integer      totalFailed    = 0;
    private Integer      rowNum         = 0;
    private List<String> errors         = new List<String>();
    private List<String> csvRows        = new List<String>{
        '"#","Id","LinkedEntityId","ContentDocumentId","ContentDocument",'
      + '"ContentDocument.Title","ContentDocument.FileExtension","ContentDocument.ContentSize",'
      + '"ContentDocument.CreatedDate","ContentDocument.CreatedBy","ContentDocument.CreatedBy.Name",'
      + '"ContentDocument.OwnerId","ContentDocument.Owner","ContentDocument.Owner.Name",'
      + '"ContentDocument.LastModifiedDate","ShareType","Visibility",'
      + '"FileUpload Id(신규)","마이그레이션 결과"'
    };

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, ContentDocumentId, LinkedEntityId, ShareType, Visibility
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN (SELECT Id FROM Quote)
            ORDER BY LinkedEntityId, ContentDocumentId
        ]);
    }

    public void execute(Database.BatchableContext bc, List<ContentDocumentLink> quoteCdls) {
        try {
            Set<Id> cdIds    = new Set<Id>();
            Set<Id> quoteIds = new Set<Id>();
            for (ContentDocumentLink cdl : quoteCdls) {
                cdIds.add(cdl.ContentDocumentId);
                quoteIds.add(cdl.LinkedEntityId);
            }

            Map<Id, ContentDocument> docMap = new Map<Id, ContentDocument>([
                SELECT Id, Title, FileExtension, ContentSize,
                       CreatedDate, CreatedById, CreatedBy.Name,
                       OwnerId, Owner.Name, LastModifiedDate
                FROM ContentDocument
                WHERE Id IN :cdIds
            ]);

            List<FileUpload__c> newFus = new List<FileUpload__c>();
            for (ContentDocumentLink cdl : quoteCdls) {
                ContentDocument doc   = docMap.get(cdl.ContentDocumentId);
                String          title = doc != null ? doc.Title : null;
                if (title != null && title.length() > 80) title = title.left(80);
                newFus.add(new FileUpload__c(
                    Parent_Record_Id__c = String.valueOf(cdl.LinkedEntityId),
                    Object__c           = 'Quote',
                    Type__c             = '내부공유자료',
                    Name                = String.isNotBlank(title) ? title : '파일',
                    OwnerId             = doc != null ? doc.CreatedById : null,
                    Is_Migrated__c      = true
                ));
            }
            insert newFus;

            List<ContentDocumentLink> newCdls = new List<ContentDocumentLink>();
            for (Integer i = 0; i < newFus.size(); i++) {
                newCdls.add(new ContentDocumentLink(
                    LinkedEntityId    = newFus[i].Id,
                    ContentDocumentId = quoteCdls[i].ContentDocumentId,
                    ShareType         = 'V',
                    Visibility        = 'AllUsers'
                ));
            }
            insert newCdls;

            delete quoteCdls; // 검증 완료 후 주석 해제하여 재실행

            for (Integer i = 0; i < quoteCdls.size(); i++) {
                rowNum++;
                ContentDocumentLink cdl = quoteCdls[i];
                ContentDocument     doc = docMap.get(cdl.ContentDocumentId);

                String title        = doc != null ? doc.Title            : null;
                String ext          = doc != null ? doc.FileExtension     : null;
                String contentSize  = doc != null ? String.valueOf(doc.ContentSize) : null;
                String createdDate  = doc != null ? String.valueOf(doc.CreatedDate).left(10) : null;
                String createdById  = doc != null ? String.valueOf(doc.CreatedById) : null;
                String createdName  = doc != null ? doc.CreatedBy.Name    : null;
                String ownerId      = doc != null ? String.valueOf(doc.OwnerId) : null;
                String ownerName    = doc != null ? doc.Owner.Name        : null;
                String lastModDate  = doc != null ? String.valueOf(doc.LastModifiedDate).left(10) : null;

                csvRows.add(
                    '"' + rowNum                        + '",'
                  + '"' + cdl.Id                        + '",'
                  + '"' + cdl.LinkedEntityId            + '",'
                  + '"' + cdl.ContentDocumentId         + '",'
                  + '"' + cdl.ContentDocumentId         + '",'
                  + '"' + esc(title)                    + '",'
                  + '"' + esc(ext)                      + '",'
                  + '"' + esc(contentSize)              + '",'
                  + '"' + esc(createdDate)              + '",'
                  + '"' + esc(createdById)              + '",'
                  + '"' + esc(createdName)              + '",'
                  + '"' + esc(ownerId)                  + '",'
                  + '"' + esc(ownerId)                  + '",'
                  + '"' + esc(ownerName)                + '",'
                  + '"' + esc(lastModDate)              + '",'
                  + '"' + esc(cdl.ShareType)            + '",'
                  + '"' + esc(cdl.Visibility)           + '",'
                  + '"' + newFus[i].Id                  + '",'
                  + '"성공"'
                );
            }
            totalProcessed += quoteCdls.size();

        } catch (Exception e) {
            totalFailed += quoteCdls.size();
            String errMsg = e.getMessage();
            errors.add('배치 실패 (' + quoteCdls.size() + '건): ' + errMsg);
            for (ContentDocumentLink cdl : quoteCdls) {
                rowNum++;
                csvRows.add(
                    '"' + rowNum                + '",'
                  + '"' + cdl.Id               + '",'
                  + '"' + cdl.LinkedEntityId   + '",'
                  + '"' + cdl.ContentDocumentId + '",'
                  + '"","","","","","","","","","","","","","실패: ' + esc(errMsg) + '"'
                );
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        String csv = String.join(csvRows, '\n');
        ContentVersion cv = new ContentVersion(
            Title          = '견적파일_마이그레이션_결과',
            PathOnClient   = '견적파일_마이그레이션_결과.csv',
            VersionData    = Blob.valueOf('﻿' + csv), // BOM: Excel 한글 깨짐 방지
            IsMajorVersion = true
        );
        insert cv;

        System.debug('=== Batch_MigrateQuoteFiles 완료 ===');
        System.debug('성공: ' + totalProcessed + '건');
        System.debug('실패: ' + totalFailed + '건');
        System.debug('결과 CSV ContentVersion Id: ' + cv.Id);
        for (String err : errors) System.debug('오류: ' + err);
    }

    private static String esc(String s) {
        if (s == null) return '';
        return s.replace('"', '""');
    }
}