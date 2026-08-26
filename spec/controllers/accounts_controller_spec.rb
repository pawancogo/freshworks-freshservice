require 'spec_helper'

describe AccountsController do
  include AttachmentHelper
  include ErmHelper
  include HashUtil
  include WorkspacesHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    stub_attachment_virus_check
    @account.technicians = @account.users
    allow_any_instance_of(User).to receive(:update_agents_count_in_crm).and_return(true)
  end

  after(:each) do
    @account.reload
    @account.make_current
    login_admin
  end

  # AccountConstants::NAME_REGEX requires a lowercase letter; Faker::Lorem.characters can fail ChangeUrl validation.
  def valid_new_subdomain
    "sub#{SecureRandom.hex(4)}"
  end

  describe 'set_additional_signup_params' do
    let(:controller_instance) { AccountsController.new }
    let(:base_signup_params) do
      {
        user_email: 'test@example.com',
        account_name: 'Test Company',
        account_domain: nil
      }
    end

    before do
      allow(controller_instance).to receive(:params).and_return(params)
      allow(controller_instance).to receive(:render)
    end

    context 'when account_domain is present and local signup is disabled' do
      let(:params) do
        {
          signup: base_signup_params.merge(account_domain: 'custom-domain'),
          callback: 'test_callback'
        }
      end

      before do
        allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
      end

      it 'returns early without processing' do
        expect(DomainGenerator).not_to receive(:new)
        expect(controller_instance).not_to receive(:render)

        controller_instance.send(:set_additional_signup_params)
      end
    end

    context 'when account_domain is blank or local signup is enabled' do
      before do
        allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(true)
      end

      context 'when domain generator is valid' do
        before do
          allow_any_instance_of(DomainGenerator).to receive(:valid?).and_return(true)
        end

        context 'when account_domain is blank' do
          let(:params) do
            {
              signup: base_signup_params.merge(account_domain: nil),
              callback: 'test_callback'
            }
          end

          it 'sets account_domain to subdomain' do
            allow_any_instance_of(DomainGenerator).to receive(:domain).and_return('test-company')
            controller_instance.send(:set_additional_signup_params)

            expect(params[:signup][:account_domain]).to eq('test-company')
          end
        end

        context 'when account_domain is empty string' do
          let(:params) do
            {
              signup: base_signup_params.merge(account_domain: ''),
              callback: 'test_callback'
            }
          end

          it 'sets account_domain to subdomain' do
            allow_any_instance_of(DomainGenerator).to receive(:domain).and_return('test-company')
            controller_instance.send(:set_additional_signup_params)

            expect(params[:signup][:account_domain]).to eq('test-company')
          end
        end

        context 'when account_domain is already present' do
          let(:params) do
            {
              signup: base_signup_params.merge(account_domain: 'existing-domain'),
              callback: 'test_callback'
            }
          end

          it 'does not change the existing account_domain' do
            controller_instance.send(:set_additional_signup_params)

            expect(params[:signup][:account_domain]).to eq('existing-domain')
          end
        end
      end

      context 'when domain generator is invalid' do
        let(:params) do
          {
            signup: base_signup_params,
            callback: 'test_callback'
          }
        end

        let(:mock_errors) { double('errors') }
        let(:error_json) { { 'base' => ['domain is not available'] } }

        before do
          allow_any_instance_of(DomainGenerator).to receive(:valid?).and_return(false)
          allow_any_instance_of(DomainGenerator).to receive(:errors).and_return(mock_errors)
          allow(mock_errors).to receive(:fd_json).and_return(error_json)
        end

        it 'renders error JSON with callback' do
          expect(controller_instance).to receive(:render).with(
            json: { success: false, errors: error_json },
            callback: 'test_callback'
          )

          controller_instance.send(:set_additional_signup_params)
        end

        it 'does not modify params' do
          original_params = params[:signup].dup

          controller_instance.send(:set_additional_signup_params)

          expect(params[:signup]).to eq(original_params)
        end
      end

      context 'when local signup is disabled but account_domain is blank' do
        let(:params) do
          {
            signup: base_signup_params.merge(account_domain: nil),
            callback: 'test_callback'
          }
        end

        before do
          allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
          allow_any_instance_of(DomainGenerator).to receive(:valid?).and_return(true)
        end

        it 'processes the request normally' do
          controller_instance.send(:set_additional_signup_params)

          expect(params[:signup][:account_domain]).to eq('testcompany')
        end
      end
    end
  end

  it 'should signup a new account for esm' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }
    Resque.inline = true
    allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    signup_status["url"].should be_present

    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
    # map admin user to global workspace in itsm
    expect(User.current.tagged_workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  ensure
    new_account&.delete
  end

  it 'should signup a new account for esm - production environment' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }
    Resque.inline = true
    allow(Rails.env).to receive(:production?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    signup_status["url"].should be_present

    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
  ensure
    new_account&.delete
  end

  it 'should signup a new account for esm - non asset plan' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name }, "esm": true }
    Resque.inline = true
    allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
    allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter])
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    signup_status["url"].should be_present

    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
  ensure
    new_account&.delete
  end

  it 'should signup a new account with api_v1_restricted as false if feature flag is disabled' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

    Resque.inline = true
    Erm.disable({ feature: :api_v1_deprecated_wf_feature, level: 'new_signups' })
    Erm.disable({ feature: :api_v1_deprecated_pc_feature, level: 'new_signups' })
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy

    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
    new_account.api_v1_restricted?.should be_falsey
  ensure
    new_account&.delete
  end

  it 'should signup a new account with api_v1_restricted as true if feature flag is enabled' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

    Resque.inline = true
    Erm.enable({ feature: :api_v1_deprecated_wf_feature, level: 'new_signups' })
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy

    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
    new_account.api_v1_restricted?.should be_truthy
  ensure
    new_account&.delete
  end

  it 'should signup a new account with pc 2.0 enabled' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name }, "misc" => { "ubx_pc_version" => 2.0 } }

    Resque.inline = true
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    new_account = Account.fetch_by_id(signup_status["account_id"])
  ensure
    new_account&.delete
  end

  it 'should signup a new account with custom features' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name }, "custom_features" => ['route_iq'] }

    Resque.inline = true
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    new_account = Account.fetch_by_id(signup_status["account_id"])
  ensure
    new_account&.delete
  end

  it 'should signup a new account with agent load configs' do
    allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(true)
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

    Resque.inline = true
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    new_account = Account.fetch_by_id(signup_status["account_id"])
    test_user = new_account.users.find_by(email: admin_email)
    expect(test_user.workload_configs.count).to eq(1)
  ensure
    new_account&.delete
  end

  it 'should signup a new account and Interstellar update should be scheduled' do
    allow(Rails.env).to receive(:production?).and_return(true)
    allow(SeedFu::PopulateSeed).to receive(:populate).and_return(true)
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

    Resque.inline = true
    Sidekiq::Testing.fake! do
      post :new_signup_free, params: signup_params
      expect { Interstellar::SubscriptionEventsWorker.perform_async({}) }.not_to raise_error
    end
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
  end

  it 'should signup a new account for esm and enqueue FeatureCallbacksWorker' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name }, "esm": true }
    Resque.inline = true
    allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    signup_status["url"].should be_present

    new_account = Account.fetch_by_id(signup_status["account_id"])
    job = Sidekiq::Queues.jobs_by_queue["signup"]
    success = false
    job.each do |value|
      next unless value["class"] == "AccountSignup::FeatureCallbacksWorker"
      success = true
      break
    end
    expect(success == true)
  ensure
    new_account&.delete
  end

  it 'should signup a new account and enqueue FixturesCallbackWorker' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name }, "esm": true }
    Resque.inline = true
    allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    signup_status["url"].should be_present

    new_account = Account.fetch_by_id(signup_status["account_id"])
    job = Sidekiq::Queues.jobs_by_queue["signup"]
    success = false
    job.each do |value|
      next unless value["class"] == "AccountSignup::FixturesCallbackWorker"
      success = true
      break
    end
    expect(success == true)
  ensure
    new_account&.delete
  end

  it 'should signup a new account with native_discovery_cloud_recon_v2 as true' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }
    Resque.inline = true
    allow_any_instance_of(Billing::Subscription).to receive(:create_subscription).and_return(true)
    post :new_signup_free, params: signup_params
    Resque.inline = false
    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    new_account = Account.find(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
    new_account.native_discovery_cloud_recon_v2?.should be_truthy
  ensure
    new_account&.delete
  end

  context 'deprecation of basic auth' do
    it 'should signup a new account with basic_auth_api_v2_deprecation as true if feature flag is enabled' do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

      Resque.inline = true
      BaseRedis.set_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH, true)
      post :new_signup_free, params: signup_params
      Resque.inline = false
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy

      new_account = Account.fetch_by_id(signup_status["account_id"])
      new_account.admin_email.should match(admin_email)
      new_account.basic_auth_api_v2_deprecation?.should be_truthy
    ensure
      new_account&.delete
      BaseRedis.remove_key(Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH)
    end

    it 'should signup a new account with basic_auth_api_v2_deprecation as false if feature flag is disabled' do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

      Resque.inline = true
      post :new_signup_free, params: signup_params
      Resque.inline = false
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy

      new_account = Account.fetch_by_id(signup_status["account_id"])
      new_account.admin_email.should match(admin_email)
      new_account.basic_auth_api_v2_deprecation?.should be_falsey
    ensure
      new_account&.delete
    end
  end

  context "Test post logout redirect uri" do
    it 'should signup a new account with freshid_post_logout_redirect as true if redis is set' do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

      Resque.inline = true
      BaseRedis.set_key(Redis::RedisKeys::FRESHID_POST_LOGOUT_REDIRECT, true)
      post :new_signup_free, params: signup_params
      Resque.inline = false
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy

      new_account = Account.fetch_by_id(signup_status["account_id"])
      new_account.admin_email.should match(admin_email)
      new_account.freshid_post_logout_redirect?.should be_truthy
    ensure
      new_account&.delete
      BaseRedis.remove_key(Redis::RedisKeys::FRESHID_POST_LOGOUT_REDIRECT)
    end

    it 'should signup a new account with freshid_post_logout_redirect as false if redis is not set' do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }

      Resque.inline = true
      post :new_signup_free, params: signup_params
      Resque.inline = false
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy

      new_account = Account.fetch_by_id(signup_status["account_id"])
      new_account.admin_email.should match(admin_email)
      new_account.freshid_post_logout_redirect?.should be_falsey
    ensure
      new_account&.delete
    end
  end

  context "when language of an account is passed" do
    it 'signups a new account with language passed' do
      admin_email = "freshservice-test#{Faker::Internet.email}"
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test1", "lang" => "ja-JP" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => Faker::Name.name } }

      post :new_signup_free, params: signup_params

      expect(response).to have_http_status(:success)
      signup_status = JSON.parse(response.body)
      expect(signup_status["success"]).to eq(true)

      new_account = Account.fetch_by_id(signup_status["account_id"])
      expect(new_account.admin_email).to eq(admin_email)
      expect(new_account.language).to eq(signup_params["account"]["lang"])
    ensure
      new_account&.delete
    end
  end
  describe "#email_only_signup" do
    context "when language of an account is passed" do
      it 'signups a new account using email with language passed' do
        admin_email = "freshservice-test#{Faker::Internet.email}"
        signup_params = { "callback" => "", "account" => { "name" => "RSpec Test2", "lang" => "ja-JP" },
                          "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => Faker::Name.name } }

        post :email_only_signup, params: signup_params

        expect(response).to have_http_status(:success)
        signup_status = JSON.parse(response.body)
        expect(signup_status["success"]).to eq(true)

        new_account = Account.fetch_by_id(signup_status["account_id"])
        expect(new_account.admin_email).to eq(admin_email)
        expect(new_account.language).to eq(signup_params["account"]["lang"])
      ensure
        new_account&.delete
      end
    end
  end

  it 'should get account data on edit without redis_display_id feature' do
    get :edit
    @account.features.redis_display_id.destroy
    assigns[:obj].get_ticket_display_id.should be_eql(@account.get_max_display_id)
  end

  it 'should get updated ticket display id with redis_display_id feature' do
    @account.features.redis_display_id.create
    controller.remove_key "TICKET_DISPLAY_ID:#{@account.id}"
    allow_any_instance_of(Account).to receive(:get_max_display_id).and_return(0)
    new_display_id = (10000..1000000).to_a.sample
    @account.update(:ticket_display_id => new_display_id)
    get :edit
    assigns[:obj].get_ticket_display_id.should be_eql(new_display_id - 1)

    @account.features.redis_display_id.destroy
  end

  it 'should get account data on edit with pula currency' do
    Account.current.enable_vl_sep_hack_day!
    get :edit
    expect(response.body).to match('Pula')
    Account.current.clear_vl_sep_hack_day!
  end

  it 'should get account data on edit without pula currency' do
    Account.current.clear_vl_sep_hack_day!
    get :edit
    expect(response.body).not_to match('Pula')
  end

  it 'should get account data on edit with Bahrain currency' do
    get :edit
    expect(response.body).to match('Bahrain Dinar')
  end

  it 'should redirects to servicedesk settings when Multiple Portals ERM flag is true' do
    allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
    allow(Account).to receive(:current).and_return(@account)
    get :edit
    expect(response).to redirect_to(admin_servicedesk_settings_path)
  end

  it 'should update account details' do
    begin
      @account.update({ account_additional_settings_attributes: { id: @account.account_additional_settings.id, supported_languages: %w(hr da)} })
      new_time_format = (@account.time_format == FsTimeFormat::TIME_FORMATS[:default]) ? FsTimeFormat::TIME_FORMATS[:military] : FsTimeFormat::TIME_FORMATS[:default]
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                                     "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                                "tab_color" => "#006063", "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                       "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                       "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.time_format).to be_eql(new_time_format)
      expect(@account.account_additional_settings_from_cache.try(:additional_settings)[:time_format]).to be_eql(new_time_format)
      @account.main_portal.name.should match("RSpec new account")
      expect(@account.account_additional_settings.supported_languages).to match_array(%w(hr da))
    ensure
      @account.update({ account_additional_settings_attributes: { id: @account.account_additional_settings.id, supported_languages: [] } })
    end
  end

  context 'updating account preferences' do
    let(:updated_tab_color) { '#006063' }
    let(:updated_modern_tab_color) { '#400570' }
    let(:new_time_format) { (@account.time_format == FsTimeFormat::TIME_FORMATS[:default]) ? FsTimeFormat::TIME_FORMATS[:military] : FsTimeFormat::TIME_FORMATS[:default] }

    it 'should update agent portal colour to modern_tab_colour if present in account details' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "modern_tab_color" => updated_modern_tab_color, "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:modern_tab_color]).to eq(updated_modern_tab_color)
    end

    it 'should update agent portal colour to tab_colour in account details' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "tab_color" => updated_tab_color, "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:tab_color]).to eq(updated_tab_color)
    end

    it 'should update tab_colour and modern_tab_color in account details if passed as params' do
       update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "tab_color" => updated_tab_color, "modern_tab_color" => updated_modern_tab_color, "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:tab_color]).to eq(updated_tab_color)
      expect(account.main_portal.preferences[:modern_tab_color]).to eq(updated_modern_tab_color)
    end

    it 'should update the classic_ui_enabled value to false in account preferences if passed' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "classic_ui_enabled" => false, "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:classic_ui_enabled]).to eq(false)
    end

    it 'should update the classic_ui_enabled value to true in account preferences if passed' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "classic_ui_enabled" => true, "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:classic_ui_enabled]).to eq(true)
    end

    it 'should update the apply_dew_color value to false in account preferences if passed' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "classic_ui_enabled" => false, "bg_color" => "#efefef", "contact_info" => "", "apply_dew_color" => "false" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:apply_dew_color]).to eq(false)
    end

    it 'should update the apply_dew_color value to true in account preferences if passed' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "classic_ui_enabled" => true, "bg_color" => "#efefef", "contact_info" => "", "apply_dew_color" => "true" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:apply_dew_color]).to eq(true)
    end

    it 'should not update the apply_dew_color value if not passed' do
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account",
                                                               "portal_url" => "", "language" => "en", "preferences" => { "logo_link" => "", "header_color" => "#252525",
                                                                                                                          "classic_ui_enabled" => true, "bg_color" => "#efefef", "contact_info" => "" }, "id" => "1" },
                                 "account_additional_settings_attributes" => { "date_format" => "1", "currency_symbol" => "$", "id" => "1" },
                                 "time_zone" => "Chennai", "time_format" => new_time_format, "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(account.main_portal.preferences[:apply_dew_color]).to eq(true) # returns default value
    end
  end

  it "should not update account primary language from account update when it has supported languages" do
    begin
      @account.features.multi_language.create
      @account.clear_account_additional_settings_from_cache
      @account.update({ main_portal_attributes: { "id": @account.main_portal.id, language: "en" }, account_additional_settings_attributes: { id: @account.account_additional_settings.id, supported_languages: %w(hr da) } })
      update_params = { "account": { "time_zone" => "Chennai", "time_format" => FsTimeFormat::TIME_FORMATS[:default], "ticket_display_id" => "100",
                                     "main_portal_attributes" => { "id": @account.main_portal.id, "name" => "updated account", "language" => "da", 'preferences' => { 'contact_info' => '' } },
                                     "account_additional_settings_attributes" => { "id": @account.account_additional_settings.id, "date_format": "1", "currency_symbol": "$", "supported_languages": ["ca"] }
      }
      }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      @account.main_portal.name.should match("updated account")
      expect(@account.account_additional_settings.supported_languages).to match_array(%w(hr da))
      expect(@account.main_portal.language).to eq("en")
    ensure
      @account.features.multi_language.destroy!
      @account.update({ main_portal_attributes: { "id": @account.main_portal.id, language: "en" }, account_additional_settings_attributes: { id: @account.account_additional_settings.id, supported_languages: [] } })
    end
  end

  it "should update account primary language from account update when it does not have supported languages" do
    begin
      @account.features.multi_language.create
      @account.update({ main_portal_attributes: { "id": @account.main_portal.id, language: "en" }, account_additional_settings_attributes: { id: @account.account_additional_settings.id, supported_languages: [] } })
      update_params = { "account": { "time_zone" => "Chennai", "time_format" => FsTimeFormat::TIME_FORMATS[:default], "ticket_display_id" => "100",
                                     "main_portal_attributes" => { "id": @account.main_portal.id, "name" => "updated account", "language" => "da", 'preferences' => { 'contact_info' => '' } },
                                     "account_additional_settings_attributes" => { "id": @account.account_additional_settings.id, "date_format": "1", "currency_symbol": "$", "supported_languages": ["ca"] }
      }
      }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      @account.main_portal.name.should match("updated account")
      expect(@account.account_additional_settings.supported_languages).to match_array([])
      expect(@account.main_portal.language).to eq("da")
    ensure
      @account.features.multi_language.destroy!
      @account.update({ main_portal_attributes: { "id": @account.main_portal.id, language: "en" } })
    end
  end

  it "should delete the existing module names file if account primary language is updated" do
    begin
      @account.features.multi_language.create
      CustomTranslate.enable!
      @account.enable_pirate_language!
      create_sample_attachment_for_module_names_translation
      @account.update({ main_portal_attributes: { "id": @account.main_portal.id, language: "en" }, account_additional_settings_attributes: { id: @account.account_additional_settings.id, supported_languages: [] } })
      update_params = { "account": { "time_zone" => "Chennai", "time_format" => FsTimeFormat::TIME_FORMATS[:default], "ticket_display_id" => "100",
                                     "main_portal_attributes" => { "id": @account.main_portal.id, "name" => "updated account", "language" => "da", 'preferences' => { 'contact_info' => '' } },
                                     "account_additional_settings_attributes" => { "id": @account.account_additional_settings.id, "date_format": "1", "currency_symbol": "$" }
      }
      }
      put :update, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      @account.main_portal.name.should match("updated account")
      expect(@account.main_portal.language).to eq("da")
      expect(Itil::Attachment.translation_for("en")).to eq(nil)
    ensure
      @account.features.multi_language.destroy!
      @account.clear_pirate_language!
      CustomTranslate.disable!
      @account.update({ main_portal_attributes: { "id": @account.main_portal.id, language: "en" } })
    end
  end

  it "should render noncovered feature if pirate language is not enabled" do
    begin
      @account.features.multi_language.create
      CustomTranslate.enable!
      @account.clear_pirate_language!
      create_sample_attachment_for_module_names_translation
      get :module_name_customization
      expect(response).to be_successful
      response.should render_template 'errors/non_covered_feature'
    ensure
      @account.features.multi_language.destroy!
      CustomTranslate.disable!
    end
  end

  it "should redirect to account edit page if primary language is non english" do
    begin
      @account.features.multi_language.create
      CustomTranslate.enable!
      @account.enable_pirate_language!
      @account.main_portal.language = "ar"
      @account.main_portal.save!
      get :module_name_customization
      expect(response).to redirect_to("/account/edit")
      expect(flash["error"]).to match(I18n.t('flash.general.access_denied'))
    ensure
      @account.main_portal.language = I18n.default_locale.to_s
      @account.main_portal.save!
      @account.features.multi_language.destroy!
      @account.clear_pirate_language!
      CustomTranslate.disable!
    end
  end

  it "should display all the custom module translation" do
    begin
      @account.features.multi_language.create
      CustomTranslate.enable!
      @account.enable_pirate_language!
      create_sample_attachment_for_module_names_translation
      get :module_name_customization
      expect(response).to be_successful
      response.body.should =~ /customTranslations/
      response.body.should =~ /Service Request Test/
      response.body.should =~ /Tickets Test/
      response.body.should =~ /Incidents Test/
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    ensure
      @account.features.multi_language.destroy!
      @account.clear_pirate_language!
      CustomTranslate.disable!
    end
  end

  it "should display custom module translation form with empty values" do
    begin
      @account.features.multi_language.create
      @account.enable_pirate_language!
      get :module_name_customization
      expect(response).to be_successful
      response.body.should =~ /customTranslations/
      response.body.should include('Service Request') # Default value of Service Request
      response.body.should include('Tickets') # Default value of Tickets
      response.body.should include('Incidents') # Default value of Incidents
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    ensure
      @account.features.multi_language.destroy!
      @account.clear_pirate_language!
    end
  end

  it 'should delete main portal logo' do
    @account.main_portal.build_logo(content: fixture_file_upload('image.gif', 'image/gif', :binary),
                                    description: "logo",
                                    account_id: @account.id).save

    delete :delete_logo
    @account.reload
    @account.main_portal.logo.should be_blank
  end

  it 'should delete main portal favicon' do
    @account.main_portal.build_fav_icon(content: fixture_file_upload('image.gif', 'image/gif', :binary),
                                        description: "fav_icon",
                                        account_id: @account.id).save

    delete :delete_favicon
    @account.reload
    @account.main_portal.fav_icon.should be_blank
  end

  it 'should signup a legacy msp new account' do
    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    account_name = Faker::Company.name; domain = Faker::Internet.domain_word

    signup_params = { "account" => { "name" => account_name, "domain" => domain, "msp_website_signup" => "true" },
                      "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name },
                      "account_name" => "true" }
    Resque.inline = true
    post :new_signup_free, params: signup_params
    Resque.inline = false

    expect(response).to be_successful
    signup_status = JSON.parse(response.body)
    signup_status["success"].should be_truthy
    signup_status["url"].should match(%r/http:\/\/#{domain}.#{AppConfig[:base_domain]['test']}\/signup_complete/)

    new_account = Account.fetch_by_id(signup_status["account_id"])
    new_account.admin_email.should match(admin_email)
    new_account.features_included?(:msp_plugin).should be_truthy
  ensure
    new_account&.delete
  end

  it 'should restore the default changes in agent portal' do
    @account.main_portal.build_logo(content: fixture_file_upload('image.gif', 'image/gif', :binary),
                                    description: 'logo',
                                    account_id: @account.id).save
    @account.main_portal.build_fav_icon(content: fixture_file_upload('image.gif', 'image/gif', :binary),
                                        description: 'fav_icon',
                                        account_id: @account.id).save
    delete :restore_default
    @account.reload
    @account.clear_account_additional_settings_from_cache
    @account.main_portal.fav_icon.should be_blank
    @account.main_portal.logo.should be_blank
    expect(@account.main_portal.preferences['logo_link']).to be_eql('')
    expect(@account.main_portal.preferences['tab_color']).to be_eql('#12344D')
    expect(@account.main_portal.preferences['modern_tab_color']).to be_eql('#2362D9')
    expect(@account.main_portal.preferences['apply_dew_color']).to be_eql(true)
  end

  it 'should update the portal preference' do
    update_params = { 'favicon_option' => 'update_favicon',
                      'account' => { 'main_portal_attributes' => { 'logo_attributes' => { 'content' => fixture_file_upload('image.gif', 'image/gif', :binary) },
                                                                   'preferences' => { 'logo_link' => '', 'tab_color' => '#12344D' }, 'id' => '1' } } }
    patch :update_portal_preference, params: update_params
    @account.reload
    @account.clear_account_additional_settings_from_cache
    expect(@account.main_portal.logo.present?).to be_eql(true)
    expect(@account.main_portal.fav_icon.present?).to be_eql(true)
    expect(@account.main_portal.logo.content_file_name).to be_eql('image.gif')
    expect(@account.main_portal.fav_icon.content_file_name).to be_eql('image.gif')
    expect(@account.main_portal.preferences['logo_link']).to be_eql('')
    expect(@account.main_portal.preferences['tab_color']).to be_eql('#12344D')
  end

  it 'should reset and update the logo to new logo' do
    delete :restore_default
    @account.reload
    @account.clear_account_additional_settings_from_cache
    @account.main_portal.fav_icon.should be_blank
    @account.main_portal.logo.should be_blank
    expect(@account.main_portal.preferences['logo_link']).to be_eql('')

    update_params = { 'favicon_option' => 'update_favicon',
                      'account' => { 'main_portal_attributes' => { 'logo_attributes' => { 'content' => fixture_file_upload('image.gif', 'image/gif', :binary) },
                                                                   'preferences' => { 'logo_link' => '', 'tab_color' => '#12344D' }, 'id' => '1' } } }
    patch :update_portal_preference, params: update_params
    @account.reload
    @account.clear_account_additional_settings_from_cache
    expect(@account.main_portal.logo.present?).to be_eql(true)
    expect(@account.main_portal.fav_icon.present?).to be_eql(true)
    expect(@account.main_portal.logo.content_file_name).to be_eql('image.gif')
    expect(@account.main_portal.fav_icon.content_file_name).to be_eql('image.gif')
    expect(@account.main_portal.preferences['logo_link']).to be_eql('')
    expect(@account.main_portal.preferences['tab_color']).to be_eql('#12344D')
  end

  context 'dew retirement flash message' do
    it 'should show the dew retirement flash message if the account is using classic_ui' do
      update_params = { 'favicon_option' => 'update_favicon',
                      'account' => { 'main_portal_attributes' => { 'logo_attributes' => { 'content' => fixture_file_upload('image.gif', 'image/gif', :binary) },
                                                                   'preferences' => { 'logo_link' => '', 'tab_color' => '#12344D', 'classic_ui_enabled' => true }, 'id' => '1' } } }
      patch :update_portal_preference, params: update_params
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.main_portal.logo.present?).to be_eql(true)
      expect(@account.main_portal.fav_icon.present?).to be_eql(true)
      expect(@account.main_portal.logo.content_file_name).to be_eql('image.gif')
      expect(@account.main_portal.fav_icon.content_file_name).to be_eql('image.gif')
      expect(@account.main_portal.preferences['logo_link']).to be_eql('')
      expect(@account.main_portal.preferences['tab_color']).to be_eql('#12344D')
    end
  end

  context 'Holiday theme' do

    def theme_params(theme_id = 1)
      {
        favicon_option: 'update_favicon',
        account: {
          main_portal_attributes: {
            logo_attributes: { content: fixture_file_upload('image.gif', 'image/gif', :binary) },
            preferences: { logo_link: '', tab_color: '#12344D', theme_id: theme_id },
            id: '1'
          }
        }
      }.deep_stringify_keys
    end

    it 'should fail to update the theme with invalid theme_id' do
      patch :update_portal_preference, params: theme_params(4)
      @response.status.should eql(400)
    end

    it 'should update the theme with theme_id' do
      patch :update_portal_preference, params: theme_params(2)
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.main_portal.preferences['theme_id']).to be_eql('2')
    end

    it 'should reset the theme_id during update_portal_preference' do
      patch :update_portal_preference, params: theme_params(nil)
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.main_portal.preferences['theme_id']).to be_eql('')

      patch :update_portal_preference, params: theme_params('')
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.main_portal.preferences['theme_id']).to be_eql('')
    end

    it 'should reset the theme_id during restore_default' do
      delete :restore_default
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.main_portal.preferences['theme_id']).to be_eql('')
    end
  end

  it 'should change account url' do
    new_url = valid_new_subdomain
    current_domain = @account.full_domain
    patch :change_url, params: { old_url: current_domain, new_url: new_url, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
    @account.reload
    expect(@account.full_domain.should).to eq("#{new_url}.#{AppConfig[:base_domain][Rails.env]}")
  ensure
    @account.full_domain = current_domain
    @account.save
    @account.reload
  end

  describe "account self service" do
    let(:fetch_pod_mock_response) { { "account_id" => {} } }
    let(:change_subdomain_mock_response) { { "account_id" => { "domain" => "mocked_domain" } } }
    it 'should change subdomain url on global pod' do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      allow(Fdadmin::ApiCalls).to receive(:connect_main_pod) do |param|
        if param[:target_method] == :fetch_pod_info
          fetch_pod_mock_response
        elsif param[:target_method] == :change_domain_mapping_for_pod
          change_subdomain_mock_response
        end
      end
      current_domain = @account.full_domain
      subdomain = valid_new_subdomain
      patch :change_sub_domain_url, params: { sub_domain: subdomain, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(200)
      @account.reload
      expect(@account.full_domain.should).to eq("#{subdomain}.#{AppConfig[:base_domain][Rails.env]}")
    ensure
      @account.full_domain = current_domain
      @account.save
      @account.reload
    end

    it 'should change subdomain url on local pod' do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      current_domain = @account.full_domain
      subdomain = valid_new_subdomain
      patch :change_sub_domain_url, params: { sub_domain: subdomain, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(200)
      @account.reload
      expect(@account.full_domain.should).to eq("#{subdomain}.#{AppConfig[:base_domain][Rails.env]}")
    ensure
      @account.full_domain = current_domain
      @account.save
      @account.reload
    end

    it 'should return subdomain url with port' do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(DomainGenerator).to receive(:valid_domain_for_change_url?).and_return(true)
      allow(Rails.env).to receive(:development?).and_return(true)
      current_domain = @account.full_domain
      subdomain = "sub#{SecureRandom.hex(5)}"
      patch :change_sub_domain_url, params: { sub_domain: subdomain, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response["url"]).to match(/:\d+/)
    ensure
      @account.full_domain = current_domain
      @account.save
      @account.reload
    end

    it 'should return subdomain url without port' do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
      allow(DomainGenerator).to receive(:valid_domain_for_change_url?).and_return(true)
      current_domain = @account.full_domain
      subdomain = "sub#{SecureRandom.hex(5)}"
      patch :change_sub_domain_url, params: { sub_domain: subdomain, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response["url"]).not_to include(":")
    ensure
      @account.full_domain = current_domain
      @account.save
      @account.reload
    end

    it 'should fail when subdomain url is empty' do
      patch :change_sub_domain_url, params: { sub_domain: "", account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(422)
    end

    it 'should fail when subdomain url validation fails' do
      allow(Account).to receive(:reserved_domains_regex).and_return([/.*/])
      patch :change_sub_domain_url, params: { sub_domain: Faker::Lorem.characters(number: 5), account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(422)
    end

    it 'should fail when subdomain url length is >=64' do
      allow(Account).to receive(:reserved_domains_regex).and_return([/.*/])
      patch :change_sub_domain_url, params: { sub_domain: Faker::Lorem.characters(number: 64), account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(422)
    end

    it 'should return error as last fallback' do
      allow(Account).to receive(:reserved_domains_regex).and_return([/.*/])
      allow_any_instance_of(ActiveModel::Errors).to receive(:any?).and_return(false)
      patch :change_sub_domain_url, params: { sub_domain: Faker::Lorem.characters(number: 5), account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      json_response = JSON.parse(response.body)
      expect(response.status).to eq(422)
      expect(json_response['status']).to eq('error')
    end

    it 'should fail when subdomain exist' do
      subdomain = @account.full_domain.split('.')[0]
      patch :change_sub_domain_url, params: { sub_domain: subdomain, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(422)
    end


    it 'should change account name' do
      new_account_name = Faker::Lorem.characters(number: 5)
      current_account_name = @account.name
      patch :change_account_name, params: { account_name: new_account_name, account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      @account.reload
      expect(@account.name.should).to eq(new_account_name)
    ensure
      @account.name = current_account_name
      @account.save
      @account.reload
    end


    it 'should fail when account name is empty' do
      patch :change_account_name, params: { account_name: "", account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(400)
    end

    it 'should fail when account name is null' do
      patch :change_account_name, params: { account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      expect(response.status).to eq(400)
    end

    it 'should fail and return error as last fallback' do
      allow_any_instance_of(ActiveModel::Errors).to receive(:any?).and_return(false)
      patch :change_account_name, params: { account_name: "", account: { main_portal_attributes: { name: "Test Account", id: @account.id } }, workspace_id: @account.workspaces.primary_workspace&.display_id }
      json_response = JSON.parse(response.body)
      expect(response.status).to eq(400)
      expect(json_response['status']).to eq('error')
    end
  end

  describe 'freshid v2 signup' do

    it 'verify export tickets privilege on new signup' do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      account_name = Faker::Company.name; domain = Faker::Internet.domain_word
      signup_params = { "account": { "name": account_name, "domain": domain },
                        "utc_offset": "5.5", "user": { "email": admin_email, "name": admin_name },
                        "freshid_version": "V2" }

      create_freshid_v2_stub(account_name, domain, admin_name, admin_email)
      Resque.inline = true
      allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
      post :new_signup_free, params: signup_params
      Resque.inline = false

      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy
      signup_status["url"].should be_present

      freshid_account = Account.find(signup_status["account_id"])
      freshid_account.admin_email.should match(admin_email)
      default_agent_roles = ['IT Agent', 'IT Supervisor', 'Business Agent', 'Business Team Supervisor', 'Problem Manager', 'Change Manager', 'Release Manager', 'Configuration Manager', 'Contract Manager', 'Project Manager', 'Project Member', 'IT Ops Agent', 'Procurement Manager']
      default_agent_roles.each do |role_name|
        expect(freshid_account.roles.find_by(name: role_name).abilities.include?(:export_tickets)).to eq(true)
      end
    end

  end

  it "should update all users language for blossom accounts" do
    begin
      @account.features.multi_language.destroy!
      updated_language = (Language.all_codes - [@account.language]).sample
      previous_language = @account.language
      update_params = { "account" => { "main_portal_attributes" => { "name" => "RSpec new account", "portal_url" => "", "language" => updated_language,
                                                                     "preferences" => { "logo_link" => "", "header_color" => "#252525", "tab_color" => "#006063", "bg_color" => "#efefef",
                                                                                        "contact_info" => "" }, "id" => "1" }, "account_additional_settings_attributes" => { "date_format" => "1",
                                                                                                                                                                             "currency_symbol" => "$", "id" => "1" }, "time_zone" => "Chennai", "ticket_display_id" => "100" }, "redirect_url" => "" }
      put :update, params: update_params
      updated_account = Account.fetch_by_id(@account.id)
      expect(updated_account.language).to eq(updated_language)
      expect(updated_account.all_users.select(:language).distinct.pluck(:language)).to eq([updated_language])
    ensure
      @account.features.multi_language.create
      @account.main_portal.update(language: previous_language)
      Account.current.all_users.each { |user| user.update(language: previous_language) }
    end
  end

  describe 'Account cancellation - UBX enabled' do

    before_all do
      @account.reload
      @account.make_current
    end

    before do
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(Faker::Number.number(digits: 18))
    end

    it 'should cancel account if subscription is in trial state' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15))
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(false)
      subscription = @account.subscription
      state = subscription.state
      subscription.state = 'trial'
      subscription.save
      url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}/cancel"
      stub_request(:post, url).to_return(status: 200, body: { subscription: { status: 'cancelled' } }.to_json)
      cancel_params = { account: { name: Faker::Name.name, email: Faker::Internet.email } }
      post :cancel, params: cancel_params
      @account.subscription_cancel_revertible_key_exists?.should eql(false)
    ensure
      subscription.state = state
      subscription.save
    end

    it 'should schedule cancellation if subscription is in active state' do
      organisation = Organisation.create(name: Faker::Lorem.word, org_uid: Faker::Lorem.characters(number: 15))
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(false)
      subscription = @account.subscription
      state = subscription.state
      subscription.state = 'active'
      subscription.save
      url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}/cancel"
      stub_request(:post, url).to_return(status: 200, body: { subscription: { status: 'active' } }.to_json)
      cancel_params = { account: { name: Faker::Name.name, email: Faker::Internet.email } }
      post :cancel, params: cancel_params
      @account.subscription_cancel_revertible_key_exists?.should eql(true)
    ensure
      @account.remove_subscription_cancel_revertible_key
      subscription.state = state
      subscription.save
    end

    it 'should remove scheduled cancellation' do
      subscription = @account.subscription
      config_hash = { name: Faker::Name.name, email: Faker::Internet.email, request_type: 'cancellation' }
      @account.create_subscription_change_request(config_hash)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}/remove_scheduled_cancellation"
      stub_request(:post, url).to_return(status: 200, body: { subscription: { status: 'active' } }.to_json)
      delete :remove_scheduled_subscription
      @response.status.should eql(200)
    ensure
      @account.destroy_scheduled_subscription(false, :cancellation)
    end

    it 'should not schedule cancellation when there is an exception' do
      @account.remove_subscription_cancel_revertible_key
      subscription = @account.subscription
      state = subscription.state
      subscription.state = 'active'
      subscription.save
      cancel_params = { account: { name: Faker::Name.name, email: Faker::Internet.email } }
      exception = RestClient::ExceptionWithResponse.new(RuntimeError)
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      expect { post :cancel, params: cancel_params }.to raise_error(RuntimeError)
      @account.subscription_cancel_revertible_key_exists?.should eql(false)
    ensure
      subscription.state = state
      subscription.save
    end

    it 'should not remove scheduled cancellation when there is an exception' do
      @account.remove_scheduled_cancellation_removal_key
      config_hash = { name: Faker::Name.name, email: Faker::Internet.email, request_type: 'cancellation' }
      @account.create_subscription_change_request(config_hash)
      exception = RestClient::ExceptionWithResponse.new(RuntimeError)
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      expect { delete :remove_scheduled_subscription }.to raise_error(RuntimeError)
      @account.scheduled_cancellation_removal_key_exists?.should eql(false)
    ensure
      @account.destroy_scheduled_subscription(false, :cancellation)
    end
  end

  describe 'Account Cancellation redis key cases' do

    before_all do
      @account.make_current
    end

    it 'should set SUBSCRIPTION_CANCEL_REVERTIBLE key for the current account' do
      @account.set_subscription_cancel_revertible_key
      @account.subscription_cancel_revertible_key_exists?.should eql(true)
      BaseRedis.key_exists?(Itil::RedisKeys::SUBSCRIPTION_CANCEL_REVERTIBLE % { account_id: Faker::Number.number(digits: 7) }).should eql(false)
    ensure
      @account.remove_subscription_cancel_revertible_key
    end

    it 'should set REMOVE_SCHEDULED_SUBSCRIPTION_CANCEL key for current account' do
      @account.set_scheduled_cancellation_removal_key
      @account.scheduled_cancellation_removal_key_exists?.should eql(true)
      BaseRedis.key_exists?(Itil::RedisKeys::REMOVE_SCHEDULED_SUBSCRIPTION_CANCEL % { account_id: Faker::Number.number(digits: 7) }).should eql(false)
    ensure
      @account.remove_scheduled_cancellation_removal_key
    end
  end

  describe "#Advanced ACL cases" do

    it "should add advanced access control feature when access control feature is present" do
      last_account_id = Account.last.id
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "accesscontrol#{rand(1..29)}" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }
      allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
      post :new_signup_free, params: signup_params
      response_json = JSON.parse(response.body)
      response_json["success"].should be_truthy
      new_account = Account.fetch_by_id(response_json["account_id"])
      (new_account.advanced_access_control_enabled?).should be_truthy
    ensure
      new_account&.delete
    end
  end

  it "should show export data" do
    data_export = current_account.data_exports.data_backup[0]
    data_export.destroy if data_export
    get :show
    response.body.match(I18n.t('accounts.show.export_now'))
    expect(@export_download_url).to be_nil
  end

  it "should show download option when latest export available" do
    data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    data_export.save
    data_export.completed!
    hash_file_name = digest_hash(data_export.id.to_s + Time.now.to_f.to_s)
    data_export.save_hash!(hash_file_name)

    get :show
    response.body.match(I18n.t('accounts.show.exported_on'))
    expect(@export_download_url).should_not be_nil
    expect(@export_date).should_not be_nil

    data_export.destroy
  end

  describe 'ERM cases' do
    before_all do
      setup_erm_features
      Erm::Store.send(:clear_all_for_, :new_signups)
    end

    it "should not add new features during signup" do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      account_name = Faker::Company.name; domain = Faker::Internet.domain_word
      signup_params = { "account": { "name": account_name, "domain": domain },
                        "utc_offset": "5.5", "user": { "email": admin_email, "name": admin_name } }
      allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
      post :new_signup_free, params: signup_params

      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy
      signup_status["url"].should match(%r/http:\/\/#{domain}.#{AppConfig[:base_domain]['test']}\/signup_complete/)

      new_account = Account.fetch_by_id(signup_status["account_id"])
      new_account.admin_email.should match(admin_email)
      new_account.features_any?([:test1, :test2, :new_selectable]).should be(false)
      new_account.block_normal_login?.should be(false)
    ensure
      new_account&.delete
    end

    it "should add new features during signup after enabled in ERM" do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      account_name = Faker::Company.name; domain = Faker::Internet.domain_word
      signup_params = { "account": { "name": account_name, "domain": domain },
                        "utc_offset": "5.5", "user": { "email": admin_email, "name": admin_name } }

      Erm.enable({ feature: :test1, level: 'new_signups' })
      Erm.enable({ feature: :new_selectable, level: 'new_signups' })
      Erm.enable({ feature: :block_normal_login, level: 'new_signups' })
      post :new_signup_free, params: signup_params

      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy
      signup_status["url"].should match(%r/http:\/\/#{domain}.#{AppConfig[:base_domain]['test']}\/signup_complete/)

      new_account = Account.fetch_by_id(signup_status["account_id"])
      new_account.admin_email.should match(admin_email)
      new_account.has_features?([:test1, :new_selectable]).should be(true)
      new_account.features_included?(:test2).should be(false)
      new_account.block_normal_login?.should be_truthy
    ensure
      new_account&.delete
    end

    before do
      @erm_config = YAML.load_file(Rails.root.join('spec/fixtures/files/erm/reports_erm.yml'))
      Reports::Constants.const_set(:ERM_CONFIG, @erm_config)
    end

    it "should not throw error if invalid account id is given to ERM" do
      expect { Erm.enable({ feature: :reports_sharing, level: 'account', account_id: -100 }) }.not_to raise_error
    end
  end

  describe 'Custom SSL Service' do
    before(:each) do
      @account.make_current
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_cname_domain).and_return([Fcm::DomainDTO.new(custom_domain: 'rspec.freshservice.com', region: PodConfig['CURRENT_REGION'], cname_domain: 'test.freshservice-dev.com'), 200])
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: 'IN_PROGRESS', updated_at: Time.zone.now, type: 'CREATE_CERTIFICATE')]), 200])
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:delete_certificate).and_return(true)
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:validate_custom_domain).and_return([nil, 200])
    end

    after(:each) do
      @account.main_portal.update(portal_url: '')
    end

    it 'should update portal url' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end

    it 'should enqueue delete and create fcm, connector apps worker while updating portal url', :sidekiq_testing_disable do
      @account.add_feature :connector_apps
      @account.main_portal.update(portal_url: "#{Faker::Internet.domain_word}.freshservice.com")
      prev_job_count = Sidekiq::Queue.new("lightweight_low").size
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: "#{Faker::Internet.domain_word}.freshservice.com", preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      @account.reload
      put :update, params: update_params
      Sidekiq::Queue.new("lightweight_low").size.should eql prev_job_count + 2 # actually 2 fcm jobs will enqueue but due to stubing only delete job alone enqueued.
    end

    it 'should update portal url and should not throw error if fcm throws 404 for get certificate call' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: nil, certificate_requests: nil), 404])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end

    it 'should update portal url and skip create certificate call since fcm certificate already exists' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: Fcm::CertificateDTO.new(cname_domain: 'test.freshservice-dev.com', created_at: Time.zone.now, custom_domain: portal_url, expiry: Time.zone.now, updated_at: Time.zone.now), certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: 'ACTIVE', updated_at: Time.zone.now, type: 'CREATE_CERTIFICATE')]), 200])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end

    it 'should update portal url if get certificate response has one past success status of delete certificate request' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: Fcm::CertificateDTO.new(cname_domain: 'test.freshservice-dev.com', created_at: Time.zone.now, custom_domain: portal_url, expiry: Time.zone.now, updated_at: Time.zone.now), certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: 'CERTIFICATE_DELETE_SUCCESS', updated_at: Time.zone.now, type: 'DELETE_CERTIFICATE')]), 200])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end

    it 'should update portal url if get certificate response has certificate and invalid cert request for delete case' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: Fcm::CertificateDTO.new(cname_domain: 'test.freshservice-dev.com', created_at: Time.zone.now, custom_domain: portal_url, expiry: Time.zone.now, updated_at: Time.zone.now), certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: 'CERTIFICATE_DELETE_FAILED', updated_at: Time.zone.now, type: 'CREATE_CERTIFICATE')]), 200])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end

    it 'should not update portal url and throw error due to delete inprogress status of certificate request also cert is present' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: Fcm::CertificateDTO.new(cname_domain: 'test.freshservice-dev.com', created_at: Time.zone.now, custom_domain: portal_url, expiry: Time.zone.now, updated_at: Time.zone.now), certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: 'CERTIFICATE_DELETE_FAILED', updated_at: Time.zone.now, type: 'DELETE_CERTIFICATE')]), 200])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).should_not be_eql(portal_url)
    end

    it 'should update portal url if get certificate response has invalid responses nil certificate status' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: Fcm::CertificateDTO.new(cname_domain: 'test.freshservice-dev.com', created_at: Time.zone.now, custom_domain: portal_url, expiry: Time.zone.now, updated_at: Time.zone.now), certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: 'rspec.freshservice.com', cname_domain: 'test.freshservice-dev.com', status: nil, updated_at: Time.zone.now, type: 'DELETE_CERTIFICATE')]), 200])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end

    it 'should update portal url if get certificate response has invalid responses 0 certificate requests' do
      portal_url = "#{Faker::Internet.domain_word}.freshservice.com"
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:get_certificate).and_return([Fcm::GetCertificateResponseDTO.new(certificate: Fcm::CertificateDTO.new(cname_domain: 'test.freshservice-dev.com', created_at: Time.zone.now, custom_domain: portal_url, expiry: Time.zone.now, updated_at: Time.zone.now), certificate_requests: []), 200])
      update_params = { account: { time_zone: 'Chennai', time_format: FsTimeFormat::TIME_FORMATS[:default], ticket_display_id: 100,
                                   main_portal_attributes: { id: @account.main_portal.id, name: @account.name, portal_url: portal_url, preferences: { contact_info: '' } },
                                   account_additional_settings_attributes: { id: @account.account_additional_settings.id, date_format: @account.date_format, currency_symbol: @account.currency_symbol }
      }
      }
      put :update, params: update_params
      @account.reload
      expect(@account.main_portal.portal_url).to be_eql(portal_url)
    end
  end

  context '#spam_signup' do
    it 'should not signup and  block blacklisted spam domains' do
      admin_email = 'abc@paypal.com'
      signup_params = { 'callback' => '', 'account' => { 'name' => 'RSpec Test1', 'domain' => 'paypal.com' },
                        'utc_offset' => '5.5', 'user' => { 'email' => admin_email, 'name' => Faker::Name.name } }
      new_domain = AccountConstants::SPAM_EMAIL_EXACT_REGEX.to_s.split('|')[1]
      new_domain = "#{new_domain}.com"
      BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
      post :new_signup_free, params: signup_params
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      expect(signup_status['success']).to eq(false)
      expect(signup_status['errors']).to eq([['blocked_email_domain', 'paypal.com']])
    ensure
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
    end

    it 'should not signup when error occur during spam check' do
      admin_email = 'abc@paypal.com'
      signup_params = { 'callback' => '', 'account' => { 'name' => 'RSpec Test1', 'domain' => 'paypal.com' },
                        'utc_offset' => '5.5', 'user' => { 'email' => admin_email, 'name' => Faker::Name.name } }
      new_domain = AccountConstants::SPAM_EMAIL_EXACT_REGEX.to_s.split('|')[1]
      new_domain = "#{new_domain}.com"
      BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
      expect_any_instance_of(CustomMailer).to receive(:post).and_raise(StandardError)
      post :new_signup_free, params: signup_params
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      expect(signup_status['success']).to eq(false)
      expect(signup_status['errors']).to eq('[["domain","is invalid"],["base","domain is not available"]]')
    ensure
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
    end
  end

  context "Calendly" do
    it 'should signup a new account with grow_calendly_req_demo as true if feature flag is enabled' do
      admin_email = Faker::Internet.email; admin_name = Faker::Name.name
      signup_params = { "callback" => "", "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
                        "utc_offset" => "5.5", "user" => { "email" => admin_email, "name" => admin_name } }
      BaseRedis.set_key(Redis::RedisKeys::ENABLE_CALENDLY_REQUEST_DEMO, true)
      Resque.inline = true
      post :new_signup_free, params: signup_params
      Resque.inline = false
      expect(response).to be_successful
      signup_status = JSON.parse(response.body)
      signup_status["success"].should be_truthy
      new_account = Account.find(signup_status["account_id"])
      new_account.grow_calendly_req_demo?.should be_truthy
    ensure
      new_account&.delete
      BaseRedis.remove_key(Redis::RedisKeys::ENABLE_CALENDLY_REQUEST_DEMO)
    end
  end

  describe 'POST #new_signup_free' do
    let(:admin_email) { Faker::Internet.email }
    let(:admin_name) { Faker::Name.name }
    let(:signup_params) do
      {
        "callback" => "",
        "account" => { "name" => "RSpec Test", "domain" => "rspectest" },
        "utc_offset" => "5.5",
        "user" => { "email" => admin_email, "name" => admin_name },
        "cloud_type" => { "name" => cloud_type }
      }
    end
    before do
      Resque.inline = true
      allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
      allow(Rails.env).to receive(:production?).and_return(false)
    end

    after do
      Resque.inline = false
    end

    context 'should signup a new account for MSP' do
      let(:cloud_type) { "msp" }
      it 'when cloud_type is msp' do
        post :new_signup_free, params: signup_params
        expect(response).to be_successful
        parsed_response["success"].should be_truthy
        parsed_response["url"].should be_present
        new_account = Account.fetch_by_id(parsed_response["account_id"])
        expect(new_account.mode).to eq("msp")
      ensure
        new_account&.delete
      end

      it 'when cloud_type is msp it should have time tracking feature' do
        allow(Erm).to receive(:enable_for_new_signups?).and_return(true)
        post :new_signup_free, params: signup_params
        expect(response).to be_successful
        parsed_response['success'].should be_truthy
        parsed_response['url'].should be_present
        new_account = Account.fetch_by_id(parsed_response['account_id'])
        expect(new_account.mode).to eq('msp')
        expect(new_account.advanced_time_tracking?).to eq(true)
        expect(new_account.time_sheet_form).to eq(nil)
      end

      context 'when account mode is MSP' do
        before do
          allow(Erm).to receive(:enable_for_new_signups?).and_return(true)
        end

        it 'should have collision feature enabled' do
          post :new_signup_free, params: signup_params
          expect(response).to be_successful
          expect(parsed_response['success']).to be_truthy
          expect(parsed_response['url']).to be_present
          new_account = Account.fetch_by_id(parsed_response['account_id'])
          expect(new_account.mode).to eq('msp')
          expect(new_account.features_included?(:collision)).to be_truthy
          expect(new_account.features_included?(:scheduler)).to be_truthy
        end

        it 'should have form_templates feature enabled' do
          post :new_signup_free, params: signup_params
          expect(response).to be_successful
          expect(parsed_response['success']).to be_truthy
          expect(parsed_response['url']).to be_present
          new_account = Account.fetch_by_id(parsed_response['account_id'])
          expect(new_account.mode).to eq('msp')
          expect(new_account.features_included?(:form_templates)).to be_truthy
        end

        it 'should enable ms_teams_v2 flag' do
          post :new_signup_free, params: signup_params
          expect(response).to be_successful
          expect(parsed_response['success']).to be_truthy
          expect(parsed_response['url']).to be_present
          new_account = Account.fetch_by_id(parsed_response['account_id'])
          expect(new_account.mode).to eq('msp')
          expect(new_account.ms_teams_v2?).to be_truthy
        end
      end
    end

    context 'should signup a new account for ESM' do
      let(:cloud_type) { "test_cloud_type" }
      it 'when cloud_type is not msp' do
        post :new_signup_free, params: signup_params
        expect(response).to be_successful
        parsed_response["success"].should be_truthy
        parsed_response["url"].should be_present
        new_account = Account.fetch_by_id(parsed_response["account_id"])
        expect(new_account.mode).to eq("itsm")
      ensure
        new_account&.delete
      end
    end
  end

  describe '#manage_languages' do
    context 'when multiple portals erm is enabled' do
      it 'should render manage languages page with service desk settings back url in breadcrumb' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(true)
        get :manage_languages
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'when multiple portals erm is not enabled' do
      it 'should render manage languages page with security settings back url in breadcrumb' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
        allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(false)
        get :manage_languages
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end

  describe 'FreshID Bundle' do

      let(:bundle_response) { { bundle: { id: 'bundle_id' } } }
      let(:update_response) { double('Response', is_error: false) }

      before do
        @account.org_domain = 'example.org'
        @account.full_domain = 'account.example.org'
        allow(Account.current).to receive(:mode).and_return(account_mode)
        allow(Freshid::V2::Models::Bundle).to receive(:create).and_return(bundle_response)
        allow(Freshid::V2::Models::Account).to receive(:new).with(hash_including(domain: @account.full_domain)).and_return(double('FreshidAccount', update: update_response))
      end

      context 'when account mode is MSP' do
        let(:account_mode) { 'msp' }
        before do
          stub_const('Account::MSP_CLOUD_TYPE_IDENTIFIER', 'dummy_msp_cloud_identifier_id')
        end
        it 'creates a bundle for MSP accounts and updates the account' do
          expect(Account.current).to receive(:update_columns).with(freshid_bundle_id: 'bundle_id')
          expect(SidekiqWorker).to receive(:enqueue).with(Billing::UpdateBundleDetails, {})
          expect(Freshid::V2::Models::Bundle).to receive(:create) do |_org_info, bundle_info|
            expect(bundle_info).to have_key(:cloud_type_identifier)
            bundle_response
          end
          expect(update_response).to receive(:is_error).and_return(false)
          @account.create_bundle_and_update_account
        end

        it 'should handle if bundle creation API returns nil response' do
          allow(Freshid::V2::Models::Bundle).to receive(:create).and_return(nil)
          expect(Account.current).not_to receive(:update_columns)
          @account.create_bundle_and_update_account
        end

        it 'should not update bundle details if subscription resync flag is true' do
          allow(account.subscription).to receive(:resync_bundle_id).and_return(true)
          expect(Account.current).to receive(:update_columns).with(freshid_bundle_id: 'bundle_id')
          expect(SidekiqWorker).not_to receive(:enqueue).with(Billing::UpdateBundleDetails, {})
          @account.create_bundle_and_update_account
        end

        it 'should throw standard error if freshid bundle update fails' do
          expect(Account.current).to receive(:update_columns).with(freshid_bundle_id: 'bundle_id')
          FRESHID_V2_FALLBACK_SUPPORTED_ERROR_CODES = [1, 2, 4, 8, 10, 13, 14].freeze
          update_error_response = double('Response', is_error: true, code: 14)
          allow(Freshid::V2::Models::Account).to receive(:new).with(hash_including(domain: @account.full_domain)).and_return(double('FreshidAccount', update: update_error_response))
          expect { @account.create_bundle_and_update_account }.to raise_error(StandardError)
        end

        it 'should not throw standard error if freshid bundle update fails with unsupported error codes' do
          FRESHID_V2_FALLBACK_SUPPORTED_ERROR_CODES = [1, 2, 4, 8, 10, 13, 14].freeze
          update_error_response = double('Response', is_error: true, code: 15)
          allow(Freshid::V2::Models::Account).to receive(:new).with(domain: @account.full_domain).and_return(double('FreshidAccount', update: update_error_response))
          expect { @account.create_bundle_and_update_account }.not_to raise_error(StandardError)
        end
      end
      context 'when ESM cloud account' do
        let(:account_mode) { 'itsm' }
        before do
          stub_const('Account::ESM_CLOUD_TYPE_IDENTIFIER', 'dummy_esm_cloud_identifier_id')
        end
        it 'creates a bundle for ESM accounts and updates the account' do
          allow(::Subscription::CloudTypes).to(receive(:esm?).and_return(true))
          expect(Account.current).to receive(:update_columns).with(freshid_bundle_id: 'bundle_id')
          expect(SidekiqWorker).to receive(:enqueue).with(Billing::UpdateBundleDetails, {})
          expect(Freshid::V2::Models::Bundle).to receive(:create) do |_org_info, bundle_info|
            expect(bundle_info).to have_key(:cloud_type_identifier)
            expect(bundle_info[:cloud_type_identifier]).to eq('dummy_esm_cloud_identifier_id')
            bundle_response
          end
          expect(update_response).to receive(:is_error).and_return(false)
          @account.create_bundle_and_update_account
        end
      end
      context 'when account mode is ITSM' do
        let(:account_mode) { 'itsm' }
        before do
          stub_const('Account::ITSM_CLOUD_TYPE_IDENTIFIER', 'dummy_itsm_cloud_identifier_id')
        end
        it 'creates a bundle for ITSM accounts and updates the account' do
          expect(Freshid::V2::Models::Bundle).to receive(:create) do |_org_info, bundle_info|
            expect(bundle_info).to have_key(:cloud_type_identifier)
            expect(bundle_info[:cloud_type_identifier]).to eq('dummy_itsm_cloud_identifier_id')
            bundle_response
          end
          expect(Account.current).to receive(:update_columns).with(freshid_bundle_id: 'bundle_id')
          expect(SidekiqWorker).to receive(:enqueue).with(Billing::UpdateBundleDetails, {})
          expect(update_response).to receive(:is_error).and_return(false)
          @account.create_bundle_and_update_account
        end
      end
      context 'FreshID Exception handling and individual methods verification' do
        let(:account_mode) { 'msp' }

        it 'not creates a bundle for accounts which already got bundle Id' do
          allow(Account.current).to receive(:freshid_bundle_id).and_return("BundleId")
          expect(Freshid::V2::Models::Bundle).not_to receive(:create)
          @account.create_bundle_and_update_account
        end

        it 'handles system level exceptions' do
          allow(Freshid::V2::Models::Bundle).to receive(:create).and_raise(Exception)
          expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Exception), hash_including(error_msg: 'FRESH ID Bundle create/link anchor error'))
          @account.create_bundle_and_update_account
        end

        it 'handles standard errors' do
          allow(Freshid::V2::Models::Bundle).to receive(:create).and_raise(StandardError)
          expect { @account.create_bundle_and_update_account }.to raise_error(StandardError)
        end

        it 'should return MSP type in freshid attributes for MSP accounts' do
          allow_any_instance_of(Account).to receive(:mode).and_return('msp')
          expected_attributes = { name: 'Test Account', domain: 'account.example.org', external_id: '1', type: :MSP }
          expect(@account.freshid_attributes).to eq(expected_attributes)
        end

        it 'should return ITSM type in freshid attributes for non-MSP accounts' do
          allow_any_instance_of(Account).to receive(:mode).and_return('itsm')
          expected_attributes = { name: 'Test Account', domain: 'account.example.org', external_id: '1', type: :ITSM }
          expect(@account.freshid_attributes).to eq(expected_attributes)
        end
      end
    end

  describe 'GET #show' do
    let(:cancelled_at_timestamp) { Time.now.to_i }
    let(:expected_datetime) { Time.at(cancelled_at_timestamp).to_datetime.utc }

    before do
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return(subscription_response)
    end

    context 'when request_type is "cancellation"' do
      before do
        allow(::Config).to receive(:scheduled_subscription_config).and_return({ request_type: "cancellation" })
      end

      context 'when subscription is cancelled' do
        let(:subscription_response) { { 'subscription' => { 'cancelled_at' => cancelled_at_timestamp } } }

        it 'assigns the cancellation date' do
          get :show
          expect(assigns(:cancellation_date)).to eq(expected_datetime)
        end
      end

      context 'when subscription is not cancelled' do
        let(:subscription_response) { { 'subscription' => { 'cancelled_at' => nil } } }

        it 'assigns nil to cancellation date' do
          get :show
          expect(assigns(:cancellation_date)).to be_nil
        end
      end

      context 'when subscription response is nil' do
        let(:subscription_response) { nil }

        it 'assigns nil to cancellation date' do
          get :show
          expect(assigns(:cancellation_date)).to be_nil
        end
      end

      context 'when subscription service raises an error' do
        let(:subscription_response) { nil }
        before do
          allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription)
                                                            .and_raise(StandardError.new('Service error'))
        end

        it 'logs the error and assigns nil' do
          get :show
          expect(assigns(:cancellation_date)).to be_nil
        end
      end
    end

    context 'when request_type is not "cancellation"' do
      before do
        allow(::Config).to receive(:scheduled_subscription_config).and_return({ request_type: "downgrade" })
      end
      let(:subscription_response) { { 'subscription' => { 'cancelled_at' => cancelled_at_timestamp } } }

      it 'does not assign the cancellation date' do
        get :show
        expect(assigns(:cancellation_date)).to be_nil
      end
    end

    context 'when scheduled_subscription_config is nil' do
      before do
        allow(::Config).to receive(:scheduled_subscription_config).and_return(nil)
      end
      let(:subscription_response) { { 'subscription' => { 'cancelled_at' => cancelled_at_timestamp } } }

      it 'does not assign the cancellation date' do
        get :show
        expect(assigns(:cancellation_date)).to be_nil
      end
    end
  end

  context "#default_preferences" do
    controller do
      public :default_preferences
    end

    before do
      stub_const("DEFAULT_TAB_COLOR", "#12344D")
      stub_const("DEFAULT_MODERN_TAB_COLOR", "#2362D9")
    end

    it "returns the correct default preferences hash" do
      expected = {
        bg_color: "#ebeef0",
        header_color: "#ffffff",
        tab_color: "#12344D",
        modern_tab_color: "#2362D9"
      }.with_indifferent_access

      expect(controller.default_preferences).to eq(expected)
      expect(controller.default_preferences).to be_a(HashWithIndifferentAccess)
    end
  end

  describe '#verify_captcha_token' do
    let(:admin_email) { Faker::Internet.email }
    let(:admin_name) { Faker::Name.name }
    let(:base_signup_params) do
      {
        'callback' => '',
        'account' => { 'name' => 'RSpec Test', 'domain' => 'rspectest' },
        'utc_offset' => '5.5',
        'user' => { 'email' => admin_email, 'name' => admin_name },
        'misc' => {}
      }
    end

    before do
      allow_any_instance_of(Workspace).to receive(:make_user_current).and_return(@account.users.first)
      MemoizeUntil.clear_now_for("min", :turnstile_captcha_enabled)
      allow(BaseRedis).to receive(:key_exists?).and_call_original
      allow(BaseRedis).to receive(:key_exists?)
        .with(Redis::RedisKeys::TURNSTILE_CAPTCHA_ENABLED)
        .and_return(true)
    end

    context 'when source is omnibar' do
      it 'skips turnstile validation entirely', testID: 'TC-61812357' do
        signup_params = base_signup_params.merge('source' => 'omnibar', 'misc' => {})

        post :new_signup_free, params: signup_params

        expect(response).to be_successful
        signup_status = JSON.parse(response.body)
        expect(signup_status['success']).to be_truthy
      end
    end

    context 'when Turnstile token is not provided' do
      it 'returns 422 when feature is enabled and no token' do
        signup_params = base_signup_params.merge('misc' => {})

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
        expect(response_body['errors'][1]).to eq('Captcha verification is required')
      end
    end

    context 'when Turnstile token is provided and verification succeeds' do
      it 'allows signup with valid token' , testID: 'TC-61812360' do
        valid_token = 'valid_turnstile_token_12345'
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => valid_token })

        success_response = { 'success' => true }

        allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
          Faraday::Response.new(status: 200, body: success_response, response_headers: {})
        )

        post :new_signup_free, params: signup_params

        expect(response).to be_successful
        signup_status = JSON.parse(response.body)
        expect(signup_status['success']).to be_truthy
      end
    end

    context 'when Turnstile token is provided and verification fails' do
      it 'returns 422 with error when token is invalid' do
        invalid_token = 'invalid_token'
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => invalid_token })

        error_response = { 'success' => false }

        allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
          Faraday::Response.new(status: 200, body: error_response, response_headers: {})
        )

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
        expect(response_body['errors'][1]).to eq('Captcha verification failed')
      end
    end

    context 'when Turnstile token is empty string' do
      it 'returns 422 when feature is enabled and token is empty', testID: 'TC-61812359' do
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => '' })

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
        expect(response_body['errors'][1]).to eq('Captcha verification is required')
      end
    end

    context 'when Turnstile verification raises an error' do
      it 'returns 422 with error message on timeout' do
        valid_token = 'valid_token'
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => valid_token })

        allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_raise(
          Faraday::TimeoutError.new('Connection timed out')
        )

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
        expect(response_body['errors'][1]).to include('timed out')
      end

      it 'returns 422 with error message on connection failure' do
        valid_token = 'valid_token'
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => valid_token })

        allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_raise(
          Faraday::ConnectionFailed.new('Connection refused')
        )

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
        expect(response_body['errors'][1]).to include('connection failed')
      end
    end

    context 'when secret is sample (development bypass)' do
      it 'allows signup with any token when secret is sample' do
        valid_token = 'any_token_in_development'
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => valid_token })

        success_response = { 'success' => true }

        allow_any_instance_of(TurnstileVerifyProxy).to receive(:call).and_return(
          Faraday::Response.new(status: 200, body: success_response, response_headers: {})
        )

        post :new_signup_free, params: signup_params

        expect(response).to be_successful
        signup_status = JSON.parse(response.body)
        expect(signup_status['success']).to be_truthy
      end
    end

    context 'when Redis key is absent (feature disabled)' do
      before do
        MemoizeUntil.clear_now_for("min", :turnstile_captcha_enabled)
        allow(BaseRedis).to receive(:key_exists?).and_call_original
        allow(BaseRedis).to receive(:key_exists?)
          .with(Redis::RedisKeys::TURNSTILE_CAPTCHA_ENABLED)
          .and_return(false)
      end

      it 'allows signup without token (backward compatibility)', testID: 'TC-61812362' do
        signup_params = base_signup_params.merge('misc' => {})

        post :new_signup_free, params: signup_params

        expect(response).to be_successful
        signup_status = JSON.parse(response.body)
        expect(signup_status['success']).to be_truthy
      end

      it 'allows signup even with invalid token' do
        signup_params = base_signup_params.merge('misc' => { 'turnstile_token' => 'invalid_token' })

        post :new_signup_free, params: signup_params

        expect(response).to be_successful
        signup_status = JSON.parse(response.body)
        expect(signup_status['success']).to be_truthy
      end
    end

    context 'when bypass param is used' do
      it 'skips turnstile when bypass param is true', testID: 'TC-61812358' do
        signup_params = base_signup_params.merge(
          'misc' => { AccountsController::TURNSTILE_BYPASS_PARAM => 'true' }
        )

        post :new_signup_free, params: signup_params

        expect(response).to be_successful
        signup_status = JSON.parse(response.body)
        expect(signup_status['success']).to be_truthy
      end

      it 'deletes bypass param from params after validation' do
        signup_params = base_signup_params.merge(
          'misc' => { AccountsController::TURNSTILE_BYPASS_PARAM => 'true' }
        )

        post :new_signup_free, params: signup_params

        expect(controller.params.dig('misc', AccountsController::TURNSTILE_BYPASS_PARAM)).to be_nil
      end

      it 'returns 422 when bypass param value is not true' do
        signup_params = base_signup_params.merge(
          'misc' => { AccountsController::TURNSTILE_BYPASS_PARAM => 'false' }
        )

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
      end

      it 'returns 422 when bypass param is absent and no token' do
        signup_params = base_signup_params.merge('misc' => {})

        post :new_signup_free, params: signup_params

        expect(response.status).to eq(422)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to be_falsey
        expect(response_body['errors'][0]).to eq('turnstile_token')
      end
    end
  end
end
