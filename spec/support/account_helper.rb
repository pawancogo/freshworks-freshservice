# frozen_string_literal: true

require Rails.root.join('lib/pre_bootstrap_migrations')

module AccountHelper
  include Redis::RedisKeys
  include FreshdeskCore::Model

  def create_test_account(name = "test_account", domain = Faker::Internet.domain_word, options = {})
    PreBootstrapMigrations.run_all
    # Skip returning test account.
    unless options[:freshid_v2_account]
      subscription = Subscription.where("state != 'suspended'").first
      @acc = Account.fetch_by_id(subscription.account_id) unless subscription.nil?
      @acc = Account.find_by(name: 'Test Account') if @acc.nil?
      unless @acc.nil?
        # Some specs depend on Account.current.mode to route workspace strategies.
        # Ensure a deterministic default mode for the shared test account.
        @acc.update_column(:mode, AccountConstants::ACCOUNT_MODES[AccountConstants::ITSM_ACCOUNT_MODE]) if @acc.mode.blank?
        @acc.make_current
        create_dummy_customer
        return @acc
      end
    end

    options[:freshid_v2_account] ? create_new_account(domain, Helpdesk::EMAIL[:sample_email], freshid_v2_account: true) : create_new_account(domain)
    update_currency
    @account = @acc
    @acc
  end

  def current_account
    Account.current || @account
  end

  def current_user
    User.current || @user
  end

  def shard_mappings_auto_increment
    auto_increment_query = "ALTER TABLE shard_mappings AUTO_INCREMENT = #{Time.now.to_i}"
    ActiveRecord::Base.connection.execute(auto_increment_query)
  end

  def create_test_billing_acccount
    create_new_account("billingtest#{Time.now.to_i}", "sample+#{Time.now.to_i}@freshdesk.com")
  end

  def create_new_account(domain = Faker::Internet.domain_word, user_email = Helpdesk::EMAIL[:sample_email], options = {})
    # Run pre-bootstrap migrations before account creation
    PreBootstrapMigrations.run_all

    if options[:freshid_v2_account]
      allow_any_instance_of(Post).to receive(:post_to_yammer).and_return(true)
      allow_any_instance_of(Itil::RequesterGroup).to receive(:filter_gp_events).and_return(true)
      allow_any_instance_of(User).to receive(:update_agents_count_in_crm).and_return(true)
      allow_any_instance_of(Account).to receive(:agent_password_policy_from_cache).and_return(nil)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    signup = Signup.new(
      account_name: 'Test Account',
      account_domain: domain,
      locale: I18n.default_locale,
      user_name: 'Support',
      user_password: 'test',
      user_password_confirmation: 'test',
      user_email: user_email,
      user_helpdesk_agent: true,
      user_api_key_enabled: true,
      ws_signup_params: {}
    )

    # set freshid version for v2.
    if options[:freshid_v2_account]
      signup.account.freshid_version = "V2"
    end

    signup.save
    PopulateGlobalBlacklistIpsTable.create_default_record
    @acc = signup.account
    # Signup helper in specs doesn’t pass account_mode; default to ITSM to avoid nil-mode routing.
    @acc.update_column(:mode, AccountConstants::ACCOUNT_MODES[AccountConstants::ITSM_ACCOUNT_MODE]) if @acc.mode.blank?
    @acc.make_current
    create_dummy_customer
    @acc
  end

  def create_new_esm_account(name, domain, options = {})
    # Run pre-bootstrap migrations before account creation
    PreBootstrapMigrations.run_all

    User.reset_current_user
    Current.workspace_creation_seeding = true
    signup = Signup.new(
      account_name: name,
      account_domain: "#{domain}-#{Time.now.to_i}",
      locale: I18n.default_locale,
      user_name: 'Support',
      user_password: 'test',
      user_password_confirmation: 'test',
      user_email: "sample+#{Time.now.to_i}@freshdesk.com",
      user_helpdesk_agent: true,
      user_api_key_enabled: true,
      ws_signup_params: {}
    )
    signup.account.cloned_account = true if options[:cloned_account]
    signup.save
    account = signup.account
    account.workspaces.create({ name: 'HR', account_id: account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: 0, display_id: 3 })
    Workspace.reset_current
    Current.workspace_creation_seeding = nil
    account
  end

  def create_dummy_customer
    @customer = @acc.users.where("helpdesk_agent = 0 and email IS NOT NULL and active = 1 and deleted = 0").limit(1).first

    if @customer.nil?
      @customer = FactoryBot.build(:user, :account => @acc, :email => Faker::Internet.email, :user_role => SpecConstants::CUSTOM_ROLE)
      @customer.save
    end
    @customer
  end

  def clear_data
    #Account.destroy_all
    User.destroy_all
    Group.destroy_all
    Agent.destroy_all
    Helpdesk::Ticket.destroy_all
    AgentGroup.destroy_all
    Solution::Category.destroy_all
    Solution::Folder.destroy_all  
    Solution::Article.destroy_all  
  end

  def destroy_account(account)
    allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix)
    perform_destroy(account)
  end

  def update_currency
    currency = Subscription::Currency.find_by(name: "USD")
    if currency.blank?
      Subscription::Currency.create!(
        name: "USD",
        billing_site: "freshpo-test",
        billing_api_key: "test_billing_api_key",
        exchange_rate: 1
      )
    end
    subscription = @acc.subscription
    subscription.set_billing_params("USD")
    subscription.state.downcase!
    subscription.save(validate: false)
  end

  def mue_key_state(account)
    $redis_others.sismember(USER_EMAIL_MIGRATED, account.id.to_s)
  end

  def enable_mue_key(account)
    $redis_others.sadd(USER_EMAIL_MIGRATED, account.id.to_s) unless $redis_others.sismember(USER_EMAIL_MIGRATED, account.id.to_s)
  end

  def disable_mue_key(account)
    $redis_others.srem(USER_EMAIL_MIGRATED, account.id.to_s) if $redis_others.sismember(USER_EMAIL_MIGRATED, account.id.to_s)
  end

  def restore_default_feature feature
    @account.reload
    @account.features.send(feature).create unless @account.features_included?(feature.to_sym)
  end

  def enable_default_feature(default_feature)
    @account.reset_feature_from_cache_variable
    @account.features.safe_send(default_feature).create unless @account.features_included?(default_feature.to_sym)
    @account.reload
  end

  def disable_default_feature(default_feature)
    @account.features.send(default_feature).destroy if @account.features_included?(default_feature.to_sym)
    @account.reset_feature_from_cache_variable
    @account.reload
  end

  def portal_url
    return nil unless @account
    portal    = @account.main_portal
    protocol  = portal.ssl_enabled? ? 'https://' : 'http://'
    return (protocol + portal.host)
  end

  def account_protocol
    portal    = @account.main_portal
    protocol  = portal.ssl_enabled? ? 'https://' : 'http://'
  end

  def account
    Account.current
  end

  # Test cases use this to create a new acount.
  def create_new_test_account(name, domain, admin_email, admin_name)
    signup_params = { "callback"=>"", "account"=>{"name"=> name, "domain"=>domain}, 
        "utc_offset"=>"5.5", "user"=>{"email"=>admin_email, "name"=>admin_name} }
      
    Resque.inline = true
    post :new_signup_free, signup_params
    Resque.inline = false
  end
  
  def get_features_list account
    plan_name = account.plan_name
    features_list = SubscriptionPlan.get_plan_features(plan_name)

    new_features = SubscriptionPlan.current.map{ |f| f.name.downcase.to_sym }
    features_list += new_features[0..new_features.find_index(plan_name)]
    features_list += Account::SELECTABLE_FEATURES.select {|k,v| v==true}.keys
    features_list
  end

  def create_freshid_v2_stub(account_name, domain, admin_name, admin_email)

    begin
      response = Faraday.get "https://#{FRESHID_V2_END_POINT}"
      return if response.success?
    rescue
    end
    endpoint = FRESHID_V2_END_POINT.remove('accounts.')
    # FreshID Auth HTTP request
    auth = Base64::strict_encode64("#{FRESHID_V2_CLIENT_ID}:#{FRESHID_V2_CLIENT_SECRET}")
    stub_request(:post, /.*#{endpoint}\/oauth\/token.*/).
        with(headers: {'Accept'=>'*/*; q=0.5, application/xml', 'Accept-Encoding'=>'gzip, deflate',
                       'Authorization'=>"Basic #{auth}",
                       'User-Agent'=>'Ruby'}).
        to_return(status: 200, body: {"access_token": "asdfmliwerkn324ikafmn", "expires_in": 3600,
                                      "scope": "string", "token_type": "access_token"}.to_json)

    org_domain = Faker::Internet.domain_word
    org_id = rand(10 ** 17).to_s.rjust(10,'0')
    account_id = rand(10 ** 17).to_s.rjust(10,'0')
    user_id = rand(10 ** 17).to_s.rjust(10,'0')

    signup_response = { :organisation=> {:id=>org_id, :name=>account_name, :title=>nil, :description=>nil,
                                        :domain=>"#{org_domain}.#{endpoint}", :alternate_domain=>nil,
                                        :address=>nil, :phone=>nil, :time_zone=>nil, :locale=>nil, :region_code=>:US},
                       :account=> {:id=>account_id, :organisation_id=>org_id, :product_id=>FRESHID_V2_PRODUCT_ID,
                                   :name=>account_name, :domain=>"#{domain}.freshgenie.com", :description=>nil,
                                   :url=>nil, :locale=>nil, :time_zone=>nil, :status=>:ACTIVATED, :external_id=>nil,
                                   :region_code=>:UNSPECIFIED},
                       :user=> {:id=>user_id, :organisation_id=>org_id, :first_name=>"FreshID_V2", :middle_name=>nil,
                                :last_name=>"User", :email=>admin_email, :phone=>nil, :mobile=>nil, :job_title=>nil,
                                :company_name=>nil, :activate_time=>nil, :locale=>nil, :status=>:ACTIVATED,
                                :accounts=>[], :admin=>true}}

    user_activation_hash = {:organisation_id=>org_id, :user_id=>user_id,
                            :hash_code=>"a9a5bef4-8879-4b9a-8139-48a7f9413f2a", :expire_time=>15708730140,
                            :status=>:ACTIVE, :type=>:INVITE, :redirect_uri=>"https://#{domain}.freshgenie.com/support/login",
                            :url=>"https://#{org_domain}.#{endpoint}/invite/a9a5bef4-8879-4b9a-8139-48a7f9413f2a"}

    freshid_response = Freshworks::GRPCHelper::hash_to_grpc_request(
        Freshworks::User::V2::CreateOrganisationAccountUserResponse, signup_response)
    GrpcMock.stub_request("/freshworks.user.v2.UserService/CreateOrganisationAccountUser").to_return(freshid_response)

    signup_response[:user][:admin] = false
    get_user = lambda {
                signup_response[:user][:id] = rand(10 ** 17).to_s.rjust(10,'0')
                signup_response[:user]
              }
    # Same user response is returned for all user create request
    GrpcMock.stub_request("/freshworks.user.v2.UserService/CreateUser").
        to_return(Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::User, get_user.call),
                  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::User, get_user.call),
                  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::User, get_user.call))
    GrpcMock.stub_request("/freshworks.user.v2.UserHashService/CreateActivationHash").
        to_return(Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::UserHash, user_activation_hash))
  end

  def enable_feature(feature)
    @account.features.send(feature).send(:create)
    @account.make_current.reload
    yield
    @account.features.send(feature).send(:destroy)
    @account.make_current.reload
  end
end
