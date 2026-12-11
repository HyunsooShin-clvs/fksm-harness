/**
 * Proejct 데이터를 외부 API로 전송하는 Queueable 클래스 (Insert 전용)
 * Insert 시 Proejct 정보를 중계서버로 전송 + ERP 프로젝트코드 응답 값 업데이트
 */
public with sharing class Ctr_InsertProjectQueueable implements Queueable, Database.AllowsCallouts {
  private static final Integer MAX_RETRY_COUNT = 1; //최대 시도 횟수
  private Integer retryCount; //현재 재시도 횟수

  private Map<String, Object> projectData;

  /**
   * 생성자 - 단일 데이터로 POST 요청 (기본 생성자)
   * @param projectData 단일 Project 데이터
   */
  public Ctr_InsertProjectQueueable(Map<String, Object> projectData) {
    this.projectData = projectData;
    this.retryCount = 0;
  }

  /**
   * 생성자 - 재시도용 생성자
   * @param projectData 단일 Project 데이터
   * @param retryCount 재시도 횟수
   */
  public Ctr_InsertProjectQueueable(
    Map<String, Object> projectData,
    Integer retryCount
  ) {
    this.projectData = projectData;
    this.retryCount = retryCount;
  }

  /**
   * Queueable 실행 메서드
   * @param context QueueableContext
   */
  public void execute(QueueableContext context) {
    try {
      // ENDPOINT 가져오기
      System.debug('----Get Endpoint----');
      List<FKSM_API_KEY__c> endpointList = [
        SELECT Id, endpoint__c
        FROM FKSM_API_KEY__c
        LIMIT 1
      ];
      String endpoint = 'http://';
      if ((endpointList.size() > 0) && (endpointList[0].endpoint__c != null)) {
        endpoint = endpointList[0].endpoint__c + '/api/project';
      }

      // Access Token 가져오기
      System.debug('----Get Access Token----');
      List<FKSM_ACCESS_TOKEN__c> accessTokenList = [
        SELECT Id, access_token__c
        FROM FKSM_ACCESS_TOKEN__c
        LIMIT 1
      ];
      String accessToken = null;
      if (accessTokenList.size() > 0) {
        accessToken = accessTokenList[0].access_token__c;
      }

      // API 호출
      try {
        // HTTP Request 생성
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Authorization', 'Bearer ' + accessToken);
        req.setMethod('POST');
        req.setBody(JSON.serialize(projectData));
        req.setTimeout(120000); // 2분 타임아웃

        // HTTP 요청 실행
        System.debug('----API Callout Start----');
        Http http = new Http();
        HttpResponse res = http.send(req);
        System.debug('----API Callout End----');

        // API 호출 로그 생성
        Log.LogWrapper apiLog = new Log.LogWrapper();
        apiLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        apiLog.method = 'POST';
        apiLog.statusCode = String.valueOf(res.getStatusCode());
        apiLog.endpoint = endpoint;
        apiLog.requestBody = JSON.serialize(projectData);
        apiLog.requestTime = Datetime.now();
        apiLog.responseBody = res.getBody();
        apiLog.responseTime = Datetime.now();
        apiLog.relatedObject = 'Project__c';
        apiLog.className = 'Ctr_InsertProjectQueueable';
        List<String> relatedRecordIds = new List<String>();
        relatedRecordIds.add((String) projectData.get('CRMProjectID'));
        apiLog.relatedRecordId = relatedRecordIds;

        // HTTP 상태코드별 처리
        switch on res.getStatusCode() {
          when 200, 201 {
            // 성공 처리
            System.debug('200, 201 Success');
            apiLog.status = 'Success';
            Log.createLog(apiLog);

            // ERP 프로젝트코드(if null) = 프로젝트번호
            String projectId = (String) projectData.get('CRMProjectID');
            List<Project__c> projects = [
              SELECT Id, /* Project_No__c, */ Project_Cd__c
              FROM Project__c
              WHERE Id = :projectId
              LIMIT 1
            ];
            Project__c projectToUpdate = projects[0];

            if (String.isBlank(projectToUpdate.Project_Cd__c)) {
              System.debug('----ERP프로젝트코드 업데이트 진행----');
              // System.debug('----ERP프로젝트코드 업데이트 진행----' + projectToUpdate.Project_No__c);
              System.debug(
                '----ERP프로젝트코드 업데이트 진행----' +
                projectToUpdate.Project_Cd__c
              );

              // projectToUpdate.Project_Cd__c = projectToUpdate.Project_No__c;
              update projectToUpdate;
            }

            // // 성공 응답 처리 (200, 201)
            // try {
            //   Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            //   String erpProjectCode = (String) responseMap.get('ProjectCd'); // ERP 프로젝트 코드 가져오기
            //   System.debug('erpProjectCode=' + erpProjectCode);
            //   if (erpProjectCode != null && projectData.containsKey('CRMProjectID')) {
            //     // Project 업데이트
            //     String projectId = (String) projectData.get('CRMProjectID');
            //     Project__c projectToUpdate = new Project__c(Id = projectId);
            //     projectToUpdate.Project_Cd__c = erpProjectCode;

            //     update projectToUpdate;

            //     System.debug('Project 업데이트 완료: ' + projectId + ', ERP Project Code: ' + erpProjectCode);
            //   } else {
            //     System.debug('요청에서 Project Id가 존재하지 않거나 응답에서 ERP Project Code가 존재하지 않습니다.');
            //   }
            // } catch (Exception e) {
            //   Log.LogWrapper exceptionLog = new Log.LogWrapper();
            //   exceptionLog.recordTypeId = Schema.getGlobalDescribe().get('Log__c').getDescribe().getRecordTypeInfosByName().get('Outbound API').getRecordTypeId();
            //   exceptionLog.className = 'Ctr_InsertProjectQueueable';
            //   exceptionLog.status = 'Error';
            //   exceptionLog.exceptionMessage = e.getMessage();
            //   exceptionLog.startTime = Datetime.now();
            //   Log.createLog(exceptionLog);
            // }
          }
          when 401 {
            // 401 Unauthorized - Access Token 갱신 후 재시도
            System.debug('401 Unauthorized - Access Token 갱신 시도');

            if (retryCount < MAX_RETRY_COUNT) {
              try {
                // Access Token 갱신
                Ctr_GetAccessToken.getAccessToken();

                // 재시도용 Queueable 생성 및 실행
                Ctr_InsertProjectQueueable retryQueueable = new Ctr_InsertProjectQueueable(
                  projectData,
                  retryCount + 1
                );
                System.enqueueJob(retryQueueable, 1);

                // 로그에 재시도 정보 기록
                apiLog.status = 'In Progress';
                apiLog.errorMessage =
                  '401 Unauthorized - Access Token 갱신 후 재시도 (시도 횟수: ' +
                  (retryCount + 1) +
                  ')';
                Log.createLog(apiLog);

                System.debug(
                  '재시도 예약 완료 - 시도 횟수: ' + (retryCount + 1)
                );
              } catch (Exception e) {
                // Access Token 갱신 실패
                apiLog.status = 'Error';
                apiLog.errorMessage =
                  '401 Unauthorized - Access Token 갱신 실패: ' +
                  e.getMessage();
                Log.createLog(apiLog);
                System.debug('Access Token 갱신 실패: ' + e.getMessage());
              }
            } else {
              // 최대 재시도 횟수 초과
              apiLog.status = 'Error';
              apiLog.errorMessage =
                '401 Unauthorized - 최대 재시도 횟수 초과 (' +
                MAX_RETRY_COUNT +
                '회)';
              Log.createLog(apiLog);
              System.debug('최대 재시도 횟수 초과: ' + MAX_RETRY_COUNT + '회');
            }
          }
          when else {
            // 기타 에러 (TODO)
            apiLog.status = 'Error';
            apiLog.errorMessage =
              'API 호출 실패: Status Code ' + res.getStatusCode();
            Log.createLog(apiLog);
          }
        }
      } catch (Exception e) {
        Log.LogWrapper exceptionLog = new Log.LogWrapper();
        exceptionLog.recordTypeId = Schema.getGlobalDescribe()
          .get('Log__c')
          .getDescribe()
          .getRecordTypeInfosByName()
          .get('Outbound API')
          .getRecordTypeId();
        exceptionLog.className = 'Ctr_InsertProjectQueueable';
        exceptionLog.status = 'Error';
        exceptionLog.exceptionMessage = e.getMessage();
        exceptionLog.startTime = Datetime.now();
        Log.createLog(exceptionLog);
      }
    } catch (Exception e) {
      Log.LogWrapper exceptionLog = new Log.LogWrapper();
      exceptionLog.recordTypeId = Schema.getGlobalDescribe()
        .get('Log__c')
        .getDescribe()
        .getRecordTypeInfosByName()
        .get('Outbound API')
        .getRecordTypeId();
      exceptionLog.className = 'Ctr_InsertProjectQueueable';
      exceptionLog.status = 'Error';
      exceptionLog.exceptionMessage = e.getMessage();
      exceptionLog.startTime = Datetime.now();
      Log.createLog(exceptionLog);
    }
  }
}
