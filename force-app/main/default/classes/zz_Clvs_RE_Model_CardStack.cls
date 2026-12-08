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

public with sharing class zz_Clvs_RE_Model_CardStack {

    public zz_Clvs_RE_Model_CardStack() { }

    public List<Stack> stacks = new List<Stack>();
    public MetaInfo metainfo = new MetaInfo();

    public class Stack {
        public Integer id;
        public MainCard main_card = new MainCard();
        public List<SubCard> sub_cards = new List<SubCard>();
        public List<Memo> memos = new List<Memo>();
        public List<Groups> groups = new List<Groups>();
        public Team team = new Team();
        public Book book = new Book();
        public String created_at;
        public String updated_at;
        public String trashed_at;
        public String deleted_at;
    }

    public class MainCard {
        public Integer id;
        public String name;
        public String company;
        public String department;
        public String position;
        public PhoneNumber mobile = new PhoneNumber();
        public PhoneNumber fax = new PhoneNumber();
        public PhoneNumber tel = new PhoneNumber();
        public String email;
        public AddressInfo address = new AddressInfo();
        public ImageUrl image_url = new ImageUrl();
        public User user = new User();
        public String created_at;
        public String updated_at;
    }

    public class SubCard {
        public Integer id;
        public String name;
        public String company;
        public String department;
        public String position;
        public PhoneNumber mobile = new PhoneNumber();
        public PhoneNumber fax = new PhoneNumber();
        public String email;
        public AddressInfo address = new AddressInfo();
        public ImageUrl image_url = new ImageUrl();
        public User user = new User();
        public String created_at;
        public String updated_at;
    }

    public class Memo {
        public Integer id;
        public String value;
        public User user = new User();
        public String created_at;
        public String updated_at;
    }

    public class Groups {
        public Integer id;
        public String name;
        public String created_at;
        public String updated_at;
    }

    public class Team {
        public Integer id;
        public String name;
        public String created_at;
        public String updated_at;
    }

    public class Book {
        public Integer id;
        public String name;
        public String created_at;
        public String updated_at;
    }

    public class PhoneNumber {
        public String international_code;
        public String national_number;
        public String normalized_number;
    }

    public class AddressInfo {
        public String cityAndState;
        public String detail;
    }


    public class ImageUrl {
        public String front;
        public String back;
    }

    public class User {
        public Integer id;
        public String email;
        public String created_at;
        public String updated_at;
    }

    public class MetaInfo {
        public Integer page;
        public Integer per;
        public Integer total_count;
        public Integer total_pages;
    }
}