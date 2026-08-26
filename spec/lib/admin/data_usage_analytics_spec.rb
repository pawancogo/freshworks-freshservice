# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::DataUsageAnalytics, type: :unit do
  let(:user) do
    instance_double(
      'User',
      first_name:       'support',
      last_name:        'test',
      email:            'support@example.com',
      time_zone:        'Chennai',
      account_id:       1,
      id:               42,
      time_format:      0,
      language:         'en',
      theme_preference: 'light'
    )
  end

  subject(:analytics) { described_class.new(user: user) }

  let(:client_secret) { 'test-secret' }
  let(:base_url)      { 'http://fv.example.com' }
  let(:client_name)   { 'fw_platforms' }

  # Fixed epoch pair for stubbed token_payload — avoids nondeterminism from two Time.now calls.
  let(:token_payload_iat) { Time.utc(2030, 1, 1, 0, 0, 0).to_i }
  let(:token_payload_exp) { token_payload_iat + 60 }

  describe '#initialize' do
    it 'defaults to User.current when no user is provided' do
      stub_const('User', double('User', current: user))
      default_analytics = described_class.new
      expect(default_analytics.instance_variable_get(:@user)).to eq(user)
    end

    it 'uses the provided user when given' do
      expect(analytics.instance_variable_get(:@user)).to eq(user)
    end
  end

  before do
    stub_const('Admin::DataUsageAnalytics::CONTRACT_VERSION', 1)
    stub_const('Admin::DataUsageAnalytics::CONTRACT_SURFACE', 'admin_data_usage')
    stub_const('FRESHVISUALS_CONFIG', {
      'base_url'                    => base_url,
      'app_data_usage_client_name'  => client_name,
      'app_data_usage_client_secret' => client_secret
    })

    allow(analytics).to receive(:token_payload).with(user).and_return({
      'firstName'        => user.first_name,
      'email'            => user.email,
      'tenantId'         => user.account_id,
      'userId'           => user.id,
      'exp'              => token_payload_exp,
      'iat'              => token_payload_iat
    })

    allow(analytics).to receive(:classic_ui_enabled?).and_return(false)
  end

  describe '#iframe_url' do
    it 'includes the Freshvisuals base URL' do
      expect(analytics.iframe_url).to start_with("#{base_url}/?")
    end

    it 'includes auth param with JWT token' do
      expect(analytics.iframe_url).to include('auth=')
    end

    it 'includes appName from app_data_usage_client_name config' do
      expect(analytics.iframe_url).to include("appName=#{client_name}")
    end

    it 'includes the admin-data-usage route' do
      expect(analytics.iframe_url).to include('route=admin-data-usage')
    end

    it 'includes mode param' do
      expect(analytics.iframe_url).to match(/mode=(classic|dew)/)
    end

    it 'includes theme param from user preference' do
      expect(analytics.iframe_url).to include("theme=#{user.theme_preference}")
    end

    it 'uses classic mode when classic_ui_enabled? is true' do
      allow(analytics).to receive(:classic_ui_enabled?).and_return(true)
      expect(analytics.iframe_url).to include('mode=classic')
    end

    it 'uses dew mode when classic_ui_enabled? is false' do
      allow(analytics).to receive(:classic_ui_enabled?).and_return(false)
      expect(analytics.iframe_url).to include('mode=dew')
    end
  end

  describe '#expires_at' do
    it 'returns an ISO8601 timestamp' do
      expect(analytics.expires_at).to match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\z/)
    end

    it 'reflects the exp claim from the JWT' do
      fixed_time = Time.utc(2030, 1, 1, 0, 0, 0)
      allow(analytics).to receive(:token_payload).with(user).and_return({
        'exp' => fixed_time.to_i,
        'iat' => fixed_time.to_i - 60
      })
      expect(analytics.expires_at).to eq('2030-01-01T00:00:00Z')
    end
  end

  describe 'JWT claims' do
    let(:payload) do
      JWT.decode(analytics.send(:jwt_token), client_secret, true, algorithms: ['HS256']).first
    end

    it 'includes all required claims' do
      expect(payload).to include(
        'surface' => 'admin_data_usage',
        'contract_version' => 1,
        'productName' => 'Freshservice',
        'roles' => '{"global":"View"}'
      )
    end

    it 'is signed with the client_secret using HS256' do
      expect do
        JWT.decode(analytics.send(:jwt_token), 'wrong-secret', true, algorithms: ['HS256'])
      end.to raise_error(JWT::VerificationError)
    end
  end

  describe 'memoization' do
    it 'builds jwt_token only once' do
      expect(JWT).to receive(:encode).once.and_call_original
      analytics.send(:jwt_token)
      analytics.send(:jwt_token)
    end
  end
end
