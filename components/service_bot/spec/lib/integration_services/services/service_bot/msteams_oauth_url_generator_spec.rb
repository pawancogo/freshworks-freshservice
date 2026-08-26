# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator do
  def msteams_oauth_url_generator
    request = double('Request', uuid: '1234', host: 'test.host')
    @_msteams_oauth_url_generator ||= IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator.new(
      request: request,
      params: {redirect_url: 'https://example.com'}
    )
  end

  describe '#call' do
    before do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
      allow_any_instance_of(Account).to receive(:virtual_agent_enabled?).and_return(:false)
      allow_any_instance_of(Rails.env.class).to receive(:development?).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return('some random token')
      @portal = @account.main_portal
      @account.make_current
      User.first.make_current
    end

    it 'redirect url should include state' do
      expect(msteams_oauth_url_generator.send(:call).include?('state=some random token')).to be true
    end

    it 'redirect url should include client_id' do
      expect(msteams_oauth_url_generator.send(:call).include?("client_id=#{SERVICE_BOT_CONFIG['msteams']['client_id']}")).to be true
    end

    it 'redirect url should include scope' do
      expect(msteams_oauth_url_generator.send(:call).include?('scope=https://graph.microsoft.com/.default offline_access')).to be true
    end

    it 'redirect url should include redirect uri' do
      expect(msteams_oauth_url_generator.send(:call).include?("redirect_uri=https://api.freshchannel.freshpo.com/api/v2/webhook/msteams/oauth/#{SERVICE_BOT_CONFIG['msteams']['app_id']}")).to be true
    end

    it 'without redirect url should not include redirect_url query params' do
      request = double('Request', uuid: '1234', host: 'test.host')
      oauth_url_generator = IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator.new(
        request: request,
        params: {redirect_url: nil}
      )
      expect(oauth_url_generator.send(:call).include?("?redirect_url=")).to be false
    end

    it 'stores states when msteams unified entry is enabled' do
      allow_any_instance_of(Account).to receive(:msteams_v2?).and_return(true)
      allow(BaseRedis).to receive(:set_key_and_expiry)
      allow_any_instance_of(Rails.env.class).to receive(:development?).and_return(false)
      IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator.new(
        request: double('Request', uuid: '1234', host: 'test.host'),
        params: {redirect_url: 'https://example.com'}
      ).call
      expect(BaseRedis).to have_received(:set_key_and_expiry)
    end
  end

  describe '#store_states (private)' do
    before do
      @account.make_current
      User.first.make_current
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return('token')
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    let(:expected_key) { ::ServiceBot::Msteams::InstallationConfigs.states_key }

    context 'when features include virtual_agent and collaborate' do
      it 'stores both feature flags as true with correct key and expiry' do
        generator = described_class.new(
          request: double('Request', uuid: '1234', host: 'test.host'),
          params: { redirect_url: 'https://example.com', features: 'virtual_agent,collaborate' }
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: true, collaborate: true, chat_ai_agent: false, app_upgrade: false }.to_json,
          15.minutes.to_i
        )
      end
    end

    context 'when features include only virtual_agent' do
      it 'stores virtual_agent as true and collaborate as false' do
        generator = described_class.new(
          request: double('Request', uuid: '1234', host: 'test.host'),
          params: { redirect_url: 'https://example.com', features: 'virtual_agent' }
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: true, collaborate: false, chat_ai_agent: false, app_upgrade: false }.to_json,
          15.minutes.to_i
        )
      end
    end

    context 'when features is nil' do
      it 'stores all feature flags as false' do
        generator = described_class.new(
          request: double('Request', uuid: '1234', host: 'test.host'),
          params: { redirect_url: 'https://example.com' }
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: false, collaborate: false, chat_ai_agent: false, app_upgrade: false }.to_json,
          15.minutes.to_i
        )
      end
    end

    context 'when app_upgrade is present' do
      it 'stores app_upgrade as true' do
        generator = described_class.new(
          request: double('Request', uuid: '1234', host: 'test.host'),
          params: { redirect_url: 'https://example.com', features: 'collaborate', app_upgrade: 'true' }
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: false, collaborate: true, chat_ai_agent: false, app_upgrade: true }.to_json,
          15.minutes.to_i
        )
      end
    end
  end
end
