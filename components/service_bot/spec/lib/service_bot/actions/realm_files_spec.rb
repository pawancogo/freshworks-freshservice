# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Actions::RealmFiles do
  let(:file_id) { '12345' }
  let(:channel_type) { 'slack' }
  let(:workspace_id) { 123 }
  let(:params) do
    {
      realm_file_id: file_id,
      channel_type: channel_type,
      realm_workspace_id: workspace_id
    }
  end

  let(:instance) { described_class.new(params) }

  before do
    @agent.make_current
  end

  describe '#active_attachment_url' do
    context 'when http_call is successful and has a URL' do
      let(:response_body) do
        { data: { item: { url: 'https://example.com/attachment.png' } } }
      end

      before do
        allow(instance).to receive(:http_call).and_return(double(success?: true, body: response_body))
      end

      it 'returns the URL from the response' do
        expect(instance.active_attachment_url).to eq('https://example.com/attachment.png')
      end
    end

    context 'when http_call is successful but response has no URL' do
      let(:response_body) do
        { data: { item: {} } }
      end

      before do
        allow(instance).to receive(:http_call).and_return(double(success?: true, body: response_body))
      end

      it 'returns an empty string' do
        expect(instance.active_attachment_url).to eq('')
      end
    end

    it 'makes the real http_call' do
      result = instance.active_attachment_url
      expect(result).to be_a(String)
    end

    context 'when http_call is not successful' do
      before do
        allow(instance).to receive(:http_call).and_return(double(success?: false))
      end

      it 'returns an empty string' do
        expect(instance.active_attachment_url).to eq('')
      end
    end
  end

  describe '#query_params' do
    it 'returns the expected query params' do
      expect(instance.send(:query_params)).to eq({
        realm: channel_type,
        realm_workspace_id: workspace_id
      })
    end
  end

  describe '#url' do
    it 'constructs the correct URL' do
      expected_url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/realm-files/#{file_id}"
      expect(instance.send(:url)).to eq(expected_url)
    end
  end

  describe '#jwt_payload' do
    it 'returns a hash with correct keys' do
      payload = instance.send(:jwt_payload)
      expect(payload).to include(
        product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
        product_account_id: account.id,
        is_server: true
      )
      expect(payload[:exp]).to be_within(5).of(ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i)
    end
  end
end
