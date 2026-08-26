# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator, type: :unit do
  let(:request) { double('Request', host: 'test.freshservice.com', uuid: 'test-request-uuid-1234') }
  let(:params) { { features: 'virtual_agent', redirect_url: 'https://example.com/callback' } }
  let(:generator) { described_class.new(request: request, params: params) }

  let(:freshchannel_response_body) { { 'install_url' => 'https://accounts.google.com/o/oauth2/auth?client_id=test' } }
  let(:freshchannel_response) { double('FreshchannelResponse', body: freshchannel_response_body) }
  let(:freshchannel_proxy) { double('FreshchannelProxy', call: freshchannel_response) }

  before do
    @account.make_current
    @agent.make_current
    allow(VirtualAgent::FreshchannelProxy).to receive(:new).and_return(freshchannel_proxy)
    allow(BaseRedis).to receive(:set_key_and_expiry)
  end

  describe 'CHANNEL_TYPE' do
    it 'equals GCHAT' do
      expect(described_class::CHANNEL_TYPE).to eq('GCHAT')
    end
  end

  describe '#initialize' do
    it 'stores account, request, params and consent_bypass' do
      inst = described_class.new(request: request, params: params, consent_bypass: true)
      expect(inst.instance_variable_get(:@account)).to eq(Account.current)
      expect(inst.instance_variable_get(:@request)).to eq(request)
      expect(inst.instance_variable_get(:@params)).to eq(params)
      expect(inst.instance_variable_get(:@consent_bypass)).to be true
    end

    it 'defaults consent_bypass to false' do
      expect(generator.instance_variable_get(:@consent_bypass)).to be false
    end
  end

  describe '#call' do
    it 'stores states in Redis and returns install_url' do
      expect(BaseRedis).to receive(:set_key_and_expiry).with(
        anything,
        anything,
        15.minutes.to_i
      )
      result = generator.call
      expect(result).to eq('https://accounts.google.com/o/oauth2/auth?client_id=test')
    end

    it 'returns nil when freshchannel response has no install_url' do
      allow(freshchannel_response).to receive(:body).and_return({})
      result = generator.call
      expect(result).to be_nil
    end
  end

  describe '#send(:store_states)' do
    it 'stores virtual_agent and upgrade_available in Redis' do
      expect(BaseRedis).to receive(:set_key_and_expiry) do |_key, json_value, expiry|
        parsed = JSON.parse(json_value)
        expect(parsed).to have_key('virtual_agent')
        expect(parsed).to have_key('upgrade_available')
        expect(expiry).to eq(15.minutes.to_i)
      end
      generator.send(:store_states)
    end

    context 'when features include virtual_agent' do
      let(:params) { { features: 'virtual_agent' } }

      it 'sets virtual_agent to true' do
        expect(BaseRedis).to receive(:set_key_and_expiry) do |_key, json_value, _expiry|
          parsed = JSON.parse(json_value)
          expect(parsed['virtual_agent']).to be true
        end
        generator.send(:store_states)
      end
    end

    context 'when features do not include virtual_agent' do
      let(:params) { { features: 'other_feature' } }

      it 'sets virtual_agent to false' do
        expect(BaseRedis).to receive(:set_key_and_expiry) do |_key, json_value, _expiry|
          parsed = JSON.parse(json_value)
          expect(parsed['virtual_agent']).to be false
        end
        generator.send(:store_states)
      end
    end

    context 'when app_upgrade is present' do
      let(:params) { { features: 'virtual_agent', app_upgrade: 'true' } }

      it 'sets upgrade_available to true' do
        expect(BaseRedis).to receive(:set_key_and_expiry) do |_key, json_value, _expiry|
          parsed = JSON.parse(json_value)
          expect(parsed['upgrade_available']).to be true
        end
        generator.send(:store_states)
      end
    end

    context 'when app_upgrade is absent' do
      let(:params) { { features: 'virtual_agent' } }

      it 'sets upgrade_available to false' do
        expect(BaseRedis).to receive(:set_key_and_expiry) do |_key, json_value, _expiry|
          parsed = JSON.parse(json_value)
          expect(parsed['upgrade_available']).to be false
        end
        generator.send(:store_states)
      end
    end
  end

  describe '#send(:get_install_url_from_freshchannel)' do
    it 'calls FreshchannelProxy with post, install_url params, and freshchannel handler' do
      expect(VirtualAgent::FreshchannelProxy).to receive(:new).with(
        hash_including(
          request_method: :post,
          url: "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token",
          handler_type: :freshchannel,
          params: { with: 'install_url' }
        )
      ).and_return(freshchannel_proxy)

      generator.send(:get_install_url_from_freshchannel)
    end
  end

  describe '#send(:installation_url)' do
    it 'returns the install_token endpoint' do
      result = generator.send(:installation_url)
      expect(result).to eq("#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token")
    end
  end

  describe '#send(:headers)' do
    it 'returns org_uid when organisation_from_cache is present' do
      org = double('Organisation', org_uid: 'org-uid-123')
      allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(org)
      result = generator.send(:headers)
      expect(result['ACCOUNT_ID']).to eq(@account.id)
      expect(result['AUTHORIZATION']).to eq(SERVICE_BOT_CONFIG[:gchat][:authorization])
      expect(result['Content-Type']).to eq('application/json')
      expect(result['ORGANISATION_ID']).to eq('org-uid-123')
      expect(result['RequestId']).to eq('test-request-uuid-1234')
    end

    it 'returns nil ORGANISATION_ID when organisation_from_cache is nil' do
      allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(nil)
      result = generator.send(:headers)
      expect(result['ORGANISATION_ID']).to be_nil
    end
  end

  describe '#send(:payload)' do
    it 'returns a hash with all required keys' do
      result = generator.send(:payload)
      expect(result['version']).to eq(::ServiceBot.gchat_install_version)
      expect(result['installer_email_id']).to eq(@agent.email)
      expect(result['provider_unique_id']).to eq(SERVICE_BOT_CONFIG[:gchat][:app_id])
      expect(result['channel_type']).to eq('GCHAT')
      expect(result['domain']).to eq(@account.full_domain)
      expect(result['account_name']).to eq(@account.name)
      expect(result['contact_email']).to eq(@agent.email)
      expect(result['redirect_url']).to eq('https://example.com/callback')
      expect(result).to have_key('pod')
      expect(result).to have_key('is_msp')
      expect(result).to have_key('is_admin')
      expect(result).to have_key('create_channel')
      expect(result).to have_key('cname')
    end
  end

  describe '#send(:redirect_url)' do
    context 'when params redirect_url is present' do
      let(:params) { { redirect_url: 'https://custom.example.com/callback' } }

      it 'returns the params redirect_url' do
        expect(generator.send(:redirect_url)).to eq('https://custom.example.com/callback')
      end
    end

    context 'when params redirect_url is blank' do
      let(:params) { { features: 'virtual_agent' } }

      it 'builds redirect_url from host and config' do
        allow(generator).to receive(:host).and_return('test.freshservice.com')
        result = generator.send(:redirect_url)
        expect(result).to eq("https://test.freshservice.com#{SERVICE_BOT_CONFIG[:gchat][:redirect_url]}")
      end
    end
  end

  describe '#send(:create_channel?)' do
    context 'when gchat_app is blank (not installed)' do
      it 'returns true' do
        internal_account = generator.instance_variable_get(:@account)
        allow(internal_account).to receive(:gchat_app).and_return(nil)
        expect(generator.send(:create_channel?)).to be true
      end
    end

    context 'when gchat_app is present (already installed)' do
      it 'returns false' do
        internal_account = generator.instance_variable_get(:@account)
        allow(internal_account).to receive(:gchat_app).and_return(double('InstalledApp'))
        expect(generator.send(:create_channel?)).to be false
      end
    end

    context 'when gchat_app raises an error' do
      it 'returns true and logs the error' do
        internal_account = generator.instance_variable_get(:@account)
        allow(internal_account).to receive(:gchat_app).and_raise(StandardError, 'db error')
        expect(Rails.logger).to receive(:error).with(/Error checking GChat app existence/).ordered
        allow(Rails.logger).to receive(:error)
        expect(generator.send(:create_channel?)).to be true
      end
    end

    context 'when gchat_app raises an error with backtrace' do
      it 'logs both the error message and the backtrace' do
        error = StandardError.new('connection lost')
        error.set_backtrace(['lib/gchat.rb:10:in `check`', 'lib/gchat.rb:5:in `call`'])
        internal_account = generator.instance_variable_get(:@account)
        allow(internal_account).to receive(:gchat_app).and_raise(error)
        expect(Rails.logger).to receive(:error).with(/Error checking GChat app existence/).ordered
        expect(Rails.logger).to receive(:error).with(%r{Backtrace: lib/gchat\.rb:10}).ordered
        result = generator.send(:create_channel?)
        expect(result).to be true
      end

      it 'skips backtrace log when backtrace is nil' do
        error = StandardError.new('no trace')
        allow(error).to receive(:backtrace).and_return(nil)
        internal_account = generator.instance_variable_get(:@account)
        allow(internal_account).to receive(:gchat_app).and_raise(error)
        expect(Rails.logger).to receive(:error).with(/Error checking GChat app existence/).once
        result = generator.send(:create_channel?)
        expect(result).to be true
      end

      it 'logs backtrace first line when backtrace is present' do
        error = StandardError.new('trace present')
        error.set_backtrace(['app/models/account.rb:5:in `gchat_app`'])
        internal_account = generator.instance_variable_get(:@account)
        allow(internal_account).to receive(:gchat_app).and_raise(error)
        allow(Rails.logger).to receive(:error)
        result = generator.send(:create_channel?)
        expect(result).to be true
        expect(Rails.logger).to have_received(:error).with(%r{Backtrace: app/models/account\.rb}).once
      end
    end
  end

  describe '#send(:pod)' do
    context 'in non-production environment' do
      it 'returns dev_pod value' do
        result = generator.send(:pod)
        expect(result).to be_present
      end
    end

    context 'in production environment' do
      it 'returns pod from pod_map config' do
        allow(Rails.env).to receive(:production?).and_return(true)
        stub_const('PodConfig', { 'CURRENT_POD' => 'us1' })
        allow(SERVICE_BOT_CONFIG[:freshchannel][:pod_map]).to receive(:[]).with('us1').and_return('us1-pod')
        expect(generator.send(:pod)).to eq('us1-pod')
      end
    end
  end

  describe '#send(:dev_pod)' do
    it 'returns share_pod_name or base_domain fallback' do
      result = generator.send(:dev_pod)
      expect(result).to be_present
    end
  end

  describe '#send(:host)' do
    context 'in non-development environment' do
      before { allow(Rails.env).to receive(:development?).and_return(false) }

      it 'returns request host' do
        expect(generator.send(:host)).to eq('test.freshservice.com')
      end
    end

    context 'in development environment' do
      before { allow(Rails.env).to receive(:development?).and_return(true) }

      it 'returns ngrok_host' do
        allow(generator).to receive(:ngrok_host).and_return('abc123.ngrok.io')
        expect(generator.send(:host)).to eq('abc123.ngrok.io')
      end
    end
  end

  describe '#send(:consent_required?)' do
    context 'when consent_bypass is false' do
      it 'delegates to User.current.privilege?(:admin_tasks)' do
        allow(@agent).to receive(:privilege?).with(:admin_tasks).and_return(true)
        expect(generator.send(:consent_required?)).to be true
      end
    end

    context 'when consent_bypass is true' do
      let(:generator) { described_class.new(request: request, params: params, consent_bypass: true) }

      it 'returns false' do
        expect(generator.send(:consent_required?)).to be false
      end
    end
  end

  describe '#send(:portal)' do
    it 'returns the main portal of the account' do
      expect(generator.send(:portal)).to eq(@account.main_portal)
    end

    it 'memoizes the result' do
      first = generator.send(:portal)
      second = generator.send(:portal)
      expect(first).to equal(second)
    end
  end
end
