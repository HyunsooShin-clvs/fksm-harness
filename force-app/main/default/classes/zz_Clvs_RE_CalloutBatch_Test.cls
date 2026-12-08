@isTest
public class zz_Clvs_RE_CalloutBatch_Test {

    @isTest
    static void testBatch(){
        Test.setMock(HttpCalloutMock.class, new zz_Clvs_RE_Test_Response_Card_Controller());

        //테스트 데이터를 준비
        RememberAccessInfo__c customSetting = new RememberAccessInfo__c(
            ClientKey__c = 'TestClientKey',
            SecretKey__c = 'TestSecretKey',
            EndPointUrl__c = 'https://open-api-teambook.rememberapp.co.kr/stacks.json',
            ConvertTargetObject__c = 'Lead'
        );
        insert customSetting;

        // 테스트 시작
        Test.startTest();
        
        List<Integer> li = new List<Integer>();
        li.add(1);
        zz_Clvs_RE_CalloutBatch b = new zz_Clvs_RE_CalloutBatch(li,'2024-11-01T00:00:00.110+09:00', '2024-11-30T00:00:00.110+09:00');
        Database.executeBatch(b,1);
        Test.stopTest();

    }

    
    @isTest
    static void resultMsgTest(){
        zz_Clvs_RE_Model_ResultMsg resultMsg = new zz_Clvs_RE_Model_ResultMsg();
        System.Assert.areEqual('success', resultMsg.status);
        Map<String, Object> errorData = new Map<String, Object>{
            'instance' => 'https://example.com',
            'type' => 'Bad Request',
            'title' => 'Invalid request',
            'data' => new Map<String, Object>{
                'field1' => 'Error message 1',
                'field2' =>     'Error message 2'
            }
        };

        zz_Clvs_RE_Model_ResultMsg calloutResultMsg = new zz_Clvs_RE_Model_ResultMsg(errorData);
        zz_Clvs_RE_Model_ResultMsg inputResultMsg = new zz_Clvs_RE_Model_ResultMsg('fail', 'Bad Request', 'Invalid request');
    }

