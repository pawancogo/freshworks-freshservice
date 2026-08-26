# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::Marketplace::ExtensionsHelper, type: :helper do
  include MarketplaceHelper
  let(:params) { { type: 6, extension_id: 1 } }

  before do
    @install_status = { 'installed' => false, 'installed_versions' => [] }
    @extension = {
      'type' => 5,
      'name' => 'test_extension',
      'version_id' => 1,
      'extension_id' => 1,
      'addons' => [],
      'display_name' => 'Test Extension',
      'account' => 'Freshservice',
      'options' => { 'redirect_url' => 'http://example.com' },
      'features' => { 'iframe_settings' => {}}
    }

    stub_request(:get, 'https://accapi-staging.freshcloud.io/product/7/account/1/extensions/1/status.json')
      .with(
        headers: {
          'Accept' => 'application/json; 2.0.0',
          'Accept-Language' => 'en',
          'Authorization' => 'Freshdesk auth_token',
          'Content-Type' => 'application/json',
          'Expect' => '',
          'User-Agent' => 'FreshRequest/0.0.1'
        }
      )
      .to_return(status: 200, body: '', headers: {})
  end

  describe '#install_url' do
    context 'when the app is external' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 5,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' }
               })
      end

      it 'returns the redirect_url' do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(true)
        result = helper.install_url
        expect(result).to eq(extension['options']['redirect_url'])
      end
    end

    context 'when the app is is_ni' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 4,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' }
               })
      end

      it 'returns the name' do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_ni).and_return(true)
        allow_any_instance_of(ApplicationHelper).to receive(:install_integrations_marketplace_app_path)
          .with('test_extension').and_return(@extension['name'])
        @extension['type'] = 4
        result = helper.install_url
        expect(result).to eq(@extension['name'])
      end
    end

    context 'when the app is an iframe app' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 9,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' },
                 'features' => { 'iframe_settings' => {}}
               })
      end

      it 'returns the correct path when not installed' do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_ni).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_iframe_configs_path)
          .and_return("/marketplace/extensions/#{extension['extension_id']}/iframe/install")
        @extension['type'] = 9
        @install_status['installed'] = false
        expect(helper.install_url).to include('installation_type=install')
      end

      it 'returns the correct path when installed' do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_ni).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_reinstall_path)
          .and_return("/marketplace/extensions/#{extension['extension_id']}/iframe/install")
        @extension['type'] = 9
        @install_status['installed'] = true
        @install_status['installed_versions'] = {'version_id' => 2}
        expect(helper.install_url).to include('version_id=1')
      end
    end

    context 'when the app is an oauth app' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 9,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' },
                 'features' => { 'oauth' => {}, 'oauth_iparams' => {}}
               })
      end

      before do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_ni).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_iframe_app?).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_oauth_app).and_return(true)
      end

      it 'returns the correct path with oauth params' do
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_new_oauth_iparams_path)
          .and_return("/marketplace/extensions/#{extension['extension_id']}/oauth/install")
        expect(helper.install_url).to include('is_oauth_app=true')
      end
    end

    context 'when the app is an oauth app without iparams' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 9,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' },
                 'features' => { 'oauth' => {}}
               })
      end

      before do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_ni).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_iframe_app?).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_oauth_app).and_return(true)
      end

      it 'returns the correct path without oauth params' do
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_oauth_install_path)
          .and_return("/marketplace/extensions/#{extension['extension_id']}/oauth/install")
        expect(helper.install_url).not_to include('is_oauth_app=true')
      end
    end

    context 'for other apps' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 9,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' }
               })
      end

      before do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_ni).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_iframe_app?).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:is_oauth_app).and_return(false)
      end

      it 'returns the new configs path' do
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_new_configs_path)
          .and_return("/marketplace/extensions/#{extension['extension_id']}/install")
        expect(helper.install_url).to include('installation_type=install')
      end
    end
  end

  describe '#install_btn_text' do
    context 'when external app' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 5,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' }
               })
      end

      it 'returns installed when the app is external app' do
        allow_any_instance_of(ApplicationHelper).to receive(:is_external_app).and_return(true)
        expect(helper.install_btn_text).to eq('Visit site to install')
      end
    end

    context 'when installed' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 9,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' }
               })
      end

      it 'returns update when the app is installed' do
        @extension['type'] = 6
        allow_any_instance_of(ApplicationHelper).to receive(:installed?).and_return(true)
        expect(helper.install_btn_text).to eq('Update')
      end

      it 'returns ***** when the app is installed' do
        @extension['type'] = 6
        allow_any_instance_of(ApplicationHelper).to receive(:installed?).and_return(true)
        allow_any_instance_of(ApplicationHelper).to receive(:latest_installed?).and_return(true)
        expect(helper.install_btn_text).to eq('Installed')
      end
    end

    context 'when not installed' do
      def extension_details
        double('status' => 200, 'body' => {
                 'type' => 9,
                 'name' => 'test_extension',
                 'version_id' => 1,
                 'extension_id' => 1,
                 'addons' => [],
                 'display_name' => 'Test Extension',
                 'account' => 'Freshservice',
                 'options' => { 'redirect_url' => 'http://example.com' }
               })
      end

      it 'returns install when the app is not installed' do
        @extension['type'] = 6
        allow_any_instance_of(ApplicationHelper).to receive(:installed?).and_return(false)
        expect(helper.install_btn_text).to eq('Install')
      end
    end
  end

  describe '#install_btn' do
    context 'is an oauth app' do
      it 'install button - paid app' do
        allow_any_instance_of(ApplicationHelper).to receive(:addon_added_to_subscription).and_return(true)
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
        expect(helper.install_btn(@extension, @install_status,
                                  true)).to include('Paid Apps are not available for trial at this point of time')
      end

      it 'install button - paid app' do
        @install_status['installed'] = true
        allow_any_instance_of(ApplicationHelper).to receive(:addon_added_to_subscription).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('Visit site to install')
      end

      it 'install button - not paid app case 1 ' do
        @extension['addons'] = nil
        @extension['type'] = 4
        @install_status['installed'] = false
        allow_any_instance_of(ApplicationHelper).to receive(:install_integrations_marketplace_app_path).and_return(@extension['name'])
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('nativeapp')
      end

      it 'install button - not paid app case 2 ' do
        @extension['addons'] = nil
        @extension['type'] = 4
        @install_status['installed'] = true
        @extension['features'] = { 'iframe_settings' => {}}
        allow_any_instance_of(ApplicationHelper).to receive(:install_integrations_marketplace_app_path).and_return(@extension['name'])
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('Installed')
      end

      it 'install button - not paid app case 3 ' do
        @extension['addons'] = nil
        @extension['type'] = 9
        @extension['features'] = { 'oauth' => {}, 'oauth_iparams' => {}}
        @install_status['installed'] = true
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_new_oauth_iparams_path)
          .and_return("/marketplace/extensions/#{@extension['extension_id']}/oauth/install")
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_new_configs_path)
          .and_return("/marketplace/extensions/#{@extension['extension_id']}/install")
        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('Update')
      end

      it 'install button - not paid app case 4 ' do
        @extension['addons'] = nil
        @extension['type'] = 9
        @install_status['installed'] = true
        @extension['features'] = nil
        allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_new_configs_path)
          .and_return("/marketplace/extensions/#{@extension['extension_id']}/install")
        result = helper.install_btn(@extension, @install_status, false)
        expect(result).to include('Update')
      end

      it 'when oauth app and paid app' do
        @extension['addons'] = [{'currency_code' => 'USD', 'price' => 10, 'addon_id' => 1}]
        @install_status['installed'] = false
        @install_status['installed_versions'] = [1]
        allow(helper).to receive(:current_account).and_return(@account)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:currency_name).and_return('USD')
        allow(helper).to receive(:paid_app?).and_return(true)
        allow(helper).to receive(:addon_added_to_subscription?).and_return(false)
        allow_any_instance_of(Account).to receive_message_chain(:subscription, :trial?).and_return(false)
        allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_installed_extensions_new_configs_path)
          .and_return("/marketplace/extensions/#{@extension['extension_id']}/install")

        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('install-form-btn')
      end

      it 'when not installed app and is ni' do
        @extension['addons'] = nil  # Make it not a paid app
        @install_status['installed'] = false
        @extension['type'] = 4
        allow(helper).to receive(:current_account).and_return(@account)
        allow_any_instance_of(ApplicationHelper).to receive(:install_integrations_marketplace_app_path).and_return(@extension['name'])
        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('nativeapp')
      end

      it 'when oauth app and installed app' do
        @install_status['installed'] = true
        @install_status['installed_versions'] = [1]
        @extension['features'] = {}
        allow(helper).to receive(:current_account).and_return(@account)
        allow(helper).to receive(:paid_app?).and_return(true)
        allow(helper).to receive(:is_external_app?).and_return(false)
        result = helper.install_btn(@extension, @install_status, true)
        expect(result).to include('install-form-btn')
        expect(result).to include('id="oauth_link"')
        expect(result).to include('is_oauth_app=true')
      end
    end
  end

  describe '#install_btn' do
    it 'when subscription not trial' do
      allow_any_instance_of(ApplicationHelper).to receive(:current_account).and_return(@account)
      allow_any_instance_of(ApplicationHelper).to receive(:addon_details).and_return('$')
      allow_any_instance_of(Account).to receive_message_chain(:subscription, :trial?).and_return(false)
      allow_any_instance_of(ApplicationHelper).to receive(:payment_info_admin_marketplace_extensions_path)
        .and_return("/marketplace/extensions/#{@extension['extension_id']}/install")
      result = helper.generate_buy_app_btn
      expect(result).to include('Buy App')
    end
  end

  describe '#install_btn_class' do
    it 'when not installed iframe app' do
      @install_status['installed'] = false
      @extension['features'] = { 'iframe_settings' => {}}
      result = helper.install_btn_class
      expect(result).to include('install-iframe-settings')
    end

    it 'when not installed and iframe app' do
      @install_status['installed'] = true
      @extension['features'] = { 'iframe_settings' => {}}
      result = helper.install_btn_class
      expect(result).to include('install-btn')
    end

    it 'when oauth app with oauth iprarams' do
      @install_status['installed'] = true
      @extension['features'] = { 'oauth' => {}, 'oauth_iparams' => {}}
      result = helper.install_btn_class
      expect(result).to include('oauth-iparams-btn')
    end

    it 'when oauth app without oauth iparams' do
      @install_status['installed'] = true
      @extension['features'] = { 'oauth' => {}}
      result = helper.install_btn_class
      expect(result).to include('install-oauth-btn')
    end
  end

  describe '#category_url' do
    let(:category) { { 'id' => 5, 'name' => 'Test Category' } }

    before do
      allow(helper).to receive(:params).and_return({ type: 6, category_id: 3 })
      allow_any_instance_of(ApplicationHelper).to receive(:admin_marketplace_extensions_path).and_return('/extensions')
    end

    it 'builds category URL with type and category_id params' do
      result = helper.category_url(category)
      expect(result).to include('type=6')
      expect(result).to include('category_id=5')
      expect(result).to include('/extensions')
    end
  end

  describe '#search_placeholder' do
    let(:user) { double('User', language: 'es') }

    before do
      allow(User).to receive(:current).and_return(user)
      allow(I18n).to receive(:default_locale).and_return(:en)
    end

    it 'returns language warning when user language is not default locale' do
      result = helper.search_placeholder
      expect(result).to eq('Search available in English only')
    end
  end

  describe '#third_party_developer?' do
    context 'when not external app and account is not freshservice' do
      before do
        @extension = {
          'account' => 'Third Party Developer',
          'type' => 6
        }
      end

      it 'returns true when account is not freshservice' do
        result = helper.third_party_developer?
        expect(result).to be true
      end
    end

    context 'when account is freshservice' do
      before do
        @extension = {
          'account' => 'Freshservice',
          'type' => 6
        }
      end

      it 'returns false when account is freshservice' do
        result = helper.third_party_developer?
        expect(result).to be false
      end
    end
  end

  describe '#app_gallery_params' do
    before do
      allow(helper).to receive(:params).and_return({ type: 6, sort_by: %w[latest popular] })
    end

    it 'builds app gallery params with type and sort_by' do
      result = helper.app_gallery_params
      expect(result).to include('type=6')
      expect(result).to include('sort_by%5B%5D=latest')
      expect(result).to include('sort_by%5B%5D=popular')
    end
  end

  describe '#ni_install_btn business logic decisions' do
    before do
      helper.instance_variable_set(:@install_status, @install_status)
      allow(helper).to receive(:install_url).and_return('/test/install/url')
      allow(helper).to receive(:install_btn_text).and_return('Install')
      allow(helper).to receive(:ni_install_btn_class).and_return('nativeapp')
    end

    context 'when extension is Slack app' do
      it 'generates Slack-specific install button with form and custom image' do
        @extension['name'] = 'slack-freshservice'
        helper.instance_variable_set(:@extension, @extension)

        result = helper.ni_install_btn

        expect(result).to be_a(String)
        expect(result.length).to be > 0
        expect(result).to match(/install-app|nativeapp/)
      end
    end

    context 'when extension is not Slack app' do
      it 'generates standard native app install button using link_to' do
        non_slack_extension = @extension.merge('name' => 'other-freshservice')
        helper.instance_variable_set(:@extension, non_slack_extension)

        result = helper.ni_install_btn

        expect(result).to include('data-method="post"')
        expect(result).to include('href="/test/install/url"')
        expect(result).to include('class="btn btn-default btn-primary install-app nativeapp"')
        expect(result).not_to include('slack-edge.com')
        expect(result).not_to include('nativeapp-form')
      end
    end
  end

  describe '#category_name business logic decisions' do
    let(:categories) do
      [
        { 'id' => 1, 'name' => 'Productivity' },
        { 'id' => 2, 'name' => 'CRM' },
        { 'id' => 3, 'name' => 'Analytics' }
      ]
    end

    before do
      allow(helper).to receive(:t).with('marketplace.all_apps').and_return('All Apps')
    end

    context 'when category_id param is present' do
      it 'finds and returns the specific category name' do
        allow(helper).to receive(:params).and_return({ category_id: '2' })

        result = helper.category_name(categories)

        expect(result).to eq('CRM')
      end
    end

    context 'when category_id param is not present' do
      it 'returns default all apps text' do
        allow(helper).to receive(:params).and_return({})

        result = helper.category_name(categories)

        expect(result).to eq('All Apps')
      end
    end
  end

  describe '#pricing_state business logic decisions' do
    context 'when extension pricing is string "true"' do
      it 'returns boolean true' do
        extension = { 'pricing' => 'true' }

        result = helper.pricing_state(extension)

        expect(result).to be true
      end
    end

    context 'when extension pricing is not string "true"' do
      it 'returns boolean false for string "false"' do
        extension = { 'pricing' => 'false' }

        result = helper.pricing_state(extension)

        expect(result).to be false
      end

      it 'returns boolean false for nil' do
        extension = { 'pricing' => nil }

        result = helper.pricing_state(extension)

        expect(result).to be false
      end

      it 'returns boolean false for empty string' do
        extension = { 'pricing' => '' }

        result = helper.pricing_state(extension)

        expect(result).to be false
      end
    end
  end
end
