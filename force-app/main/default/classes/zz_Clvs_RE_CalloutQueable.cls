public with sharing class zz_Clvs_RE_CalloutQueable implements Queueable, Database.AllowsCallouts {

    private Date startDate;
    private Date endDate;
    private Integer currentPage=1;

    // 리멤버 API 최초 조회 -> Total size를 알아내기 위함.
    
    public zz_Clvs_RE_CalloutQueable(Date startDate, Date endDate) {
        this.startDate = startDate;
        this.endDate = endDate;
    }

    public zz_Clvs_RE_CalloutQueable(Date startDate, Date endDate, Integer currentPage) {
        this.startDate = startDate;
        this.endDate = endDate;
        
        if(currentPage != null && currentPage != 0){
            this.currentPage = currentPage;
        }                
    }

    public void execute(QueueableContext context) {


        Log.LogWrapper logObj = new Log.LogWrapper();
        logObj.recordTypeId = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Outbound API').getRecordTypeId();
        
        try{
            // DateTime으로 변환하여 문자열 생성
            String startDateTime = DateTime.newInstance(this.startDate, Time.newInstance(0, 0, 0, 0)).format('yyyy-MM-dd\'T\'HH:mm:ss.SSSXXX', 'Asia/Seoul');
            String endDateTime   = DateTime.newInstance(this.endDate, Time.newInstance(0, 0, 0, 0)).format('yyyy-MM-dd\'T\'HH:mm:ss.SSSXXX', 'Asia/Seoul');
            
            String start_at = 'start_at=' + startDateTime;
            String end_at   = 'end_at=' + endDateTime;
            Integer page    = 1;
            Integer per     = 500;

            HttpRequest req = zz_Clvs_RememberCallout.setup();
            
            // ENDPOINT 변경하여 추가
            String endPoint = req.getEndpoint();
            req.setEndpoint(endPoint + '?page=' + page + '&per=' + per + '&' + start_at + '&' + end_at); 
            
            logObj.className = 'zz_Clvs_RE_CalloutQueable';
            logObj.method = req.getMethod();
            // logObj.endpoint = req.getEndpoint();
            logObj.responseBody = '[ ' +req.getEndpoint() +' ]\n';
            logObj.requestTime = Datetime.now();
            HttpResponse response = zz_Clvs_RememberCallout.send(req);
            String responseBody   = response.getBody();
            // logObj.responseBody += responseBody;
            logObj.responseTime = Datetime.now();
            logObj.statusCode = String.valueOf(response.getStatusCode());
            logObj.type = 'Queueable';

            Map<String, Object> responseMap = (Map<String, Object>)JSON.deserializeUntyped(responseBody);

            if(response.getStatusCode() == 200){
                System.debug('response Code ===' + response.getStatusCode() + 'response ==== ' + response.getBody());
                String updatedJson = JSON.serialize(responseMap);
                        
                //응답 값 변환 ( 모델링 )
                zz_Clvs_RE_Model_CardStack apiResponse = (zz_Clvs_RE_Model_CardStack) JSON.deserialize(updatedJson, zz_Clvs_RE_Model_CardStack.class);
                System.debug('stacks.size() : ' + apiResponse.stacks.size());
                System.debug('metainfo_Total_Count : ' + apiResponse.metainfo.total_count + 'metainfo_Total_pages: ' + apiResponse.metainfo.total_pages);
                System.debug('metainfo_Page : ' + apiResponse.metainfo.page);
                Integer totalPages = apiResponse.metainfo.total_pages;           
                
                if(totalPages >= page){
                List<Integer> liLoop = new List<Integer>();
                for(Integer i = page ; i <= totalPages ; i++){
                    liLoop.add(i);
                }
            
                Database.executeBatch(new zz_Clvs_RE_CalloutBatch(liLoop, startDateTime, endDateTime),1);
                
                }
            }

        } catch (Exception e){
            System.debug('e.getMessage() 확인 -- ' + e.getMessage());

            
            logObj.status = 'Error';
            logObj.errorMessage = e.getMessage();
            logObj.startTime = Datetime.now();
            logObj.endpoint = null;
            
        } finally {
            logObj.endTime = Datetime.now();
            Log.createLog(logObj);
        }

    }
}