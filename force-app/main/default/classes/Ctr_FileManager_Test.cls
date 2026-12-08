@isTest
private class Ctr_FileManager_Test {

    @TestSetup
    static void makeData() {
        TestDataFactory.createSalesDatas();
    }

    private static FileUpload__c createFileUpload(Id quoteId) {
        FileUpload__c fu = new FileUpload__c(
            Parent_Record_Id__c = String.valueOf(quoteId),
            Object__c           = 'Quote',
            Type__c             = '고객수신자료',
            Name                = '업로드중...'
        );
        insert fu;
        return fu;
    }

    private static Id createContentAndLink(Id linkedEntityId, String title) {
        ContentVersion cv = new ContentVersion(
            Title         = title,
            PathOnClient  = title + '.pdf',
            VersionData   = Blob.valueOf('Test content'),
            IsMajorVersion = true
        );
        insert cv;

        Id cdId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;

        insert new ContentDocumentLink(
            LinkedEntityId    = linkedEntityId,
            ContentDocumentId = cdId,
            ShareType         = 'V',
            Visibility        = 'AllUsers'
        );

        return cdId;
    }

    // ───────────── getFilesByRecord ─────────────

    @isTest
    static void testGetFilesByRecord_WithFiles() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        createContentAndLink(fu.Id, 'TestDoc');

