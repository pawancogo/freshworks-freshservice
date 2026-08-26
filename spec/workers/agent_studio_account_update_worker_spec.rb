# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AgentStudioAccountUpdateWorker, type: :worker do
  subject(:worker) { described_class.new }
  let(:organisation) do
    Organisation.create!(
      org_uid: 'org-123',
      domain: 'example.com',
      name: 'Test Organisation'
    )
  end
  let(:args) { {} }
  let(:account_id) { @account.id }
  let(:expected_url) do
    "#{SERVICE_BOT_CONFIG.dig(:ai_agent_studio, :host)}#{SERVICE_BOT_CONFIG.dig(:ai_agent_studio, :account_uri)}?product=#{described_class::PRODUCT}&product_account_id=#{account_id}"
  end
  let(:jwt_token) { 'mock.jwt.token' }
  let(:success_response_body) { { success: true, account_id: account_id }.to_json }
  let(:success_response) { instance_double('RestClient::Response', body: success_response_body, code: 200) }
  let(:freshid_data_mock) { { product_id: 'freshid-product-123' } }

  before do
    @account.id = 1
    @account.organisation = organisation
    @account.save!
    @account.make_current
    allow(worker).to receive(:generate_jwt_token).and_return(jwt_token)
    allow(Freshid::V2::Models::Account).to receive(:find_by_product_account_id).and_return(freshid_data_mock)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#perform' do
    context 'when API call is successful' do
      before do
        allow(RestClient::Request).to receive(:execute).and_return(success_response)
      end

      it 'makes a PUT request to the AI Agent Studio API with correct parameters' do
        expect(RestClient::Request).to receive(:execute).with(
          hash_including(
            method: :put,
            url: expected_url,
            timeout: described_class::API_TIMEOUT
          )
        )
        worker.perform(args)
      end

      it 'sends the correct payload structure' do
        expect(RestClient::Request).to receive(:execute) do |args|
          payload = JSON.parse(args[:payload])
          expect(payload['account_domain']).to eq(@account.full_domain)
          expect(payload['account_name']).to eq(@account.name)
          expect(payload['account_admin_email']).to eq('sample@freshservice.com')
          expect(payload['sku_type']).to eq(@account.mode.upcase)
          expect(payload['org_id']).to eq('org-123')
          expect(payload['org_domain']).to eq('example.com')
          expect(payload['bot_features']).to eq([{ 'ai_agent' => { 'state' => 'enabled' } }])
          expect(payload['widget_properties']['host']).to eq('example.com')
          success_response
        end
        worker.perform(args)
      end

      it 'sends the correct headers' do
        expect(RestClient::Request).to receive(:execute).with(
          hash_including(
            headers: {
              'Authorization' => "Bearer #{jwt_token}",
              'x-fwi-tenant-account-id' => account_id.to_s,
              'x-fwi-tenant-id' => described_class::PRODUCT,
              'Content-Type' => 'application/json'
            }
          )
        )
        worker.perform(args)
      end
    end

    context 'when RestClient raises ExceptionWithResponse' do
      let(:error_response_body) { { error: 'Bad Request', message: 'Invalid data' }.to_json }
      let(:error_response) { instance_double('RestClient::Response', body: error_response_body, code: 400) }
      let(:exception) { RestClient::ExceptionWithResponse.new(error_response) }

      before do
        allow(RestClient::Request).to receive(:execute).and_raise(exception)
      end

      it 'logs the error with response details' do
        expect(Rails.logger).to receive(:info).with(/AI Agent Studio Account Update Failed/)
        expect { worker.perform(args) }.to raise_error(RestClient::ExceptionWithResponse)
      end

      it 'logs error when response is nil' do
        exception_without_response = RestClient::ExceptionWithResponse.new
        allow(RestClient::Request).to receive(:execute).and_raise(exception_without_response)
        expect(Rails.logger).to receive(:info).with(/AI Agent Studio Account Update Failed/)
        expect { worker.perform(args) }.to raise_error(RestClient::ExceptionWithResponse)
      end

      it 'notifies NewRelic and re-raises the exception' do
        expect { worker.perform(args) }.to raise_error(RestClient::ExceptionWithResponse)
      end
    end

    context 'when RestClient raises a generic exception' do
      let(:exception) { StandardError.new('Connection timeout') }

      before do
        allow(RestClient::Request).to receive(:execute).and_raise(exception)
      end

      it 'notifies NewRelic and re-raises the exception' do
        expect { worker.perform(args) }.to raise_error(StandardError, 'Connection timeout')
      end
    end

    context 'when account mode is lowercase' do
      before do
        allow(@account).to receive(:mode).and_return('production')
        allow(RestClient::Request).to receive(:execute).and_return(success_response)
      end

      it 'converts mode to uppercase in the payload' do
        expect(RestClient::Request).to receive(:execute).with(
          hash_including(
            payload: include('"sku_type":"PRODUCTION"')
          )
        )
        worker.perform(args)
      end
    end
  end

  describe '#build_payload' do
    before do
      worker.instance_variable_set(:@account, @account)
      worker.instance_variable_set(:@account_id, @account.id)
    end

    it 'returns a hash with all required fields' do
      payload = worker.send(:build_payload)
      expect(payload).to include(
        account_domain: @account.full_domain,
        account_name: @account.name,
        account_admin_email: 'sample@freshservice.com',
        sku_type: @account.mode.upcase,
        org_id: 'org-123',
        org_domain: 'example.com'
      )
    end

    it 'includes bot_features with ai_agent enabled' do
      payload = worker.send(:build_payload)
      expect(payload[:bot_features]).to eq([{ ai_agent: { state: 'enabled' } }])
    end

    it 'uses organisation domain for widget host' do
      payload = worker.send(:build_payload)
      expect(payload[:widget_properties][:host]).to eq(organisation.domain)
    end
  end

  describe '#jwt_payload' do
    before do
      worker.instance_variable_set(:@account, @account)
      worker.instance_variable_set(:@account_id, @account.id)
    end

    it 'returns a hash with expected JWT claims' do
      freeze_time = Time.now.to_i
      allow(worker).to receive(:current_time).and_return(freeze_time)

      payload = worker.send(:jwt_payload)

      expect(payload[:iss]).to eq(described_class::PRODUCT)
      expect(payload[:iat]).to eq(freeze_time)
      expect(payload[:exp]).to eq(freeze_time + described_class::JWT_EXPIRY_TIME.to_i)
      expect(payload[:privileges]).to eq('0')
      expect(payload[:product]).to eq(described_class::PRODUCT)
      expect(payload[:account_id]).to eq(@account.id.to_s)
      expect(payload[:user_id]).to eq('0')
      expect(payload[:additional_info]).to be_nil
      expect(payload[:type]).to eq('user')
      expect(payload[:username]).to eq('System')
    end
  end

  describe 'sidekiq configuration' do
    it 'uses the correct queue' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:ai_agent_studio_account_update)
    end

    it 'has retry set to 1' do
      expect(described_class.sidekiq_options_hash['retry']).to eq(1)
    end
  end
end
