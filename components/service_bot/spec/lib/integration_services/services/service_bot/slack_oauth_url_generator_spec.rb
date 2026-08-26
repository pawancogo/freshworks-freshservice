# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator do
  def new_slack_oauth_url_generator
    request = double('Request', uuid: '1234', host: 'test.host')
    @_new_slack_oauth_url_generator ||= IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator.new(
      request: request,
      params: {}
    )
  end
  describe '#scope' do
    it 'has app_mentions:read scope' do
      expect(new_slack_oauth_url_generator.send(:scope).include?('app_mentions:read')).to be true
    end

    it 'should have files:write scope' do
      expect(new_slack_oauth_url_generator.send(:scope).include?('files:write')).to be true
    end

    context 'when mee_slack_reactions_write_version is enabled' do
      it 'has reactions:write scope' do
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
        expect(new_slack_oauth_url_generator.send(:scope).include?('reactions:write')).to be true
      end
    end

    context 'when mee_slack_reactions_write_version is not enabled' do
      it 'reactions:write scope is not present' do
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
        expect(new_slack_oauth_url_generator.send(:scope).include?('reactions:write')).to be false
      end
    end

    context 'when redis key is not present' do
      it 'has stable version scope' do
        expect(new_slack_oauth_url_generator.send(:scope).include?('channels:history,groups:history')).to be false
      end
    end

    context 'when only multi modal support is enabled' do
      it 'has files:read scope' do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        expect(new_slack_oauth_url_generator.send(:scope).include?('files:read')).to be true
      end
    end

    context 'when both multi modal support and slack reactions write is enabled' do
      it 'has files:read and reactions:write scope' do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
        expect(new_slack_oauth_url_generator.send(:scope).include?('files:read')).to be true
        expect(new_slack_oauth_url_generator.send(:scope).include?('reactions:write')).to be true
      end
    end
  end

  describe '#store_states (private)' do
    before do
      @account.make_current
      @agent.make_current
      allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return('token')
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    let(:expected_key) { ::ServiceBot::Slack::InstallationConfigs.states_key }

    context 'when features include virtual_agent and collaborate' do
      it 'stores both feature flags as true with correct key and expiry' do
        request = double('Request', uuid: '1234', host: 'test.host')
        generator = described_class.new(
          request: request,
          params: { features: 'virtual_agent,collaborate' }
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: true, collaborate: true, chat_ai_agent: false, upgrade_available: false }.to_json,
          15.minutes.to_i
        )
      end
    end

    context 'when features is nil' do
      it 'stores all feature flags as false' do
        request = double('Request', uuid: '1234', host: 'test.host')
        generator = described_class.new(
          request: request,
          params: {}
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: false, collaborate: false, chat_ai_agent: false, upgrade_available: false }.to_json,
          15.minutes.to_i
        )
      end
    end

    context 'when app_upgrade is present' do
      it 'stores upgrade_available as true' do
        request = double('Request', uuid: '1234', host: 'test.host')
        generator = described_class.new(
          request: request,
          params: { features: 'virtual_agent', app_upgrade: 'true' }
        )
        generator.call

        expect(BaseRedis).to have_received(:set_key_and_expiry).with(
          expected_key,
          { virtual_agent: true, collaborate: false, chat_ai_agent: false, upgrade_available: true }.to_json,
          15.minutes.to_i
        )
      end
    end
  end

  describe '#scope (private)' do
    it 'uses ::ServiceBot.slack_install_version to build the config key' do
      request = double('Request', uuid: '1234', host: 'test.host')
      generator = described_class.new(request: request, params: {})
      version = ::ServiceBot.slack_install_version
      expected_scope = SERVICE_BOT_CONFIG[:slack][:"scope_v#{version}"]
      expect(generator.send(:scope)).to eq(expected_scope)
    end
  end

  describe '#call' do
    # new gallery v2 test cases
    context 'redirect url for freshid v2 gallery v2' do
      before do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
        allow_any_instance_of(Account).to receive(:virtual_agent_enabled?).and_return(:false)
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return('some random token')
        allow_any_instance_of(User).to receive(:privilege?).and_return(:true)
        @portal = @account.main_portal
        @agent.make_current
      end

      it 'redirect url for slack oauth' do
        expect(new_slack_oauth_url_generator.send(:call).include?('state=some random token')).to be true
      end

      it 'redirect url for slack oauth' do
        request = double('Request', uuid: '1234', host: 'test.host')
        slack_oauth_url_generator = IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator.new(
          request: request,
          params: { features: 'virtual_agent,collaboration' }
        )
        expect(slack_oauth_url_generator.send(:call).include?('state=some random token')).to be true
      end

      it 'redirect url for slack oauth with dev host' do
        allow_any_instance_of(Rails.env.class).to receive(:development?).and_return(true)
        expect(new_slack_oauth_url_generator.send(:call).include?('state=some random token')).to be true
      end
    end

    context 'redirect url when consent bypass is sent in the params' do
      it 'should send is_admin false to state token generator if consent bypass is true' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(:true)
        @agent.make_current
        request = double('Request', uuid: '1234', host: 'test.host')
        slack_oauth_url_generator = IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator.new(
          request: request,
          params: {},
          consent_bypass: true
        )
        expect(slack_oauth_url_generator.send(:consent_required?)).to be_falsey
      end
    end
  end
end
