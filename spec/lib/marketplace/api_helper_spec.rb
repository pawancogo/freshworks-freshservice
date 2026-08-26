# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Marketplace::ApiHelper, type: :helper do
  let(:api_helper_class) do
    Class.new do
      include Marketplace::ApiHelper
      attr_accessor :extension
    end
  end
  let(:api_helper_instance) { api_helper_class.new }

  describe '#installed_mkp_apps_v2' do
    before do
      allow(api_helper_instance).to receive(:get_installed_apps).and_return('installed_apps')
    end

    context 'when an exception is raised' do
      before do
        allow(OpenTelemetry.tracer_provider).to receive_message_chain(:tracer, :in_span).and_raise(StandardError)
      end

      it 'returns error_message' do
        expect(api_helper_instance.installed_mkp_apps_v2).to eq(api_helper_instance.send(:error_message))
      end
    end
  end

  describe '#clear_orc_apps_cache' do
    before do
      allow(MemcacheKeys).to receive(:key).and_call_original
      allow(MemcacheKeys).to receive(:delete_from_cache)
    end

    context 'when Account.current.workflow_apps? is true' do
      before do
        allow(Account.current).to receive(:workflow_apps?).and_return(true)
        allow(Account.current).to receive(:workflow_orchestration?).and_return(false)
      end

      it 'deletes orchestration and cloud management app cache' do
        expect(MemcacheKeys).to receive(:key).with(:orchestration_apps_v4, Account.current.id).and_return('orc_key')
        expect(MemcacheKeys).to receive(:delete_from_cache).with('orc_key')
        expect(MemcacheKeys).to receive(:key).with(:cloud_management_apps_v1, Account.current.id).and_return('cloud_key')
        expect(MemcacheKeys).to receive(:delete_from_cache).with('cloud_key')
        api_helper_instance.clear_orc_apps_cache
      end
    end

    context 'when Account.current.workflow_orchestration? is true' do
      before do
        allow(Account.current).to receive(:workflow_apps?).and_return(false)
        allow(Account.current).to receive(:workflow_orchestration?).and_return(true)
      end

      it 'deletes orchestration and cloud management app cache' do
        expect(MemcacheKeys).to receive(:key).with(:orchestration_apps_v4, Account.current.id).and_return('orc_key')
        expect(MemcacheKeys).to receive(:delete_from_cache).with('orc_key')
        expect(MemcacheKeys).to receive(:key).with(:cloud_management_apps_v1, Account.current.id).and_return('cloud_key')
        expect(MemcacheKeys).to receive(:delete_from_cache).with('cloud_key')
        api_helper_instance.clear_orc_apps_cache
      end
    end

    context 'when neither workflow_apps? nor workflow_orchestration? is true' do
      before do
        allow(Account.current).to receive(:workflow_apps?).and_return(false)
        allow(Account.current).to receive(:workflow_orchestration?).and_return(false)
      end

      it 'does not delete any cache' do
        expect(MemcacheKeys).not_to receive(:key)
        expect(MemcacheKeys).not_to receive(:delete_from_cache)
        api_helper_instance.clear_orc_apps_cache
      end
    end
  end

  describe '#seed_orch_wf_data' do
    let(:config_info) { { 'is_wf_toggle_enabled' => true } }
    let(:sidekiq_worker) { class_double('SidekiqWorker').as_stubbed_const }
    let(:worker_class) { class_double('Workflow::SeedOrchWfWorker') }

    before do
      allow(api_helper_instance).to receive(:current_account).and_return(@account)
      allow(api_helper_instance).to receive(:account_configs).and_return(double(body: config_info))
      api_helper_instance.extension = { "name" => "test_app" }
      stub_const('Workflow::SeedOrchWfWorker', worker_class)
    end

    context 'when all conditions are met' do
      before do
        allow(@account).to receive(:workflow_orchestration?).and_return(true)
        allow(@account).to receive(:service_catalog_enabled?).and_return(true)
        allow(@account).to receive(:is_sandbox?).and_return(false)
        allow(sidekiq_worker).to receive(:enqueue)
      end

      it 'enqueues the SidekiqWorker with correct arguments' do
        expect(sidekiq_worker).to receive(:enqueue).with(
          worker_class,
          hash_including(
            app_name: "test_app",
            config: config_info,
            account_id: @account.id
          )
        )
        api_helper_instance.seed_orch_wf_data
      end
    end

    context 'when workflow_orchestration? is false' do
      before do
        allow(@account).to receive(:workflow_orchestration?).and_return(false)
      end

      it 'does not enqueue the worker' do
        expect(sidekiq_worker).not_to receive(:enqueue)
        api_helper_instance.seed_orch_wf_data
      end
    end

    context 'when service_catalog_enabled? is false' do
      before do
        allow(@account).to receive(:workflow_orchestration?).and_return(true)
        allow(@account).to receive(:service_catalog_enabled?).and_return(false)
      end

      it 'does not enqueue the worker' do
        expect(sidekiq_worker).not_to receive(:enqueue)
        api_helper_instance.seed_orch_wf_data
      end
    end

    context 'when is_sandbox? is true' do
      before do
        allow(@account).to receive(:workflow_orchestration?).and_return(true)
        allow(@account).to receive(:service_catalog_enabled?).and_return(true)
        allow(@account).to receive(:is_sandbox?).and_return(true)
      end

      it 'does not enqueue the worker' do
        expect(sidekiq_worker).not_to receive(:enqueue)
        api_helper_instance.seed_orch_wf_data
      end
    end

    context "when config_info['is_wf_toggle_enabled'] is false" do
      let(:config_info) { { 'is_wf_toggle_enabled' => false } }

      before do
        allow(@account).to receive(:workflow_orchestration?).and_return(true)
        allow(@account).to receive(:service_catalog_enabled?).and_return(true)
        allow(@account).to receive(:is_sandbox?).and_return(false)
      end

      it 'does not enqueue the worker' do
        expect(sidekiq_worker).not_to receive(:enqueue)
        api_helper_instance.seed_orch_wf_data
      end
    end
  end

  describe '#get_installed_apps' do
    let(:installed_list) do
      double(
        body: [
          { 'extension_id' => 'eid1', 'extension_type' => 'plug', 'installed_extension_id' => 'ieid1' }
        ]
      )
    end

    before do
      allow(api_helper_instance).to receive(:current_account).and_return(@account)
      allow(MemcacheKeys).to receive(:key).with(:installed_mkp_apps_v2, @account.id).and_return('cache_key')
      allow(api_helper_instance).to receive(:mkp_memcache_fetch).with('cache_key', anything).and_yield
      allow(api_helper_instance).to receive(:installed_extensions).and_return(installed_list)
      allow(api_helper_instance).to receive(:error_status?).and_return(false)
      allow(api_helper_instance).to receive(:extension_details).and_return(double(body: { 'features' => [], 'extension_id' => 'eid1', 'version_id' => 'v1' }))
      allow(api_helper_instance).to receive(:authorize_url).and_return('auth_url')
      allow(api_helper_instance).to receive(:reauthorize_url).and_return('reauth_url')
    end

    it 'populates @installed_mkp_apps with extension and installation details' do
      api_helper_instance.send(:get_installed_apps)
      expect(api_helper_instance.instance_variable_get(:@installed_mkp_apps)).to eq([
        {
          extension_details: { 'features' => [], 'extension_id' => 'eid1', 'version_id' => 'v1' },
          installation_details: { 'extension_id' => 'eid1', 'extension_type' => 'plug', 'installed_extension_id' => 'ieid1' }
        }
      ])
    end

    context 'when installed_list has agent oauth feature' do
      it 'includes authorize_url and reauthorize_url in the result' do
        allow(api_helper_instance).to receive(:has_agent_oauth_feature?).and_return(true)
        api_helper_instance.send(:get_installed_apps)
        expect(api_helper_instance.instance_variable_get(:@installed_mkp_apps).first).to include(
          :authorize_url, :reauthorize_url
        )
      end
    end

    context 'when installed_list is error' do
      before do
        allow(api_helper_instance).to receive(:error_status?).and_return(true)
      end

      it 'returns error_message' do
        expect(api_helper_instance.send(:get_installed_apps)).to eq(api_helper_instance.send(:error_message))
      end
    end
  end

  describe '#installed_mkp_apps_list' do
    let(:page) { :integrations_list }
    let(:other_page) { :some_other_page }
    let(:cache_invalidation_time) { 100 }
    let(:integrations_cache_invd_time) { 200 }
    let(:key) { 'some_cache_key' }
    let(:params) { { type: 'plug, custom_app', enabled: true } }
    let(:installed_extensions_result) { double('installed_extensions_result') }

    before do
      stub_const('MarketplaceConfig::INTEGRATIONS_CACHE_INVD_TIME', integrations_cache_invd_time)
      stub_const('MarketplaceConfig::CACHE_INVALIDATION_TIME', cache_invalidation_time)
      stub_const('Marketplace::Constants::DISPLAY_PAGE', { integrations_list: page, some_other_page: other_page })
      allow(Account).to receive_message_chain(:current, :id).and_return(@account.id)
      allow(MemcacheKeys).to receive(:multi_key).and_return(key)
      allow(MemcacheKeys).to receive(:key).and_return(key)
      allow(api_helper_instance).to receive(:mkp_memcache_fetch).and_yield
      allow(api_helper_instance).to receive(:installed_extensions).and_return(installed_extensions_result)
    end

    context 'when page is integrations_list' do
      it 'uses integrations cache invalidation time and correct params' do
        expect(MemcacheKeys).to receive(:multi_key).with(:installed_freshplugs, page, @account.id).and_return(key)
        expect(api_helper_instance).to receive(:mkp_memcache_fetch).with(key, integrations_cache_invd_time).and_yield
        expect(api_helper_instance).to receive(:installed_extensions).with(hash_including(include: Marketplace::Constants::SECURE_IPARAMS)).and_return(installed_extensions_result)
        api_helper_instance.send(:installed_mkp_apps_list, page)
        expect(api_helper_instance.instance_variable_get(:@installed_list)).to eq(installed_extensions_result)
      end
    end

    context 'when page is not integrations_list' do
      it 'uses default cache invalidation time and correct params' do
        expect(MemcacheKeys).to receive(:multi_key).with(:installed_freshplugs, other_page, @account.id).and_return(key)
        expect(api_helper_instance).to receive(:mkp_memcache_fetch).with(key, cache_invalidation_time).and_yield
        expect(api_helper_instance).to receive(:installed_extensions).with(hash_including(type: Marketplace::Constants::INSTALLED_LIST_EXTENSION_TYPES, display_page: other_page, enabled: true)).and_return(installed_extensions_result)
        api_helper_instance.send(:installed_mkp_apps_list, other_page)
        expect(api_helper_instance.instance_variable_get(:@installed_list)).to eq(installed_extensions_result)
      end
    end
  end

  describe '#installed_mkp_app_details' do
    let(:installed_list) { double('installed_list', body: installed_apps) }
    let(:plug_extension_details) { { 'app_type' => 'plug', 'extension_id' => 'eid1', 'version_id' => 'v1' } }
    let(:custom_extension_details) { { 'app_type' => Marketplace::Constants::APP_TYPE[:custom], 'extension_id' => 'eid2', 'version_id' => 'v2' } }
    let(:hidden_extension_details) { { 'app_type' => Marketplace::Constants::APP_TYPE[:hidden], 'extension_id' => 'eid3', 'version_id' => 'v3' } }

    before do
      api_helper_instance.instance_variable_set(:@installed_list, installed_list)
      allow(api_helper_instance).to receive(:extension_details) do |extension_id, _|
        case extension_id
        when 'eid1'
          double(body: plug_extension_details)
        when 'eid2'
          double(body: custom_extension_details)
        when 'eid3'
          double(body: hidden_extension_details)
        end
      end
    end

    context 'when installed_list contains plug and custom apps' do
      let(:installed_apps) do
        [
          { 'extension_id' => 'eid1', 'extension_type' => 'plug', 'installed_extension_id' => 'ieid1' },
          { 'extension_id' => 'eid2', 'extension_type' => Marketplace::Constants::EXTENSION_TYPE[:custom_app], 'installed_extension_id' => 'ieid2' }
        ]
      end

      it 'returns installed_mkp_apps and installed_custom_apps correctly' do
        result = api_helper_instance.send(:installed_mkp_app_details)
        expect(result[:installed_mkp_apps]).to eq([
          {
            extension_details: plug_extension_details,
            installation_details: { 'extension_id' => 'eid1', 'extension_type' => 'plug', 'installed_extension_id' => 'ieid1' }
          }
        ])
        expect(result[:installed_custom_apps]).to eq([
          {
            extension_details: custom_extension_details,
            installation_details: { 'extension_id' => 'eid2', 'extension_type' => Marketplace::Constants::EXTENSION_TYPE[:custom_app], 'installed_extension_id' => 'ieid2' }
          }
        ])
      end
    end

    context 'when installed_list contains a hidden app' do
      let(:installed_apps) do
        [
          { 'extension_id' => 'eid3', 'extension_type' => 'plug', 'installed_extension_id' => 'ieid3' }
        ]
      end

      it 'skips hidden apps in the result' do
        result = api_helper_instance.send(:installed_mkp_app_details)
        expect(result[:installed_mkp_apps]).to eq([])
        expect(result[:installed_custom_apps]).to eq([])
      end
    end

    context 'when installed_list is empty' do
      let(:installed_apps) { [] }

      it 'returns empty arrays for both installed_mkp_apps and installed_custom_apps' do
        result = api_helper_instance.send(:installed_mkp_app_details)
        expect(result[:installed_mkp_apps]).to eq([])
        expect(result[:installed_custom_apps]).to eq([])
      end
    end

    context 'when installed_list is nil' do
      let(:installed_list) { double('installed_list', body: nil) }

      it 'returns empty arrays for both installed_mkp_apps and installed_custom_apps' do
        result = api_helper_instance.send(:installed_mkp_app_details)
        expect(result[:installed_mkp_apps]).to eq([])
        expect(result[:installed_custom_apps]).to eq([])
      end
    end
  end

  describe '#installed_params' do
    let(:integrations_list_page) { :integrations_list }
    let(:other_page) { :some_other_page }

    before do
      stub_const('Marketplace::Constants::DISPLAY_PAGE', { integrations_list: integrations_list_page, some_other_page: other_page })
      stub_const('Marketplace::Constants::INSTALLED_LIST_EXTENSION_TYPES', 'plug,custom_app')
    end

    context 'when page is not integrations_list' do
      it 'merges display_page and enabled into installed_params' do
        params = api_helper_instance.send(:installed_params, Marketplace::Constants::DISPLAY_PAGE[:some_other_page])
        expect(params).to include(type: 'plug,custom_app', display_page: other_page, enabled: true)
        expect(params).not_to include(:include)
      end
    end
  end

  describe '#plug_code_from_cache' do
    let(:version_id) { 'v123' }
    let(:cache_key) { "freshplug_code_#{version_id}" }
    let(:cache_invalidation_time) { 100 }
    let(:plug_code) { 'some plug code' }

    before do
      stub_const('MarketplaceConfig::CACHE_INVALIDATION_TIME', cache_invalidation_time)
      stub_const('MemcacheKeys::FRESHPLUG_CODE', 'freshplug_code_v123')
    end

    context 'when code is present in cache' do
      it 'returns the plug code from cache' do
        expect(api_helper_instance).to receive(:mkp_memcache_fetch).with(cache_key, cache_invalidation_time).and_yield
        expect(api_helper_instance).to receive(:plug_code_from_s3).with(version_id).and_return(plug_code)
        expect(api_helper_instance.send(:plug_code_from_cache, version_id)).to eq(plug_code)
      end
    end

    context 'when an exception occurs in mkp_memcache_fetch' do
      it 'notices the error and returns nil' do
        expect(api_helper_instance).to receive(:mkp_memcache_fetch).and_raise(StandardError.new('cache error'))
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        expect(api_helper_instance.send(:plug_code_from_cache, version_id)).to be_nil
      end
    end
  end

  describe '#plug_code_from_s3' do
    let(:version_id) { 'v123' }
    let(:s3_id) { version_id.reverse }
    let(:cdn_url) { "https://cdn.example.com/#{s3_id}/plug.js" }
    let(:plug_code) { 'console.log("plug code");' }

    before do
      stub_const('MarketplaceConfig::CDN_STATIC_ASSETS', 'cdn.example.com')
      stub_const('Marketplace::Constants::PLG_FILENAME', 'plug.js')
    end

    context 'when the S3 file is fetched successfully' do
      it 'returns the plug code from S3' do
        expect(URI).to receive(:open).with(cdn_url).and_return(double(read: plug_code))
        expect(api_helper_instance.send(:plug_code_from_s3, version_id)).to eq(plug_code)
      end
    end

    context 'when an exception occurs while fetching from S3' do
      let(:error) { StandardError.new('S3 error') }

      it 'notices the error and returns nil' do
        expect(URI).to receive(:open).with(cdn_url).and_raise(error)
        expect(NewRelic::Agent).to receive(:notice_error).with(error)
        expect(api_helper_instance.send(:plug_code_from_s3, version_id)).to be_nil
      end
    end
  end

  describe '#freshplug_script' do
    let(:installed_plug) do
      {
        version_id: 'v123',
        extension_id: 'eid1',
        configs: { 'foo' => 'bar' }
      }
    end
    let(:plug_code) { 'Hello {{ iparam.foo }}' }
    let(:default_liquids) do
      {
        'current_user' => double('current_user', to_liquid: {}),
        'account_id' => 1,
        'portal_id' => 2,
        'requester' => double('requester', to_liquid: {})
      }
    end
    let(:liquid_objs) { { 'iparam' => double('iparam', to_liquid: {}), 'app_id' => 'app_eid1_v123' }.merge(default_liquids) }

    before do
      allow(api_helper_instance).to receive(:plug_code_from_cache).with('v123').and_return(plug_code)
      allow(api_helper_instance).to receive(:freshplug_liquids).with(installed_plug).and_return(liquid_objs)
      allow(api_helper_instance).to receive(:default_liquids).and_return(default_liquids)
      allow(Liquid::Template).to receive(:parse).and_call_original
      allow(Liquid::Template).to receive(:render).and_return('rendered_html')
      allow(api_helper_instance).to receive(:t).with('marketplace.apps_unavailable').and_return('Apps unavailable')
    end

    context 'when plug code is blank' do
      before do
        allow(api_helper_instance).to receive(:plug_code_from_cache).with('v123').and_return('')
        allow_any_instance_of(String).to receive(:html_safe).and_call_original
      end

      it 'returns an error html_safe string' do
        result = api_helper_instance.send(:freshplug_script, installed_plug)
        expect(result).to include('Apps unavailable')
        expect(result).to include('alert-error')
      end
    end

    context 'when plug code is nil' do
      before do
        allow(api_helper_instance).to receive(:plug_code_from_cache).with('v123').and_return(nil)
        allow_any_instance_of(String).to receive(:html_safe).and_call_original
      end

      it 'returns an error html_safe string' do
        result = api_helper_instance.send(:freshplug_script, installed_plug)
        expect(result).to include('Apps unavailable')
        expect(result).to include('alert-error')
      end
    end
  end

  describe '#freshplug_liquids' do
    let(:current_user) { double('current_user') }
    let(:current_account) { double('current_account', id: 123) }
    let(:current_portal) { double('current_portal', id: 456) }

    before do
      allow(api_helper_instance).to receive(:current_user).and_return(current_user)
      allow(api_helper_instance).to receive(:current_account).and_return(current_account)
      allow(api_helper_instance).to receive(:current_portal).and_return(current_portal)
    end

    context 'when installed_plug[:configs] is present' do
      let(:configs) { { 'foo' => 'bar' } }
      let(:installed_plug) { { extension_id: 'eid1', version_id: 'v1', configs: configs } }

      it 'merges default_liquids, iparam, and app_id' do
        result = api_helper_instance.send(:freshplug_liquids, installed_plug)
        expect(result).to include('iparam', 'app_id', 'current_user', 'account_id', 'portal_id')
        expect(result['app_id']).to eq('app_eid1_v1')
        expect(result['iparam']).to be_a_kind_of(IparamDrop)
      end
    end

    context 'when installed_plug[:configs] is blank' do
      let(:installed_plug) { { extension_id: 'eid2', version_id: 'v2', configs: nil } }

      it 'does not include iparam but includes app_id and default_liquids' do
        result = api_helper_instance.send(:freshplug_liquids, installed_plug)
        expect(result).not_to have_key('iparam')
        expect(result['app_id']).to eq('app_eid2_v2')
        expect(result).to include('current_user', 'account_id', 'portal_id')
      end
    end

    context 'when installed_plug[:configs] is an empty hash' do
      let(:installed_plug) { { extension_id: 'eid3', version_id: 'v3', configs: {} } }

      it 'does not include iparam but includes app_id and default_liquids' do
        result = api_helper_instance.send(:freshplug_liquids, installed_plug)
        expect(result).not_to have_key('iparam')
        expect(result['app_id']).to eq('app_eid3_v3')
        expect(result).to include('current_user', 'account_id', 'portal_id')
      end
    end

    context 'ensures app_id is always present and correct' do
      let(:installed_plug) { { extension_id: 'eidX', version_id: 'vX', configs: nil } }

      it 'sets app_id correctly' do
        result = api_helper_instance.send(:freshplug_liquids, installed_plug)
        expect(result['app_id']).to eq('app_eidX_vX')
      end
    end
  end

  # Start of Tests for Marketplace::ApiUtil module methods
  describe '#Marketplace::ApiUtil' do
    let(:api_util_class) do
      Class.new do
        include Marketplace::ApiUtil
        attr_accessor :params

        def initialize
          @params = {}
        end

        # Mock controller methods that might be called
        def respond_to?(method_name)
          method_name == :params || super
        end
      end
    end
    let(:api_util_instance) { api_util_class.new }

    describe '#curr_user_language' do
      context 'when User.current exists' do
        let(:user) { double('user', language: 'en') }

        before do
          allow(User).to receive(:current).and_return(user)
        end

        it 'returns the current user language' do
          expect(api_util_instance.curr_user_language).to eq('en')
        end
      end

      context 'when User.current is nil but Portal.current exists' do
        let(:portal) { double('portal', language: 'es') }

        before do
          allow(User).to receive(:current).and_return(nil)
          allow(Portal).to receive(:current).and_return(portal)
        end

        it 'returns the current portal language' do
          expect(api_util_instance.curr_user_language).to eq('es')
        end
      end

      context 'when User.current and Portal.current are nil but Account.current exists' do
        let(:account) { double('account', language: 'fr') }

        before do
          allow(User).to receive(:current).and_return(nil)
          allow(Portal).to receive(:current).and_return(nil)
          allow(Account).to receive(:current).and_return(account)
        end

        it 'returns the current account language' do
          expect(api_util_instance.curr_user_language).to eq('fr')
        end
      end

      context 'when all current objects are nil' do
        before do
          allow(User).to receive(:current).and_return(nil)
          allow(Portal).to receive(:current).and_return(nil)
          allow(Account).to receive(:current).and_return(nil)
          allow(I18n).to receive(:default_locale).and_return(:de)
        end

        it 'returns the default locale as string' do
          expect(api_util_instance.curr_user_language).to eq('de')
        end
      end
    end

    describe '#mkp_oauth_payload' do
      let(:api_endpoint) { 'oauth/token' }
      let(:product_id) { 'prod123' }
      let(:account) { double('account', id: 456) }

      before do
        allow(Account).to receive(:current).and_return(account)
        api_util_instance.params = { version_id: 'v1.0' }
        stub_const('MarketplaceConfig::MKP_OAUTH_URL', 'https://oauth.marketplace.com')
      end

      it 'constructs OAuth payload URL with correct parameters' do
        result = api_util_instance.send(:mkp_oauth_payload, api_endpoint, product_id)
        expected_code = "tokens:freshapps:#{product_id}:#{account.id}:v1.0"
        expect(result).to include('https://oauth.marketplace.com/oauth/token')
        expect(result).to include("code=#{CGI.escape(expected_code)}")
      end
    end

    describe '#post_api' do
      let(:url) { 'https://api.example.com/endpoint' }
      let(:params) { { data: 'test' } }
      let(:timeout) { { conn: 30, read: 60 } }
      let(:api_request) { double('api_request') }
      let(:response) { double('response', status: 200) }

      before do
        allow(api_util_instance).to receive(:construct_api_request).with(url, params, timeout).and_return(api_request)
        allow(api_request).to receive(:post).and_return(response)
        allow(api_util_instance).to receive(:clear_installed_cache)
      end

      it 'makes POST request and clears cache' do
        expect(api_util_instance).to receive(:construct_api_request).with(url, params, timeout)
        expect(api_request).to receive(:post)
        expect(api_util_instance).to receive(:clear_installed_cache)

        result = api_util_instance.send(:post_api, url, params, timeout)
        expect(result).to eq(response)
      end
    end

    describe '#put_api' do
      let(:url) { 'https://api.example.com/endpoint' }
      let(:params) { { data: 'test' } }
      let(:timeout) { { conn: 30, read: 60 } }
      let(:api_request) { double('api_request') }
      let(:response) { double('response', status: 200) }

      before do
        allow(api_util_instance).to receive(:construct_api_request).with(url, params, timeout).and_return(api_request)
        allow(api_request).to receive(:put).and_return(response)
        allow(api_util_instance).to receive(:clear_installed_cache)
      end

      it 'makes PUT request and clears cache' do
        expect(api_util_instance).to receive(:construct_api_request).with(url, params, timeout)
        expect(api_request).to receive(:put)
        expect(api_util_instance).to receive(:clear_installed_cache)

        result = api_util_instance.send(:put_api, url, params, timeout)
        expect(result).to eq(response)
      end
    end

    describe '#patch_api' do
      let(:url) { 'https://api.example.com/endpoint' }
      let(:params) { { data: 'test' } }
      let(:timeout) { { conn: 30, read: 60 } }
      let(:api_request) { double('api_request') }
      let(:response) { double('response', status: 200) }

      before do
        allow(api_util_instance).to receive(:construct_api_request).with(url, params, timeout).and_return(api_request)
        allow(api_request).to receive(:patch).and_return(response)
        allow(api_util_instance).to receive(:clear_installed_cache)
      end

      it 'makes PATCH request and clears cache' do
        expect(api_util_instance).to receive(:construct_api_request).with(url, params, timeout)
        expect(api_request).to receive(:patch)
        expect(api_util_instance).to receive(:clear_installed_cache)

        result = api_util_instance.send(:patch_api, url, params, timeout)
        expect(result).to eq(response)
      end
    end

    describe '#delete_api' do
      let(:url) { 'https://api.example.com/endpoint' }
      let(:params) { { data: 'test' } }
      let(:timeout) { { conn: 30, read: 60 } }
      let(:api_request) { double('api_request') }
      let(:response) { double('response', status: 200) }

      before do
        allow(api_util_instance).to receive(:construct_api_request).with(url, params, timeout).and_return(api_request)
        allow(api_request).to receive(:delete).and_return(response)
        allow(api_util_instance).to receive(:clear_installed_cache)
      end

      it 'makes DELETE request and clears cache' do
        expect(api_util_instance).to receive(:construct_api_request).with(url, params, timeout)
        expect(api_request).to receive(:delete)
        expect(api_util_instance).to receive(:clear_installed_cache)

        result = api_util_instance.send(:delete_api, url, params, timeout)
        expect(result).to eq(response)
      end
    end

    describe '#data_from_url_params' do
      before do
        stub_const('Marketplace::Constants::API_PERMIT_PARAMS', [:allowed_param, :another_allowed])
        api_util_instance.params = {
          'allowed_param' => 'value1',
          'another_allowed' => 'value2',
          'forbidden_param' => 'value3',
          :allowed_param => 'symbol_value'
        }
      end

      it 'filters params to only include permitted parameters' do
        result = api_util_instance.send(:data_from_url_params)
        expect(result).to include('allowed_param' => 'value1', 'another_allowed' => 'value2')
        expect(result).not_to include('forbidden_param')
      end

      context 'when params is empty' do
        before do
          api_util_instance.params = {}
        end

        it 'returns empty hash' do
          result = api_util_instance.send(:data_from_url_params)
          expect(result).to eq({})
        end
      end
    end

    describe '#clear_installed_cache' do
      let(:account) { double('account', id: 123) }
      let(:freshplugs_key) { 'freshplugs_cache_key' }
      let(:mkp_apps_key) { 'mkp_apps_cache_key' }

      before do
        allow(Account).to receive(:current).and_return(account)
        stub_const('Marketplace::Constants::DISPLAY_PAGE', { integrations_list: :integrations })
        allow(MemcacheKeys).to receive(:multi_key).with(:installed_freshplugs, :integrations, 123).and_return(freshplugs_key)
        allow(MemcacheKeys).to receive(:key).with(:installed_mkp_apps_v2, 123).and_return(mkp_apps_key)
        allow(MemcacheKeys).to receive(:delete_from_cache)
      end

      it 'deletes both freshplugs and mkp apps cache keys' do
        expect(MemcacheKeys).to receive(:delete_from_cache).with(freshplugs_key)
        expect(MemcacheKeys).to receive(:delete_from_cache).with(mkp_apps_key)

        api_util_instance.send(:clear_installed_cache)
      end
    end

    describe '#mkp_memcache_fetch' do
      let(:cache_key) { 'test_cache_key' }
      let(:expiry) { 3600 }
      let(:cached_data) { 'cached_response' }
      let(:api_response) { double('api_response', status: 200) }

      context 'when cache data exists' do
        before do
          allow(MemcacheKeys).to receive(:get_from_cache).with(cache_key).and_return(cached_data)
        end

        it 'returns cached data without calling the block' do
          block_called = false
          result = api_util_instance.send(:mkp_memcache_fetch, cache_key, expiry) do
            block_called = true
            api_response
          end

          expect(result).to eq(cached_data)
          expect(block_called).to be_falsey
        end
      end

      context 'when cache data is nil and API response is successful' do
        before do
          allow(MemcacheKeys).to receive(:get_from_cache).with(cache_key).and_return(nil)
          allow(MemcacheKeys).to receive(:cache)
        end

        it 'calls block, caches successful response, and returns it' do
          expect(MemcacheKeys).to receive(:cache).with(cache_key, api_response, expiry)

          result = api_util_instance.send(:mkp_memcache_fetch, cache_key, expiry) do
            api_response
          end

          expect(result).to eq(api_response)
        end
      end

      context 'when cache data is nil and API response has error status' do
        let(:error_response) { double('error_response', status: 404) }

        before do
          allow(MemcacheKeys).to receive(:get_from_cache).with(cache_key).and_return(nil)
          allow(MemcacheKeys).to receive(:cache)
        end

        it 'calls block but does not cache error response' do
          expect(MemcacheKeys).not_to receive(:cache)

          result = api_util_instance.send(:mkp_memcache_fetch, cache_key, expiry) do
            error_response
          end

          expect(result).to be_nil
        end
      end

      context 'when cache data is nil and API response is nil' do
        before do
          allow(MemcacheKeys).to receive(:get_from_cache).with(cache_key).and_return(nil)
          allow(MemcacheKeys).to receive(:cache)
        end

        it 'calls block but does not cache nil response' do
          expect(MemcacheKeys).not_to receive(:cache)

          result = api_util_instance.send(:mkp_memcache_fetch, cache_key, expiry) do
            nil
          end

          expect(result).to be_nil
        end
      end
    end
  end
  # End of Test case for Tests for Marketplace::ApiUtil module methods

end
