require 'spec_helper'
RSpec.describe BannerController, type: :controller, v2_controller: true do
  include EmailConfigsHelper
  include WorkspaceHelper

  before do
    initial_setup
    @active_record = create_trial_subscription_record
  end
  before_all do
    account = Account.first
    message = "This is test message"
    banner = FactoryBot.build(:subscription_announcement, :message => message.to_json)
    banner.criteria[:plans] = [account.subscription_from_cache.subscription_plan.name]
    banner.criteria[:accountId] = [account.id]
    banner.save
  end

  def initial_setup
    setup

    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    allow_any_instance_of(BannerController).to receive(:allowed_to_access?).and_return(true)
  end

  def create_banner
    account = Account.first
    message = 'This is test message'
    @banner = FactoryBot.build(:subscription_announcement, message: message.to_json)
    @banner.criteria[:plans] = [account.subscription_from_cache.subscription_plan.name]
    @banner.criteria[:accountId] = [account.id]
    @banner.save
  end

  it 'returns empty banner list when list_banners returns nil (covers if !!banner false branch)' do
    allow_any_instance_of(BannerController).to receive(:list_banners).and_return(nil)
    get :index, params: controller_params[:params]
    assert_response(200)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect(response_data[:bannerList]).to eq({})
  end

  it 'should return payment_banner for active accounts' do
    update_additional_settings({pmt_banner_enabled: true})
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    get(:index, controller_params)
    assert_response(200)
    @account.subscription.update(state: Subscription::ACTIVE)
    expect(get_banner_data(3).key?(:filterParams)).to eq(true)
    expect(get_banner_data(3)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
  ensure
    remove_additional_settings(:pmt_banner_enabled)
  end

  it 'should return freddy_banner for active accounts' do
    @account.set_redis_key(:freddy_banner)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return true
    allow_any_instance_of(Itil::Banner).to receive(:dew_freddy_icon_enabled?).and_return(false)
    @account.subscription.update({state: 'active'})
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(34).key?(:message)).to eq(true)
    expect(get_banner_data(34)[:criticality]).to eq('info-normal')
    expect(get_banner_data(34)[:filterParams][:custom_class]).to eq('freddy-icon')
  ensure
    @account.remove_redis_key(:freddy_banner)
  end

  it 'should return freddy_banner with dew icon when flag is enabled' do
    @account.set_redis_key(:freddy_banner)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return true
    allow_any_instance_of(Itil::Banner).to receive(:dew_freddy_icon_enabled?).and_return(true)
    @account.subscription.update({state: 'active'})
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(34)[:filterParams][:custom_class]).to eq('freddy-dew-icon')
  ensure
    @account.remove_redis_key(:freddy_banner)
  end

  it 'should not return freddy_banner for non active accounts' do
    @account.set_redis_key(:freddy_banner)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return true
    @account.subscription.update({state: Subscription::TRIAL})
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(34)).to eq({})
  ensure
    @account.remove_redis_key(:freddy_banner)
  end

  it 'should not return freddy_banner for active accounts after 30 days' do
    @account.subscription.update({state: Subscription::ACTIVE})
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(34)).to eq({})
  end

  context 'Freddy Copilot Metric Banner' do
    let(:banner_index) { 999 }
    let(:test_instance) { Object.new.extend(Itil::Banner) }

    before do
      allow_any_instance_of(User).to receive(:agent?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:co_pilot_lic_count).and_return(100)
    end

    describe '#freddy_copilot_metric_banner' do
      it 'returns correct banner structure with all required fields' do
        allow(test_instance).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:available_co_pilot_count).and_return(25)
        allow(I18n).to receive(:t).with('module_names.agents').and_return('agents')
        allow(I18n).to receive(:t).with('copilot_metric_banner_info', numberOfLicenses: 25, agents: 'agents').and_return('Test message with 25 licenses')

        banner = test_instance.safe_send(:freddy_copilot_metric_banner)

        expect(banner[:criticality]).to eq('freddy')
        expect(banner[:index]).to eq(999)
        expect(banner[:close]).to eq(true)
        expect(banner[:copilotLicenseBanner]).to eq(true)
        expect(banner[:message]).to be_present
        expect(banner[:filterParams]).to eq({})
      end

      it 'includes the correct number of available licenses in the message' do
        allow(test_instance).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:available_co_pilot_count).and_return(42)
        allow(I18n).to receive(:t).with('module_names.agents').and_return('agents')
        allow(I18n).to receive(:t).with('copilot_metric_banner_info', numberOfLicenses: 42, agents: 'agents').and_return('You have 42 available licenses')

        banner = test_instance.safe_send(:freddy_copilot_metric_banner)

        expect(banner[:message]).to include('42')
      end
    end

    describe 'in list_banners' do
      before do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(BannerController).to receive(:api_current_user).and_return(@agent)
        allow_any_instance_of(BannerController).to receive(:customer?).and_return(false)
        allow_any_instance_of(BannerController).to receive(:requester_with_pm_access?).and_return(false)
        allow_any_instance_of(BannerController).to receive(:verify_password_expired?).and_return(false)
      end

      it 'should return freddy_copilot_metric_banner when show_freddy_copilot_notifications? and admin_eligible_for_copilot_banner? return true' do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        allow_any_instance_of(Account).to receive(:admin_eligible_for_copilot_banner?).and_return(true)
        allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(25)
        @account.subscription.update({state: Subscription::ACTIVE})
        get :index, params: controller_params[:params]
        assert_response(200)
        banner_data = get_banner_data(banner_index)
        expect(banner_data[:criticality]).to eq('freddy')
        expect(banner_data[:index]).to eq(999)
        expect(banner_data[:close]).to eq(true)
        expect(banner_data[:copilotLicenseBanner]).to eq(true)
        expect(banner_data[:message]).to be_present
        expect(banner_data[:filterParams]).to eq({})
      end

      it 'should not return freddy_copilot_metric_banner when show_freddy_copilot_notifications? returns false' do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(false)
        allow_any_instance_of(Account).to receive(:admin_eligible_for_copilot_banner?).and_return(true)
        @account.subscription.update({state: Subscription::ACTIVE})
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end

      it 'should not return freddy_copilot_metric_banner when admin_eligible_for_copilot_banner? returns false' do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        allow_any_instance_of(Account).to receive(:admin_eligible_for_copilot_banner?).and_return(false)
        @account.subscription.update({state: Subscription::ACTIVE})
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end

      it 'should include correct number of licenses in banner message' do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        allow_any_instance_of(Account).to receive(:admin_eligible_for_copilot_banner?).and_return(true)
        allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(42)
        @account.subscription.update({state: Subscription::ACTIVE})
        get :index, params: controller_params[:params]
        assert_response(200)
        banner_data = get_banner_data(banner_index)
        expect(banner_data[:message]).to include('42')
      end
    end
  end

  context 'Geo limitation consent banner' do
    let(:banner_index) { 21 }
    let(:pi_sts_on) do
      { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => true } } }
    end
    let(:pi_sts_off) do
      { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => false } } }
    end
    let(:pi_sts_on_consented) do
      { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => true, 'geo_limitation_consent' => true } } }
    end

    def stub_geo_controller_auth
      allow(controller).to receive(:api_current_user).and_return(@agent)
      allow(controller).to receive(:customer?).and_return(false)
      allow(controller).to receive(:requester_with_pm_access?).and_return(false)
      allow(controller).to receive(:verify_password_expired?).and_return(false)
    end

    def stub_geo_user_context
      allow(User).to receive(:current).and_return(@agent)
      allow(@agent).to receive(:privilege?).and_return(true)
      allow(@agent).to receive(:agent?).and_return(true)
      allow(@account).to receive(:instance_management_enabled?).and_return(false)
    end

    def stub_pod_config_current_region(region)
      allow(PodConfig).to receive(:[]).and_wrap_original do |method, key|
        (key.to_s == 'CURRENT_REGION') ? region : method.call(key)
      end
    end

    # Non-US/EU pod (e.g. ap-southeast-2 → au): banner only for these regions per account_region_not_us_or_eu?
    context 'non-US/EU region pod', account_mode: :itsm do
      before do
        stub_geo_controller_auth
        stub_geo_user_context
        stub_pod_config_current_region('ap-southeast-2')
        allow_any_instance_of(Account).to receive(:sts_in_default_region?).and_return(false)
        @account.subscription.update({state: Subscription::ACTIVE})
      end

      it 'returns banner at index 21 when slider on, STS on, consent not given' do
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
        allow(Config).to receive(:predictive_intelligence_config).and_return(pi_sts_on)
        get :index, params: controller_params[:params]
        assert_response(200)
        banner = get_banner_data(banner_index)
        expect(banner[:index]).to eq(21)
        expect(banner[:criticality]).to eq('info-normal')
        expect(banner[:filterParams][:custom_class]).to eq('geo-announcement-icon')
        expect(banner[:message]).to include(I18n.t('geo_limitation_consent_banner_info'))
      end

      it 'returns no banner when ai_copilot_sts_geo_slider is off' do
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(false)
        allow(Config).to receive(:predictive_intelligence_config).and_return(pi_sts_on)
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end

      it 'returns no banner when similar incident suggester is off' do
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
        allow(Config).to receive(:predictive_intelligence_config).and_return(pi_sts_off)
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end

      it 'returns no banner when geo_limitation_consent is already true' do
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
        allow(Config).to receive(:predictive_intelligence_config).and_return(pi_sts_on_consented)
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end
    end

    context 'US region pod', account_mode: :itsm do
      before do
        stub_geo_controller_auth
        stub_geo_user_context
        stub_pod_config_current_region('us-east-1')
        allow_any_instance_of(Account).to receive(:sts_in_default_region?).and_return(true)
        @account.subscription.update({state: Subscription::ACTIVE})
      end

      it 'returns no banner (not non-US/EU region)' do
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
        allow(Config).to receive(:predictive_intelligence_config).and_return(pi_sts_on)
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end
    end

    context 'EU region pod', account_mode: :itsm do
      before do
        stub_geo_controller_auth
        stub_geo_user_context
        stub_pod_config_current_region('eu-central-1')
        allow_any_instance_of(Account).to receive(:sts_in_default_region?).and_return(true)
        @account.subscription.update({state: Subscription::ACTIVE})
      end

      it 'returns no banner (not non-US/EU region)' do
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
        allow(Config).to receive(:predictive_intelligence_config).and_return(pi_sts_on)
        get :index, params: controller_params[:params]
        assert_response(200)
        expect(get_banner_data(banner_index)).to eq({})
      end
    end
  end

  it 'should return payment_banner for restricted accounts' do
    update_additional_settings({pmt_banner_enabled: true})
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    get(:index, controller_params)
    assert_response(200)
    @account.subscription.update(state: Subscription::RESTRICTED)
    expect(get_banner_data(3)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
  ensure
    remove_additional_settings(:pmt_banner_enabled)
  end

  it 'should return not return payment_banner for trial accounts' do
    update_additional_settings({pmt_banner_enabled: true})
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    get(:index, controller_params)
    assert_response(200)
    @account.subscription.update(state: Subscription::TRIAL)
    expect(get_banner_data(3)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(false)
  ensure
    remove_additional_settings(:pmt_banner_enabled)
  end

  it 'should show downgrade_or_cancel_banner for active accounts' do
    update_additional_settings({downgrade_request: true, sub_changes_scheduled: true})
    allow(::Config).to receive(:scheduled_subscription_config).and_return({request_type: 'downgrade'})
    allow_any_instance_of(Account).to receive(:subscription_change_config).and_return(nil)
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    @account.subscription.update(state: Subscription::ACTIVE, next_renewal_at: Time.now)
    get(:index, controller_params)
    assert_response(200)
    expect(get_banner_data(4)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
    additional_settings = @account.account_additional_settings.additional_settings.except(:downgrade_request, :sub_changes_scheduled)
    @account.account_additional_settings.update_attribute(:additional_settings, additional_settings)
  end

  it 'should show downgrade_or_cancel_banner for active for core accounts ' do
    update_additional_settings({downgrade_request: true, sub_changes_scheduled: true})
    @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Core')&.id
    @account.subscription.save(validate: false)
    allow(::Config).to receive(:scheduled_subscription_config).and_return({request_type: 'downgrade'})
    allow_any_instance_of(Account).to receive(:subscription_change_config).and_return(nil)
    allow_any_instance_of(Account).to(receive(:plan_change_dump).and_return({esm_to_itsm: false}))
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Account).to(receive(:downgrade_count_mismatch).and_return([:agent, :business_agents]))
    @account.subscription.state = Subscription::ACTIVE
    @account.subscription.next_renewal_at = Time.zone.now
    @account.subscription.save(validate: false)
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(4)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
    additional_settings = @account.account_additional_settings.additional_settings.except(:downgrade_request, :sub_changes_scheduled)
    @account.account_additional_settings.additional_settings = additional_settings
    @account.account_additional_settings.save
  end

  it 'should show downgrade_or_cancel_banner for active for enterprise accounts ' do
    update_additional_settings({downgrade_request: true, sub_changes_scheduled: true})
    @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Enterprise')&.id
    @account.subscription.save(validate: false)
    allow(::Config).to receive(:scheduled_subscription_config).and_return({request_type: 'downgrade'})
    allow_any_instance_of(Account).to receive(:subscription_change_config).and_return(nil)
    allow_any_instance_of(Account).to(receive(:plan_change_dump).and_return({esm_to_itsm: false}))
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Account).to(receive(:downgrade_count_mismatch).and_return([:agent, :business_agents]))
    @account.subscription.state = Subscription::ACTIVE
    @account.subscription.next_renewal_at = Time.zone.now
    @account.subscription.save(validate: false)
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(4)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
    additional_settings = @account.account_additional_settings.additional_settings.except(:downgrade_request, :sub_changes_scheduled)
    @account.account_additional_settings.additional_settings = additional_settings
    @account.account_additional_settings.save
  end

  it 'should show downgrade_or_cancel_banner for active for enterprise accounts and esm cloud type change' do
    update_additional_settings({downgrade_request: true, sub_changes_scheduled: true})
    @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Enterprise')&.id
    @account.subscription.save(validate: false)
    allow(::Config).to receive(:scheduled_subscription_config).and_return({request_type: 'downgrade'})
    allow_any_instance_of(Account).to receive(:subscription_change_config).and_return(nil)
    allow_any_instance_of(Account).to(receive(:plan_change_dump).and_return({esm_to_itsm: false}))
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
    allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Account).to(receive(:downgrade_count_mismatch).and_return([:agent, :business_agents]))
    @account.subscription.state = Subscription::ACTIVE
    @account.subscription.next_renewal_at = Time.zone.now
    @account.subscription.save(validate: false)
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(4)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
    additional_settings = @account.account_additional_settings.additional_settings.except(:downgrade_request, :sub_changes_scheduled)
    @account.account_additional_settings.additional_settings = additional_settings
    @account.account_additional_settings.save
  end

  it'should not show downgrade_or_cancel_banner - downgrade banner for trial accounts' do
    update_additional_settings({downgrade_request: true, sub_changes_scheduled: true})
    allow(::Config).to receive(:scheduled_subscription_config).and_return({request_type: 'downgrade'})
    allow_any_instance_of(Account).to receive(:subscription_change_config).and_return(nil)
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    @account.subscription.update(state: Subscription::TRIAL, next_renewal_at: Time.now)
    @account.reload
    get(:index, controller_params)
    assert_response(200)
    expect(get_banner_data(4)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(false)
    additional_settings = @account.account_additional_settings.additional_settings.except(:downgrade_request, :sub_changes_scheduled)
    @account.account_additional_settings.additional_settings = additional_settings
    @account.account_additional_settings.save
  end

  it'should not show account cancellation scheduled banner on trail accounts' do
    update_additional_settings({downgrade_request: true, sub_changes_scheduled: true})
    allow(::Config).to receive(:scheduled_subscription_config).and_return({request_type: 'cancellation'})
    allow_any_instance_of(Account).to receive(:subscription_change_config).and_return(nil)
    allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    @account.reload
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(4)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(false)
    expect(get_banner_data(4)[:message].include?('Your account will be cancelled')).to eq(true)
    additional_settings = @account.account_additional_settings.additional_settings.except(:downgrade_request, :sub_changes_scheduled)
    @account.account_additional_settings.additional_settings = additional_settings
    @account.account_additional_settings.save
  end

  it'should return account state param for the banner in response' do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    @account.set_account_cancel_revertible_key("12:00")
    @account.subscription.update(state: Subscription::ACTIVE)
    get(:index, controller_params)
    assert_response(200)
    expect(get_banner_data(5)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
    @account.remove_account_cancel_revertible_key
  end

  it 'should return downgrade_banner' do
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
    @account.set_redis_key(:downgrade_tc_banner, true)
    @account.subscription.update(state: Subscription::ACTIVE)
    get(:index, controller_params)
    assert_response(200)
    expect(get_banner_data(6)[:filterParams][:account_state].include?(@account.subscription.state)).to eq(true)
    @account.remove_redis_key(:downgrade_tc_banner)
  end

  context 'load_subscription_data' do
   it'should test criticality info' do
     create_banner
     get :index, params: controller_params[:params]
     expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
     parsed_response = JSON.parse(response.body)
     expect(parsed_response['bannerList'][0]['criticality']).to eq('info')
     @banner&.destroy
   end

   it'should test criticality info negative' do
     create_banner
     allow_any_instance_of(SubscriptionAnnouncement).to receive(:criteria).and_return({ 'type' => 'Error' })
     get :index, params: controller_params[:params]
     expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
     parsed_response = JSON.parse(response.body)
     expect(parsed_response['bannerList'][0]['criticality']).to eq('warning')
     @banner&.destroy
   end

 end

  it "index" do
    get(:index, controller_params)
    assert_response(200)
  end
  it 'display the banner when custom mailbox has errors' do
    email_config = create_custom_mailbox
    allow_any_instance_of(Account).to(receive(:custom_mailbox_enhancements?).and_return(true))
    message = smtp_mailbox_failure_params(email_config)
    Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    get :index, params: controller_params[:params]
    assert_response(200)
    response_data = parse_response(response.body).deep_symbolize_keys
    assert_includes(response_data[:bannerList].first[:message], I18n.t('custom_mailbox_error_banner_title', email_config_url: "/ws/#{@primary_ws.display_id}/admin/email_configs"))
    expect(response_data[:bannerList].first[:close]).to(eq(false))
  end
  it 'ESM account - should not disable the custom mailbox errors banner when current ws is nil' do
    email_config = create_custom_mailbox({ workspace_id: @primary_ws.display_id })
    allow_any_instance_of(Account).to(receive(:custom_mailbox_enhancements?).and_return(false))
    message = smtp_mailbox_failure_params(email_config)
    Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    allow_any_instance_of(Itil::RouteHelper).to receive(:route_workspace_id).and_return(@primary_ws.display_id)
    get :index, params: controller_params[:params]
    assert_response(200)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect(response_data[:bannerList].first[:message]).to be_nil
  end
  it 'ESM account - display the banner when custom mailbox has errors' do
    email_config = create_custom_mailbox({ workspace_id: @primary_ws.display_id })
    allow_any_instance_of(Account).to(receive(:custom_mailbox_enhancements?).and_return(true))
    message = smtp_mailbox_failure_params(email_config)
    Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    allow_any_instance_of(BannerController).to receive(:current_ws).and_return(@primary_ws)
    allow_any_instance_of(Itil::RouteHelper).to receive(:route_workspace_id).and_return(@primary_ws.display_id)
    get :index, params: controller_params[:params]
    assert_response(200)
    response_data = parse_response(response.body).deep_symbolize_keys
    assert_includes(response_data[:bannerList].first[:message], I18n.t('custom_mailbox_error_banner_title', email_config_url: "/ws/#{@primary_ws.display_id}/admin/email_configs"))
    expect(response_data[:bannerList].first[:close]).to(eq(false))
  end
  it 'MSP account - display the banner when global mailbox has errors', account_mode: :msp do
    global_ws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    email_config = create_custom_mailbox({ workspace_id: global_ws.display_id })
    allow_any_instance_of(Account).to(receive(:custom_mailbox_enhancements?).and_return(true))
    message = smtp_mailbox_failure_params(email_config)
    Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    allow_any_instance_of(BannerController).to receive(:current_ws).and_return(global_ws)
    allow_any_instance_of(Itil::RouteHelper).to receive(:route_workspace_id).and_return(global_ws.display_id)
    allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
    get :index, params: controller_params[:params]
    assert_response(200)
    response_data = parse_response(response.body).deep_symbolize_keys
    assert_includes(response_data[:bannerList].first[:message], I18n.t('custom_mailbox_error_banner_title', email_config_url: "/ws/#{global_ws.display_id}/admin/email_configs"))
    expect(response_data[:bannerList].first[:close]).to(eq(false))
  end
  it 'MSP account - should not display the banner when current workspace is nil', account_mode: :msp do
    global_ws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    email_config = create_custom_mailbox({ workspace_id: global_ws.display_id })
    allow_any_instance_of(Account).to(receive(:custom_mailbox_enhancements?).and_return(true))
    message = smtp_mailbox_failure_params(email_config)
    Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
    allow_any_instance_of(BannerController).to receive(:current_ws).and_return(nil)
    allow_any_instance_of(Itil::RouteHelper).to receive(:route_workspace_id).and_return(global_ws.display_id)
    allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
    get :index, params: controller_params[:params]
    assert_response(200)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect(response_data[:bannerList].first[:message]).to be_nil
  end
  it "display the banner when email config migrate key present" do
    begin
      key = Redis::RedisKeys.key(:migrate_mailbox_to_oauth, @account.id)
      email_config = create_custom_mailbox
      BaseRedis.sadd(key, [email_config.id], -1)
      allow_any_instance_of(User).to(receive(:is_admin?).and_return(true))
      get(:index, controller_params)
      assert_response(200)
      banner_data = get_banner_data(10)
      expect(I18n.t("email_configs.oauth_banner", :url => ("#{@account.full_url}/admin/email_configs"))).to(eq(banner_data[:message]))
      expect(banner_data[:close]).to(eq(false))
    ensure
      BaseRedis.remove_key(key)
    end
  end
  it "index when user not activated" do
    allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(false)
    begin
      (current_user = @agent.make_current
      current_user.primary_email.verified = false
      current_user.save
      @account.reload
      get(:index, controller_params)
      assert_response(200)
      response_data = parse_response(response.body).deep_symbolize_keys
      banner_message = response_data[:bannerList].select do |banner|
        banner[:message] if (banner[:index] == 13)
      end.first.to_h
      assert_includes(banner_message[:message], current_user.email))
    ensure
      (current_user.primary_email.verified = true
      current_user.save
      @account.reload)
      allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_call_original
    end
  end
  it "explore plan day1 banner" do
    create_trial_subscription_record unless @active_record
    @active_record.created_at = Time.now.utc
    @active_record.save
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    get(:index, controller_params)
    assert_response(200)
    banner_data = get_banner_data(15)
    expect(15).to(eq(banner_data[:index]))
  end
  it "explore plan day16 banner" do
    create_trial_subscription_record unless @active_record
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    @active_record.created_at = (Time.now.utc - ExplorePlan::TrialSubscription::TRIAL_EXPIRY_REMINDER_LENGTH.days)
    @active_record.save
    get(:index, controller_params)
    assert_response(200)
    banner_data = get_banner_data(16)
    expect(16).to(eq(banner_data[:index]))
  end
  it "explore plan day21 banner" do
    create_trial_subscription_record unless @active_record
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    @active_record.ends_at = Time.now.utc
    @active_record.created_at = (Time.now.utc - ExplorePlan::TrialSubscription::TRIAL_PERIOD_LENGTH.days)
    @active_record.save
    get(:index, controller_params)
    assert_response(200)
    banner_data = get_banner_data(17)
    expect(17).to(eq(banner_data[:index]))
  end
  it "explore plan in between days banner" do
    create_trial_subscription_record unless @active_record
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    @active_record.ends_at = (Time.now.end_of_day.utc + 10.days)
    @active_record.save
    get(:index, controller_params)
    assert_response(200)
    expect({}).to(eq(get_banner_data([15, 16])))
  end
  it "explore plan banner cancelled" do
    create_trial_subscription_record unless @active_record
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(true))
    @active_record.update(ends_at: Time.now.utc, status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:cancelled])
    get(:index, controller_params)
    assert_response(200)
    banner_data = get_banner_data(18)
    expect(18).to(eq(banner_data[:index]))
  end
  it "explore plan banner non admin user" do
    create_trial_subscription_record unless @active_record
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    allow_any_instance_of(User).to(receive(:is_account_admin?).and_return(false))
    get(:index, controller_params)
    assert_response(200)
    expect({}).to(eq(get_banner_data([15, 16])))
  end
  it "explore plan banner trial subscription record not present" do
    @account.trial_subscriptions.last.destroy if @active_record
    allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
    get(:index, controller_params)
    assert_response(200)
  end
  it "index with trans expiry message" do
    begin
      (current_user = @agent.make_current
      current_user.save
      allow_any_instance_of(BannerController).to(receive(:show_trans_message).and_return(true))
      allow_any_instance_of(Account).to(receive(:organisation).and_return(@account))
      get(:index, controller_params)
      assert_response(200)
      response_data = parse_response(response.body)
      expect(true).to(eq(response_data.key?("bannerList"))))
    ensure
      @account.reload
    end
  end
  it 'e_signature expiry with trans expiry message' do
    allow_any_instance_of(Account).to receive(:workflow_orchestration?).and_return(false)
    allow_any_instance_of(BannerController).to receive(:show_trans_message).and_return(true)
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(11)).should_not be_nil
  end
  it 'should return web request expiry with trans expiry message' do
    allow_any_instance_of(Account).to receive(:workflow_orchestration?).and_return(false)
    allow_any_instance_of(BannerController).to receive(:show_trans_message).with(:orchestration).and_return(false)
    allow_any_instance_of(BannerController).to receive(:show_trans_message).with(:e_signature).and_return(false)
    allow_any_instance_of(BannerController).to receive(:show_trans_message).with(:webrequest).and_return(true)
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
    get :index, params: controller_params[:params]
    assert_response(200)
    expect(get_banner_data(35)).to eq({close: true, criticality: 'info', filterParams: nil, index: 35, message: "Hey there! You've exhausted % of your available webrequest transactions."})
  end

  it 'esignature trans_expiry_message false case' do
    allow_any_instance_of(Itil::Banner).to(receive(:is_assumed_user?).and_return(false))
    allow_any_instance_of(Itil::Banner).to(receive(:current_account).and_return(@account))
    allow_any_instance_of(Itil::Banner).to(receive(:show_payment_banner).and_return(false))
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    log_in(user)
    allow_any_instance_of(SubscriptionAdmin::SubscriptionHelper).to(receive(:current_user).and_return(user))
    banner = Object.new.extend(Itil::Banner)
    res = banner.safe_send(:list_banners)
    expect(true).to(eq(res.present?))
  end

  it 'downgrade request banner content shoud not show when config not present' do
    @account.account_additional_settings.update_additional_settings({sub_changes_scheduled: true})
    ::Config.scheduled_subscription = nil
    allow_any_instance_of(Account).to(receive(:plan_change_dump).and_return({esm_to_itsm: true}))
    allow_any_instance_of(Account).to(receive(:downgrade_count_mismatch).and_return([:agent, :business_agents]))
    get :index, params: controller_params[:params]
    assert_response(200)
  end

  it 'esignature trans_expiry_message esm' do
    Itil::Banner.class_eval do
      public :show_trans_message
    end
    allow_any_instance_of(Itil::Banner).to(receive(:is_assumed_user?).and_return(false))
    allow_any_instance_of(Itil::Banner).to(receive(:current_account).and_return(@account))
    allow_any_instance_of(Itil::Banner).to(receive(:show_payment_banner).and_return(false))
    allow_any_instance_of(Itil::Banner).to receive(:show_trans_message).and_return(true)
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    log_in(user)
    allow_any_instance_of(SubscriptionAdmin::SubscriptionHelper).to(receive(:current_user).and_return(user))
    banner = Object.new.extend(Itil::Banner)
    res = banner.safe_send(:list_banners)
    expect(true).to(eq(res.present?))
  ensure
    Itil::Banner.class_eval do
      private :show_trans_message
    end
  end

  describe 'Api v1 deprecation' do
    context 'when delegate is assigned ' do
      context 'end_date is present ' do
        it 'should call delegator_header_message_agent' do
          create_banner
          user = FactoryBot.build(:user, account: @account, phone: Faker::PhoneNumber.phone_number, email: Faker::Internet.email, active: true)
          user.save
          delegate = FactoryBot.build(:delegations, id: '', user_id: @agent.id, delegatee_id: user.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          delegate.save
          @account.delegations.reload
          get :index, params: controller_params[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          JSON.parse(response.body)
          expect(JSON.parse(response.body).deep_symbolize_keys![:bannerList][0][:message]).to eq(" Requests will be delegated to <b>#{user.name}</b> From #{formated_date(Itil::Delegation.current_delegation(@agent.id).start_date, format: :short_day_with_time_separated)} To #{formated_date(Itil::Delegation.current_delegation(@agent.id).end_date, format: :short_day_with_time_separated)} - <a class=\"link remove-delegate\" data-remote=\"true\" rel=\"nofollow\" data-method=\"delete\" href=\"/profiles/destroy_delegate\">Turn Off Delegation</a>")
          @banner&.destroy
        end
      end

      context 'end_date is not present ' do
        it 'should call delegator_header_message_agent' do
          create_banner
          user = FactoryBot.build(:user, account: @account, phone: Faker::PhoneNumber.phone_number, email: Faker::Internet.email, active: true)
          user.save
          delegate = FactoryBot.build(:delegations, id: '', user_id: @agent.id, delegatee_id: user.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          delegate.end_date = nil
          delegate.save
          @account.delegations.reload
          get :index, params: controller_params[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          JSON.parse(response.body)
          expect(JSON.parse(response.body).deep_symbolize_keys![:bannerList][0][:message]).to eq(" Requests will be delegated to <b>#{user.name}</b> From #{formated_date(Itil::Delegation.current_delegation(@agent.id).start_date, format: :short_day_with_time_separated)} - <a class=\"link remove-delegate\" data-remote=\"true\" rel=\"nofollow\" data-method=\"delete\" href=\"/profiles/destroy_delegate\">Turn Off Delegation</a>")
          @banner&.destroy
        end
      end

      context 'when delegate_eob_eof is set' do
        it 'should call delegator_header_message_agent' do
          create_banner
          user = FactoryBot.build(:user, account: @account, phone: Faker::PhoneNumber.phone_number, email: Faker::Internet.email, active: true)
          user.save
          delegate = FactoryBot.build(:delegations, id: '', user_id: @agent.id, delegatee_id: user.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          delegate.save
          @account.delegations.reload
          get :index, params: controller_params[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          JSON.parse(response.body)
          expect(JSON.parse(response.body).deep_symbolize_keys![:bannerList][0][:message]).to eq(" Requests will be delegated to <b>#{user.name}</b> From #{formated_date(Itil::Delegation.current_delegation(@agent.id).start_date, format: :short_day_with_time_separated)} To #{formated_date(Itil::Delegation.current_delegation(@agent.id).end_date, format: :short_day_with_time_separated)} - <a class=\"link remove-delegate\" data-remote=\"true\" rel=\"nofollow\" data-method=\"delete\" href=\"/profiles/destroy_delegate\">Turn Off Delegation</a>")
          @banner&.destroy
        end
      end
    end
  end

  describe '#check_privilege' do
    context 'when the method is invoked' do

      it 'should return false if api_current_user is nil' do
        allow(@controller).to(receive(:api_current_user).and_return(nil))
        allow(@controller).to(receive(:customer?).and_return(true))
        allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
        allow(@controller).to(receive(:allowed_to_access?).and_return(true))
        allow(@controller).to(receive(:access_denied).and_return(true))
        res = @controller.safe_send(:check_privilege)
        expect(res).to(eq(false))
      end

      it 'should return false if allowed_to_access is false' do
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:customer?).and_return(true))
        allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
        allow(@controller).to(receive(:allowed_to_access?).and_return(false))
        allow(@controller).to(receive(:access_denied).and_return(true))
        res = @controller.safe_send(:check_privilege)
        expect(res).to(eq(false))
      end

      it 'should return false if verify_password_expired is false' do
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:customer?).and_return(true))
        allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
        allow(@controller).to(receive(:allowed_to_access?).and_return(true))
        allow(@controller).to(receive(:verify_password_expired?).and_return(true))
        allow(@controller).to(receive(:render_request_error).and_return(true))
        res = @controller.safe_send(:check_privilege)
        expect(res).to(eq(false))
      end

      it 'should return true if check_privilege is true' do
        allow(@controller).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to(receive(:customer?).and_return(true))
        allow(@controller).to(receive(:requester_with_pm_access?).and_return(false))
        allow(@controller).to(receive(:allowed_to_access?).and_return(true))
        allow(@controller).to(receive(:verify_password_expired?).and_return(false))
        res = @controller.safe_send(:check_privilege)
        expect(res).to(eq(true))
      end
    end
  end

  context 'Instance Mangement Feature Banner' do
    let(:test_instance) { Object.new.extend(Itil::Banner) }

    it 'should not show sandbox expiry banner when im flag enabled and sandbox is not present' do
      stub_methods
      test_instance.safe_send(:sandbox_expiry_header_message)
      banner_msg = test_instance.safe_send(:new_sandbox_feature_header_message)
      expect(banner_msg).to be_nil
    end

    it 'should show sandbox expiry banner when im flag enabled and sandbox is present' do
      stub_methods
      expiry_in = (Time.zone.today + 10.days).to_time
      allow_any_instance_of(Account).to receive(:get_sandbox_expiry_date).and_return(expiry_in)
      expected_msg = "#{I18n.t('sandbox.new_feature_msg', expiry_in: 10 )}"
      banner_msg = test_instance.safe_send(:new_sandbox_feature_header_message)
      expect(banner_msg).to be_eql(expected_msg)
    end

    it 'should not show sandbox expiry banner when im flag disabled and sandbox is present' do
      stub_methods(false)
      banner_msg = test_instance.safe_send(:sandbox_expiry_header_message)
      expect(banner_msg).to be_eql(nil)
      banner_msg = test_instance.safe_send(:new_sandbox_feature_header_message)
      expect(banner_msg).to be_eql(nil)
    end

    private

    def stub_methods(enable_flag = true)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(enable_flag)
      allow(test_instance).to receive(:current_account).and_return(Account.current)
    end
  end

  context 'payment_banner_content when account is restricted' do
    it 'returns admin payment due error message' do
      allow(controller).to receive(:is_restricted).and_return(true)
      expect(controller.payment_banner_content).to eq(I18n.t('admin_payment_due_error'))
    end
  end

  context 'payment_banner_content error with online_customer? validation' do
    it 'returns agent payment due banner error when online_customer? is true' do
      allow(controller).to receive(:online_customer?).and_return(true)
      expect(controller.payment_banner_content).to eq(I18n.t('agent_payment_due_banner_error', email: Billing::Constants::ONLINE_EMAIL))
    end

    it 'returns offline payment due banner error when online_customer? is false' do
      allow(controller).to receive(:online_customer?).and_return(false)
      expect(controller.payment_banner_content).to eq(I18n.t('offline_payment_due_banner_error', email: Billing::Constants::OFFLINE_EMAIL))
    end
  end  

  context 'ITSM DAP Banner Logic' do
    let(:banner_index) { 14 }
    let(:itsm_dap_key) { Redis::RedisKeys::ITSM_DAP_BANNER_DISABLED }
    let(:show_dap_key) { Redis::RedisKeys::ITSM_SHOW_DAP_BANNER }
    let(:dap_temp_key) { 'ITSM_SHOW_DAP_BANNER' }
    let(:calendly_token) { 'CALENDLY_LINK_TOKEN' }
    let(:learn_more_token) { 'LEARN_MORE_PATH_TOKEN' }

    before do
      allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
      allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
      allow_any_instance_of(Subscription).to receive(:cmrr).and_return(1000)
      BaseRedis.remove_key(itsm_dap_key)
      stubbed_message_template = "<b>#{I18n.t('itsm_dap_banner_title')}: </b>#{I18n.t('itsm_dap_banner_message')}<br><a href='#{calendly_token}' target='_blank'>#{I18n.t('schedule_now')}</a> | <a target='blank' href='#{learn_more_token}'>#{I18n.t('collaboration.admin_page.learn_more')}</a>"
      allow_any_instance_of(Itil::Banner).to receive(:itsm_dap_banner).and_return({
        criticality: 'info',
        close: true,
        index: 14,
        filterParams: { account_state: [Subscription::SUBSCRIPTION_TYPES[0]] },
        message: stubbed_message_template
      })
    end

    it 'should display the banner when all three conditions are met and ITSM_SHOW_DAP_BANNER is true, verifying structure' do
      BaseRedis.set_key(show_dap_key, true)
      get :index, params: controller_params[:params]
      assert_response(200)
      banner_data = get_banner_data(banner_index)
      expect(banner_data[:message]).to include(I18n.t('schedule_now'))
      expect(banner_data[:message]).to include(I18n.t('collaboration.admin_page.learn_more'))
      expect(banner_data[:message]).to include(calendly_token)
    ensure
      BaseRedis.remove_key(show_dap_key)
    end

    it 'should NOT display the banner when ITSM_SHOW_DAP_BANNER is false' do
      BaseRedis.set_key(show_dap_key, false)
      get :index, params: controller_params[:params]
      assert_response(200)
      expect(get_banner_data(banner_index)).to eq({})
    ensure
      BaseRedis.remove_key(show_dap_key)
    end

    it 'should NOT display the banner when account ID is present in ITSM_DAP_BANNER_DISABLED set' do
      BaseRedis.set_key(show_dap_key, true)
      BaseRedis.sadd(itsm_dap_key, @account.id.to_s)
      get :index, params: controller_params[:params]
      assert_response(200)
      expect(get_banner_data(banner_index)).to eq({})
    ensure
      BaseRedis.remove_key(show_dap_key)
      BaseRedis.remove_key(itsm_dap_key)
    end

    it 'should NOT display the banner when CMRR is high (>= 3300)' do
      allow_any_instance_of(Subscription).to receive(:cmrr).and_return(4000)
      BaseRedis.set_key(show_dap_key, true)
      get :index, params: controller_params[:params]
      assert_response(200)
      expect(get_banner_data(banner_index)).to eq({})
    ensure
      BaseRedis.remove_key(show_dap_key)
    end
  end

  private
  def create_trial_subscription_record
    @account.trial_subscriptions&.destroy_all
    params = { :ends_at => (Time.now.end_of_day.utc + ExplorePlan::TrialSubscription::TRIAL_PERIOD_LENGTH.days), :from_plan => 12, :trial_plan => 13, :actor_id => @account.users.first.id, :account_id => @account.id, :status => ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active] }
    @account.trial_subscriptions.create(params)
  end
  def get_banner_data(index)
    response_data = parse_response(response.body).deep_symbolize_keys
    response_data[:bannerList].select do |banner|
      banner[:message] if (banner[:index] == index)
    end.first.to_h
  end

  def update_additional_settings(field_attr)
    additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge(field_attr)
    @account.account_additional_settings.update_attribute(:additional_settings, additional_settings)
  end

  def remove_additional_settings(field_attr)
    additional_settings = @account.account_additional_settings_from_cache.additional_settings.except(field_attr)
    @account.account_additional_settings.update_attribute(:additional_settings, additional_settings)
  end
end
