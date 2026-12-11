public with sharing class TriggerHandler_Project extends TriggerHandler {
  /**
   * Project__c Insert 시 API 호출을 위한 데이터 처리
   *
   * 필드 매핑:
   * <Request>
   * - 법인코드: CoCd → Co_Cd__c
   * - CRM프로젝트코드: CRMProjectID → Id
   * - 프로젝트명: ProjectNm → Name
   * - End User: UseCust → Use_Cust__c
   * - 사용처관할지: UseCustQrcDiv → Use_Cust_Qrc_Div__c
   * - 등록일: InDt	→ CreatedDate
   * - 수정일: UpDt	→ LastModifiedDate
   *
   * <Response>
   * - ERP프로젝트코드: ProjectCd → Project_Cd__c
   */

  private Map<Id, Project__c> newMap;
  private List<Project__c> newList;

  public TriggerHandler_Project() {
    this.newMap = (Map<Id, Project__c>) Trigger.newMap;
    this.newList = (List<Project__c>) Trigger.new;
  }

  public override void afterInsert() {
    System.debug('----Project__c Trigger Handler Start : After Insert----');

    // 1. 새로 생성된 Project 데이터 조회
    List<Project__c> projectsToProcess = [
      SELECT
        Co_Cd__c,
        Id,
        Name,
        Use_Cust__c,
        CreatedById,
        CreatedDate,
        LastModifiedById,
        LastModifiedDate,
        Exp_So_Amt__c,
        Flowserve_Compensation_Amount__c,
        Contribution_Profit__c,
        Total_Sales_Profit__c,
        Construction_Period__c,
        AM_Estimated_Period__c,
        Sales_Oem__c,
        Operating_Dt__c,
        Assign_Yn__c,
        Use_Yn__c,
        Profitability_Yn__c,
        Special_Margin_Yn__c,
        Purpose__c,
        Remark__c,
        Project_No__c,
        Spare_Exp_Cost__c,
        Project_St_Nm__c,
        Spare_Year__c,
        IsErpCode_Yn__c,
        Project_Type__c,
        F_Creator_Emp_No__c,
        F_Modifier_Emp_No__c
      FROM Project__c
      WHERE Id IN :this.newMap.keySet()
    ];

    Set<Id> accIds = new Set<Id>();
    Set<Id> userIds = new Set<Id>();
    for (Project__c p : projectsToProcess) {
      if (p.Use_Cust__c != null) {
        accIds.add(p.Use_Cust__c);
      }
      if (p.LastModifiedById != null) {
        userIds.add(p.LastModifiedById);
      }
    }

    Map<Id, Account> accMap = new Map<Id, Account>(
      [
        SELECT Id, Is_Exception_Project_Integration__c
        FROM Account
        WHERE Id IN :accIds
      ]
    );

    // User 정보를 bulk로 조회
    Map<Id, User> userMap = new Map<Id, User>(
      [
        SELECT Id, Profile.Name
        FROM User
        WHERE Id IN :userIds
      ]
    );

    // 2. 각 Project에 대해 단건으로 API 호출
    for (Project__c project : projectsToProcess) {
      // 1. API Only Integrations 사용자에 의한 업데이트인 경우 API 호출 제외
      User modifier = userMap.get(project.LastModifiedById);
      if (
        modifier != null &&
        modifier.Profile.Name == 'Minimum Access - API Only Integrations'
      ) {
        System.debug(
          'API Only Integrations 사용자에 의한 Insert - API 호출 제외: ' +
          project.Id
        );
        continue;
      }

      Boolean isException = false;
      if (
        project.Use_Cust__c != null && accMap.containsKey(project.Use_Cust__c)
      ) {
        isException = accMap.get(project.Use_Cust__c)
          .Is_Exception_Project_Integration__c;
      }
      // ERP 전송 대상 여부 확인
      if (
        project.IsErpCode_Yn__c == 'N' ||
        project.Project_Type__c == '수처리' ||
        isException == true
      )
        break;

      Map<String, Object> projectData = new Map<String, Object>();
      // 필수 필드들 매핑
      projectData.put('CoCd', project.Co_Cd__c);
      projectData.put('CRMProjectID', project.Id);
      projectData.put('ProjectNm', project.Name);

      if (project.Use_Cust__c != null) {
        Account acc = [
          SELECT Id, Cust_Cd__c
          FROM Account
          WHERE Id = :project.Use_Cust__c
        ];
        if (acc.Cust_Cd__c != null) {
          projectData.put('UseCust', acc.Cust_Cd__c);
        } else {
          // projectData.put('UseCust', ' ');
          Project__c triggerNew = this.newMap.get(project.Id);
          triggerNew.addError(
            '사용처의 ERP 거래처코드가 없습니다. ERP 거래처코드를 확인해주세요.'
          );
        }
      } else {
        Project__c triggerNew = this.newMap.get(project.Id);
        triggerNew.addError(
          '사용처의 ERP 거래처코드가 없습니다. ERP 거래처코드를 확인해주세요.'
        );
      }

      if (project.Use_Cust__c != null) {
        Account acc = [
          SELECT Id, Use_Cust_Qrc_Div__c
          FROM Account
          WHERE Id = :project.Use_Cust__c
        ];
        if (acc.Use_Cust_Qrc_Div__c != null) {
          projectData.put('UseCustQrcDiv', acc.Use_Cust_Qrc_Div__c);
        } else {
          Project__c triggerNew = this.newMap.get(project.Id);
          triggerNew.addError(
            '사용처의 사용처 관할지가 없습니다. 사용처 관할지를 확인해주세요.'
          );
        }
      } else {
        Project__c triggerNew = this.newMap.get(project.Id);
        triggerNew.addError(
          '사용처의 사용처 관할지가 없습니다. 사용처 관할지를 확인해주세요.'
        );
      }

      projectData.put('InDt', project.CreatedDate);
      projectData.put('UpDt', project.LastModifiedDate);
      projectData.put('CRMProjectNo', project.Project_No__c);
      projectData.put('ProjectStNm', project.Project_St_Nm__c);
      projectData.put('SpareExpCost', project.Spare_Exp_Cost__c);
      projectData.put('SpareYear', project.Spare_Year__c);
      projectData.put('ExpSoAmt', project.Exp_So_Amt__c);
      projectData.put(
        'FlsCompensationAmt',
        project.Flowserve_Compensation_Amount__c
      );
      projectData.put('ContributionProfit', project.Contribution_Profit__c);
      projectData.put('TotSalesProfit', project.Total_Sales_Profit__c);
      projectData.put('ConstructionPeriod', project.Construction_Period__c);
      projectData.put('AmEstimatePeriod', project.AM_Estimated_Period__c);
      projectData.put('SalesOem', project.Sales_Oem__c);
      projectData.put('OperationDt', project.Operating_Dt__c);
      projectData.put('AssignYn', project.Assign_Yn__c);
      projectData.put('UseYn', project.Use_Yn__c);
      projectData.put('ProfitabilityYn', project.Profitability_Yn__c);
      projectData.put('SpecialMarginYn', project.Special_Margin_Yn__c);
      projectData.put('Purpose', project.Purpose__c);
      projectData.put('Remark', project.Remark__c);
      projectData.put('InId', project.F_Creator_Emp_No__c);
      projectData.put('UpId', project.F_Modifier_Emp_No__c);

      System.debug('project Data for API: ' + projectData);

      // 3. SFDC API 호출 (Queueable 사용 - 단건)
      Ctr_InsertProjectQueueable insertQueueable = new Ctr_InsertProjectQueueable(
        projectData
      );
      System.enqueueJob(insertQueueable);
    }

    System.debug('----Project__c Trigger Handler End : After Insert----');
  }

  public override void afterUpdate() {
    System.debug('----Project__c Trigger Handler Start : After Update----');

    Set<Id> accIds = new Set<Id>();
    Set<Id> userIds = new Set<Id>();
    for (Project__c p : newList) {
      if (p.Use_Cust__c != null) {
        accIds.add(p.Use_Cust__c);
      }
      if (p.LastModifiedById != null) {
        userIds.add(p.LastModifiedById);
      }
    }

    Map<Id, Account> accMap = new Map<Id, Account>(
      [
        SELECT Id, Is_Exception_Project_Integration__c
        FROM Account
        WHERE Id IN :accIds
      ]
    );

    // User 정보를 bulk로 조회
    Map<Id, User> userMap = new Map<Id, User>(
      [
        SELECT Id, Profile.Name
        FROM User
        WHERE Id IN :userIds
      ]
    );

    for (Project__c p : newList) {
      // API Only Integrations 사용자에 의한 업데이트인 경우 API 호출 제외
      User modifier = userMap.get(p.LastModifiedById);
      if (
        modifier != null &&
        modifier.Profile.Name == 'Minimum Access - API Only Integrations'
      ) {
        System.debug(
          'API Only Integrations 사용자에 의한 Update - API 호출 제외: ' + p.Id
        );
        continue;
      }

      Boolean isException = false;
      if (p.Use_Cust__c != null && accMap.containsKey(p.Use_Cust__c)) {
        isException = accMap.get(p.Use_Cust__c)
          .Is_Exception_Project_Integration__c;
      }
      // ERP 전송 대상 여부 확인
      if (
        p.IsErpCode_Yn__c == 'N' ||
        p.Project_Type__c == '수처리' ||
        isException == true
      )
        break;

      Map<String, Object> projectData = new Map<String, Object>();
      projectData.put('CoCd', p.Co_Cd__c);
      projectData.put('CRMProjectID', p.Id);
      projectData.put('ProjectNm', p.Name);

      if (p.Use_Cust__c != null) {
        Account acc = [
          SELECT Id, Cust_Cd__c
          FROM Account
          WHERE Id = :p.Use_Cust__c
        ];
        if (acc.Cust_Cd__c != null) {
          projectData.put('UseCust', acc.Cust_Cd__c);
        } else {
          // projectData.put('UseCust', ' ');
          Project__c triggerNew = this.newMap.get(p.Id);
          triggerNew.addError(
            '사용처의 ERP 거래처코드가 없습니다. ERP 거래처코드를 확인해주세요.'
          );
        }
      } else {
        Project__c triggerNew = this.newMap.get(p.Id);
        triggerNew.addError(
          '사용처의 ERP 거래처코드가 없습니다. ERP 거래처코드를 확인해주세요.'
        );
      }

      if (p.Use_Cust__c != null) {
        Account acc = [
          SELECT Id, Use_Cust_Qrc_Div__c
          FROM Account
          WHERE Id = :p.Use_Cust__c
        ];
        if (acc.Use_Cust_Qrc_Div__c != null) {
          projectData.put('UseCustQrcDiv', acc.Use_Cust_Qrc_Div__c);
        } else {
          Project__c triggerNew = this.newMap.get(p.Id);
          triggerNew.addError(
            '사용처의 사용처 관할지가 없습니다. 사용처 관할지를 확인해주세요.'
          );
        }
      } else {
        Project__c triggerNew = this.newMap.get(p.Id);
        triggerNew.addError(
          '사용처의 사용처 관할지가 없습니다. 사용처 관할지를 확인해주세요.'
        );
      }

      projectData.put('InDt', p.CreatedDate);
      projectData.put('UpDt', p.LastModifiedDate);
      projectData.put('ExpSoAmt', p.Exp_So_Amt__c);
      projectData.put('FlsCompensationAmt', p.Flowserve_Compensation_Amount__c);
      projectData.put('ContributionProfit', p.Contribution_Profit__c);
      projectData.put('TotSalesProfit', p.Total_Sales_Profit__c);
      projectData.put('ConstructionPeriod', p.Construction_Period__c);
      projectData.put('AmEstimatePeriod', p.AM_Estimated_Period__c);
      projectData.put('SalesOem', p.Sales_Oem__c);
      projectData.put('OperationDt', p.Operating_Dt__c);
      projectData.put('AssignYn', p.Assign_Yn__c);
      projectData.put('UseYn', p.Use_Yn__c);
      projectData.put('ProfitabilityYn', p.Profitability_Yn__c);
      projectData.put('SpecialMarginYn', p.Special_Margin_Yn__c);
      projectData.put('Purpose', p.Purpose__c);
      projectData.put('Remark', p.Remark__c);

      projectData.put('CRMProjectNo', p.Project_No__c);
      projectData.put('ProjectStNm', p.Project_St_Nm__c);
      projectData.put('SpareExpCost', p.Spare_Exp_Cost__c);
      projectData.put('SpareYear', p.Spare_Year__c);
      projectData.put('InId', p.F_Creator_Emp_No__c);
      projectData.put('UpId', p.F_Modifier_Emp_No__c);

      // SFDC API 호출 (Queueable 사용 - 단건)
      Ctr_UpdateProjectQueueableV2 updateQueueable = new Ctr_UpdateProjectQueueableV2(
        projectData
      );
      System.enqueueJob(updateQueueable);
    }
  }
}
