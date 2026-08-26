# frozen_string_literal: true
require 'spec_helper'

describe Admin::EmailConfigsController do
  include TicketHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include EmailConfigsHelper
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper
  include Itil::RouteHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include ClientHelper

  setup :activate_authlogic

  before(:each) do
    set_default_email_configs
    login_admin
  end

  it "should make the given email_config as primary" do
    previous_primary_email_config = @account.primary_email_config
    email_config_attrs = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: true, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id).attributes.compact
    email_config_attrs['created_at'] = Time.current
    email_config_attrs['updated_at'] = Time.current
    EmailConfig.upsert_all([email_config_attrs])
    email_config = EmailConfig.find_by(reply_email: email_config_attrs['reply_email'])
    put :make_primary, params: { id: email_config.id }
    email_config.reload.primary_role.should eql true
    put :make_primary, params: { id: previous_primary_email_config.id }
    email_config.destroy
  end

  context 'survey serv' do
    it 'should enqueue survey trigger collector worker to update email config' do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      previous_primary_email_config = @account.primary_email_config
      email_config_attrs = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: true, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id).attributes.compact
      email_config_attrs['created_at'] = Time.current
      email_config_attrs['updated_at'] = Time.current
      EmailConfig.upsert_all([email_config_attrs])
      email_config = EmailConfig.find_by(reply_email: email_config_attrs['reply_email'])
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        put :make_primary, params: { id: email_config.id }
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
        expect(job).not_to be_nil
      end
      email_config.reload.primary_role.should eql true
      put :make_primary, params: { id: previous_primary_email_config.id }
    ensure
      email_config.destroy
    end

    it 'should not enqueue survey trigger collector worker to update email config' do
      previous_primary_email_config = @account.primary_email_config
      email_config_attrs = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: true, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id).attributes.compact
      email_config_attrs['created_at'] = Time.current
      email_config_attrs['updated_at'] = Time.current
      EmailConfig.upsert_all([email_config_attrs])
      email_config = EmailConfig.find_by(reply_email: email_config_attrs['reply_email'])
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        put :make_primary, params: { id: email_config.id }
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
        expect(job).to be_nil
      end
      email_config.reload.primary_role.should eql true
      put :make_primary, params: { id: previous_primary_email_config.id }
    ensure
      email_config.destroy
    end
  end

  it "should not make unverify email_config as primary" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: false, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save(validate: false)
    put :make_primary, params: { id: email_config.id }
    flash[:warning].should eql I18n.t('flash.email_settings.make_primary.failure')
  end

  # DKIM test cases start
  it "should create email config and not dkim config" do
    post :create, params: get_email_config_params
    dc = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dc).to be_nil
  end

  it "should create email config and dkim config" do
    @domain = @domain.upcase
    @email = "#{@name}@#{@domain}.com"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dc).not_to be_nil
    expect( dc.email_domain == "#{@domain}.com".downcase )
    expect( dc.status == 0 )
  ensure
    ec.destroy
  end

  it "should not create dkim config for public domain with subdomain matches" do
    @domain = "test.#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][0]}"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_nil
    expect(dc).to be_nil
  ensure
    ec.destroy
  end

  it "should not create dkim config for public domain match case" do
    @domain = "#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][2]}"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_nil
    expect(dc).to be_nil
  ensure
    ec.destroy
  end

  it "should create dkim config for public domain with subdomain matches" do
    @domain = "#{Time.now.to_i}#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][0]}"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_eql(dc.id)
  ensure
    ec.destroy
  end

  it "should create dkim config for public domain with subdomain matches" do
    @domain = "test.#{Time.now.to_i}#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][0]}"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_eql(dc.id)
  ensure
    ec.destroy
  end

  it "should create dkim config for substring matches in the domain with special character eg., test.a-public_domain.com" do
    @domain = "test.#{Time.now.to_i}-#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][0]}"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_eql(dc.id)
  ensure
    ec.destroy
  end

  it "should create dkim config for substring matches in the domain with special character eg., test.a-public_domain.com.test" do
    @domain = "test.#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][0]}.co"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_eql(dc.id)
  ensure
    ec.destroy
  end

  it "should create dkim config for substring matches in the domain with special character eg., a-public_domain.com" do
    @domain = "#{Time.now.to_i}-#{EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][0]}"
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    dc = @account.dkim_configs.find_by(email_domain: @domain)
    expect(ec.reload.dkim_config_id).to be_eql(dc.id)
  ensure
    ec.destroy
  end

  it "should create two email configs with same domain and update dkim config" do
    create_email_config_with_dkim_config
    @email = "#{Faker::Internet.user_name}@#{@domain}.com"
    dc = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    post :create, params: get_email_config_params
    email_config2 = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: email_config2.activator_token }
    expect(email_config2.reload.dkim_config_id).to be_eql(dc.id)
  ensure
    email_config2.destroy
  end

  it "should create email config and delete dkim config" do
    post :create, params: get_email_config_params
    ec = @account.all_email_configs.find_by(reply_email: @email)
    get :register_email, params: { activation_code: ec.activator_token }
    delete :destroy, params: { id: ec.id }
    dc = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dc).to be_nil
  ensure
    ec.destroy
  end

  it "should create email config and dkim config should not be deleted" do
    email_config1 = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: email_config1.activator_token }
    @email = "#{Faker::Internet.user_name}@#{@domain}.com"
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    email_config2 = create_email_config_with_dkim_config(dkim_config)
    get :register_email, params: { activation_code: email_config2.activator_token }
    delete :destroy, params: { id: email_config2.id }
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dkim_config).not_to be_nil
    delete :destroy, params: { id: email_config1.id }
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dkim_config).to be_nil
  end

  it "should delete dkim config when email config updated to another domain" do
    ec = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: ec.activator_token }
    dkim_domain = @domain
    set_default_email_configs
    params = get_email_config_params
    params[:id] = ec.id
    put :update, params: params
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{dkim_domain}.com")
    expect(dkim_config).to be_nil
    expect(ec.reload.dkim_config_id).to be_nil
  ensure
    ec.destroy
  end

  it "should delete dkim config when email config updated to verified custom domain" do
    ec = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: ec.activator_token }
    dkim_domain = @domain
    @domain = EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][2]
    @email = "#{@name}@#{@domain}"
    params = get_email_config_params
    params[:id] = ec.id
    put :update, params: params
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{dkim_domain}.com")
    expect(dkim_config).to be_nil
    expect(ec.reload.dkim_config_id).to be_nil
  ensure
    ec.destroy
  end

  it "should not delete dkim config when email config updated to verified custom domain" do
    email_config1 = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: email_config1.activator_token }
    dkim_domain = @domain
    set_default_email_configs
    @domain = dkim_domain
    @email = "#{@name}@#{@domain}.com"
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    email_config2 = create_email_config_with_dkim_config(dkim_config)
    get :register_email, params: { activation_code: email_config2.activator_token }
    @domain = EMAIL_SERVICE_CONFIG[:dkim][:exclude_domain][2]
    @email = "#{@name}@#{@domain}"
    params = get_email_config_params
    params[:id] = email_config1.id
    put :update, params: params
    expect(dkim_config.reload).not_to be_nil
    expect(email_config1.reload.dkim_config_id).to be_nil
  ensure
    email_config1.destroy
    email_config2.destroy
  end

  it "should create and update email_config with dkim config empty state" do
    email_config1 = create_email_config_with_dkim_config
    @email = "#{Faker::Internet.user_name}@#{@domain}.com"
    dkim_domain = @domain
    set_default_email_configs
    email_config2 = create_email_config_with_dkim_config
    @domain = dkim_domain
    @email = "#{@name}@#{@domain}.com"
    params = get_email_config_params
    params[:id] = email_config2.id
    put :update, params: params
    expect(email_config2.reload.dkim_config_id).to be_nil
  ensure
    email_config1.destroy
    email_config2.destroy
  end

  it "should not delete dkim config when email config updated from default to custom server if more than one email config with same domain present" do
    email_config1 = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: email_config1.activator_token }
    @email = "#{Faker::Internet.user_name}@#{@domain}.com"
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    email_config2 = create_email_config_with_dkim_config(dkim_config)
    get :register_email, params: { activation_code: email_config2.activator_token }
    params = oauth_custom_mailbox_params({ username: email_config2.reply_email })
    params[:id] = email_config2.id
    allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
    put :update, params: params
    expect(dkim_config.reload).not_to be_nil
    expect(email_config2.reload.dkim_config_id).to be_nil
  end

  it "should delete dkim config when email config updated from default to custom server" do
    @email = "#{@name}@#{@domain.upcase}.com"
    ec = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: ec.activator_token }
    params = oauth_custom_mailbox_params({ username: ec.reply_email })
    params[:id] = ec.id
    allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
    put :update, params: params
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dkim_config).to be_nil
    expect(ec.reload.dkim_config_id).to be_nil
  end

  it "should delete dkim config when email config updated from default to custom server with different domain" do
    ec = create_email_config_with_dkim_config
    get :register_email, params: { activation_code: ec.activator_token }
    username = Faker::Internet.email
    params = oauth_custom_mailbox_params({ username: username })
    params[:id] = ec.id
    allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
    put :update, params: params
    dkim_config = @account.dkim_configs.find_by(email_domain: "#{@domain}.com")
    expect(dkim_config).to be_nil
    expect(ec.reload.dkim_config_id).to be_nil
  end
  # DKIM test cases end

  it 'should not able to create default mailbox using public domain' do
    @domain = MailboxConstants::PUBLIC_EMAIL_DOMAINS[0]
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    flash[:warning].should eql I18n.t('email_configs.default_mailbox_public_domain_error_v2')
    response.should render_template "admin/email_configs/new"
  end

  it 'should not able to create default mailbox using public domain and validate the enhanced mailbox text' do
    @domain = MailboxConstants::PUBLIC_EMAIL_DOMAINS[0]
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    flash[:warning].should eql I18n.t('email_configs.default_mailbox_public_domain_error_v2')
    response.should render_template "admin/email_configs/new"
  ensure
  end

  it 'should not able to update any existing default mailbox to mailbox with public domain' do
    ec = create_email_config({reply_email: @email})
    @domain = MailboxConstants::PUBLIC_EMAIL_DOMAINS[0]
    @email = "#{@name}@#{@domain}"
    params = get_email_config_params
    params[:id] = ec.id
    put :update, params: params
    flash[:warning].should eql I18n.t('email_configs.default_mailbox_public_domain_error_v2')
    response.should render_template "admin/email_configs/edit"
  end

  it 'should able to create default mailbox using non-public domain' do
    @domain = 'myowndomain.com'
    @email = "#{Faker::Internet.user_name}@#{@domain}"
    post :create, params: get_email_config_params
    flash[:notice].should eql I18n.t('email_configs.email_added_succ_msg_v2')
    response.should redirect_to '/admin/email_configs'
  end

  it 'should able to create mailbox and validate the enhanced mailbox text' do
    post :create, params: get_email_config_params
    expect(flash[:notice]).to eq(I18n.t('email_configs.email_added_succ_msg_v2'))
    response.should redirect_to '/admin/email_configs'
  ensure
  end

  it 'should able to update any existing default mailbox to mailbox with non-public domain' do
    ec = create_email_config({reply_email: @email})
    @domain = 'myowndomain.com'
    @email = "#{@name}@#{@domain}"
    params = get_email_config_params
    params[:id] = ec.id
    put :update, params: params
    flash[:notice].should eql I18n.t('email_configs.mailbox_update_success')
    response.should redirect_to '/admin/email_configs'
  end

  it 'should update the mailbox and validate the enhanced mailbox text' do
    ec = create_email_config({reply_email: @email})
    params = get_email_config_params
    params[:id] = ec.id
    put :update, params: params
    flash[:notice].should eql I18n.t('email_configs.mailbox_update_success')
    expect(ec.reload.name).to eq(params[:email_config][:name])
    response.should redirect_to '/admin/email_configs'
  ensure
  end

  # Creating new email configs with and without custom mailbox
  it "should create a new email config without custom mailbox" do
    get :index
    response.should render_template("admin/email_configs/index")
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: { email_config: {   name: Faker::Name.name,
                                        reply_email: @email,
                                        group_id: "",
                                        to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
                                        smtp_mailbox_attributes: { _destroy: "1",
                                                                      server_name: +"smtp.gmail.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{@email}",
                                                                      password: "",
                                                                      domain: +""
                                                                    },
                                        imap_mailbox_attributes: { _destroy: "1",
                                                                      server_name: +"imap.gmail.com",
                                                                      port: "993",
                                                                      use_ssl: "true",
                                                                      delete_from_server: "0",
                                                                      authentication: "plain",
                                                                      user_name: +"#{@email}",
                                                                      password: "",
                                                                      folder: "inbox"
                                                                    }
                                        }
                    }
      new_email_config = @account.all_email_configs.find_by(reply_email: @email)
      new_email_config.should be_an_instance_of(EmailConfig)
      new_email_config.imap_mailbox.should be_nil
      new_email_config.smtp_mailbox.should be_nil
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("activation_instructions")
      job[0]["args"][0]["performable"].should include("AR:EmailConfig:#{new_email_config.id}")
    end
  end

  # validate mailbox cases
  it 'should throw an error while validate mailbox settings and mailbox folder is invalid' do
    allow(controller).to receive(:verify_using_service).and_return({
      'RequestId': SecureRandom.hex(24),
      'custom_mailbox_incoming' => {
        'Status' => 'Failure',
         'Message' => 'Error while verifying connectivity. Error:standard-folder folder = Inbox1 -not found',
         'Error' => 'FOLDER_NOT_FOUND'
      },
      'custom_mailbox_outgoing' => {
          'Status' => 'Success'
      }
    })
    post :validate_mailbox_details, params: oauth_custom_mailbox_params({ username: Faker::Internet.email, imap_oauth: 'false', smtp_oauth: 'false' })
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.folder_not_found', type: 'IMAP'))
  end

  it "should validate the custom mailbox settings for oauth mailbox along with feature custom_mailbox_enhancements" do
    Account.current.enable_custom_mailbox_enhancements!
    body_hash = { 'RequestId': SecureRandom.hex(24), 'custom_mailbox_incoming' => { 'Status' => 'Success' }, 'custom_mailbox_outgoing' => { 'Status' => 'Success' } }
    res = Struct.new(:code, :body).new(200, body_hash.to_json)
    allow(controller).to receive(:get_refresh_token).and_return(SecureRandom.hex(24))
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(res)
    post :validate_mailbox_details, params: oauth_custom_mailbox_params
    result = JSON.parse(response.body)
    result['success'].should be true
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should throw an error while validate mailbox settings and verify failure response when custom_mailbox_enhancements is enabled' do
    Account.current.enable_custom_mailbox_enhancements!
    allow(controller).to receive(:verify_using_service).and_return({
      'RequestId': SecureRandom.hex(24),
      'custom_mailbox_incoming' => {
        'Status' => 'Failure',
        'Message' => 'authentication failure',
        'Error' => 'AUTHENTICATION_FAILURE'
      },
      'custom_mailbox_outgoing' => {
        'Status' => 'Failure',
        'Message' => 'authentication failure',
        'Error' => 'AUTHENTICATION_FAILURE'
      }
    })
    post :validate_mailbox_details, params: oauth_custom_mailbox_params({ username: Faker::Internet.email, imap_oauth: 'false', smtp_oauth: 'false' })
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['imap_error']).to be_eql('authentication_failure')
    expect(result['smtp_error']).to be_eql('authentication_failure')
    expect(result['msg']).to be_eql("#{I18n.t('mailbox.custom_smtp.authentication_failure', type: 'IMAP')}</br>#{I18n.t('mailbox.custom_smtp.authentication_failure', type: 'SMTP')}")
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should throw an error while validate mailbox settings and service raise the exception' do
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise('Exception')
    post :validate_mailbox_details, params: oauth_custom_mailbox_params({ username: Faker::Internet.email, imap_oauth: 'false', smtp_oauth: 'false' })
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.unknown_error', type: ''))
  end

  it 'should throw an error while validate mailbox settings when refresh token is missing' do
    allow(controller).to receive(:get_refresh_token).and_return(nil)
    post :validate_mailbox_details, params: oauth_custom_mailbox_params
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.refresh_token_missing'))
  end

  it 'should throw an error while validate mailbox settings when refresh token is missing along with feature custom_mailbox_enhancements' do
    Account.current.enable_custom_mailbox_enhancements!
    allow(controller).to receive(:get_refresh_token).and_return(nil)
    post :validate_mailbox_details, params: oauth_custom_mailbox_params
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['imap_error']).to be_eql('refresh_token_missing')
    expect(result['smtp_error']).to be_eql('refresh_token_missing')
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.refresh_token_missing'))
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should throw an error while validate mailbox settings when service raise the exception along with feature custom_mailbox_enhancements' do
    Account.current.enable_custom_mailbox_enhancements!
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise('Exception')
    post :validate_mailbox_details, params: oauth_custom_mailbox_params({ username: Faker::Internet.email, imap_oauth: 'false', smtp_oauth: 'false' })
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['imap_error']).to be_eql('unknown_error')
    expect(result['smtp_error']).to be_eql('unknown_error')
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.unknown_error', type: ''))
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should throw an error while validate mailbox settings and service is unavailable' do
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new(:test_handler))
    post :validate_mailbox_details, params: oauth_custom_mailbox_params({ username: Faker::Internet.email, imap_oauth: 'false', smtp_oauth: 'false' })
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.unknown_error', type: ''))
  end

  it 'should throw an error while validate mailbox settings and service is unavailable along with feature custom_mailbox_enhancements' do
    Account.current.enable_custom_mailbox_enhancements!
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new(:test_handler))
    post :validate_mailbox_details, params: oauth_custom_mailbox_params({ username: Faker::Internet.email, imap_oauth: 'false', smtp_oauth: 'false' })
    result = JSON.parse(response.body)
    result['success'].should be false
    expect(result['imap_error']).to be_eql('service_unavailable')
    expect(result['smtp_error']).to be_eql('service_unavailable')
    expect(result['msg']).to include(I18n.t('mailbox.custom_smtp.unknown_error', type: ''))
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it "should validate the custom mailbox settings for normal mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
      "RequestId": SecureRandom.hex(24),
      "custom_mailbox_incoming" => {
        "Status" => "Success"
      },
      "custom_mailbox_outgoing" => {
          "Status" => "Success"
      }
    })
    post :validate_mailbox_details, params: {
                                      email_config: {
                                        name: Faker::Name.name,
                                        reply_email: mailbox_username,
                                        group_id: "",
                                        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                        smtp_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"smtp.gmail.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{mailbox_username}",
                                                                      password: mailbox_password,
                                                                      domain: +"freshservice.com"
                                                                    },
                                        imap_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"imap.gmail.com",
                                                                      port: "993",
                                                                      use_ssl: "true",
                                                                      delete_from_server: "0",
                                                                      authentication: "cram-md5",
                                                                      user_name: +"#{support_email_id}",
                                                                      password: mailbox_password,
                                                                      folder: "inbox"
                                                                    }
                                        }
                                    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should validate the custom mailbox settings for normal mailbox with additional spaces" do
    mailbox_username = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
      "RequestId": SecureRandom.hex(24),
      "custom_mailbox_incoming" => {
        "Status" => "Success"
      },
      "custom_mailbox_outgoing" => {
          "Status" => "Success"
      }
    })
    email_config_params = oauth_custom_mailbox_params({ username: "  #{mailbox_username}  ", smtp_server_name: "  smtp.gmail.com  ", domain: "  freshservice.com  ", imap_server_name: "  imap.gmail.com  ", imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:reply_email] = mailbox_username
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
    post :validate_mailbox_details, params: { email_config: email_config_params[:email_config] }
    result = JSON.parse(response.body)
    result["success"].should be true
    expect(result["imap_user_name"]).to be_eql(mailbox_username)
    expect(result["smtp_user_name"]).to be_eql(mailbox_username)
  end

  it "should validate the custom mailbox settings for normal mailbox with custom timeout" do
    @account.enable_mailbox_custom_timeout!
    expect(controller).to receive(:verify_using_service).with(hash_including(custom_connection_timeout: MailboxValidator::MAILBOX_TIMEOUT)).at_least(:twice).and_return({
      'RequestId': SecureRandom.hex(24),
      'custom_mailbox_incoming' => {
        'Status' => 'Success'
      },
      'custom_mailbox_outgoing' => {
          'Status' => 'Success'
      }
    })
    email_config_params = oauth_custom_mailbox_params({imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
    post :validate_mailbox_details, params: { email_config: email_config_params[:email_config] }
    result = JSON.parse(response.body)
    result['success'].should be true
  end

  it "should validate the custom mailbox settings for outgoing only configuration" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    allow(controller).to receive(:verify_using_service).and_return({
      "RequestId": SecureRandom.hex(24),
      "custom_mailbox_incoming" => {
        "Status" => "Success"
      },
      "custom_mailbox_outgoing" => {
          "Status" => "Success"
      }
    })
    post :validate_mailbox_details, params: {
                                      email_config: {
                                        name: Faker::Name.name,
                                        reply_email: mailbox_username,
                                        group_id: "",
                                        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                        smtp_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"smtp.gmail.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{mailbox_username}",
                                                                      password: mailbox_password,
                                                                      domain: +"freshservice.com"
                                                                    },
                                        imap_mailbox_attributes: { _destroy: 1,
                                                                      server_name: +'',
                                                                      port: '',
                                                                      use_ssl: "true",
                                                                      delete_from_server: '',
                                                                      authentication: '',
                                                                      user_name: +'',
                                                                      password: '',
                                                                      folder: ''
                                                                    }
                                        }
                                    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should validate the custom mailbox settings for outgoing only configuration with additional spaces" do
    mailbox_username = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
      "RequestId": SecureRandom.hex(24),
      "custom_mailbox_outgoing" => {
          "Status" => "Success"
      }
    })
    email_config_params = oauth_custom_mailbox_params({ username: "  #{mailbox_username}  ", smtp_server_name: "  smtp.gmail.com  ", domain: "  freshservice.com  ", imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:reply_email] = mailbox_username
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config].delete(:imap_mailbox_attributes)
    email_config_params[:email_config][:imap_mailbox_attributes] = { _destroy: '1' }
    post :validate_mailbox_details, params: { email_config: email_config_params[:email_config] }
    result = JSON.parse(response.body)
    result["success"].should be true
    expect(result["imap_user_name"]).to be_eql("")
    expect(result["smtp_user_name"]).to be_eql(mailbox_username)
  end

  it "should validate the custom mailbox settings for oauth shared mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
      "RequestId": SecureRandom.hex(24),
      "custom_mailbox_incoming" => {
        "Status" => "Success",
        "Username" => mailbox_username,
        "IsSharedMailbox" => true
      },
      "custom_mailbox_outgoing" => {
          "Status" => "Success",
          "Username" => support_email_id,
          "IsSharedMailbox" => true
      }
    })
    allow(controller).to receive(:get_refresh_token).and_return(SecureRandom.hex(24))
    post :validate_mailbox_details, params: {
                                      oauth: 'true',
                                      email_config: {
                                        name: Faker::Name.name,
                                        reply_email: mailbox_username,
                                        group_id: "",
                                        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                        smtp_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"smtp.gmail.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{mailbox_username}",
                                                                      password: mailbox_password,
                                                                      domain: +"freshservice.com"
                                                                    },
                                        imap_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"imap.gmail.com",
                                                                      port: "993",
                                                                      use_ssl: "true",
                                                                      delete_from_server: "0",
                                                                      authentication: "cram-md5",
                                                                      user_name: +"#{support_email_id}",
                                                                      password: mailbox_password,
                                                                      folder: "inbox"
                                                                    }
                                        }
                                    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should validate incoming and outgoing shared custom mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
                                                                     "RequestId": SecureRandom.hex(24),
                                                                     "custom_mailbox_incoming" => {
                                                                       "Status" => "Success",
                                                                       "Username" => support_email_id,
                                                                       "IsSharedMailbox" => true
                                                                     },
                                                                     "custom_mailbox_outgoing" => {
                                                                       "Status" => "Success",
                                                                       "Username" => support_email_id
                                                                     }
                                                                   })
    allow(controller).to receive(:get_refresh_token).and_return(SecureRandom.hex(24))
    post :validate_mailbox_details, params: {
      oauth: 'true',
      email_config: {
        name: Faker::Name.name,
        reply_email: mailbox_username,
        group_id: "",
        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
        smtp_mailbox_attributes: { _destroy: 0,
                                   server_name: +"smtp.gmail.com",
                                   port: "587",
                                   use_ssl: "true",
                                   authentication: "plain",
                                   user_name: +"#{mailbox_username}",
                                   password: mailbox_password,
                                   domain: +"freshservice.com"
        },
        imap_mailbox_attributes: { _destroy: 0,
                                   server_name: +"imap.gmail.com",
                                   port: "993",
                                   use_ssl: "true",
                                   delete_from_server: "0",
                                   authentication: "cram-md5",
                                   user_name: +"#{support_email_id}",
                                   password: mailbox_password,
                                   folder: "inbox" }
      }
    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should validate shared custom mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
                                                                     "RequestId": SecureRandom.hex(24),
                                                                     "custom_mailbox_outgoing" => {
                                                                       "Status" => "Success",
                                                                       "Username" => support_email_id
                                                                     }
                                                                   })
    allow(controller).to receive(:get_refresh_token).and_return(SecureRandom.hex(24))
    post :validate_mailbox_details, params: {
      oauth: 'true',
      email_config: {
        name: Faker::Name.name,
        reply_email: mailbox_username,
        group_id: "",
        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
        smtp_mailbox_attributes: { _destroy: 0,
                                   server_name: +"smtp.gmail.com",
                                   port: "587",
                                   use_ssl: "true",
                                   authentication: "plain",
                                   user_name: +"#{mailbox_username}",
                                   password: mailbox_password,
                                   domain: +"freshservice.com"
        },
        imap_mailbox_attributes: { _destroy: 1 }
      }
    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should validate the custom mailbox settings for oauth mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
      "RequestId": SecureRandom.hex(24),
      "custom_mailbox_incoming" => {
        "Status" => "Success"
      },
      "custom_mailbox_outgoing" => {
          "Status" => "Success"
      }
    })
    allow(controller).to receive(:get_refresh_token).and_return(SecureRandom.hex(24))
    post :validate_mailbox_details, params: {
                                      oauth: 'true',
                                      email_config: {
                                        name: Faker::Name.name,
                                        reply_email: mailbox_username,
                                        group_id: "",
                                        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                        smtp_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"smtp.gmail.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{mailbox_username}",
                                                                      password: mailbox_password,
                                                                      domain: +"freshservice.com"
                                                                    },
                                        imap_mailbox_attributes: { _destroy: 0,
                                                                      server_name: +"imap.gmail.com",
                                                                      port: "993",
                                                                      use_ssl: "true",
                                                                      delete_from_server: "0",
                                                                      authentication: "cram-md5",
                                                                      user_name: +"#{support_email_id}",
                                                                      password: mailbox_password,
                                                                      folder: "inbox"
                                                                    }
                                        }
                                    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should validate the custom mailbox settings for ms graph mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    allow(controller).to receive(:verify_using_service).and_return({
                                                                     "RequestId": SecureRandom.hex(24),
                                                                     "custom_mailbox_incoming" => {
                                                                       "Status" => "Success"
                                                                     },
                                                                     "custom_mailbox_outgoing" => {
                                                                       "Status" => "Success"
                                                                     }
                                                                   })
    allow(controller).to receive(:get_refresh_token).and_return(SecureRandom.hex(24))
    post :validate_mailbox_details, params: {
      oauth: 'true',
      email_config: {
        name: Faker::Name.name,
        reply_email: mailbox_username,
        group_id: "",
        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
        smtp_mailbox_attributes: { _destroy: 0,
                                   server_name: +"graph.microsoft.com",
                                   port: "443",
                                   use_ssl: "true",
                                   authentication: "plain",
                                   user_name: +"#{mailbox_username}",
                                   password: mailbox_password,
                                   domain: +"freshservice.com"
        },
        imap_mailbox_attributes: { _destroy: 0,
                                   server_name: +"graph.microsoft.com",
                                   port: "443",
                                   use_ssl: "true",
                                   delete_from_server: "0",
                                   authentication: "cram-md5",
                                   user_name: +"#{support_email_id}",
                                   password: mailbox_password,
                                   folder: "inbox"
        }
      }
    }
    result = JSON.parse(response.body)
    result["success"].should be true
  end

  it "should hit the new action with xhr request" do
    xhr :get, :new
    expect(response).to render_template(partial: 'itil/getting_started/_custom_mailbox')
  end

  it "should update the email config with xhr request" do
    name = Faker::Name.name
    email_config = create_email_config
    xhr :post, :update, { id: email_config.id, email_config: {
        name: name,
        reply_email: email_config.reply_email,
        to_email: email_config.to_email,
        smtp_mailbox_attributes: { _destroy: '1' },
        imap_mailbox_attributes: { _destroy: '1' }
      }
    }
    expect(JSON.parse(response.body)['status']).to be true
    expect(email_config.reload.name).to eql(name)
  end

  it "should create a new email config without custom mailbox with xhr request" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    xhr :post, :create, { email_config: { name: Faker::Name.name,
                                    reply_email: mailbox_username,
                                    group_id: "",
                                    to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                    smtp_mailbox_attributes: {  _destroy: "0",
                                                                server_name: +"smtp.gmail.com",
                                                                port: "587",
                                                                use_ssl: "true",
                                                                authentication: "plain",
                                                                user_name: +"#{mailbox_username}",
                                                                password: mailbox_password,
                                                                domain: +"freshservice.com"
                                                              },
                                    imap_mailbox_attributes:  { _destroy: "0",
                                                                server_name: +"imap.gmail.com",
                                                                port: "993",
                                                                use_ssl: "true",
                                                                delete_from_server: "0",
                                                                authentication: "plain",
                                                                user_name: +"#{mailbox_username}",
                                                                password: mailbox_password,
                                                                folder: "inbox"
                                                              }
                                      }
                                    }
    new_email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
    new_email_config.should be_an_instance_of(EmailConfig)
    expect(JSON.parse(response.body)["status"]).to be true
  end

  it "should create the custom mailbox settings with google oauth" do
    username = Faker::Internet.email
    allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
    post :create, params: oauth_custom_mailbox_params({ username: username })
    new_email_config = @account.all_email_configs.find_by(reply_email: username)
    expect(new_email_config).not_to be_nil
  end

  it "should create the custom mailbox settings with google oauth along with avatar and profile name" do
    username = Faker::Internet.email
    allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
    params = oauth_custom_mailbox_params({ username: username })
    params[:email_config][:profile_name] = Faker::Name.first_name
    params[:email_config][:avatar] = Faker::Internet.url
    post :create, params: params
    new_email_config = @account.all_email_configs.find_by(reply_email: username)
    expect(new_email_config).not_to be_nil
    expect(new_email_config.oauth_config['profile_name']).to eql(params[:email_config][:profile_name])
    expect(new_email_config.oauth_config['avatar']).to eql(params[:email_config][:avatar])
  end

  it "should create the custom mailbox settings with outlook oauth" do
    username = Faker::Internet.email
    allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
    post :create, params: oauth_custom_mailbox_params({ username: username, smtp_server_name: 'smtp.office365.com', imap_server_name: 'smtp.office365.com', provider: 'outlook' })
    new_email_config = @account.all_email_configs.find_by(reply_email: username)
    new_email_config.should_not be nil
  end

  it "should create the custom mailbox settings for shared mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    post :create, params: { email_config: { name: Faker::Name.name,
                                    reply_email: support_email_id,
                                    group_id: "",
                                    to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                    smtp_mailbox_attributes: {  _destroy: "0",
                                                                server_name: +"smtp.gmail.com",
                                                                port: "587",
                                                                use_ssl: "true",
                                                                user_name: +"#{mailbox_username}",
                                                                password: mailbox_password,
                                                                domain: +'freshservice.com'
                                                              },
                                    imap_mailbox_attributes:  { _destroy: "0",
                                                                server_name: +"imap.gmail.com",
                                                                port: "993",
                                                                use_ssl: "true",
                                                                delete_from_server: "0",
                                                                user_name: +"#{support_email_id}",
                                                                password: mailbox_password,
                                                                folder: "inbox"
                                                              }
                                      },
                                      imap_oauth: 'true',
                                      smtp_oauth: 'true',
                                      provider: 'gmail'
                                    }
    new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
    new_email_config.should_not be nil
  end

  it "should create the custom mailbox settings for ms graph mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    post :create, params: { email_config: { name: Faker::Name.name,
                                            reply_email: support_email_id,
                                            group_id: "",
                                            to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                            smtp_mailbox_attributes: {  _destroy: "0",
                                                                        server_name: +"graph.microsoft.com",
                                                                        port: "443",
                                                                        use_ssl: "true",
                                                                        user_name: +"#{mailbox_username}",
                                                                        password: mailbox_password,
                                                                        domain: +'freshservice.com'
                                            },
                                            imap_mailbox_attributes:  { _destroy: "0",
                                                                        server_name: +"graph.microsoft.com",
                                                                        port: "443",
                                                                        use_ssl: "true",
                                                                        delete_from_server: "0",
                                                                        user_name: +"#{support_email_id}",
                                                                        password: mailbox_password,
                                                                        folder: "inbox"
                                            }
    },
                            imap_oauth: 'true',
                            smtp_oauth: 'true',
                            provider: 'outlook'
    }
    new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
    new_email_config.should_not be nil
  end

  # Happy path
  it "should create the custom shared mailbox for ms graph mailbox" do
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    support_email_id = Faker::Internet.email
    post :create, params: { email_config: { name: Faker::Name.name,
                                            reply_email: support_email_id,
                                            group_id: "",
                                            to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                            smtp_mailbox_attributes: {  _destroy: "0",
                                                                        server_name: +"graph.microsoft.com",
                                                                        port: "443",
                                                                        use_ssl: "true",
                                                                        user_name: +"#{mailbox_username}",
                                                                        password: mailbox_password,
                                                                        domain: +'freshservice.com'
                                            },
                                            imap_mailbox_attributes:  { _destroy: "0",
                                                                        server_name: +"graph.microsoft.com",
                                                                        port: "443",
                                                                        use_ssl: "true",
                                                                        delete_from_server: "0",
                                                                        user_name: +"#{support_email_id}",
                                                                        password: mailbox_password,
                                                                        folder: "inbox"
                                            }
    },
                            imap_oauth: 'true',
                            smtp_oauth: 'true',
                            provider: 'outlook',
                            is_shared_mailbox: true,
    }
    new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
    expect(new_email_config).not_to be_nil
  end

  it "should create the custom mailbox settings for shared mailbox with imap basic and smtp basic with additional spaces" do
    mailbox_username = Faker::Internet.email
    email_config_params = oauth_custom_mailbox_params({ username: "  #{mailbox_username}  ", smtp_server_name: "  smtp.gmail.com  ", domain: "  freshservice.com  ", imap_server_name: "  imap.gmail.com  ", imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:reply_email] = mailbox_username
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
    post :create, params: email_config_params
    new_email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
    new_email_config.should_not be nil
    new_email_config.imap_mailbox.authentication.should eql 'plain'
    new_email_config.smtp_mailbox.authentication.should eql 'plain'
    expect(new_email_config.imap_mailbox.user_name).to be_eql(mailbox_username)
    expect(new_email_config.imap_mailbox.server_name).to be_eql("imap.gmail.com")
    expect(new_email_config.smtp_mailbox.user_name).to be_eql(mailbox_username)
    expect(new_email_config.smtp_mailbox.server_name).to be_eql("smtp.gmail.com")
    expect(new_email_config.smtp_mailbox.domain).to be_eql("freshservice.com")
  end

  it "should create the custom mailbox settings for shared mailbox with smtp basic with additional spaces" do
    mailbox_username = Faker::Internet.email
    email_config_params = oauth_custom_mailbox_params({ username: "  #{mailbox_username}  ", smtp_server_name: "  smtp.gmail.com  ", domain: "  freshservice.com  ", imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:reply_email] = mailbox_username
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config].delete(:imap_mailbox_attributes)
    email_config_params[:email_config][:imap_mailbox_attributes] = { _destroy: '1' }
    post :create, params: email_config_params
    new_email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
    new_email_config.should_not be nil
    new_email_config.imap_mailbox.should eql nil
    new_email_config.smtp_mailbox.authentication.should eql 'plain'
    expect(new_email_config.smtp_mailbox.user_name).to be_eql(mailbox_username)
    expect(new_email_config.smtp_mailbox.server_name).to be_eql("smtp.gmail.com")
    expect(new_email_config.smtp_mailbox.domain).to be_eql("freshservice.com")
  end

  it "should create the custom mailbox settings for shared mailbox with imap oauth and smtp basic" do
    support_email_id = Faker::Internet.email
    params = oauth_custom_mailbox_params({ username: support_email_id, imap_oauth: 'true', smtp_oauth: 'false'})
    params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    post :create, params: params
    new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
    new_email_config.should_not be nil
    new_email_config.imap_mailbox.authentication.should eql MailboxConstants::GOOGLE_AUTHENTICATION_TYPE
    new_email_config.smtp_mailbox.authentication.should eql 'plain'
  end

  it "should create the custom mailbox settings for shared mailbox with smtp oauth" do
    support_email_id = Faker::Internet.email
    params = oauth_custom_mailbox_params({ username: support_email_id})
    params[:email_config].delete(:imap_mailbox_attributes)
    params[:email_config][:imap_mailbox_attributes] = { _destroy: '1' }
    post :create, params: params
    new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
    new_email_config.smtp_mailbox.authentication.should eql MailboxConstants::GOOGLE_AUTHENTICATION_TYPE
    new_email_config.imap_mailbox.should eql nil
  end

  it "should create the custom mailbox settings for shared mailbox with imap basic and smtp oauth" do
    support_email_id = Faker::Internet.email
    params = oauth_custom_mailbox_params({ username: support_email_id, imap_oauth: 'false', smtp_oauth: 'true'})
    params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      post :create, params: params
      new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
      new_email_config.active.should eql false
      new_email_config.imap_mailbox.authentication.should eql 'plain'
      new_email_config.smtp_mailbox.authentication.should eql MailboxConstants::GOOGLE_AUTHENTICATION_TYPE
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("activation_instructions")
      job[0]["args"][0]["performable"].should include("AR:EmailConfig:#{new_email_config.id}")
    end
  end

  it "should update the custom mailbox settings for shared mailbox with imap oauth and smtp basic" do
    support_email_id = Faker::Internet.email
    params = oauth_custom_mailbox_params({ username: support_email_id })
    params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    post :create, params: params
    new_email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
    new_email_config.should_not be nil
    params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    params[:imap_oauth] = 'true'
    params[:smtp_oauth] = 'false'
    params[:id] = new_email_config.id
    put :update, params: params
    new_email_config.reload
    new_email_config.imap_mailbox.authentication.should eql MailboxConstants::GOOGLE_AUTHENTICATION_TYPE
    new_email_config.smtp_mailbox.authentication.should eql 'plain'
  end

  it "should edit an email config" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save
    put :update, params: {  id: email_config.id,
                    email_config: {name: Faker::Name.name,
                                      reply_email: @email,
                                      group_id: "",
                                      to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
                                      smtp_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{@email}",
                                                                    password: "",
                                                                    domain: +""
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"imap.gmail.com",
                                                                    port: "993",
                                                                    use_ssl: "true",
                                                                    delete_from_server: "0",
                                                                    authentication: "plain",
                                                                    user_name: +"#{@email}",
                                                                    password: "",
                                                                    folder: "inbox"
                                                                  }
                                      }
                  }
    new_email_config = @account.all_email_configs.find_by(reply_email: @email)
    new_email_config.should be_an_instance_of(EmailConfig)
  end

  it "should edit an ms graph shared email config" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save
    put :update, params: {  id: email_config.id,
                            is_shared_mailbox: true,
                            email_config: {name: Faker::Name.name,
                                           reply_email: @email,
                                           group_id: "",
                                           to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
                                           smtp_mailbox_attributes: { _destroy: "1",
                                                                      server_name: +"graph.microsoft.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{@email}",
                                                                      password: "",
                                                                      domain: +""
                                           },
                                           imap_mailbox_attributes: { _destroy: "1",
                                                                      server_name: +"graph.microsoft.com",
                                                                      port: "993",
                                                                      use_ssl: "true",
                                                                      delete_from_server: "0",
                                                                      authentication: "plain",
                                                                      user_name: +"#{@email}",
                                                                      password: "",
                                                                      folder: "inbox"
                                           }
                            }
    }
    new_email_config = @account.all_email_configs.find_by(reply_email: @email)
    new_email_config.should be_an_instance_of(EmailConfig)
  end

  it "should edit the primary email config in to a custom mailbox and verify emails are being sent" do
    @account.features.mailbox.create
    test_email = "dev-ops@freshservice.com"
    email_config = @account.primary_email_config
    imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: email_config.id, account_id: @account.id)
    imap_mailbox.save
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save
    put :update, params: {  id: email_config.id,
                    email_config: {name: Faker::Name.name,
                                      reply_email: test_email,
                                      group_id: "",
                                      to_email: "freshservicecomdev-ops@#{@account.full_domain}",
                                      smtp_mailbox_attributes: { _destroy: "0",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{test_email}",
                                                                    password: "freshstage123",
                                                                    domain: +"freshservice.com",
                                                                    id: smtp_mailbox.id
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "0",
                                                                    server_name: +"imap.gmail.com",
                                                                    port: "993",
                                                                    use_ssl: "true",
                                                                    delete_from_server: "0",
                                                                    authentication: "plain",
                                                                    user_name: +"#{test_email}",
                                                                    password: "freshstage123",
                                                                    folder: "inbox",
                                                                    id: imap_mailbox.id
                                                                  }
                                      }
                  }
    EmailConfig.find(email_config.id).update(active: true)
    email_config.imap_mailbox.should be_an_instance_of(ImapMailbox)
    email_config.smtp_mailbox.should be_an_instance_of(SmtpMailbox)
  ensure
    clear_email_config
  end

  it "should edit an email config with custom IMAP and SMTP mailboxes" do
    email_config = FactoryBot.build(:primary_email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save
    imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: email_config.id, account_id: @account.id)
    imap_mailbox.save
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)

    put :update, params: {  id: email_config.id,
                    email_config: {name: Faker::Name.name,
                                      reply_email: mailbox_username,
                                      group_id: "",
                                      to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                      smtp_mailbox_attributes: { _destroy: "0",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{mailbox_username}",
                                                                    password: mailbox_password,
                                                                    domain: +"freshservice.com",
                                                                    id: smtp_mailbox.id
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "0",
                                                                    server_name: +"imap.gmail.com",
                                                                    port: "993",
                                                                    use_ssl: "true",
                                                                    delete_from_server: "0",
                                                                    authentication: "plain",
                                                                    user_name: +"#{mailbox_username}",
                                                                    password: mailbox_password,
                                                                    folder: "inbox",
                                                                    id: imap_mailbox.id
                                                                  }
                                      }
                  }
    email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
    email_config.should be_an_instance_of(EmailConfig)
    email_config.imap_mailbox.should be_an_instance_of(ImapMailbox)
    email_config.smtp_mailbox.should be_an_instance_of(SmtpMailbox)
  end

  it "should edit an email config with custom IMAP and SMTP mailboxes with additional spaces" do
    email_config = create_custom_mailbox
    mailbox_username = Faker::Internet.email
    email_config_params = oauth_custom_mailbox_params({ username: "  #{mailbox_username}  ", smtp_server_name: "  smtp.gmail.com  ", domain: "  freshservice.com  ", imap_server_name: "  imap.gmail.com  ", imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:reply_email] = mailbox_username
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config][:smtp_mailbox_attributes][:id] = email_config.smtp_mailbox.id
    email_config_params[:email_config][:imap_mailbox_attributes][:id] = email_config.imap_mailbox.id
    put :update, params: { id: email_config.id, email_config: email_config_params[:email_config] }
    email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
    email_config.should be_an_instance_of(EmailConfig)
    email_config.imap_mailbox.should be_an_instance_of(ImapMailbox)
    email_config.smtp_mailbox.should be_an_instance_of(SmtpMailbox)
    expect(email_config.imap_mailbox.user_name).to be_eql(mailbox_username)
    expect(email_config.imap_mailbox.server_name).to be_eql("imap.gmail.com")
    expect(email_config.smtp_mailbox.user_name).to be_eql(mailbox_username)
    expect(email_config.smtp_mailbox.server_name).to be_eql("smtp.gmail.com")
    expect(email_config.smtp_mailbox.domain).to be_eql("freshservice.com")
  end

  it "should edit an email config with custom SMTP mailbox" do
    email_config = FactoryBot.build(:primary_email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save
    mailbox_username = Faker::Internet.email
    mailbox_password = Faker::Lorem.characters(number: 10)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :update, params: { id: email_config.id,
                      email_config: {name: Faker::Name.name,
                                        reply_email: mailbox_username,
                                        group_id: "",
                                        to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                        smtp_mailbox_attributes: { _destroy: "0",
                                                                      server_name: +"smtp.gmail.com",
                                                                      port: "587",
                                                                      use_ssl: "true",
                                                                      authentication: "plain",
                                                                      user_name: +"#{mailbox_username}",
                                                                      password: mailbox_password,
                                                                      domain: +"freshservice.com",
                                                                      id: smtp_mailbox.id
                                                                    },
                                        imap_mailbox_attributes: { _destroy: "1" }
                                        }
                    }
      email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
      email_config.should be_an_instance_of(EmailConfig)
      email_config.imap_mailbox.should be_nil

      email_config.smtp_mailbox.should be_an_instance_of(SmtpMailbox)
      email_config.smtp_mailbox.user_name.should be_eql(mailbox_username)
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      expect( job.size == 1 )
      job[0]["args"][0]["performable"].should include("activation_instructions")
      job[0]["args"][0]["performable"].should include("AR:EmailConfig:#{email_config.id}")
    end
  end

  it "should edit an email config with custom SMTP mailbox with additional spaces" do
    email_config = create_custom_mailbox
    email_config.imap_mailbox.destroy
    mailbox_username = Faker::Internet.email
    email_config_params = oauth_custom_mailbox_params({ username: "  #{mailbox_username}  ", smtp_server_name: "  smtp.gmail.com  ", domain: "  freshservice.com  ", imap_oauth: 'false', smtp_oauth: 'false'})
    email_config_params[:email_config][:reply_email] = mailbox_username
    email_config_params[:email_config][:smtp_mailbox_attributes][:id] = email_config.smtp_mailbox.id
    email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
    email_config_params[:email_config].delete(:imap_mailbox_attributes)
    email_config_params[:email_config][:imap_mailbox_attributes] = { _destroy: '1' }
    put :update, params: { id: email_config.id, email_config: email_config_params[:email_config] }
    email_config = @account.all_email_configs.find_by(reply_email: mailbox_username)
    email_config.should be_an_instance_of(EmailConfig)
    email_config.smtp_mailbox.should be_an_instance_of(SmtpMailbox)
    email_config.smtp_mailbox.user_name.should be_eql(mailbox_username)
    email_config.imap_mailbox.should eql nil
    expect(email_config.smtp_mailbox.user_name).to be_eql(mailbox_username)
    expect(email_config.smtp_mailbox.server_name).to be_eql("smtp.gmail.com")
    expect(email_config.smtp_mailbox.domain).to be_eql("freshservice.com")
  end

  it "should remove the configured IMAP and SMTP mailboxes when switching back to default mail server" do
    email_config = FactoryBot.build(:primary_email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save
    imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: email_config.id, account_id: @account.id)
    imap_mailbox.save
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save

    put :update, params: { id: email_config.id,
                    email_config: {name: Faker::Name.name,
                                      reply_email: email_config.reply_email,
                                      group_id: "",
                                      to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
                                      smtp_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{smtp_mailbox.user_name}",
                                                                    password: smtp_mailbox.password,
                                                                    domain: +"freshservice.com",
                                                                    id: smtp_mailbox.id
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"imap.gmail.com",
                                                                    port: "993",
                                                                    use_ssl: "true",
                                                                    delete_from_server: "0",
                                                                    authentication: "plain",
                                                                    user_name: +"#{imap_mailbox.user_name}",
                                                                    password: imap_mailbox.password,
                                                                    folder: "inbox",
                                                                    id: imap_mailbox.id
                                                                  }
                                      }
                  }
    email_config = @account.all_email_configs.find_by(reply_email: email_config.reply_email)
    email_config.should be_an_instance_of(EmailConfig)
    email_config.imap_mailbox.should be_nil
    email_config.smtp_mailbox.should be_nil
  end

  it "should remove the configured SMTP mailbox when switching back to default mail server" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save

    put :update, params: { id: email_config.id,
                    email_config: {name: Faker::Name.name,
                                      reply_email: email_config.reply_email,
                                      group_id: "",
                                      to_email: email_config.to_email,
                                      smtp_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{smtp_mailbox.user_name}",
                                                                    password: smtp_mailbox.password,
                                                                    domain: +"freshservice.com",
                                                                    id: smtp_mailbox.id
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "1" }
                                      }
                  }
    email_config = @account.all_email_configs.find_by(reply_email: email_config.reply_email)
    email_config.should be_an_instance_of(EmailConfig)
    email_config.smtp_mailbox.should be_nil
  end

  # Deleting email configs with and without custom mailbox

  it "should delete a non-primary email config without custom mailbox" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save!
    delete :destroy, params: { id: email_config.id }
    @account.all_email_configs.find_by(reply_email: email_config.reply_email).should be_nil
  end

  it "should delete a non-primary email config and nullify associated models" do
    email_config = create_email_config
    ticket = create_ticket
    release = create_release
    change = create_change
    problem = create_problem
    ticket.email_config_id = release.email_config_id = change.email_config_id = problem.email_config_id = email_config.id
    ticket.save
    release.save
    change.save
    problem.save
    Sidekiq::Testing.inline! do
      delete :destroy, params: { id: email_config.id }
    end
    @account.all_email_configs.find_by(id: email_config.id).should be_nil
    ticket.reload.email_config_id.should be_nil
    release.reload.email_config_id.should be_nil
    change.reload.email_config_id.should be_nil
    problem.reload.email_config_id.should be_nil
  end

  it "should delete a non-primary email config and enqueue job for nullifying association" do
    email_config = create_email_config
    Sidekiq::Worker.clear_all
    expect(Sidekiq::Queues.jobs_by_queue["email_config_nullify"].size == 0)
    Sidekiq::Testing.fake! do
      delete :destroy, params: { id: email_config.id }
    end
    expect(Sidekiq::Queues.jobs_by_queue["email_config_nullify"].size == 1)
  end

  it "should delete a non-primary email config with custom mailbox" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id)
    email_config.save!
    imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: email_config.id, account_id: @account.id)
    imap_mailbox.save
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save
    delete :destroy, params: { id: email_config.id }
    @account.all_email_configs.find_by(reply_email: email_config.reply_email).should be_nil
    email_config.imap_mailbox.should be_nil
    email_config.smtp_mailbox.should be_nil
  end

  it "should get an existing email config" do
    get :existing_email, params: { email_address: @account.all_email_configs.last.reply_email }
    JSON.parse(response.body)["success"].should eql false
  end

  it "should not get an existing email config" do
    get :existing_email, params: { email_address: Faker::Internet.email }
    JSON.parse(response.body)["success"].should eql true
  end

  it "should initialize a new email config" do
    get :new
    response.should render_template "admin/email_configs/new"
  end

  it "should edit an existing email config" do
    get :edit, params: { id: @account.all_email_configs.last.id }
    response.should render_template "admin/email_configs/edit"
  end

  it "should deliver test email" do
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :test_email, params: { id: @account.all_email_configs.last.id }
      jobs = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      success = jobs.detect do |job|
        if job.key?("args") && job["args"].first["performable"].include?("EmailConfigNotifier")
          job["args"].first["performable"].should include("test_email")
        end
      end
      expect(success).to be_truthy
    end
    JSON.parse(response.body)["email_sent"].should eql true
  end

  it "should register email" do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, workspace_id: Workspace.primary_workspace_display_id)
    email_config.account_id = @account.id
    email_config.set_activator_token
    email_config.save!
    get :register_email, params: { activation_code: email_config.activator_token }
    email_config.reload
    email_config.active.should eql true
    flash[:notice].should =~ /#{email_config.reply_email} has been activated!/
  end

  it 'should not register email if save is failed' do
    role = create_role({ privilege_list: [:manage_agents] })
    user = add_agent(@account, {role_ids: [role.id]})
    login_as(user)
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, workspace_id: Workspace.primary_workspace_display_id)
    email_config.account_id = @account.id
    email_config.set_activator_token
    email_config.save!
    allow_any_instance_of(RecordNotUnique::InstanceMethods).to receive(:save).and_return(false)
    get :register_email, params: { activation_code: email_config.activator_token }
    email_config.reload
    email_config.active.should_not eql true
    flash[:notice].should be_nil
  end

  it "should not register email" do
    role = create_role({ privilege_list: [:manage_agents] })
    user = add_agent(@account, {role_ids: [role.id]})
    login_as(user)
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email)
    email_config.account_id = @account.id
    email_config.set_activator_token
    email_config.save!
    get :register_email, params: { activation_code: Faker::Lorem.words(number: 4).join("-") }
    email_config.reload
    email_config.active.should_not eql true
    flash[:warning].should =~ /The activation code is not valid!/
  end

  it "should get already registered email" do
    email_config = @account.email_configs.first
    if email_config.activator_token.nil?
      email_config.activator_token = Digest::MD5.hexdigest(Helpdesk::SECRET_1 + email_config.reply_email + Time.now.to_f.to_s).downcase
      email_config.save(validate: false)
      email_config.reload
    end
    get :register_email, params: { activation_code: email_config.activator_token }
    email_config.reload
    email_config.active.should eql true
    flash[:warning].should =~ /#{email_config.reply_email} has been activated already!/
  end

  it "should enable reply_to email feature" do
    post :reply_to_email_enable
    @account.reload
    @account.features?(:reply_to_based_tickets).should eql true
  end

  it "should disable reply_to email feature" do
    disable_default_feature('reply_to_based_tickets')
    post :reply_to_email_disable
    @account.reload
    @account.features?(:reply_to_based_tickets).should eql false
  end

  it "should enable personalized email" do
    restore_default_feature('personalized_email_replies')
    post :personalized_email_enable
    @account.reload
    @account.features?(:personalized_email_replies).should eql true
  end

  it "should disable personalized email" do
    post :personalized_email_disable
    @account.reload
    @account.features?(:personalized_email_replies).should eql false
  end

  it "should throw error on create" do
    to = "#{@domain}com#{@name}@#{@account.full_domain}"
    post :create, params: { email_config: {name: Faker::Name.name,
                                      reply_email: @account.primary_email_config.reply_email,
                                      group_id: "",
                                      to_email: to,
                                      smtp_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{@email}",
                                                                    password: "",
                                                                    domain: +""
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"imap.gmail.com",
                                                                    port: "993",
                                                                    use_ssl: "true",
                                                                    delete_from_server: "0",
                                                                    authentication: "plain",
                                                                    user_name: +"#{@email}",
                                                                    password: "",
                                                                    folder: "inbox"
                                                                  }
                                      }
                  }
  new_email_config = @account.all_email_configs.find_by(to_email: to)
  new_email_config.should eql nil
  end

  it "should throw error on update" do
    reply_email = Faker::Internet.email
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: reply_email, account_id: @account.id )
    email_config.save
    put :update, params: {  id: email_config.id,
                    email_config: {name: Faker::Name.name,
                                      reply_email: @account.primary_email_config.reply_email,
                                      group_id: "",
                                      to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
                                      smtp_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"smtp.gmail.com",
                                                                    port: "587",
                                                                    use_ssl: "true",
                                                                    authentication: "plain",
                                                                    user_name: +"#{@email}",
                                                                    password: "",
                                                                    domain: +""
                                                                  },
                                      imap_mailbox_attributes: { _destroy: "1",
                                                                    server_name: +"imap.gmail.com",
                                                                    port: "993",
                                                                    use_ssl: "true",
                                                                    delete_from_server: "0",
                                                                    authentication: "plain",
                                                                    user_name: +"#{@email}",
                                                                    password: "",
                                                                    folder: "inbox"
                                                                  }
                                      }
                  }
  expect(@account.all_email_configs.find_by(reply_email: reply_email)).to be_present
  end

  it "should not delete primary email config" do
    delete :destroy, params: { id: @account.primary_email_config.id }
    flash[:notice] =~ /Cannot delete a primary email./
  end

  # context "custom mailbox error check" do

  #   before(:each) do
  #     email_config = FactoryBot.build(:email_config, :to_email => "#{@domain}com#{@name}@#{@account.full_domain}", :reply_email => @email, :account_id => @account.id )
  #     email_config.save
  #     @imap_mailbox = FactoryBot.build(:imap_mailbox, :email_config_id => email_config.id, :account_id => @account.id)
  #     @imap_mailbox.save
  #     smtp_mailbox = FactoryBot.build(:smtp_mailbox, :email_config_id => email_config.id, :account_id => @account.id)
  #     smtp_mailbox.save
  #     put :update, {  id: email_config.id,
  #                     email_config: {name: Faker::Name.name,
  #                                       reply_email: @email,
  #                                       group_id: "",
  #                                       to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
  #                                       smtp_mailbox_attributes: { _destroy: "1",
  #                                                                     server_name: "smtp.gmail.com",
  #                                                                     port: "587",
  #                                                                     use_ssl: "true",
  #                                                                     authentication: "plain",
  #                                                                     user_name: @email,
  #                                                                     password: "",
  #                                                                     domain: ""
  #                                                                   },
  #                                       imap_mailbox_attributes: { _destroy: "1",
  #                                                                     server_name: "imap.gmail.com",
  #                                                                     port: "993",
  #                                                                     use_ssl: "true",
  #                                                                     delete_from_server: "0",
  #                                                                     authentication: "plain",
  #                                                                     user_name: @email,
  #                                                                     password: "",
  #                                                                     folder: "inbox"
  #                                                                   }
  #                                       }
  #                   }

  #     put :make_primary, id: email_config.id
  #     put :register_email, activation_code: email_config.activator_token
  #   end

  #   it "should update custom mailbox error_type" do
  #     code = 547
  #     message = {pod_info: "us", account_id: @account.id, folder: "inbox", status: "failed", mailbox_id: 1, user_name: "Custom", to_email: "#{@domain}com#{@name}@#{@account.full_domain}", message: "Unable to fetch", error: { code: code, message: "Unable to fetch"}}
  #     sqs_config = YAML::load(ERB.new(File.read("#{Rails.root}/config/sqs.yml")).result)
  #     @custom_mailbox_status_check_queue = AWS::SQS.new.queues.named(sqs_config["test"]["custom_mailbox_status_check"])
  #     @custom_mailbox_status_check_queue.send_message(message.to_json)

  #     Sidekiq::Testing.inline! do
  #       GlobalSidekiqWorker.enqueue(Clockwork::CustomMailboxStatusPoller, {})
  #     end

  #     @imap_mailbox.reload
  #     @imap_mailbox.error_type.should eql code
  #   end

  #   it "should show error alert in list" do
  #     code = 547
  #     message = {pod_info: "us", account_id: @account.id, folder: "inbox", status: "failed", mailbox_id: 1, user_name: "Custom", to_email: "#{@domain}com#{@name}@#{@account.full_domain}", message: "Unable to fetch", error: { code: code, message: "Unable to fetch"}}
  #     sqs_config = YAML::load(ERB.new(File.read("#{Rails.root}/config/sqs.yml")).result)
  #     @custom_mailbox_status_check_queue = AWS::SQS.new.queues.named(sqs_config["test"]["custom_mailbox_status_check"])
  #     @custom_mailbox_status_check_queue.send_message(message.to_json)

  #     Sidekiq::Testing.inline! do
  #       GlobalSidekiqWorker.enqueue(Clockwork::CustomMailboxStatusPoller, {})
  #     end

  #     get :index
  #     response.body.should =~ /Email server inaccessible/
  #   end

  # end

  context 'custom mailbox imap' do

    before(:each) do

      @email_config = create_custom_mailbox({name: @name, domain: @domain, email: @email})
    end

    it 'should update custom imap invalid login failure and verify notification email to list' do
      Account.current.enable_custom_mailbox_enhancements!
      allow_any_instance_of(Account).to(receive(:esm_enhancements_enabled?).and_return(true))
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      workspace = create_workspace
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        CustomMailboxStatusProcessor.new.perform(imap_mailbox_failure_params(create_custom_mailbox({workspace_id: workspace.display_id})))
        success = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial'].detect do |job|
          job['args'].first['performable'].should include('custom_mailbox_error') if job.key?('args') && job['args'].first['performable'].include?('EmailConfigNotifier')
        end
        success['args'].first['performable'].should include(@agent.email)
      end
    ensure
      Account.current.clear_custom_mailbox_enhancements!
    end

    it 'should update custom imap suspended failure error' do
      message = imap_mailbox_failure_params(@email_config)
      message[:status] = 'suspended'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(@email_config.reload.imap_mailbox.error_type).to eql(MailboxConstants::SUSPENDED)
    end

    it 'should not update the same error code as before' do
      message = imap_mailbox_failure_params(@email_config)
      imap_mailbox = @email_config.imap_mailbox
      imap_mailbox.error_type = message[:error][:code]
      imap_mailbox.save(validate: false)
      # allow(Rails.logger).to receive(:info)
      # expect(Rails.logger).to receive(:info).with(/custom mailbox status : Same error type as before/)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    end

    it 'should not update custom imap when passing invalid internal code' do
      Account.current.enable_custom_mailbox_enhancements!
      message = imap_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.IN.5.00111111'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.imap_mailbox.error_type.should be_nil
    ensure
      Account.current.clear_custom_mailbox_enhancements!
    end

    it 'should update custom imap authentication failure when custom_mailbox_enhancements is enabled' do
      Account.current.enable_custom_mailbox_enhancements!
      message = imap_mailbox_failure_params(@email_config)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(@email_config.reload.imap_mailbox.error_type).to eql(MailboxConstants::IMAP_INTERNAL_ERROR_CODES[message[:internal_code]])
    ensure
      Account.current.clear_custom_mailbox_enhancements!
    end

    it 'should update custom imap token expired or revoked when custom_mailbox_enhancements is enabled' do
      Account.current.enable_custom_mailbox_enhancements!
      message = imap_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.IN.5.007'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      expect(@email_config.reload.imap_mailbox.error_type).to eql(MailboxConstants::IMAP_INTERNAL_ERROR_CODES[message[:internal_code]])
    ensure
      Account.current.clear_custom_mailbox_enhancements!
    end

  end

  context "custom mailbox smtp" do

    before(:each) do

      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      Account.current.enable_custom_mailbox_enhancements!
      @email_config = create_custom_mailbox({name: @name, domain: @domain, email: @email})
    end

    after(:each) do
      Account.current.clear_custom_mailbox_enhancements!
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
    end

    it 'should update custom smtp authorization failure' do
      message = smtp_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.001'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.smtp_mailbox.error_type.should eql MailboxConstants::SMTP_INTERNAL_ERROR_CODES[message[:internal_code]]
    end

    it 'should update custom smtp mailbox limit exceeded failure' do
      message = smtp_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.002'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.smtp_mailbox.error_type.should eql MailboxConstants::SMTP_INTERNAL_ERROR_CODES[message[:internal_code]]
    end

    it 'should update custom smtp authentication unsuccessful or token expired failure' do
      message = smtp_mailbox_failure_params(@email_config)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.smtp_mailbox.error_type.should eql MailboxConstants::SMTP_INTERNAL_ERROR_CODES[message[:internal_code]]
    end

    it 'should update custom smtp with status is running' do
      message = smtp_mailbox_failure_params(@email_config)
      message[:status] = 'running'
      @email_config.smtp_mailbox.error_type = MailboxConstants::SMTP_INTERNAL_ERROR_CODES['FW.CUST.OUT.5.001']
      @email_config.smtp_mailbox.save!(validate: false)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.reload.smtp_mailbox.error_type.should eql MailboxConstants::RUNNING
    end

    it 'should not update custom smtp when passing invalid internal code' do
      message = smtp_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.009999'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.smtp_mailbox.error_type.should be_nil
    end

    it 'should show error alert in email config index page' do
      message = smtp_mailbox_failure_params(@email_config)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      @email_config.smtp_mailbox.error_type.should eql MailboxConstants::SMTP_INTERNAL_ERROR_CODES[message[:internal_code]]
      get :index
      response.body.should include(I18n.t('js_translations.mailbox.mailbox_errors.authentication_unsuccessful_or_token_expired.alert'))
    end

    it 'should show authorization failure div when editing particular email config' do
      message = smtp_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.001'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      get :edit, params: {id: @email_config.id}
      response.body.should include(I18n.t('js_translations.mailbox.mailbox_errors.smtp_authentication_failure.concise_alert'))
    end

    it 'should show mailbox limit exceeded div when editing particular email config' do
      message = smtp_mailbox_failure_params(@email_config)
      message[:internal_code] = 'FW.CUST.OUT.5.002'
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      get :edit, params: {id: @email_config.id}
      response.body.should include(I18n.t('js_translations.mailbox.mailbox_errors.mailbox_limit_exceeded.concise_alert'))
    end

    it 'mailbox should be running state when updating it' do
      message = smtp_mailbox_failure_params(@email_config)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
      email_config_params = oauth_custom_mailbox_params({ imap_oauth: 'false', smtp_oauth: 'false'})
      email_config_params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
      email_config_params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
      email_config_params[:email_config][:smtp_mailbox_attributes][:id] = @email_config.smtp_mailbox.id
      email_config_params[:email_config][:imap_mailbox_attributes][:id] = @email_config.imap_mailbox.id
      params = { id: @email_config.id, name: 'Test Mailbox', email_config: email_config_params[:email_config] }
      put :update, params: params
      @email_config.smtp_mailbox.reload.error_type.should eql MailboxConstants::RUNNING
    end

    it "custom mailbox should be active by default if creating via oauth" do
      username = Faker::Internet.email
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      post :create, params: oauth_custom_mailbox_params({ username: username })
      email_config = @account.all_email_configs.find_by(reply_email: username)
      expect(email_config.active).to be_truthy
      email_config.activator_token.should be_nil
    end

    it "should not be active by default if custom mailbox created via oauth & edited to default with different helpdesk address" do
      # creating custom mailbox via oauth
      username = Faker::Internet.email
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      post :create, params: oauth_custom_mailbox_params({ username: username })
      email_config = @account.all_email_configs.find_by(reply_email: username)
      # should be active
      expect(email_config.active).to be_truthy
      name = Faker::Name.first_name
      domain = Faker::Internet.domain_word
      email = "#{name}@#{domain}.com"
      put :update, params: {
            id: email_config.id,
            email_config: {
                name: email_config.name,
                reply_email: email,
                group_id: "",
                to_email: "#{domain}com#{name}@#{@account.full_domain}",
                smtp_mailbox_attributes: { _destroy: "1", id: email_config.smtp_mailbox.id },
                imap_mailbox_attributes: { _destroy: "1", id: email_config.imap_mailbox.id }
              }
        }
      # should not be active
      expect(email_config.reload.active).to be_falsey
    end

    it "should save the password without encryption and return without decryption for oauth custom mailboxes" do
      username = Faker::Internet.email
      password = 'refresh token'
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      allow(controller).to receive(:get_refresh_token).and_return(password)
      post :create, params: oauth_custom_mailbox_params({ username: username })
      email_config = @account.all_email_configs.find_by(reply_email: username)
      email_config.imap_mailbox.password.should eql password
      email_config.smtp_mailbox.password.should eql password
      # calling method decrypt_password
      email_config.imap_mailbox.decrypt_password.should eql password
      email_config.smtp_mailbox.decrypt_password.should eql password
    end

    it "should save the password with encryption and return with decryption for custom mailboxes" do
      username = Faker::Internet.email
      password = 'test1234'
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      params = oauth_custom_mailbox_params({ username: username, password: password })
      # converting params to the normal custom mailbox params
      params.delete(:imap_oauth)
      params.delete(:smtp_oauth)
      params.delete(:provider)
      params[:email_config][:smtp_mailbox_attributes][:authentication] = 'plain'
      params[:email_config][:imap_mailbox_attributes][:authentication] = 'plain'
      post :create, params: params
      email_config = @account.all_email_configs.find_by(reply_email: username)
      email_config.imap_mailbox.password.should_not eql password
      email_config.smtp_mailbox.password.should_not eql password
      # calling method decrypt_password
      email_config.imap_mailbox.decrypt_password.should eql password
      email_config.smtp_mailbox.decrypt_password.should eql password
    end

    it "should not create the email config if the user already exists with same email id" do
      Account.current.clear_custom_mailbox_enhancements!
      post :create, params: {
        email_config:
        {
          name: Faker::Name.name,
          reply_email: @account.all_users.last.email.upcase,
          group_id: '',
          to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
          smtp_mailbox_attributes: { _destroy: "1" },
          imap_mailbox_attributes: { _destroy: "1" }
        }
      }
      response.body.should =~ /Reply email cannot be one of user emails/
    end

    it "should not create the email config if user already exists with same email and verify new error msg with custom_mailbox_enhancements feature" do
      Account.current.enable_custom_mailbox_enhancements!
      post :create, params: {
        email_config:
        {
          name: Faker::Name.name,
          reply_email: @account.all_users.last.email.upcase,
          group_id: '',
          to_email: "#{@domain}com#{@name}@#{@account.full_domain}",
          smtp_mailbox_attributes: { _destroy: "1" },
          imap_mailbox_attributes: { _destroy: "1" }
        }
      }
      response.body.should include(I18n.t('js_translations.mailbox.common.username_used'))
    ensure
      Account.current.clear_custom_mailbox_enhancements!
    end

    it "should not create the email config if the mailbox already exists with same reply email id" do
      email_config = create_email_config
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      @email = email_config.reply_email
      params = get_email_config_params
      params[:email_config][:to_email] = email_config.to_email
      post :create, params: params
      response.body.should =~ /#{I18n.t('email_configs.duplicate_reply_email')}/
    end

    it "should not create the email config if the mailbox already exists with same to email id" do
      email_config = create_email_config
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      allow(controller).to receive(:set_forward_address).and_return('')
      params = get_email_config_params
      params[:email_config][:to_email] = email_config.to_email
      post :create, params: params
      response.body.should =~ /#{I18n.t('email_configs.duplicate_reply_email')}/
    end
  end

  it "should show tool tip msg if the mailbox is not active and trying to making it primary" do
    email_config = create_email_config
    email_config.active = false
    email_config.save(validate: false)
    get :index
    response.body.should =~ /#{email_config.reply_email}/
    response.body.should =~ /#{I18n.t('email_configs.supp_email_tool_tip')}/
  end

  it 'should show new email settings button if multiple emails feature is present' do
    get :index
    response.body.should =~ /#{I18n.t('email_configs.new_email_settings_v2')}/
  end

  it 'should show grey out new email settings button if multiple emails feature is not present' do
    allow(controller).to receive(:feature?).and_call_original
    allow(controller).to receive(:feature?).with(:multiple_emails).and_return(false)
    get :index
    response.body.should =~ /#{I18n.t('non_covered_feature_error')}/
  end

  it 'should show not validated info in list page if mailbox is not active' do
    email_config = create_email_config({reply_email: @email})
    email_config.active = false
    email_config.save(validate: false)
    get :index
    response.body.should =~ /#{I18n.t('email_configs.not_validated_v2')}/
    response.body.should =~ /id=\"unauthenticated-#{email_config.id}\"/
    response.body.should =~ /data-active=\"false\"/
  end

  it 'should show not validated info in list page if mailbox is not dkim compliance' do
    email_config = create_email_config_with_dkim_config
    get :index
    response.body.should =~ /#{I18n.t('email_configs.not_validated_v2')}/
    response.body.should =~ /id=\"unauthenticated-#{email_config.id}\"/
    response.body.should =~ /data-authentication=\"true\"/
  end

  it 'should not show not validated info in list page if mailbox is dkim compliance' do
    email_config = create_email_config_with_dkim_config
    email_config.active = true
    email_config.save(validate: false)
    email_config.dkim_config.status = Admin::DkimConfig::STATUS['verified']
    email_config.dkim_config.save(validate: false)
    get :index
    response.body.should_not =~ /#{I18n.t('email_configs.not_validated_v2')}/
  end

  it 'should show not validated info in list page if there is no dkim' do
    email_config = create_email_config({reply_email: @email})
    get :index
    response.body.should =~ /#{I18n.t('email_configs.not_validated_v2')}/
    response.body.should =~ /id=\"unauthenticated-#{email_config.id}\"/
    response.body.should =~ /data-authentication=\"true\"/
  end

  it 'should show invalid mailbox alert in list page for existing default mailbox with public domain' do
    name = Faker::Name.first_name
    domain = MailboxConstants::PUBLIC_EMAIL_DOMAINS[0]
    email_config = create_email_config({reply_email: "#{name}@#{domain}"})
    email_config.active = true
    email_config.save(validate: false)
    get :index
    response.body.should =~ /#{I18n.t('email_configs.invalid')}/
    response.body.should =~ /id=\"unauthenticated-#{email_config.id}\" data-public-custom-domain =\"true\">/
  end

  context "Disassociate Department" do

    before(:each) do
      @email_config = create_email_config({ reply_email: Faker::Internet.email, department_id: create_department.id })
    end

    it "should able to delete the mailbox that is the only one linked to a department" do
      delete :destroy, params: { id: @email_config.id }
      @account.all_email_configs.find_by(id: @email_config.id).should be_nil
    end

    it "should not delete a primary mailbox that is linked to a department and it has morethan one mailbox" do
      department_id = @email_config.department_id
      create_email_config({ reply_email: Faker::Internet.email, department_id: department_id })
      delete :destroy, params: { id: @email_config.id }
      flash[:notice].should eql I18n.t('email_configs.delete_primary_email')
      response.should redirect_to '/admin/email_configs'
      expect(@account.all_email_configs.find_by(id: @email_config.id)).to be_present
    end

    it "should able to update the department of a primary mailbox that is the only one linked to a department" do
      department_id = create_department.id
      put :update, params: {
        id: @email_config.id,
        email_config: {
          name: @email_config.name,
          reply_email: @email_config.reply_email,
          to_email: @email_config.to_email,
          department_id: department_id
        }
      }
      assert_equal(department_id, @email_config.reload.department_id)
      assert_equal(true, @email_config.primary_role)
    end

    it "should able to create the mailbox with department" do
      support_email_id = Faker::Internet.email
      department_id = create_department.id
      post :create, params: { email_config:
        {
          name: Faker::Name.name,
          reply_email: support_email_id,
          to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
          department_id: department_id
        }
      }
      email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
      assert_equal(department_id, email_config.department_id)
      assert_equal(support_email_id, email_config.reply_email)
    end

    it "should able to create the mailbox with department and the associated department already has a primary mailbox" do
      support_email_id = Faker::Internet.email
      department_id = @email_config.department_id
      post :create, params: { email_config:
        {
          name: Faker::Name.name,
          reply_email: support_email_id,
          to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
          department_id: department_id
        }
      }
      email_config = @account.all_email_configs.find_by(reply_email: support_email_id)
      assert_equal(department_id, email_config.department_id)
      assert_equal(false, email_config.primary_role)
      assert_equal(2, @account.all_email_configs.where(department_id: department_id).count)
    end

    it "should able to link the department to existing mailbox and the associated department already has a primary mailbox" do
      existing_mailbox = create_email_config({ reply_email: Faker::Internet.email })
      department_id = create_department.id
      # creating department primary mailbox
      create_email_config({ reply_email: Faker::Internet.email, department_id: department_id })
      put :update, params: {
        id: existing_mailbox.id,
        email_config: {
          name: existing_mailbox.name,
          reply_email: existing_mailbox.reply_email,
          to_email: existing_mailbox.to_email,
          department_id: department_id
        }
      }
      assert_equal(department_id, existing_mailbox.reload.department_id)
      assert_equal(false, existing_mailbox.primary_role)
      assert_equal(2, @account.all_email_configs.where(department_id: department_id).count)
    end

    it "should able to link the department to existing mailbox and the associated department does not have a primary mailbox" do
      existing_mailbox = create_email_config({ reply_email: Faker::Internet.email })
      department_id = create_department.id
      put :update, params: {
        id: existing_mailbox.id,
        email_config: {
          name: existing_mailbox.name,
          reply_email: existing_mailbox.reply_email,
          to_email: existing_mailbox.to_email,
          department_id: department_id
        }
      }
      assert_equal(department_id, existing_mailbox.reload.department_id)
      assert_equal(true, existing_mailbox.primary_role)
      assert_equal(1, @account.all_email_configs.where(department_id: department_id).count)
    end

    it "should throw the warning when updating department of primary mailbox that is linked to a department and it has morethan one mailbox" do
      department_primary_mailbox = @email_config
      department_id = department_primary_mailbox.department_id
      # creating another mailbox for same department
      create_email_config({ reply_email: Faker::Internet.email, department_id: department_id })
      # now updating the primary mailbox department
      put :update, params: {
        id: department_primary_mailbox.id,
        email_config: {
          name: department_primary_mailbox.name,
          reply_email: department_primary_mailbox.reply_email,
          to_email: department_primary_mailbox.to_email,
          department_id: 999
        }
      }
      assert_equal(department_id, department_primary_mailbox.reload.department_id)
      flash[:warning].should eql I18n.t('flash.email_settings.update_department.failure_warning_msp2', name: department_primary_mailbox.department.name)
      response.should render_template 'admin/email_configs/edit'
    end

    it "should not allow association of a department for the global primary mailbox" do
      global_primary_email = @account.primary_email_config
      department_id = global_primary_email.department_id
      put :update, params: {
        id: global_primary_email.id,
        email_config: {
          name: global_primary_email.name,
          reply_email: global_primary_email.reply_email,
          to_email: global_primary_email.to_email,
          department_id: 999
        }
      }
      assert_equal(department_id, global_primary_email.reload.department_id)
      flash[:warning].should eql I18n.t('flash.email_settings.update_department.failure_warning_msp3')
      response.should render_template 'admin/email_configs/edit'
    end
  end

  it 'should send email config verification successfully' do
    email_config = create_email_config({reply_email: Faker::Internet.email})
    old_activator_token = email_config.activator_token
    body_hash = {
      body: {
        Status: 'Success',
        Details: "#{email_config.reply_email} is NOT in suppression list of freshservice",
        RequestId: '181f37bd-9b53-4a5e-a53d-aa280b281a0c'
      }
    }
    res = Struct.new(:code, :body).new(200, body_hash.to_json)
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(res)
    put :deliver_verification, params: { id: email_config.id }
    expect(email_config.reload.activator_token).to_not be_eql(old_activator_token)
    expect(flash[:notice]).to eql(I18n.t('flash.email_settings.send_activation.success', reply_email: email_config.reply_email))
  end

  it 'should send email config verification successfully even though the suppression list api raise the exception' do
    email_config = create_email_config({reply_email: Faker::Internet.email})
    old_activator_token = email_config.activator_token
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise('Exception')
    put :deliver_verification, params: { id: email_config.id }
    expect(email_config.reload.activator_token).to_not be_eql(old_activator_token)
    expect(flash[:notice]).to eql(I18n.t('flash.email_settings.send_activation.success', reply_email: email_config.reply_email))
  end

  it 'should disable email spam' do
    disable_default_feature('email_spam_enabled')
    put :toggle_email_spam_enabled
    @account.clear_account_features_cache
    @account.features_included?(:email_spam_enabled).should eql false
    expect(flash[:notice]).to eql(I18n.t(:'email_configs.config_saved_message'))
    response.should render_template 'admin/email_configs/_show_message'
  end

  describe 'ESM scenarios' do
    before_all do
      @test_object = Object.new.extend(AutomationControllerMethods)
    end

    before(:each) do

      @global_ws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      @primary_ws = @account.workspaces.primary_workspace
      @primary_ws.make_current
      allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
      allow_any_instance_of(Admin::EmailConfigsController).to receive(:allowed_to_access?).and_return(true)
    end

    it 'should toggle disable agent forward' do
      @primary_ws.disable_agent_forward_enabled?.should eql false
      put :toggle_disable_agent_forward, params: { workspace_id: @primary_ws.display_id, use_route: :toggle_disable_agent_forward_workspaces_admin_email_configs }
      @primary_ws.reload
      @primary_ws.disable_agent_forward_enabled?.should eql true
    end

    it 'should enable email spam' do
      @primary_ws.email_spam_enabled_enabled?.should eql false
      put :toggle_email_spam_enabled, params: { workspace_id: @primary_ws.display_id, use_route: :toggle_email_spam_enabled_workspaces_admin_email_configs }
      @primary_ws.reload
      @primary_ws.email_spam_enabled_enabled?.should eql true
    end

    it 'should enabled personalized_email_replies' do
      @primary_ws.personalized_email_replies_enabled?.should eql false
      put :personalized_email_enable, params: { workspace_id: @primary_ws.display_id, use_route: :personalized_email_enable_workspaces_admin_email_configs }
      @primary_ws.reload
      @primary_ws.personalized_email_replies_enabled?.should eql true
    end

    it 'should disable personalized_email_replies' do
      put :personalized_email_disable, params: { workspace_id: @primary_ws.display_id, use_route: :personalized_email_disable_workspaces_admin_email_configs }
      @primary_ws.reload
      @primary_ws.personalized_email_replies_enabled?.should eql false
    end

    it 'should enabled reply_to_based_tickets' do
      @primary_ws.reply_to_based_tickets_enabled?.should eql false
      put :reply_to_email_enable, params: { workspace_id: @primary_ws.display_id, use_route: :reply_to_email_enable_workspaces_admin_email_configs }
      @primary_ws.reload
      @primary_ws.reply_to_based_tickets_enabled?.should eql true
    end

    it 'should disable reply_to_based_tickets' do
      put :reply_to_email_disable, params: { workspace_id: @primary_ws.display_id, use_route: :reply_to_email_disable_workspaces_admin_email_configs }
      @primary_ws.reload
      @primary_ws.reply_to_based_tickets_enabled?.should eql false
    end

    it "should deliver test email for onboarding guide" do
      workspace = create_workspace
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @account.configs.onboarding_progress_ws = { ws_setup_email: @account.all_email_configs.last.reply_email, workspace: workspace }
        @account.reload
        put :test_email, params: { id: @account.all_email_configs.last.id, workspace_id: workspace.display_id, esm_onboarding_guide: 'true' }
        jobs = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        success = jobs.detect do |job|
          job["args"].first["performable"].should include("test_email") if job.key?("args") && job["args"].first["performable"].include?("EmailConfigNotifier")
        end
        expect(success).to be_truthy
      end
      JSON.parse(response.body)["email_sent"].should eql true
      Config.destroy_onboarding_progress_ws!
      Config.clear_cache_for(:onboarding_progress_ws, workspace)
      workspace&.destroy
    end
  end

  describe 'Negative test cases for ITSM account' do
    it 'should not allow to create global mailbox in itsm account' do
      post :create, params: get_email_config_params.merge({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      expect(response.body).to match(/redirected/)
      expect(response).to redirect_to('/support/login')
    end

    it 'should not allow mailbox deletion in itsm account when workspace has only one primary mailbox' do
      workspace = create_workspace
      email_config_id = workspace.all_email_configs.first.id
      delete :destroy, params: { id: email_config_id, workspace_id: workspace.display_id }
      expect(flash[:notice]).to eq(I18n.t('email_configs.delete_primary_email'))
      expect(response).to redirect_to("/ws/#{workspace.display_id}/admin/email_configs")
    end
  end

  describe 'Email settings and mailboxes for MSP mode', account_mode: :msp do
    it 'should render the no mailbox template if the client has no mailboxes' do
      workspace = create_workspace
      get :index, params: { workspace_id: workspace.display_id }
      expect(response.body).to include("<div id=\"no-mailbox-template\" />")
      expect(response).to render_template('admin/email_configs/index')
    end

    it 'should not render the no mailbox template if the client has mailboxes' do
      workspace = create_workspace
      email_config = create_email_config({ workspace_id: workspace.display_id })
      get :index, params: { workspace_id: email_config.workspace_id }
      expect(response.body).not_to include("<div id=\"no-mailbox-template\" />")
      expect(response).to render_template('admin/email_configs/index')
      expect(response.body).to include(email_config.reply_email)
    end

    it 'should display SPF and DKIM and IP addresses options on the global mailbox page' do
      get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to render_template('admin/email_configs/index')
      expect(response.body).to include(I18n.t('email_configs.spf_dkim_authentication'))
      expect(response.body).to include(I18n.t('email_configs.ip_whitelist_v2'))
    end

    it 'should not display SPF and DKIM and IP addresses options on the client mailbox page' do
      workspace = create_workspace
      email_config = create_email_config({ workspace_id: workspace.display_id })
      get :index, params: { workspace_id: email_config.workspace_id }
      expect(response).to render_template('admin/email_configs/index')
      expect(response.body).not_to include(I18n.t('email_configs.spf_dkim_authentication'))
      expect(response.body).not_to include(I18n.t('email_configs.ip_whitelist_v2'))
    end

    it 'should display email settings options on the global mailbox page' do
      get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to render_template('admin/email_configs/index')
      expect(response.body).to include(I18n.t('email_configs.Personalized_email_replies_v2'))
      expect(response.body).to include(I18n.t('email_configs.reply_to_tickets_v2'))
      expect(response.body).to include(CGI.escapeHTML(I18n.t('email_configs.disable_agent_forward_v2')))
      expect(response.body).to include(I18n.t('email_configs.email_spam_enabled'))
    end

    it 'should display add BCC emails options on the global mailbox page' do
      get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response.body).to include(I18n.t('email_configs.add_bcc_text'))
    end

    it 'should allow making the global mailbox as the primary mailbox' do
      email_config = create_email_config({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      email_config.primary_role = false
      email_config.save(validate: false)
      put :make_primary, params: { id: email_config.id , workspace_id: email_config.workspace_id }
      expect(email_config.reload.primary_role).to be_truthy
    end

    it 'should allow making the client mailbox as the primary mailbox' do
      workspace = create_workspace
      email_config = create_email_config({ primary_role: false, workspace_id: workspace.display_id })
      email_config.primary_role = false
      email_config.save(validate: false)
      put :make_primary, params: { id: email_config.id , workspace_id: email_config.workspace_id }
      expect(email_config.reload.primary_role).to be_truthy
    end

    it 'should allow making the client mailbox as primary and validate the enhanced mailbox text' do
      workspace = create_workspace
      email_config = create_email_config({ primary_role: false, workspace_id: workspace.display_id })
      email_config.primary_role = false
      email_config.save(validate: false)
      put :make_primary, params: { id: email_config.id , workspace_id: email_config.workspace_id }
      expect(email_config.reload.primary_role).to be_truthy
      expect(flash[:notice]).to eq(I18n.t('flash.email_settings.make_primary.success_v2', reply_email: email_config.reply_email))
    ensure
    end

    it 'should initialize a new email configuration' do
      get :new, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
      expect(response).to render_template('admin/email_configs/new')
    end

    it 'should allow to create global mailbox' do
      params = get_email_config_params.merge({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      post :create, params: params
      email_config = @account.all_email_configs.find_by(reply_email: params[:email_config][:reply_email])
      expect(email_config).not_to be_nil
      expect(email_config.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    it 'should allow creating a mailbox for the client and set it as the default primary mailbox' do
      workspace = create_workspace({name: Faker::Name.name})
      params = get_email_config_params.merge({ workspace_id: workspace.display_id })
      post :create, params: params
      email_config = @account.all_email_configs.find_by(reply_email: params[:email_config][:reply_email])
      expect(email_config).not_to be_nil
      expect(email_config.primary_role).to be_truthy
      expect(email_config.workspace_id).to eq(workspace.display_id)
    end

    it 'should allow updating the client mailbox' do
      workspace = create_workspace
      email_config = create_email_config({ workspace_id: workspace.display_id })
      params = get_email_config_params
      params[:id] = email_config.id
      params[:workspace_id] = email_config.workspace_id
      put :update, params: params
      email_config.reload
      expect(email_config.name).to eq(params[:email_config][:name])
      expect(email_config.reply_email).to eq(params[:email_config][:reply_email])
      expect(email_config.workspace_id).to eq(workspace.display_id)
    end

    it 'should not automatically create a default primary mailbox when a client is created' do
      workspace = create_workspace
      expect(workspace.all_email_configs).to be_empty
    end

    it 'should not allow deletion of the global primary mailbox' do
      email_config = @account.primary_email_config
      delete :destroy, params: { id: email_config.id, workspace_id: email_config.workspace_id }
      expect(flash[:notice]).to eq(I18n.t('email_configs.delete_primary_email'))
    end

    it 'should allow mailbox deletion if the client has only one primary mailbox' do
      workspace = create_workspace
      email_config = create_email_config({ workspace_id: workspace.display_id })
      delete :destroy, params: { id: email_config.id, workspace_id: email_config.workspace_id }
      expect(flash[:notice]).to eq(I18n.t('email_configs.delete_success'))
    ensure
    end
  end

  describe 'disallowed mailbox email' do
    it 'should not allow creation of mailbox with disallowed email' do
      @email = 'test123@freshworks.com'
      params = get_email_config_params
      post :create, params: params
      expect(response.body).to match(/Email domain is restricted/)
      expect(response).to render_template('admin/email_configs/new')
    end

    it 'should not allow creation of custom mailbox (incoming and outgoing) with disallowed email' do
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      params = oauth_custom_mailbox_params({ username: 'custom.mailbox@freshworks.com' })
      params[:email_config][:reply_email] = Faker::Internet.email
      post :create, params: params
      expect(response.body).to match(/Email domain is restricted/)
      expect(response).to render_template('admin/email_configs/new')
    end

    it 'should not allow mailbox creation with disallowed email based on configured regexes' do
      BaseRedis.sadd(Redis::RedisKeys::DISALLOWED_MAILBOX_EMAIL_REGEXES, "/\\A[a-zA-Z0-9._%+-]+@freshpo\\.com\\z/")
      BaseRedis.sadd(Redis::RedisKeys::DISALLOWED_MAILBOX_EMAIL_REGEXES, "/\\A[a-zA-Z0-9._%+-]+@freshdesk\\.com\\z/")
      # generic freshworks email
      @email = 'test.automation@freshdesk.com'
      params = get_email_config_params
      post :create, params: params
      expect(response.body).to match(/Email domain is restricted/)
      expect(response).to render_template('admin/email_configs/new')
      # generic freshpo email
      @email = 'test.automation@freshpo.com'
      params = get_email_config_params
      post :create, params: params
      expect(response.body).to match(/Email domain is restricted/)
      expect(response).to render_template('admin/email_configs/new')
    ensure
      BaseRedis.remove_key(Redis::RedisKeys::DISALLOWED_MAILBOX_EMAIL_REGEXES)
    end

    it 'should allow creation of mailbox with whitelisted email' do
      @email = 'whitelisted@freshworks.com'
      BaseRedis.sadd(Redis::RedisKeys::WHITELISTED_MAILBOX_EMAILS, @email)
      params = get_email_config_params
      post :create, params: params
      new_email_config = @account.all_email_configs.find_by(reply_email: @email)
      expect(new_email_config).not_to be_nil
    ensure
      BaseRedis.srem(Redis::RedisKeys::WHITELISTED_MAILBOX_EMAILS, @email)
    end

    it 'should allow creation of custom mailbox (incoming and outgoing) with whitelisted email' do
      username = 'whitelisted.custom.mailbox@freshworks.com'
      BaseRedis.sadd(Redis::RedisKeys::WHITELISTED_MAILBOX_EMAILS, username)
      allow(controller).to receive(:verify_mailbox_details_with_service).and_return({ success: true, msg: "" })
      params = oauth_custom_mailbox_params({ username: username })
      params[:email_config][:reply_email] = Faker::Internet.email
      post :create, params: params
      new_email_config = @account.all_email_configs.find_by(reply_email: params[:email_config][:reply_email])
      expect(new_email_config).not_to be_nil
      expect(new_email_config.imap_mailbox.user_name).to be_eql(username)
      expect(new_email_config.smtp_mailbox.user_name).to be_eql(username)
    ensure
      BaseRedis.srem(Redis::RedisKeys::WHITELISTED_MAILBOX_EMAILS, username)
    end

    it 'should allows mailbox creation with disallowed email when skip_disallow_mailbox_email is enabled' do
      @account.enable_er_skip_disallow_mailbox_email!
      @email = 'sample.test@freshworks.com'
      params = get_email_config_params
      post :create, params: params
      new_email_config = @account.all_email_configs.find_by(reply_email: @email)
      expect(new_email_config).not_to be_nil
    ensure
      @account.clear_er_skip_disallow_mailbox_email!
    end
  end

  describe '#save_onboarding_progress' do
    before(:each) do
      Config.destroy_nuo_progress!
      Config.clear_cache_for(:nuo_progress)
    end

    context 'when account is in MSP mode', account_mode: :msp do
      context 'when can_save_progress? returns false' do
        before do
          allow(controller).to receive(:can_save_progress?).and_return(false)
        end

        context '#create email config for non-global client' do
          let(:client) { create_client }
          let(:non_global_params) { get_email_config_params.merge({ workspace_id: client.display_id }) }

          it 'should not save onboarding guide progress' do
            post :create, params: non_global_params
            expect(@account.all_email_configs.find_by(reply_email: non_global_params[:email_config][:reply_email])).not_to be_nil
            expect(Config.nuo_progress).to be_nil
          end
        end

        context '#update email config for global client' do
          let(:email_config) { create_email_config({workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }

          it 'should not save onboarding guide progress' do
            put :update, params: {id: email_config.id, name: Faker::Lorem.word }
            expect(Config.nuo_progress).to be_nil
          end
        end
      end

      context 'when can_save_progress? returns true' do
        context '#create email config for non-global client' do
          let(:client) { create_client }
          let(:non_global_params) { get_email_config_params.merge({ workspace_id: client.display_id }) }

          it 'should save onboarding guide progress' do
            post :create, params: non_global_params
            expect(@account.all_email_configs.find_by(reply_email: non_global_params[:email_config][:reply_email])).not_to be_nil
            expect(Config.nuo_progress[:config]['onboarding']).to include({'setup_email' => true})
          end
        end

        context '#update email config for global client' do
          before do
            allow(Workspace).to(receive(:current).and_return(@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)))
          end

          let(:email_config) { create_email_config({workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }

          it 'should save onboarding guide progress' do
            put :update, params: get_email_config_params.merge({id: email_config.id})
            expect(Config.nuo_progress[:config]['onboarding']).to include({'setup_email' => true})
          end
        end
      end
    end
  end
end
