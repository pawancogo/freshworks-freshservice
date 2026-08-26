# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Freddy::Portal::Advice, type: :unit do
  let(:account) { instance_double('Account') }
  let(:user) { instance_double('User') }
  let(:portal) { instance_double('Portal') }
  let(:input_params) do
    {
      message: [{ content: { markdown_text: 'Check VPN issue' } }],
      channel_type: 'support_portal',
      request_id: 'req-123'
    }
  end
  let(:input_payload) { { custom_key: 'custom_value' } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(::Portal).to receive(:current).and_return(portal)
    allow(User).to receive(:current).and_return(user)
    allow(account).to receive(:id).and_return(1)
    allow(account).to receive(:full_domain).and_return('demo.freshservice.com')
    allow(account).to receive(:main_portal_from_cache).and_return(portal)
    allow(portal).to receive(:id).and_return(42)
    allow(portal).to receive(:va_testing_config).and_return({})

    allow(user).to receive(:email).and_return('agent@example.com')
    allow(user).to receive(:id).and_return(99)
    allow(user).to receive(:time_zone).and_return('Asia/Kolkata')
    allow(user).to receive(:custom_field).and_return({})
    allow(user).to receive(:first_name).and_return(nil)
    allow(user).to receive(:last_name).and_return(nil)
    allow(user).to receive(:phone).and_return(nil)
    allow(user).to receive(:mobile).and_return(nil)
    allow(user).to receive(:job_title).and_return(nil)
    allow(user).to receive(:twitter_id).and_return(nil)
    allow(user).to receive(:description).and_return(nil)

    allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).and_return(:en)

    stub_const('SERVICE_BOT_CONFIG', { ngrok_host: 'abcd.ngrok.io' })
    stub_const('AppConfig', { app_name: 'freshservice' })
    stub_const('MlServiceConfig', {
      freddy_advice: {
        base_path: 'https://freddy.fake.com',
        advice_path_v2: '/v2/advice',
        secret: 'test-secret-key'
      }
    })
  end

  describe '#call' do
    context 'when query_text is blank' do
      it 'returns nil' do
        service = described_class.new(params: {})
        expect(service.call).to be_nil
      end
    end

    context 'when query_text is present' do
      it 'calls FreddyProxy with correct arguments and returns response' do
        proxy_instance = instance_double('VirtualAgent::FreddyProxy')
        expect(VirtualAgent::FreddyProxy).to receive(:new)
          .with(
            request_method: :post,
            url: 'https://freddy.fake.com/v2/advice',
            headers: hash_including(
              'authorization' => /^Bearer /,
              'account-id' => 1
            ),
            body: kind_of(String),
            handler_type: :freddy
          )
          .and_return(proxy_instance)

        expect(proxy_instance).to receive(:call).and_return('success')

        service = described_class.new(params: input_params, payload: input_payload)
        expect(service.call).to eq('success')
      end
    end
  end

  describe '#payload merging' do
    it 'merges default and input payloads' do
      service = described_class.new(params: input_params, payload: { custom_key: 'value' })
      merged_payload = JSON.parse(service.send(:payload))
      expect(merged_payload['custom_key']).to eq('value')
      expect(merged_payload['account_domain']).to eq('demo.freshservice.com')
    end
  end

  describe '#user_timezone' do
    it 'returns correct timezone offset' do
      service = described_class.new(params: input_params)
      expect(service.send(:user_timezone)).to match(/^(\+|\-)\d{2}:\d{2}$/)
    end
  end
end
