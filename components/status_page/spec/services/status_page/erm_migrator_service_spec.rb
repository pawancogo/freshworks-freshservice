# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::ErmMigratorService, type: :serviceobject do
  include WorkspacesHelper

  let(:generate_payload) do
    {
      flag: 'valid_flag',
      args: generate_args
    }
  end

  let(:generate_args) do
    key_value_pairs = {}
    5.times do
      key = Faker::Lorem.word
      value = Faker::Lorem.word
      key_value_pairs[key] = value
    end
    key_value_pairs
  end

  describe '#call' do
    context 'when status_page_account_config is nil' do
      it 'returns true without calling ProxyService' do
        expect_any_instance_of(StatusPage::ProxyService).not_to receive(:perform)
        result = described_class.new(payload: generate_payload).call
        expect(result).to be true
      end
    end

    context 'when status_page_account_config exists' do
      let(:primary_workspace) { Workspace.primary_workspace }
      let(:success_response) do
        instance_double(HTTParty::Response, body: { success: true }.to_json)
      end

      let(:failure_response) do
        instance_double(HTTParty::Response, body: { success: false, error: 'Migration failed' }.to_json)
      end

      before do
        primary_workspace.make_current
        save_status_page_config
      end

      it 'calls ProxyService with the correct arguments' do
        expected_payload = generate_payload
        expected_url = StatusPage::Constants::ENDPOINTS[:erm_migrate] % { account_id: StatusPage.account_config&.config[:account_id] }
        proxy_instance = instance_double(StatusPage::ProxyService, perform: success_response)
        expect(StatusPage::ProxyService).to receive(:new).with(expected_payload, expected_url, :PUT).and_return(proxy_instance)
        described_class.new(payload: expected_payload).call
      end

      it 'returns true when response indicates success' do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(success_response)
        result = described_class.new(payload: generate_payload).call
        expect(result).to be true
      end

      it 'returns false when response indicates failure' do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(failure_response)
        result = described_class.new(payload: generate_payload).call
        expect(result).to be false
      end

      context 'when response has unexpected structure' do
        let(:unexpected_response) do
          instance_double(HTTParty::Response, body: { data: 'something' }.to_json)
        end

        it 'returns false when success key is missing' do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(unexpected_response)
          result = described_class.new(payload: generate_payload).call
          expect(result).to be false
        end
      end

      context 'when response body is malformed' do
        let(:malformed_response) do
          instance_double(HTTParty::Response, body: 'invalid json')
        end

        it 'returns false when JSON parsing fails' do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(malformed_response)
          result = described_class.new(payload: generate_payload).call
          expect(result).to be false
        end
      end

      context 'when response body is nil' do
        let(:nil_body_response) do
          instance_double(HTTParty::Response, body: nil)
        end

        it 'returns false when response body is nil' do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(nil_body_response)
          result = described_class.new(payload: generate_payload).call
          expect(result).to be false
        end
      end
    end
  end
end
