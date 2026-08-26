# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::ImpactedServicesReader, type: :service do
  let(:api_client_double) { instance_double(Itam::Utils::ApiClientService) }
  let(:response) { { 'data' => 'some_response' } }

  before do
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client_double)
    allow(api_client_double).to receive(:get).and_return(response)
  end

  describe '#list' do
    subject(:reader) { described_class.new }

    context 'with default params' do
      it 'calls the API client with default query params and correct endpoint' do
        expected_query = {
          page: Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:per_page],
          level: Itam::Constants::DEFAULT_SERVICE_IMPACTS_LEVEL
        }

        expect(api_client_double).to receive(:get).with(expected_query, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:impacted_services])
        reader.list
      end
    end

    context 'with custom query_params and options' do
      let(:query_params) { { types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES } }
      let(:options) { { page: 5, per_page: 50, level: 3 } }

      it 'formats types and includes all custom values' do
        expected_query = {
          types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES.join(','),
          page: 5,
          per_page: 50,
          level: 3
        }

        expect(api_client_double).to receive(:get).with(expected_query, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:impacted_services])
        reader.list(query_params, options)
      end
    end

    context 'with types as a string (not an array)' do
      let(:query_params) { { types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES.join(',') } }
      let(:options) { {} }

      it 'does not re-format the types' do
        expected_query = {
          types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES.join(','),
          page: Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:per_page],
          level: Itam::Constants::DEFAULT_SERVICE_IMPACTS_LEVEL
        }

        expect(api_client_double).to receive(:get).with(expected_query, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:impacted_services])
        reader.list(query_params, options)
      end
    end

    context 'when query contains array values' do
      let(:query_params) { { types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES } }
      let(:options) { {} }

      it 'joins array values into comma-separated strings' do
        expected_query = {
          types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES.join(','),
          page: Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:per_page],
          level: Itam::Constants::DEFAULT_SERVICE_IMPACTS_LEVEL
        }

        expect(api_client_double).to receive(:get).with(expected_query, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:impacted_services])
        reader.list(query_params, options)
      end
    end

    it 'returns the API response' do
      result = reader.list
      expect(result).to eq(response)
    end
  end
end
