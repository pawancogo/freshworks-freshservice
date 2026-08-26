# frozen_string_literal: true

require 'spec_helper'

class DummyClass
  include Marketplace::ApiMethods
end

RSpec.describe Marketplace::ApiMethods, type: :helper do
  let(:dummy_class) { DummyClass.new }
  let(:params) { { extension_id: 1, version_id: 2, oauth_iparams: 'iparams', installed_extn_id: 3 } }
  let(:request) { double('request', protocol: @account.url_protocol, host_with_port: 'localhost:3000') }

  before do
    allow(dummy_class).to receive(:params).and_return(params)
    allow(dummy_class).to receive(:request).and_return(request)
    allow(Account).to receive(:current).and_return(@account)
    allow(dummy_class).to receive(:generate_md5_digest).and_return('digest')
    allow(dummy_class).to receive(:mkp_memcache_fetch).and_yield
    allow(dummy_class).to receive(:get_api).and_return({ 'success' => true })
    allow(dummy_class).to receive(:payload).and_return('payload')
    allow(dummy_class).to receive(:account_payload).and_return('account_payload')
    allow(dummy_class).to receive(:exception_logger)
  end

  describe '#oauth_handshake' do
    it 'generates the correct URL for oauth handshake' do
      result = dummy_class.send(:oauth_handshake)
      expect(result).to include('oauth_install')
      expect(result).to include('fdcode=digest')
    end
  end

  describe '#mkp_extensions' do
    it 'fetches marketplace extensions' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:mkp_extensions)
    end

    it '#mkp_extensions throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:mkp_extensions)
    end
  end

  describe '#mkp_custom_apps' do
    it 'fetches custom apps' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:mkp_custom_apps)
    end

    it '#fetches custom apps throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:mkp_custom_apps)
    end
  end

  describe '#search_mkp_extensions' do
    it 'searches marketplace extensions' do
      allow(dummy_class).to receive(:get_api).and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:search_mkp_extensions)
    end

    it 'searches marketplace extensions throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:search_mkp_extensions)
    end
  end

  describe '#auto_suggest_mkp_extensions' do
    it 'fetches auto-suggested marketplace extensions' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:auto_suggest_mkp_extensions)
    end

    it 'fetches auto-suggested marketplace extensions throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:auto_suggest_mkp_extensions)
    end
  end

  describe '#extension_details' do
    it 'fetches extension details' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:extension_details)
    end

    it 'fetches extension details throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:extension_details)
    end
  end

  describe '#version_details' do
    it 'fetches version details' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:version_details)
    end

    it 'fetches version details throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:version_details)
    end
  end

  describe '#all_categories' do
    it 'fetches all categories' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:all_categories)
    end

    it 'fetches all categories throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:all_categories)
    end
  end

  describe '#extension_configs' do
    it 'fetches extension configs' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:extension_configs)
    end

    it 'fetches extension configs throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:extension_configs)
    end
  end

  describe '#ni_latest_details' do
    it 'fetches latest details for an app' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:ni_latest_details, 'app_name')
    end

    it 'fetches latest details for an app throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:ni_latest_details, 'app_name')
    end
  end

  describe '#iframe_settings' do
    it 'fetches iframe settings' do
      expect(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
      dummy_class.send(:iframe_settings)
    end

    it 'fetches iframe settings throws error' do
      allow(dummy_class).to receive(:get_api).with('payload', MarketplaceConfig::GLOBAL_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:iframe_settings)
    end
  end

  describe '#install_status' do
    it 'fetches install status' do
      allow(dummy_class).to receive(:extension_details).and_return(double('body' => {'extension_id' => 1}))
      allow(dummy_class).to receive(:error_status?).and_return(false)
      expect(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:install_status)
    end

    it 'fetches install status when extension_detail fails' do
      allow(dummy_class).to receive(:extension_details).and_return(double('body' => {'extension_id' => 1}))
      allow(dummy_class).to receive(:error_status?).and_return(true)
      result = dummy_class.send(:install_status)
      expect(result.body['extension_id']).to eq(1)
    end

    it 'fetches install status throws error' do
      allow(dummy_class).to receive(:extension_details).and_return(double('body' => {'extension_id' => 1}))
      allow(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      allow(dummy_class).to receive(:error_status?).and_return(false)
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:install_status)
    end
  end

  describe '#patch_update_extension' do
    it 'updates an extension with patch' do
      expect(dummy_class).to receive(:patch_api).with('account_payload', 'patch_params',
                                                      MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:patch_update_extension, 'patch_params')
    end

    it 'updates an extension with patch throws error' do
      allow(dummy_class).to receive(:patch_api).with('account_payload', 'patch_params',
                                                     MarketplaceConfig::ACC_API_TIMEOUT)
                                               .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:patch_update_extension, 'patch_params')
    end
  end

  describe '#account_configs' do
    it 'fetches account configs throws error' do
      @account_configs = nil
      allow(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:account_configs)
    end

    it 'fetches account configs' do
      expect(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:account_configs)
    end
  end

  describe '#install_extension' do
    it 'installs an extension' do
      expect(dummy_class).to receive(:post_api).with('account_payload', {extension_id: 1},
                                                     MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:install_extension, {extension_id: 1})
    end

    it 'installs an extension throws error' do
      allow(dummy_class).to receive(:post_api).with('account_payload', {extension_id: 1},
                                                    MarketplaceConfig::ACC_API_TIMEOUT)
                                              .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:install_extension, {extension_id: 1})
    end
  end

  describe '#update_extension' do
    it 'updates an extension' do
      expect(dummy_class).to receive(:put_api).with('account_payload', {extension_id: 1},
                                                    MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:update_extension, {extension_id: 1})
    end

    it 'updates an extension throws error' do
      allow(dummy_class).to receive(:put_api).with('account_payload', {extension_id: 1},
                                                   MarketplaceConfig::ACC_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:update_extension, {extension_id: 1})
    end
  end

  describe '#uninstall_extension' do
    it 'uninstalls an extension' do
      expect(dummy_class).to receive(:delete_api).with('account_payload', {extension_id: 1},
                                                       MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:uninstall_extension, {extension_id: 1})
    end

    it 'uninstalls an extension throws error' do
      allow(dummy_class).to receive(:delete_api).with('account_payload', {extension_id: 1},
                                                      MarketplaceConfig::ACC_API_TIMEOUT)
                                                .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:uninstall_extension, {extension_id: 1})
    end
  end

  describe '#installed_extensions' do
    it 'fetches installed extensions' do
      expect(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:installed_extensions)
    end

    it 'fetches installed extensions throws error' do
      allow(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:installed_extensions)
    end
  end

  describe '#installed_extension_details' do
    it 'fetches details of an installed extension' do
      expect(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:installed_extension_details)
    end

    it 'fetches details of an installed extension throws error' do
      allow(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:installed_extension_details)
    end
  end

  describe '#fetch_tokens' do
    it 'fetches tokens' do
      allow(dummy_class).to receive(:mkp_oauth_payload).and_return('mkp_oauth_payload')
      expect(dummy_class).to receive(:get_api).with('mkp_oauth_payload', MarketplaceConfig::MKP_OAUTH_TIMEOUT)
      dummy_class.send(:fetch_tokens)
    end

    it 'fetches tokens throws error' do
      allow(dummy_class).to receive(:mkp_oauth_payload).and_return('mkp_oauth_payload')
      allow(dummy_class).to receive(:get_api).with('mkp_oauth_payload', MarketplaceConfig::MKP_OAUTH_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:fetch_tokens)
    end
  end

  describe '#fetch_app_status' do
    it 'fetches app status' do
      expect(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
      dummy_class.send(:fetch_app_status)
    end

    it 'fetches app status throws error' do
      allow(dummy_class).to receive(:get_api).with('account_payload', MarketplaceConfig::ACC_API_TIMEOUT)
                                             .and_raise(FreshRequest::NetworkError.new('network error'))
      expect(dummy_class).to receive(:exception_logger)
      dummy_class.send(:fetch_app_status)
    end
  end
end