        Test.startTest();
        Ctr_FileManager.getFilesByRecord(qte.Id, 'Quote');
        Test.stopTest();
    }

    @isTest
    static void testGetFilesByRecord_NoUploads() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Ctr_FileManager.getFilesByRecord(qte.Id, 'Quote');
        Test.stopTest();
    }

    @isTest
    static void testGetFilesByRecord_NoContentLinks() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        createFileUpload(qte.Id);

        Test.startTest();
        Ctr_FileManager.getFilesByRecord(qte.Id, 'Quote');
        Test.stopTest();
    }

    @isTest
    static void testGetFilesByRecord_Bulk() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];

        List<FileUpload__c> fus = new List<FileUpload__c>();
        for (Integer i = 0; i < 200; i++) {
            fus.add(new FileUpload__c(
                Parent_Record_Id__c = String.valueOf(qte.Id),
                Object__c           = 'Quote',
                Type__c             = '고객수신자료',
                Name                = 'BulkFile' + i
            ));
        }
        insert fus;

        Test.startTest();
        Ctr_FileManager.getFilesByRecord(qte.Id, 'Quote');
        Test.stopTest();
    }

    // ───────────── createFileUploadRecord ─────────────

    @isTest
    static void testCreateFileUploadRecord_Positive() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Ctr_FileManager.createFileUploadRecord(qte.Id, 'Quote', '고객수신자료');
        Test.stopTest();
    }

    @isTest
    static void testCreateFileUploadRecord_NullType() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];

        Test.startTest();
        Ctr_FileManager.createFileUploadRecord(qte.Id, 'Quote', null);
        Test.stopTest();
    }

    @isTest
    static void testCreateFileUploadRecord_NullRecordId() {
        Test.startTest();
        try {
            Ctr_FileManager.createFileUploadRecord(null, 'Quote', '고객수신자료');
        } catch (AuraHandledException e) {
            // 예상된 예외
        }
        Test.stopTest();
    }

    // ───────────── updateFileUploadName ─────────────

    @isTest
    static void testUpdateFileUploadName_NoCdls() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);

        Test.startTest();
        Ctr_FileManager.updateFileUploadName(fu.Id);
        Test.stopTest();
    }

    @isTest
    static void testUpdateFileUploadName_SingleFile() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        createContentAndLink(fu.Id, 'SingleFile');

        Test.startTest();
        Ctr_FileManager.updateFileUploadName(fu.Id);
        Test.stopTest();
    }

    @isTest
    static void testUpdateFileUploadName_MultipleFiles() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        createContentAndLink(fu.Id, 'MultiFile1');
        createContentAndLink(fu.Id, 'MultiFile2');
        createContentAndLink(fu.Id, 'MultiFile3');

        Test.startTest();
        Ctr_FileManager.updateFileUploadName(fu.Id);
        Test.stopTest();
    }

    // ───────────── deleteFile ─────────────

    @isTest
    static void testDeleteFile_OnlyLink() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        Id cdId = createContentAndLink(fu.Id, 'DeleteOnlyLink');

        Test.startTest();
        Ctr_FileManager.deleteFile(fu.Id, cdId);
        Test.stopTest();
    }

    // ───────────── createTempFileUploadRecord ─────────────

    @isTest
    static void testCreateTempFileUploadRecord_Positive() {
        Test.startTest();
        Id fuId = Ctr_FileManager.createTempFileUploadRecord('Quote', '고객수신자료');
        Test.stopTest();

        Assert.isNotNull(fuId);
        FileUpload__c fu = [SELECT Object__c, Type__c, Name FROM FileUpload__c WHERE Id = :fuId];
        Assert.areEqual('Quote', fu.Object__c);
        Assert.areEqual('고객수신자료', fu.Type__c);
    }

    // ───────────── deleteTempFileUploadRecord ─────────────

    @isTest
    static void testDeleteTempFileUploadRecord_NoCdls() {
        FileUpload__c fu = new FileUpload__c(Object__c = 'Quote', Type__c = '고객수신자료', Name = '업로드중...');
        insert fu;

        Test.startTest();
        Ctr_FileManager.deleteTempFileUploadRecord(fu.Id);
        Test.stopTest();
        // CDL 없음 → FileUpload__c 삭제 안 됨, 예외 없음
        Assert.areEqual(1, [SELECT COUNT() FROM FileUpload__c WHERE Id = :fu.Id]);
    }

    @isTest
    static void testDeleteTempFileUploadRecord_WithCdls() {
        FileUpload__c fu = new FileUpload__c(Object__c = 'Quote', Type__c = '고객수신자료', Name = '업로드중...');
        insert fu;
        Id cdId = createContentAndLink(fu.Id, 'TempDeleteFile');

        Test.startTest();
        Ctr_FileManager.deleteTempFileUploadRecord(fu.Id);
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM FileUpload__c WHERE Id = :fu.Id]);
        Assert.areEqual(0, [SELECT COUNT() FROM ContentDocument WHERE Id = :cdId]);
    }

    // ───────────── linkFileUploadRecord ─────────────

    // @isTest
    // static void testLinkFileUploadRecord_NoCvs() {
    //     Quote qte = [SELECT Id FROM Quote LIMIT 1];
    //     FileUpload__c fu = new FileUpload__c(Object__c = 'Quote', Type__c = '고객수신자료', Name = '업로드중...');
    //     insert fu;

    //     Test.startTest();
    //     Ctr_FileManager.linkFileUploadRecord(fu.Id, qte.Id, 'Quote', '고객수신자료');
    //     Test.stopTest();

    //     FileUpload__c updated = [SELECT Parent_Record_Id__c, Object__c, Type__c FROM FileUpload__c WHERE Id = :fu.Id];
    //     Assert.areEqual(String.valueOf(qte.Id), updated.Parent_Record_Id__c);
    //     Assert.areEqual('Quote', updated.Object__c);
    // }

    // @isTest
    // static void testLinkFileUploadRecord_WithCvs() {
    //     Quote qte = [SELECT Id FROM Quote LIMIT 1];
    //     FileUpload__c fu = new FileUpload__c(Object__c = 'Quote', Type__c = '고객수신자료', Name = '업로드중...');
    //     insert fu;

    //     ContentVersion cv = new ContentVersion(
    //         Title                  = 'LinkTestDoc',
    //         PathOnClient           = 'LinkTestDoc.pdf',
    //         VersionData            = Blob.valueOf('Test content'),
    //         IsMajorVersion         = true,
    //         FirstPublishLocationId = fu.Id
    //     );
    //     insert cv;

    //     Test.startTest();
    //     Ctr_FileManager.linkFileUploadRecord(fu.Id, qte.Id, 'Quote', '고객수신자료');
    //     Test.stopTest();

    //     FileUpload__c updated = [SELECT Parent_Record_Id__c FROM FileUpload__c WHERE Id = :fu.Id];
    //     Assert.areEqual(String.valueOf(qte.Id), updated.Parent_Record_Id__c);
    // }

    // ───────────── updateFileName ─────────────

    @isTest
    static void testUpdateFileName_NoCdls() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);

        Test.startTest();
        Map<String, String> result = Ctr_FileManager.updateFileName(fu.Id);
        Test.stopTest();

        Assert.isTrue(result.isEmpty());
    }

    @isTest
    static void testUpdateFileName_SingleFile() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        Id cdId = createContentAndLink(fu.Id, 'SingleDoc');

        Test.startTest();
        Map<String, String> result = Ctr_FileManager.updateFileName(fu.Id);
        Test.stopTest();

        Assert.areEqual(1, result.size());
        Assert.areEqual(String.valueOf(fu.Id), result.get(String.valueOf(cdId)));
    }

    @isTest
    static void testUpdateFileName_MultipleFiles() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        createContentAndLink(fu.Id, 'MultiDoc1');
        createContentAndLink(fu.Id, 'MultiDoc2');
        createContentAndLink(fu.Id, 'MultiDoc3');

        Test.startTest();
        Map<String, String> result = Ctr_FileManager.updateFileName(fu.Id);
        Test.stopTest();

        Assert.areEqual(3, result.size());
    }

    // ───────────── safeFileName: 80자 초과 분기 ─────────────

    @isTest
    static void testUpdateFileUploadName_LongFileName() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        createContentAndLink(fu.Id, 'A'.repeat(85));

        Test.startTest();
        Ctr_FileManager.updateFileUploadName(fu.Id);
        Test.stopTest();

        FileUpload__c updated = [SELECT Name FROM FileUpload__c WHERE Id = :fu.Id];
        Assert.areEqual(80, updated.Name.length());
    }

    @isTest
    static void testUpdateFileName_LongFileName() {
        Quote qte = [SELECT Id FROM Quote LIMIT 1];
        FileUpload__c fu = createFileUpload(qte.Id);
        createContentAndLink(fu.Id, 'B'.repeat(85));

        Test.startTest();
        Ctr_FileManager.updateFileName(fu.Id);
        Test.stopTest();

        FileUpload__c updated = [SELECT Name FROM FileUpload__c WHERE Id = :fu.Id];
        Assert.areEqual(80, updated.Name.length());
    }

}