    @isTest
    static void cardStacksTest(){
         Test.startTest();

        // 최상위 모델
        zz_Clvs_RE_Model_CardStack model = new zz_Clvs_RE_Model_CardStack();
        model.stacks = new List<zz_Clvs_RE_Model_CardStack.Stack>();
        model.metainfo = new zz_Clvs_RE_Model_CardStack.MetaInfo();
        model.metainfo.page = 1;
        model.metainfo.per = 20;
        model.metainfo.total_count = 100;
        model.metainfo.total_pages = 5;

        // Stack 생성
        zz_Clvs_RE_Model_CardStack.Stack stack = new zz_Clvs_RE_Model_CardStack.Stack();
        stack.id = 1;
        stack.created_at = '2025-01-01T00:00:00Z';
        stack.updated_at = '2025-01-02T00:00:00Z';
        stack.trashed_at = null;
        stack.deleted_at = null;

        // MainCard
        zz_Clvs_RE_Model_CardStack.MainCard mainCard = new zz_Clvs_RE_Model_CardStack.MainCard();
        mainCard.id = 10;
        mainCard.name = '홍길동';
        mainCard.company = '클로비스';
        mainCard.department = '컨설팅팀';
        mainCard.position = '과장';
        mainCard.email = 'test@example.com';
        mainCard.created_at = '2025-01-01T00:00:00Z';
        mainCard.updated_at = '2025-01-02T00:00:00Z';

        // Phone / Address / Image / User
        zz_Clvs_RE_Model_CardStack.PhoneNumber mobile = new zz_Clvs_RE_Model_CardStack.PhoneNumber();
        mobile.international_code = '+82';
        mobile.national_number = '1012345678';
        mobile.normalized_number = '+821012345678';

        zz_Clvs_RE_Model_CardStack.PhoneNumber fax = new zz_Clvs_RE_Model_CardStack.PhoneNumber();
        fax.international_code = '+82';
        fax.national_number = '261234567';
        fax.normalized_number = '+82261234567';

        zz_Clvs_RE_Model_CardStack.PhoneNumber tel = new zz_Clvs_RE_Model_CardStack.PhoneNumber();
        tel.international_code = '+82';
        tel.national_number = '221234567';
        tel.normalized_number = '+82221234567';

        zz_Clvs_RE_Model_CardStack.AddressInfo addr = new zz_Clvs_RE_Model_CardStack.AddressInfo();
        addr.cityAndState = '서울시 강남구';
        addr.detail = '어딘가 101동 1001호';

        zz_Clvs_RE_Model_CardStack.ImageUrl img = new zz_Clvs_RE_Model_CardStack.ImageUrl();
        img.front = 'https://example.com/front.png';
        img.back  = 'https://example.com/back.png';

        zz_Clvs_RE_Model_CardStack.User user = new zz_Clvs_RE_Model_CardStack.User();
        user.id = 999;
        user.email = 'user@example.com';
        user.created_at = '2025-01-01T00:00:00Z';
        user.updated_at = '2025-01-02T00:00:00Z';

        mainCard.mobile = mobile;
        mainCard.fax = fax;
        mainCard.tel = tel;
        mainCard.address = addr;
        mainCard.image_url = img;
        mainCard.user = user;

        stack.main_card = mainCard;

        // SubCard 리스트
        stack.sub_cards = new List<zz_Clvs_RE_Model_CardStack.SubCard>();
        zz_Clvs_RE_Model_CardStack.SubCard sub = new zz_Clvs_RE_Model_CardStack.SubCard();
        sub.id = 20;
        sub.name = '서브명함';
        sub.company = '서브회사';
        sub.department = '서브부서';
        sub.position = '대리';
        sub.email = 'sub@example.com';
        sub.mobile = mobile;
        sub.fax = fax;
        sub.address = addr;
        sub.image_url = img;
        sub.user = user;
        sub.created_at = '2025-01-01T00:00:00Z';
        sub.updated_at = '2025-01-02T00:00:00Z';
        stack.sub_cards.add(sub);

        // Memo 리스트
        stack.memos = new List<zz_Clvs_RE_Model_CardStack.Memo>();
        zz_Clvs_RE_Model_CardStack.Memo memo = new zz_Clvs_RE_Model_CardStack.Memo();
        memo.id = 30;
        memo.value = '메모 내용';
        memo.user = user;
        memo.created_at = '2025-01-01T00:00:00Z';
        memo.updated_at = '2025-01-02T00:00:00Z';
        stack.memos.add(memo);

        // Groups 리스트
        stack.groups = new List<zz_Clvs_RE_Model_CardStack.Groups>();
        zz_Clvs_RE_Model_CardStack.Groups g = new zz_Clvs_RE_Model_CardStack.Groups();
        g.id = 40;
        g.name = '그룹명';
        g.created_at = '2025-01-01T00:00:00Z';
        g.updated_at = '2025-01-02T00:00:00Z';
        stack.groups.add(g);

        // Team
        zz_Clvs_RE_Model_CardStack.Team team = new zz_Clvs_RE_Model_CardStack.Team();
        team.id = 50;
        team.name = '팀명';
        team.created_at = '2025-01-01T00:00:00Z';
        team.updated_at = '2025-01-02T00:00:00Z';
        stack.team = team;

        // Book
        zz_Clvs_RE_Model_CardStack.Book book = new zz_Clvs_RE_Model_CardStack.Book();
        book.id = 60;
        book.name = '주소록';
        book.created_at = '2025-01-01T00:00:00Z';
        book.updated_at = '2025-01-02T00:00:00Z';
        stack.book = book;

        // 최상위 리스트에 추가
        model.stacks.add(stack);

        Test.stopTest();


    }

}