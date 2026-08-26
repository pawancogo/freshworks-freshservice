# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::ConvSummary do

  let(:account) { instance_double(Account, id: 123, full_domain: 'example.com') }
  let(:user) { instance_double(User, id: 456, name: 'Test User') }
  let(:params) { { 'conversation_id' => 'b075179c-c9cb-4e24-9c9a-3ef432279aa9' } }
  let(:expected_payload) do
    {
      context: {
        account_domain: account.full_domain,
        user_name: user.name,
        user_id: user.id,
        context_type: 'prefilled_incident_summary',
        conversation_id: params['conversation_id'],
        internal: true
      }
    }
  end
  let(:expected_url) { 'https://system42-serv.staging.freddyproject.com/api/v1/va/conversation/summary' }

  subject { described_class.new(params: params) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
  end

  describe '#call' do
    it 'sends a request via VirtualAgent::FreddyProxy with correct parameters' do
      proxy_instance = instance_double(Freddy::AiClient, call: true)

      expect(Freddy::AiClient).to receive(:new).with(
        url: expected_url,
        payload: expected_payload,
      ).and_return(proxy_instance)

      expect(proxy_instance).to receive(:call)
      subject.call
    end
  end
end
