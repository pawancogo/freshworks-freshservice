# frozen_string_literal: true

require_relative '../../spec_helper'

describe Workato::Client, type: :unit do
  let_it_be(:client) { described_class.new }

  before do
    @account.add_feature :connector_apps
    @account.reload
    @account.clear_account_features_cache
  end

  describe '#trigger_endpoint' do
    it 'should construct proper parameters and process request for triggering endpoint' do
      options = { endpoint: 'test_endpoint', secret: 'test_secret' }
      expected_params = {
        id: client.instance_variable_get(:@external_id),
        endpoint_name: 'test_endpoint',
        secret: 'test_secret'
      }

      allow(client).to receive(:construct_params_for_http).with(:trigger_endpoint, expected_params).and_return({ test: 'params' })
      allow(client).to receive(:process_request).with({ test: 'params' }).and_return({ result: 'success' })

      result = client.trigger_endpoint(options)

      expect(client).to have_received(:construct_params_for_http).with(:trigger_endpoint, expected_params)
      expect(client).to have_received(:process_request).with({ test: 'params' })
      expect(result).to eq('success')
    end

    it 'should return nil when process_request returns nil' do
      options = { endpoint: 'test_endpoint', secret: 'test_secret' }
      allow(client).to receive(:construct_params_for_http).and_return({ test: 'params' })
      allow(client).to receive(:process_request).and_return(nil)

      result = client.trigger_endpoint(options)

      expect(result).to be_nil
    end

    it 'should return result from response data when available' do
      options = { endpoint: 'test_endpoint', secret: 'test_secret' }
      response_data = { result: { data: 'endpoint_triggered' } }
      allow(client).to receive(:construct_params_for_http).and_return({ test: 'params' })
      allow(client).to receive(:process_request).and_return(response_data)

      result = client.trigger_endpoint(options)

      expect(result).to eq({ data: 'endpoint_triggered' })
    end
  end
end
