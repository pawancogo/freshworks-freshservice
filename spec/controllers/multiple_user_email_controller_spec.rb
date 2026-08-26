require 'spec_helper'

RSpec.describe Itil::RequestersController do
  include S3Helper

  setup :activate_authlogic

  before(:each) do
    login_admin
    @account.reload
    @user_count = @account.users.all.size
    stub_s3_writes
  end

  before_all do
    @account.reload
    @key_state = mue_key_state(@account)
    enable_mue_key(@account)
    @account.reload
    @sample_contact = FactoryBot.build(:user, :account => @acc, :phone => "23423423434", :email => Faker::Internet.email,
                              :user_role => SpecConstants::CUSTOM_ROLE)
    @sample_contact.save
    @active_contact = FactoryBot.build(:user, :name => "1111", :account => @acc, :phone => "234234234234234", :email => Faker::Internet.email,
                              :user_role => SpecConstants::CUSTOM_ROLE, :active => true)
    @active_contact.save
  end  

  it "should create for wrong params with MUE feature" do
    test_email = Faker::Internet.email
    post :create, params: { :user => { :name => Faker::Name.name, :email => test_email , :time_zone => "Chennai", :language => "en" } }
    @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
    u = @account.user_emails.user_for_email(test_email)
    @account.users.all.size.should eql @user_count+1
  end

  it "should create for without email with MUE feature" do
    test_email = Faker::Internet.email
    post :create, params: { :user => { :name => Faker::Name.name, :phone => "7129837192381231" , :time_zone => "Chennai", :language => "en" } }
    @account.reload
    @account.users.all.size.should eql @user_count+1
    @account.users.find_by(phone: "7129837192381231").should be_an_instance_of(User)
  end

  it "should not create for no attributes with MUE feature" do
    test_email = Faker::Internet.email
    post :create, params: { :user => { :name => Faker::Name.name, :time_zone => "Chennai", :language => "en" } }
    @account.reload
    @account.users.all.size.should eql @user_count
    response.body.should =~ /Please enter a valid email address/  
  end

  it "should not create for blank primary email with MUE feature" do
    test_email = Faker::Internet.email
    post :create, params: { :user => { :name => Faker::Name.name, :user_emails_attributes => {
                                                        "0" => { "email"=>"", "_destroy"=>"", "primary_role" => "1"}, 
                                                        },
                                                        :time_zone => "Chennai", :language => "en" } }

    @account.reload
    @account.users.all.size.should eql @user_count
    response.body.should =~ /Please enter a valid email address/ 
  end

  it "should create for blank secondary email with MUE feature" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { user: { name: Faker::Name.name, user_emails_attributes: {
                                                          "0": { "email": test_email, "_destroy": "", "primary_role": "1"},
                                                          "1": { "email": "", "_destroy": ""}},
                                                          time_zone: "Chennai", language: "en" } }

      @account.reload
      @account.users.all.size.should eql @user_count + 1
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      u = @account.user_emails.user_for_email(test_email)
      queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:deliver_emails)
      job = Sidekiq::Queues.jobs_by_queue[queue_name]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should create new contact with MUE UI" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { user: { name: Faker::Name.name, user_emails_attributes: {
                                                          "0": { "email": test_email, "_destroy": "", "primary_role": "1"},
                                                          "1": { "email": Faker::Internet.email, "_destroy": ""}
                                                        }
                          } }
      @account.reload
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      @account.users.all.size.should eql @user_count + 1
      u = @account.user_emails.user_for_email(test_email)
      queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:deliver_emails)
      job = Sidekiq::Queues.jobs_by_queue[queue_name]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should create new contact with MUE UI without primary email" do
    test_email = Faker::Internet.email
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { user: { name: Faker::Name.name, user_emails_attributes: {
                                                          "0": { "email": test_email, "_destroy": ""},
                                                          "1": { "email": Faker::Internet.email, "_destroy": ""}
                                                        }
                          } }
      @account.reload
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      @account.users.all.size.should eql @user_count + 1
      u = @account.user_emails.user_for_email(test_email)
      queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:deliver_emails)
      job = Sidekiq::Queues.jobs_by_queue[queue_name]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.get_name_for_email)
      job[0]["args"][0]["performable"].should include("user_activation")
    end
  end

  it "should add a email to contact" do
    Sidekiq::Worker.clear_all
    user1 = add_user_with_multiple_emails(@account, 1)
    test_email = Faker::Internet.email
    put :update, params: { :id => user1.id, :user=>{:name => user1.name, :user_emails_attributes => {
                                                        "0" => { "email"=>user1.email, "_destroy"=>"", "id" => user1.primary_email.id}, 
                                                        "1" => { "email"=>user1.user_emails.last.email, "_destroy"=>"", "id" => user1.user_emails.last.id},
                                                        "2" => { "email"=>test_email, "_destroy"=>""}
                                                      }                            
                         } }
    user1.reload
    user1.user_emails.find_by(email: test_email).should be_an_instance_of(UserEmail)
    user1.user_emails.size.should eql 3
    @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
    u = @account.user_emails.user_for_email(test_email)
    Sidekiq::Worker.jobs.select{ |process_id, thread_id| 
      if process_id == Workers::AddRequesterToGroups
        thread_id[0]["args"][0]["action"].eql?("remove_and_add") && thread_id[0]["args"][0]["id"].eql?(u.id) && thread_id[0]["args"][0]["source"].eql?("itil_user_update")
      end  
    }
  end

  it "should update a secondary email" do
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      user1 = add_user_with_multiple_emails(@account, 1)
      test_email = Faker::Internet.email
      put :update, params: { id: user1.id, user: { name: user1.name, user_emails_attributes: {
        "0": { "email": user1.email, "_destroy": "", "id": user1.primary_email.id},
        "1" => { "email": test_email, "_destroy": "", "id": user1.user_emails.last.id} }
      } }
      user1.reload
      user1.user_emails.find_by(email: test_email).should be_an_instance_of(UserEmail)
      user1.user_emails.size.should eql 2
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      u = @account.user_emails.user_for_email(test_email)
      queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:deliver_emails)
      job = Sidekiq::Queues.jobs_by_queue[queue_name]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include(u.name)
      job[0]["args"][0]["performable"].should include("email_activation")
    end
  end

  it "should delete a secondary email" do
    user1 = add_user_with_multiple_emails(@account, 1)
    test_email = Faker::Internet.email
    case_email = user1.user_emails.last.email
    put :update, params: { :id => user1.id, :user=>{:name => user1.name, :user_emails_attributes => {
                                                        "0" => { "email"=>user1.email, "_destroy"=>"", "id" => user1.primary_email.id}, 
                                                        "1" => { "email"=>user1.user_emails.last.email, "_destroy"=>"1", "id" => user1.user_emails.last.id},
                                                        "2" => { "email"=>test_email, "_destroy"=>""}
                                                      }                            
                         } }
    user1.reload
    user1.user_emails.find_by(email: test_email).should be_an_instance_of(UserEmail)
    user1.user_emails.size.should eql 2
    @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
    @account.user_emails.user_for_email(case_email).should be nil
  end

  # it "should delete all emails and add no other details" do
  #   user1 = add_user_with_multiple_emails(@account, 1)
  #   user1.phone = nil
  #   user1.mobile = nil
  #   user1.save
  #   case_email = user1.user_emails.last.email
  #   del_email = user1.email
  #   put :update, :id => user1.id, :user=>{:name => user1.name, :user_emails_attributes => {
  #                                                       "0" => { "email"=>user1.email, "_destroy"=>"1", "id" => user1.primary_email.id, "primary_role" => "1"}, 
  #                                                       "1" => { "email"=>user1.user_emails.last.email, "_destroy"=>"1", "id" => user1.user_emails.last.id}
  #                                                     }                            
  #                        }
  #   user1.reload
  #   # response.body.should =~ /Please enter at least one contact detail/
  #   user1.user_emails.size.should eql 2
  #   user1[:email].should eql del_email
  #   @account.user_emails.user_for_email(case_email).should be_an_instance_of(User)
  #   @account.user_emails.user_for_email(del_email).should be_an_instance_of(User)
  # end

  it "should verify email" do
    Sidekiq::Worker.clear_all
    u = add_user_with_multiple_emails(@account, 3)
    u.active = true
    u.save
    u.reload
    put :verify_email, params: { id: u.id, :email_id => u.user_emails.last.id }, :format => 'js'
    Sidekiq::Worker.jobs.select{ |process_id, thread_id| 
      if process_id == Workers::AddRequesterToGroups
        thread_id[0]["args"][0]["action"].eql?("remove_and_add") && thread_id[0]["args"][0]["id"].eql?(u.id) && thread_id[0]["args"][0]["source"].eql?("itil_user_update")
      end  
    }
  end

end