# frozen_string_literal: true
require 'spec_helper'

RSpec.describe OmniAuth::Strategies::Office365 do
  setup :activate_authlogic

  before do
    OmniAuth.config.test_mode = true
  end

  after do
    OmniAuth.config.test_mode = false
  end

  describe '#office365 authorization' do
    let(:fresh_strategy) { Class.new(OmniAuth::Strategies::Office365) }
    subject { fresh_strategy }

    it 'office365 strategy initialized with symbolized client_options' do
      instance = subject.new('abc', 'def', client_options: {
        'authorize_url' => 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
        'site' => 'https://login.microsoftonline.com',
        'token_url' => 'https://login.microsoftonline.com/common/oauth2/v2.0/token'
      })
      expect(instance.client.options[:authorize_url]).to eq('https://login.microsoftonline.com/common/oauth2/v2.0/authorize')
      expect(instance.client.options[:token_url]).to eq('https://login.microsoftonline.com/common/oauth2/v2.0/token')
    end
  end

  describe '#authorize_params' do
    let(:request) { double('Request', params: { 'state' => 'test_state' }) }
    let(:app) { ->(_env) { [200, {}, ['Hello.']] } }
    let(:strategy) { OmniAuth::Strategies::Office365.new(app, 'client_id', 'client_secret') }

    before do
      allow(strategy).to receive(:request).and_return(request)
    end

    subject { strategy.authorize_params }

    it 'includes the correct default scope' do
      expect(subject[:scope]).to eq("openid email profile offline_access Calendars.ReadWrite Calendars.ReadWrite.Shared User.Read")
      expect(subject[:state]).to eq('test_state')
    end
  end

  describe '#raw_info' do
    let(:access_token) { instance_double('OAuth2::AccessToken') }
    let(:app) { ->(_env) { [200, {}, ['Hello.']] } }
    let(:strategy) { OmniAuth::Strategies::Office365.new(app, 'client_id', 'client_secret') }
    let(:raw_info_response) { { 'Id' => '12345', 'EmailAddress' => 'kbos@freshdesk365onmicrosoft.com', 'DisplayName' => 'Jon Snow' } }

    before do
      allow(strategy).to receive(:access_token).and_return(access_token)
      allow(access_token).to receive(:get).with('https://graph.microsoft.com/v1.0/me').and_return(double(parsed: raw_info_response))
    end

    it 'fetches and returns raw info' do
      expect(strategy.raw_info).to eq(raw_info_response)
      expect(strategy.uid).to eq('12345')
      info = strategy.info
      expect(info[:email]).to eq('kbos@freshdesk365onmicrosoft.com')
      expect(info[:display_name]).to eq('Jon Snow')
      extra = strategy.extra
      expect(extra['raw_info']).to eq(raw_info_response)
    end
  end
end
