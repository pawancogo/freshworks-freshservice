# frozen_string_literal: true

require 'spec_helper'

class DummyGoogleOauthClass
  include GoogleOauth

  attr_reader :requested_portal_url

  def params
    @params ||= {}
  end

  def set_requested_portal_url(url)
    @requested_portal_url = url
  end

  def set_params(params_hash)
    @params = params_hash
  end
end

RSpec.describe GoogleOauth, type: :module do
  let(:dummy_class) { DummyGoogleOauthClass.new }
  let(:account) { double('Account', ssl_enabled?: false, host: 'example.com') }

  describe '#construct_redirect_url' do
    it 'constructs OpenID redirect URL with HTTP protocol' do
      allow(account).to receive(:ssl_enabled?).and_return(false)

      result = dummy_class.construct_redirect_url(account, 'example.com', 'openid', '12345')

      expected_url = 'http://example.com/auth/open_id?openid_url=https://www.google.com/accounts/o8/site-xrds?hd=example.com'
      expect(result).to eq(expected_url)
    end

    it 'constructs OpenID redirect URL with HTTPS protocol when SSL enabled' do
      allow(account).to receive(:ssl_enabled?).and_return(true)

      result = dummy_class.construct_redirect_url(account, 'example.com', 'openid', '12345')

      expected_url = 'https://example.com/auth/open_id?openid_url=https://www.google.com/accounts/o8/site-xrds?hd=example.com'
      expect(result).to eq(expected_url)
    end

    it 'constructs OAuth redirect URL by calling portal_login_from_domain' do
      portal_url = 'http://example.com/sso/google_login?domain=example.com&uid=12345'
      allow(dummy_class).to receive(:portal_login_from_domain).with(account, 'example.com', 'http', '12345').and_return(portal_url)

      result = dummy_class.construct_redirect_url(account, 'example.com', 'oauth', '12345')

      expect(result).to eq(portal_url)
      expect(dummy_class).to have_received(:portal_login_from_domain).with(account, 'example.com', 'http', '12345')
    end

    it 'constructs import redirect URL with HTTP protocol' do
      allow(account).to receive(:ssl_enabled?).and_return(false)

      result = dummy_class.construct_redirect_url(account, 'example.com', 'import', '12345')

      expected_url = 'http://example.com/import/google'
      expect(result).to eq(expected_url)
    end

    it 'constructs import redirect URL with HTTPS protocol when SSL enabled' do
      allow(account).to receive(:ssl_enabled?).and_return(true)

      result = dummy_class.construct_redirect_url(account, 'example.com', 'import', '12345')

      expected_url = 'https://example.com/import/google'
      expect(result).to eq(expected_url)
    end
  end

  describe '#portal_login_from_domain' do
    it 'constructs portal login URL when state parameter is present' do
      dummy_class.set_params(state: 'some_state_value')
      dummy_class.set_requested_portal_url('portal.example.com')

      result = dummy_class.portal_login_from_domain(account, 'example.com', 'https', '12345')

      expected_url = 'https://portal.example.com/sso/google_login?domain=example.com&uid=12345&portal_url=portal.example.com'
      expect(result).to eq(expected_url)
    end

    it 'constructs standard login URL when state parameter is not present' do
      dummy_class.set_params({})

      result = dummy_class.portal_login_from_domain(account, 'example.com', 'https', '12345')

      expected_url = 'https://example.com/sso/google_login?domain=example.com&uid=12345'
      expect(result).to eq(expected_url)
    end

    it 'constructs standard login URL when state parameter is blank' do
      dummy_class.set_params(state: '')

      result = dummy_class.portal_login_from_domain(account, 'example.com', 'http', '67890')

      expected_url = 'http://example.com/sso/google_login?domain=example.com&uid=67890'
      expect(result).to eq(expected_url)
    end

    it 'handles different protocol and domain combinations correctly' do
      dummy_class.set_params(state: 'test_state')
      dummy_class.set_requested_portal_url('custom.portal.com')

      result = dummy_class.portal_login_from_domain(account, 'custom.com', 'http', 'abc123')

      expected_url = 'http://custom.portal.com/sso/google_login?domain=custom.com&uid=abc123&portal_url=custom.portal.com'
      expect(result).to eq(expected_url)
    end
  end
end
