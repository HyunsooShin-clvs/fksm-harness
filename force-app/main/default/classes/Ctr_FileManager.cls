public with sharing class Ctr_FileManager {
    
    public class FileWrapper {
        @AuraEnabled public Id       fileUploadId;
        @AuraEnabled public Id       contentDocumentId;
        @AuraEnabled public String   fileName;
        @AuraEnabled public String   uploaderName;
        @AuraEnabled public Datetime uploadedDate;
        @AuraEnabled public String   fileExtension;
        @AuraEnabled public String   type;
        @AuraEnabled public Long     fileSize;
    }
    
    /**
     * 레코드에 연결된 FileUpload__c 및 파일 메타데이터 조회 (N+1 없음: 3-query)
     */
    @AuraEnabled
    public static List<FileWrapper> getFilesByRecord(Id recordId, String objectApiName) {
        try {
            String recordIdStr = String.valueOf(recordId);
            List<FileUpload__c> uploads = [
                SELECT Id, Name, Type__c
                FROM FileUpload__c
                WHERE Parent_Record_Id__c = :recordIdStr
                AND   Object__c           = :objectApiName
                WITH USER_MODE
                ORDER BY CreatedDate DESC
            ];
            
            if (uploads.isEmpty()) return new List<FileWrapper>();
            
            Set<Id> uploadIds = new Map<Id, FileUpload__c>(uploads).keySet();
            
            List<ContentDocumentLink> cdLinks = [
                SELECT ContentDocumentId, LinkedEntityId
                FROM ContentDocumentLink
                WHERE LinkedEntityId IN :uploadIds
                WITH USER_MODE
            ];
            
            if (cdLinks.isEmpty()) return new List<FileWrapper>();
            
            Set<Id> cdIds = new Set<Id>();
            Map<Id, Id> cdToUploadMap = new Map<Id, Id>();
            for (ContentDocumentLink cdl : cdLinks) {
                cdIds.add(cdl.ContentDocumentId);
                cdToUploadMap.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
            }
            
            List<ContentDocument> docs = [
                SELECT Id, Title, FileExtension, ContentSize, CreatedDate, CreatedBy.Name
                FROM ContentDocument
                WHERE Id IN :cdIds
                ORDER BY CreatedDate DESC
            ];
            
            Map<Id, String> uploadTypeMap = new Map<Id, String>();
            for (FileUpload__c fu : uploads) {
                uploadTypeMap.put(fu.Id, fu.Type__c);
            }
            
            List<FileWrapper> result = new List<FileWrapper>();
            for (ContentDocument doc : docs) {
                Id uploadId = cdToUploadMap.get(doc.Id);
                if (uploadId == null) continue;
                
                FileWrapper fw = new FileWrapper();
                fw.fileUploadId      = uploadId;
                fw.contentDocumentId = doc.Id;
                fw.fileExtension     = doc.FileExtension;
                fw.fileName          = String.isNotBlank(doc.FileExtension)
                    ? doc.Title + '.' + doc.FileExtension
                    : doc.Title;
                fw.uploaderName      = doc.CreatedBy.Name;
                fw.uploadedDate      = doc.CreatedDate;
                fw.fileSize          = doc.ContentSize;
                fw.type              = uploadTypeMap.get(uploadId);
                result.add(fw);
            }
            return result;
            
        } catch (Exception e) {
            throw new AuraHandledException('파일 목록 조회 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }
    
    /**
     * 업로드 버튼 클릭 시 FileUpload__c 레코드 선생성 후 Id 반환
     */
    @AuraEnabled
    public static Id createFileUploadRecord(Id recordId, String objectApiName, String type) {
        try {
            if (recordId == null) {
                throw new AuraHandledException('레코드 ID가 필요합니다.');
            }
            FileUpload__c fu = new FileUpload__c(
                Parent_Record_Id__c = String.valueOf(recordId),
            Object__c           = objectApiName,
            Type__c             = type,
            Name                = '업로드중...'
                );
            insert fu;
            return fu.Id;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException('파일 레코드 생성 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }
    
    /**
     * 업로드 완료 후 처리:
     * - 파일 1개: FileUpload__c.Name 업데이트
     * - 파일 N개: 첫 번째는 기존 레코드 업데이트, 나머지는 FileUpload__c를 개별 생성하여 CDL 이전
     */
    @AuraEnabled
    public static void updateFileUploadName(Id fileUploadId) {
        try {
            List<ContentDocumentLink> cdls = [
                SELECT Id, ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :fileUploadId
                WITH USER_MODE
                ORDER BY SystemModstamp ASC
            ];
            
            if (cdls.isEmpty()) return;
            
            Set<Id> cdIds = new Set<Id>();
            for (ContentDocumentLink cdl : cdls) cdIds.add(cdl.ContentDocumentId);
            
            Map<Id, ContentDocument> docMap = new Map<Id, ContentDocument>([
                SELECT Id, Title FROM ContentDocument WHERE Id IN :cdIds WITH USER_MODE
            ]);
            
            update new FileUpload__c(Id = fileUploadId, Name = safeFileName(docMap.get(cdls[0].ContentDocumentId).Title));

            if (cdls.size() == 1) return;

            FileUpload__c original = [
                SELECT Parent_Record_Id__c, Object__c, Type__c
                FROM FileUpload__c
                WHERE Id = :fileUploadId
                WITH USER_MODE
            ];

            List<FileUpload__c> newFus = new List<FileUpload__c>();
            for (Integer i = 1; i < cdls.size(); i++) {
                newFus.add(new FileUpload__c(
                    Parent_Record_Id__c = original.Parent_Record_Id__c,
                Object__c           = original.Object__c,
                Type__c             = original.Type__c,
                Name                = safeFileName(docMap.get(cdls[i].ContentDocumentId).Title)
                    ));
            }
            insert newFus;

            List<ContentDocumentLink> newCdls = new List<ContentDocumentLink>();
            List<ContentDocumentLink> toDelete = new List<ContentDocumentLink>();
            for (Integer i = 0; i < newFus.size(); i++) {
                newCdls.add(new ContentDocumentLink(
                    LinkedEntityId    = newFus[i].Id,
                ContentDocumentId = cdls[i + 1].ContentDocumentId,
                ShareType         = 'V',
                Visibility        = 'AllUsers'
                    ));
                toDelete.add(cdls[i + 1]);
            }
            insert newCdls;
            delete toDelete;

        } catch (Exception e) {
            throw new AuraHandledException('파일명 업데이트 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }

    /**
     * FileUpload__c 삭제 및 ContentDocument 삭제
     */
    @AuraEnabled
    public static void deleteFile(Id fileUploadId, Id contentDocumentId) {
        try {
            delete new ContentDocument(Id = contentDocumentId);
            delete new FileUpload__c(Id = fileUploadId);
        } catch (Exception e) {
            throw new AuraHandledException('파일 삭제 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }
    
    /**
     * 신규 생성 화면용 - recordId 없이 임시 FileUpload__c 생성
     */
    @AuraEnabled
    public static Id createTempFileUploadRecord(String objectApiName, String type) {
        try {
            FileUpload__c fu = new FileUpload__c(
                Object__c = objectApiName,
            Type__c   = type,
            Name      = '업로드중...'
                );
            insert fu;
            return fu.Id;
        } catch (Exception e) {
            throw new AuraHandledException('임시 파일 레코드 생성 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }
    
    /**
     * 신규 생성 취소 시 임시 FileUpload__c 및 연결된 ContentDocument 일괄 삭제
     */
    @AuraEnabled
    public static void deleteTempFileUploadRecord(Id fileUploadId) {
        try {
            List<ContentDocumentLink> cdls = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :fileUploadId
                WITH USER_MODE
            ];
            if (!cdls.isEmpty()) {
                delete new FileUpload__c(Id = fileUploadId);
                List<ContentDocument> docs = new List<ContentDocument>();
                for (ContentDocumentLink cdl : cdls) {
                    docs.add(new ContentDocument(Id = cdl.ContentDocumentId));
                }
                delete docs;
            }
        } catch (Exception e) {
            throw new AuraHandledException('임시 파일 레코드 삭제 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }
    
    /**
     * 메인 레코드 저장 완료 후 임시 FileUpload__c에 실제 레코드 정보 연결.
     * Parent_Record_Id__c 세팅 후 Case.MSDS__c 업데이트를 위해 Que_CreateContentDistribution을 재실행.
     * (파일 업로드 시점에는 Case가 없어 첫 번째 Queueable에서 MSDS 업데이트가 skip됨)
     */
    @AuraEnabled
    public static void linkFileUploadRecord(Id fileUploadId, Id recordId, String objectApiName, String type) {
        try {
            update new FileUpload__c(
                Id                  = fileUploadId,
            Parent_Record_Id__c = String.valueOf(recordId),
            Object__c           = objectApiName,
            Type__c             = type
                );
            
            List<ContentVersion> cvs = [
                SELECT Id
                FROM ContentVersion
                WHERE FirstPublishLocationId = :fileUploadId
                AND IsLatest = true
                WITH USER_MODE
            ];
            if (!cvs.isEmpty()) {
                List<Id> cvIds = new List<Id>();
                for (ContentVersion cv : cvs) cvIds.add(cv.Id);
                System.enqueueJob(new Que_CreateContentDistribution(cvIds));
            }
        } catch (Exception e) {
            throw new AuraHandledException('파일 레코드 연결 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static Map<String, String> updateFileName(Id fileUploadId) {
        try {
            List<ContentDocumentLink> cdls = [
                SELECT Id, ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :fileUploadId
                WITH USER_MODE
                ORDER BY SystemModstamp ASC
            ];
            
            if (cdls.isEmpty()) return new Map<String, String>();
            
            Set<Id> cdIds = new Set<Id>();
            for (ContentDocumentLink cdl : cdls) cdIds.add(cdl.ContentDocumentId);
            
            Map<Id, ContentDocument> docMap = new Map<Id, ContentDocument>([
                SELECT Id, Title FROM ContentDocument WHERE Id IN :cdIds WITH USER_MODE
            ]);
            
            update new FileUpload__c(Id = fileUploadId, Name = safeFileName(docMap.get(cdls[0].ContentDocumentId).Title));

            Map<String, String> cdToFuMap = new Map<String, String>();
            cdToFuMap.put(String.valueOf(cdls[0].ContentDocumentId), String.valueOf(fileUploadId));

            if (cdls.size() == 1) return cdToFuMap;

            FileUpload__c original = [
                SELECT Parent_Record_Id__c, Object__c, Type__c
                FROM FileUpload__c
                WHERE Id = :fileUploadId
                WITH USER_MODE
            ];

            List<FileUpload__c> newFus = new List<FileUpload__c>();
            for (Integer i = 1; i < cdls.size(); i++) {
                newFus.add(new FileUpload__c(
                    Parent_Record_Id__c = original.Parent_Record_Id__c,
                Object__c           = original.Object__c,
                Type__c             = original.Type__c,
                Name                = safeFileName(docMap.get(cdls[i].ContentDocumentId).Title)
                    ));
            }
            insert newFus;
            
            List<ContentDocumentLink> newCdls = new List<ContentDocumentLink>();
            List<ContentDocumentLink> toDelete = new List<ContentDocumentLink>();
            for (Integer i = 0; i < newFus.size(); i++) {
                newCdls.add(new ContentDocumentLink(
                    LinkedEntityId    = newFus[i].Id,
                ContentDocumentId = cdls[i + 1].ContentDocumentId,
                ShareType         = 'V',
                Visibility        = 'AllUsers'
                    ));
                toDelete.add(cdls[i + 1]);
                cdToFuMap.put(String.valueOf(cdls[i + 1].ContentDocumentId), String.valueOf(newFus[i].Id));
            }
            insert newCdls;
            delete toDelete;
            
            return cdToFuMap;
            
        } catch (Exception e) {
            throw new AuraHandledException('파일명 업데이트 중 오류가 발생했습니다: ' + e.getMessage());
        }
    }

    private static String safeFileName(String title) {
        return title != null && title.length() > 80 ? title.left(80) : title;
    }
}