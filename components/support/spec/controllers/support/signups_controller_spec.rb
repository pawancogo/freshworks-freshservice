require 'spec_helper'

RSpec.describe Support::SignupsController do
  include ContactFieldsHelper
  include Itil::ItilModuleHelper
  include Itil::MultiportalHelper
  include ClientHelper

    setup :activate_authlogic

  before(:each) do
    @account.features.send(:signup_link).create
    @account.contact_form.fields.find_by(name: "email").update(editable_in_signup: true)
    @notification = @account.email_notifications.find_by(notification_type: EmailNotification::USER_ACTIVATION)
    @notification.update(:requester_notification => true)
  end

  def signup_permission_denied(alignment: 'center', tag: '<br> ')
    "<div align= '#{alignment}'> #{I18n.t('flash.login.signup_permission_denied')}. #{tag}#{I18n.t('flash.login.contact_administrator')} </div>"
  end

  context "For signup without custom fields" do

    it "should display new signup page" do
      get :new
      response.should render_template 'support/signups/new'
      expect(response).to be_successful
    end

    it "should not display new signup page when user logged_in" do
      user = add_test_agent(@account)
      log_in(user)
      get :new
      should redirect_to "/support/login"
      expect(response).not_to be_successful
    end

    it "should be successfully create new user" do
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      post 'create', params: { :user => { :name => Faker::Name.name, :email => test_email } }
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      flash[:notice].should eql "Activation link has been sent to #{test_email}"
    end

    it "should be successfully create new user without activation email" do
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      @notification.update(:requester_notification => false)
      test_email = Faker::Internet.email
      post 'create', params: { :user => { :name => Faker::Name.name, :email => test_email } }
      flash[:notice].should eql "Successfully registered"
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
    end

    it 'should not create a new user without a email' do
      post :create, params: { user: { name: Faker::Name.name, email: '' } }
      expect(flash[:notice]).to eq(signup_permission_denied)
    end

    it "should not create a new user with an invalid email" do
      post :create, params: { :user => { :name => Faker::Name.name, :email => Faker::Lorem.sentence } }
      response.should render_template 'support/signups/new'
    end
  end

  context "V1 support portal" do
    before(:each) do
      Account.current.disable_support_v2
    end

    it 'should render support portal v1 page when signup_link feature is enabled' do
      Account.current.features.signup_link.create
      get :new
      expect(response).to render_template('support/signups/new')
    end

    it 'should render Forbidden when signup_link feature is disabled' do
      signup_feature = Account.current.features?(:signup_link)
      Account.current.features.signup_link.destroy if signup_feature
      get :new
      expect(response.body).to match("403 Forbidden")
      Account.current.features.signup_link.create
    end
  end

  context "V2 support portal" do
    before(:each) do
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    it 'should not create a new user without a email' do
      post :create, params: { user: { email: '' } }
      expect(flash[:notice]).to eq(signup_permission_denied(alignment: 'right', tag: ''))
    end

    it "should render v2 portal page when signup_link feature is enabled" do
      get :new
      response.should render_template 'support_v2'
    end

    it "should render Forbidden when signup_link feature is disabled" do
      signup_feature = Account.current.features?(:signup_link)
      Account.current.features.signup_link.destroy if signup_feature
      get :new
      expect(response.body).to match("403 Forbidden")
      Account.current.features.signup_link.create
    end

    it "should successfully create new user" do
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      @notification.update(requester_notification: true)
      post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      flash[:notice].should eql "Activation link has been sent to #{test_email}"
    end

    it "should successfully create new user with requester_notification as false" do
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      @notification.update(requester_notification: false)
      post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      flash[:notice].should eql "Successfully registered"
    end

    it "should redirect to signup page when captcha verification fails" do
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(false)
      post :create, params: { user: {name: Faker::Name.name, email: Faker::Internet.email } }
      response.should render_template 'support_v2'
    end

    it "should successfully create new user with alias flag" do
      allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      @notification.update(requester_notification: true)
      post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      flash[:notice].should eql "Activation link has been sent to #{test_email}"
    end
  end

  context "For signup with custom fields" do

    before(:each) do
      @portal = @account.main_portal
      custom_field_params.each do |field|
        params = cf_params(field)
        create_contact_field params
      end
    end

    it "should render new signup with custom fields" do
      @account.contact_form.fields.find_by(name: "job_title").update(editable_in_signup: true)
      get :new
      response.should render_template 'support/signups/new'
      expect(response).to be_successful
      @account.contact_form.customer_signup_contact_fields.each { |field| response.body.should =~ /#{field[:label_in_portal]}/ }
    end

    it "should create a new contact with custom fields" do
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      text = Faker::Lorem.words(number: 4).join(" ")
      para = Faker::Lorem.paragraph
      post :create, params: { :user => { :name => Faker::Name.name,
                               :email => test_email,
                               :custom_field => {:cf_linetext => text, :cf_testimony => para}
                             } }
      new_user = @account.user_emails.user_for_email(test_email)
      new_user.should be_an_instance_of(User)
      new_user.flexifield_without_safe_access.should_not be_nil
      new_user.send("cf_linetext").should eql(text)
      new_user.send("cf_testimony").should eql(para)
    end

    it "should strip-off invisible signup fields" do # only testimony and linetext fields are visiable(editable) in signup
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      text = Faker::Lorem.words(number: 4).join(" ")
      para = Faker::Lorem.paragraph
      name = Faker::Name.name
      post :create, params: { :user => { :name => name,
                               :custom_field => contact_params({:linetext => text, :testimony => para, :all_ticket => "false",
                                                 :agt_count => "34", :fax => Faker::PhoneNumber.phone_number, :url => Faker::Internet.url, 
                                                 :date => date_time, :category => "Tenth"}),
                               :email => test_email 
                              } }
      new_user = @account.user_emails.user_for_email(test_email)
      new_user.should be_an_instance_of(User)
      new_user.flexifield_without_safe_access.should_not be_nil

      # only visible fields are saved.
      new_user.send("cf_linetext").should eql(text)
      new_user.send("cf_testimony").should eql(para)

      # invisible fields have been striped off
      new_user.send("cf_category").should be_nil
      new_user.send("cf_agt_count").should be_nil
      new_user.send("cf_show_all_ticket").should be_nil
      new_user.send("cf_file_url").should be_nil
    end

    it "should not create a user if mandatory fields has null values" do
      test_email = Faker::Internet.email
      post :create, params: { :user => { :name => Faker::Name.name, :email => test_email,
                             :custom_field => {:cf_linetext => Faker::Lorem.words(number: 4).join(" "), :cf_testimony => ""}
                           } }
      @account.user_emails.user_for_email(test_email).should_not be_an_instance_of(User)
    end

    # # REGEX VALIDATION :
    # # custom_field "Linetext with regex validation" should either contain "desk" or "service" as a field value 
    # # if field_value doesn't contain either of these words, request should throw an error message as "invalid value"
    
    # it "should not create a new contact with invalid value in regex field" do
    #   test_email = Faker::Internet.email
    #   text = Faker::Lorem.words(number: 4).join(" ")
    #   post :create, :user => { :name => Faker::Name.name, :email => test_email,
    #                            :custom_field => {:cf_linetext => text, :cf_testimony => Faker::Lorem.paragraph, 
    #                                              :cf_linetext_with_regex_validation => "Freshkit" }
    #                          }
    #   response.body.should =~ /prohibited this user from being saved/
    #   response.body.should =~ /Linetext with regex validation is not valid/
    #   @account.user_emails.user_for_email(test_email).should_not be_an_instance_of(User)
    # end

    it "should create a new contact" do # single line text with regex validation.
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      text = Faker::Lorem.words(number: 4).join(" ")
      post :create, params: { :user => { :name => Faker::Name.name, :email => test_email,
                               :custom_field => {:cf_linetext => text, :cf_testimony => Faker::Lorem.paragraph, 
                                                 :cf_linetext_with_regex_validation => "Freshservice product" }
                             } }
      new_user = @account.user_emails.user_for_email(test_email)
      new_user.should be_an_instance_of(User)
      new_user.flexifield_without_safe_access.should_not be_nil
      new_user.send("cf_linetext").should eql(text)
      new_user.send("cf_linetext_with_regex_validation").should eql "Freshservice product"
    end
  end

  context "Create a user in sub portal" do
    before(:each) do
      @account.make_current
      @account.add_feature(:msp_plugin)
      @account.enable_skip_portal_cname_chk!
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        @department = create_itil_department
        @department1 = create_itil_department
        @portal1 = create_itil_portal(@department.id)
        @email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, department: @department)
        @email_config.save
        @email_config.active = true
        @email_config.save
        @portal2 = create_itil_portal(@department1.id)
        @notification.update(requester_notification: true)
      end
    end

    it "should trigger activation mail from sub portal email config if present" do
      request.host = @portal1.portal_url
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
        @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
        flash[:notice].should eql "Activation link has been sent to #{test_email}"
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        expect( job.size == 1 )
        job[0]["args"][0]["performable"].should include("user_activation")
        job[0]["args"][0]["performable"].should include("#{@email_config.reply_email}")
      end
    end

    it 'when account mode is msp should validate whether email can be mapped to any client' do
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      allow(controller).to receive(:find_workspace_by_domain).and_return('1')
      request.host = @portal1.portal_url

      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
      @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
      flash[:notice].should eql "Activation link has been sent to #{test_email}"
    end

    it 'when account mode is msp and sign up not allowed for this email domain' do
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      allow(controller).to receive(:find_workspace_by_domain).and_return(nil)
      allow(controller).to receive(:render_portal_page).and_return(true)
      request.host = @portal1.portal_url

      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
      @account.user_emails.user_for_email(test_email).should be(nil)
    end

    context 'when account is in msp mode', account_mode: :msp do
      before do
        allow(Account).to receive(:current).and_return(@account)
        @account.features.send(:signup_link).create
        allow_any_instance_of(Account).to receive(:support_v2_enabled?).and_return(true)
        allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      end
      let(:portal) { create_itil_portal(nil) }

      context 'when email is associated with a client' do
        let(:domain) { Faker::Internet.domain_word }
        before do
          request.host = portal.portal_url
          allow(controller).to receive(:render_support_v2).and_return(true)
          allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
        end

        context 'when client is active' do
          let(:client) { create_client }
          before do
            allow(controller).to receive(:find_workspace_by_domain).and_return(client.display_id.to_s)
            client.helpdesk_permissible_domains.create(domain: domain)
          end

          it 'should create a user' do
            post 'create', params: { user: { name: Faker::Name.name, email: "#{Faker::Internet.username}@#{domain}" } }
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'when client is inactive' do
          let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:inactive]) }
          before do
            allow(controller).to receive(:find_workspace_by_domain).and_return(client.display_id.to_s)
            client.helpdesk_permissible_domains.create(domain: domain)
          end

          it 'should not create a user' do
            post 'create', params: { user: { name: Faker::Name.name, email: "#{Faker::Internet.username}@#{domain}" } }
            expect(flash[:error]).to eq('Contact cannot be created in an inactive client')
          end
        end
      end
    end

    it "should trigger activation mail from account domain when email config not present" do
      request.host = @portal2.portal_url
      allow_any_instance_of(controller.class).to receive(:verify_recaptcha).and_return(true)
      test_email = Faker::Internet.email
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post 'create', params: { user: { name: Faker::Name.name, email: test_email } }
        @account.user_emails.user_for_email(test_email).should be_an_instance_of(User)
        flash[:notice].should eql "Activation link has been sent to #{test_email}"
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        expect( job.size == 1 )
        job[0]["args"][0]["performable"].should include("user_activation")
        job[0]["args"][0]["performable"].should include("#{@account.primary_email_config.reply_email}")
      end
    end
  end

  describe 'create user with invalid email' do
    context 'when the request format is HTML' do
      it 'redirects back with a flash error message' do
        request.env['HTTP_REFERER'] = '/support/signup'
        expect_any_instance_of(Support::SignupsController).to receive(:create).and_raise(ArgumentError, 'Invalid email format')
        post :create, params: { user: { name: Faker::Name.name, email: 'invalid-email@' } }, format: :html
        expect(flash[:error]).to eq(I18n.t(:'support.errors.invalid_input'))
        expect(response).to redirect_to('/support/signup')
      end
    end

    context 'when the request format is JSON' do
      it 'returns a JSON error with unprocessable_entity status' do
        expect_any_instance_of(Support::SignupsController).to receive(:create).and_raise(ArgumentError, 'Invalid email format')
        post :create, params: { user: { name: Faker::Name.name, email: 'invalid-email@' } }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors']['base']).to include(I18n.t(:'support.errors.invalid_input'))
      end
    end
  end
end
