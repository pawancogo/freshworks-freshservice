# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/itam/spec/helpers/itam/reader_test_helper.rb')

RSpec.describe Itam::Services::Cmdb::BusinessServicesReader, type: :service do
  include Itam::ReaderTestHelper
  let(:user) { User.first }
  let(:business_service_id) { 18 }
  let(:business_service_ids) { [18, 19, 20] }
  let(:service) { described_class.new }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:itam_business_service_data) { build_itam_business_service_data }
  let(:itam_business_services_index_response) { build_itam_business_services_index_response }
  let(:options) { { page: 1, per_page: 50, filter: 'name~test' } }

  before do
    user.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
  end

  describe 'initialization and inheritance' do
    it 'inherits from BaseReader' do
      expect(described_class.superclass).to eq(Itam::Services::Cmdb::BaseReader)
    end

    it 'initializes with correct endpoint' do
      expect(service.endpoint).to eq(:business_services)
    end

    it 'includes required modules' do
      expect(described_class.ancestors).to include(Itam::AuthGateway::Device42Core::Constants)
      expect(described_class.ancestors).to include(Itam::Constants)
    end

    it 'responds to all BaseReader public methods' do
      expect(service).to respond_to(:find)
      expect(service).to respond_to(:index)
      expect(service).to respond_to(:filter)
      expect(service).to respond_to(:endpoint)
    end

    it 'overrides empty_collection method correctly' do
      expect(service.send(:empty_collection)).to eq({ businessapps: [] })
      # Verify it's different from BaseReader's default
      base_reader = Itam::Services::Cmdb::BaseReader.new(endpoint: :test)
      expect(base_reader.send(:empty_collection)).to eq({})
    end
  end

  describe '#find' do
    shared_examples 'returns nil for error responses' do
      it 'returns nil when response is blank' do
        expect(service.find(business_service_id)).to be_nil
      end
    end

    context 'when business_service exists' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .with({}, "#{described_class::ENDPOINTS[:business_services]}/#{business_service_id}")
                                    .and_return(itam_business_service_data)
      end

      it 'returns business_service data from itam service' do
        result = service.find(business_service_id)
        expect(result).to eq(itam_business_service_data)
        expect(result['businessapp_id']).to eq(18)
        expect(result['name']).to eq('Business Service1')
      end

      it 'calls API client with correct parameters' do
        expect(mock_api_client).to receive(:get)
                                     .with({}, "#{described_class::ENDPOINTS[:business_services]}/#{business_service_id}")
                                     .and_return(itam_business_service_data)

        service.find(business_service_id)
      end
    end

    context 'when business_services not found' do
      before do
        allow(mock_api_client).to receive(:get).and_return(nil)
      end

      include_examples 'returns nil for error responses'
    end

    context 'when response is blank string' do
      before do
        allow(mock_api_client).to receive(:get).and_return('')
      end

      it 'returns empty string response as-is' do
        result = service.find(business_service_id)
        expect(result).to eq('')
      end
    end

    context 'when response is empty hash' do
      before do
        allow(mock_api_client).to receive(:get).and_return({})
      end

      it 'returns empty hash' do
        result = service.find(business_service_id)
        expect(result).to eq({})
      end
    end

    context 'when response is whitespace string' do
      before do
        allow(mock_api_client).to receive(:get).and_return('   ')
      end

      it 'returns whitespace response as-is' do
        result = service.find(business_service_id)
        expect(result).to eq('   ')
      end
    end

    context 'with different business_service ID types' do
      [1, 999, 'string_id'].each do |test_business_service_id|
        it "handles business_service_id: #{test_business_service_id}" do
          allow(mock_api_client).to receive(:get)
                                      .with({}, "#{described_class::ENDPOINTS[:business_services]}/#{test_business_service_id}")
                                      .and_return(itam_business_service_data)

          result = service.find(test_business_service_id)
          expect(result).to eq(itam_business_service_data)
        end
      end
    end

    context 'when API client raises exception' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .and_raise(StandardError.new('API Error'))
      end

      it 'allows exception to bubble up' do
        expect { service.find(business_service_id) }.to raise_error(StandardError, 'API Error')
      end
    end

    context 'integration with BaseReader methods' do
      it 'calls ApiClientService with correct endpoint from ENDPOINTS constant' do
        expected_endpoint = "#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:business_services]}/#{business_service_id}"
        expect(mock_api_client).to receive(:get)
                                     .with({}, expected_endpoint)
                                     .and_return(itam_business_service_data)

        service.find(business_service_id)
      end

      it 'uses inherited find method from BaseReader' do
        allow(mock_api_client).to receive(:get).and_return(itam_business_service_data)

        # Verify it's calling the BaseReader's find method
        expect(service.method(:find).owner).to eq(Itam::Services::Cmdb::BaseReader)
      end
    end

    context 'with edge case business_service IDs' do
      [0, -1, Float::INFINITY, 'special/chars', 'unicode-тест'].each do |edge_case_id|
        it "handles edge case business_service_id: #{edge_case_id}" do
          allow(mock_api_client).to receive(:get)
                                      .with({}, "#{described_class::ENDPOINTS[:business_services]}/#{edge_case_id}")
                                      .and_return(itam_business_service_data)

          result = service.find(edge_case_id)
          expect(result).to eq(itam_business_service_data)
        end
      end
    end
  end

  describe '#index' do
    let(:default_query_params) { build_default_query_params }

    context 'when business_services exist' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .with(default_query_params, described_class::ENDPOINTS[:business_services])
                                    .and_return(itam_business_services_index_response)
      end

      it 'returns business_services index from itam service' do
        result = service.index
        expect(result).to eq(itam_business_services_index_response)
        expect(result['businessapps']).to be_an(Array)
        expect(result['businessapps'].size).to eq(3)
      end

      it 'calls API client with default parameters' do
        expect(mock_api_client).to receive(:get)
                                     .with(default_query_params, described_class::ENDPOINTS[:business_services])

        service.index
      end
    end

    context 'with custom options' do
      let(:custom_query_params) { build_custom_query_params }

      before do
        allow(mock_api_client).to receive(:get)
                                    .with(custom_query_params, described_class::ENDPOINTS[:business_services])
                                    .and_return(itam_business_services_index_response)
      end

      it 'uses custom pagination and filter options' do
        expect(mock_api_client).to receive(:get)
                                     .with(custom_query_params, described_class::ENDPOINTS[:business_services])

        service.index(options)
      end

      it 'returns business_services with custom options' do
        result = service.index(options)
        expect(result).to eq(itam_business_services_index_response)
      end
    end

    context 'when response is blank' do
      before do
        allow(mock_api_client).to receive(:get).and_return(nil)
      end

      it 'returns nil' do
        result = service.index
        expect(result).to be_nil
      end
    end

    context 'when response is empty string' do
      before do
        allow(mock_api_client).to receive(:get).and_return('')
      end

      it 'returns empty string response as-is' do
        result = service.index
        expect(result).to eq('')
      end
    end

    context 'when response is whitespace' do
      before do
        allow(mock_api_client).to receive(:get).and_return('   ')
      end

      it 'returns whitespace response as-is' do
        result = service.index
        expect(result).to eq('   ')
      end
    end

    context 'with array filter values' do
      let(:array_options) { { filter: ['name~test', 'type~virtual'] } }
      let(:expected_params) do
        {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: ['name~test', 'type~virtual']
        }
      end

      before do
        allow(mock_api_client).to receive(:get)
                                    .with(expected_params, described_class::ENDPOINTS[:business_services])
                                    .and_return(itam_business_services_index_response)
      end

      it 'passes array values as-is to API client' do
        expect(mock_api_client).to receive(:get)
                                     .with(expected_params, described_class::ENDPOINTS[:business_services])

        service.index(array_options)
      end
    end

    context 'with nil and empty options' do
      context 'when options is empty hash' do
        it 'handles empty hash options' do
          allow(mock_api_client).to receive(:get)
                                      .with(default_query_params, described_class::ENDPOINTS[:business_services])
                                      .and_return(itam_business_services_index_response)

          result = service.index({})
          expect(result).to eq(itam_business_services_index_response)
        end
      end
    end

    context 'when API client raises exception' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .and_raise(RestClient::InternalServerError)
      end

      it 'allows exception to bubble up' do
        expect { service.index }.to raise_error(RestClient::InternalServerError)
      end
    end

    context 'integration with BaseReader methods' do
      it 'uses build_query method internally' do
        expect(service).to receive(:build_query).with(options).and_call_original
        allow(mock_api_client).to receive(:get).and_return(itam_business_services_index_response)

        service.index(options)
      end

      it 'calls ApiClientService with correct endpoint from ENDPOINTS constant' do
        expected_endpoint = Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:business_services]
        expect(mock_api_client).to receive(:get)
                                     .with(anything, expected_endpoint)
                                     .and_return(itam_business_services_index_response)

        service.index
      end
    end
  end

  describe '#filter' do
    let(:filters_hash) { { businessapp_id: [18, 19, 20], 'name': 'Business Service1' } }
    let(:expected_filter_string) { 'businessapp_id in (18, 19, 20) AND name = "Business Service1"' }
    let(:filter_options) { { page: 2, per_page: 25, filter: expected_filter_string } }

    context 'when filters is a valid hash' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .with(filter_options, described_class::ENDPOINTS[:business_services])
                                    .and_return(itam_business_services_index_response)
      end

      it 'builds filter string and calls index with correct parameters' do
        expect(mock_api_client).to receive(:get)
                                     .with(filter_options, described_class::ENDPOINTS[:business_services])

        result = service.filter(filters: filters_hash, page: 2, per_page: 25)
        expect(result).to eq(itam_business_services_index_response)
      end

      it 'uses default pagination when not provided' do
        default_filter_options = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter_string
        }

        allow(mock_api_client).to receive(:get)
                                    .with(default_filter_options, described_class::ENDPOINTS[:business_services])
                                    .and_return(itam_business_services_index_response)

        expect(mock_api_client).to receive(:get)
                                     .with(default_filter_options, described_class::ENDPOINTS[:business_services])

        service.filter(filters: filters_hash)
      end

      it 'handles nested filters hash' do
        nested_filters = { filters: filters_hash }

        expect(mock_api_client).to receive(:get)
                                     .with(filter_options, described_class::ENDPOINTS[:business_services])

        service.filter(filters: nested_filters, page: 2, per_page: 25)
      end
    end

    context 'when filters result in blank filter string' do
      let(:blank_filters) { { name: '', businessapp_id: nil } }

      it 'returns empty collection for blank filters' do
        result = service.filter(filters: blank_filters)
        expect(result).to eq({ businessapps: [] })
      end

      it 'does not call API when filter string is blank' do
        expect(mock_api_client).not_to receive(:get)
        service.filter(filters: blank_filters)
      end
    end

    context 'when filters is not a hash' do
      ['string', 123, [], nil].each do |invalid_filter|
        it "raises ArgumentError for #{invalid_filter.class}" do
          expect { service.filter(filters: invalid_filter) }
            .to raise_error(ArgumentError, 'filters must be a Hash')
        end
      end
    end

    context 'with complex filter combinations' do
      let(:complex_filters) do
        {
          businessapp_id: [1, 2, 3],
          name: 'Business Service1'
        }
      end
      let(:expected_complex_filter) do
        'businessapp_id in (1, 2, 3) AND name = "Business Service1"'
      end

      it 'handles complex filter combinations correctly' do
        complex_filter_options = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_complex_filter
        }

        allow(mock_api_client).to receive(:get)
                                    .with(complex_filter_options, described_class::ENDPOINTS[:business_services])
                                    .and_return(itam_business_services_index_response)

        expect(mock_api_client).to receive(:get)
                                     .with(complex_filter_options, described_class::ENDPOINTS[:business_services])

        service.filter(filters: complex_filters)
      end
    end

    context 'error handling and edge cases' do
      it 'handles API client exceptions in filter method' do
        allow(mock_api_client).to receive(:get)
                                    .and_raise(RestClient::BadRequest)

        expect { service.filter(filters: filters_hash) }
          .to raise_error(RestClient::BadRequest)
      end

      it 'handles empty filters hash' do
        result = service.filter(filters: {})
        expect(result).to eq({ businessapps: [] })
      end

      it 'handles filters with only blank values' do
        blank_filters = { name: '', businessapp_id: nil, service_level_id: [] }
        result = service.filter(filters: blank_filters)
        expect(result).to eq({ businessapps: [] })
      end
    end

    context 'integration with index method' do
      it 'calls index method with correct parameters' do
        expect(service).to receive(:index)
                             .with(page: 2, per_page: 25, filter: expected_filter_string, include_cols: nil, order_by: nil, order_type: nil)
                             .and_return(itam_business_services_index_response)

        service.filter(filters: filters_hash, page: 2, per_page: 25)
      end
    end
  end

  describe '#filter_and_pluck' do

    it 'filters business_services and plucks default keys when keys arg is not sent' do
      allow(mock_api_client).to receive(:get).and_return(itam_business_services_index_response)
      response = service.filter_and_pluck(filters: { id: [18, 19, 20] })
      expect(response).to eq([{ 'businessapp_id' => 18, 'name' => 'Business Service1' }, { 'businessapp_id' => 19, 'name' => 'Business Service2' }, { 'businessapp_id' => 20, 'name' => 'Business Service3' }])
    end

    it 'filters business_services and plucks specified keys' do
      allow(mock_api_client).to receive(:get).and_return(itam_business_services_index_response)
      response = service.filter_and_pluck(filters: { id: [18, 19, 20] }, keys: [described_class::KEY_NAMES[:id], described_class::KEY_NAMES[:name], 'app_type_id'])
      expect(response).to eq([{ 'businessapp_id' => 18, 'name' => 'Business Service1', 'app_type_id' => 1 }, { 'businessapp_id' => 19, 'name' => 'Business Service2', 'app_type_id' => 1 }, { 'businessapp_id' => 20, 'name' => 'Business Service3', 'app_type_id' => 1 }])
    end

    it 'returns all data when no keys are specified' do
      allow(mock_api_client).to receive(:get).and_return(itam_business_services_index_response)
      response = service.filter_and_pluck(filters: { id: [18, 19, 20] }, keys: nil)
      expect(response).to eq(itam_business_services_index_response['businessapps'])
    end

    it 'returns an empty array if no resources match the filters' do
      allow(mock_api_client).to receive(:get).and_return({ 'businessapps' => [] })
      response = service.filter_and_pluck(filters: { name: 'nonexistent' }, keys: [described_class::KEY_NAMES[:id], described_class::KEY_NAMES[:name]])
      expect(response).to eq([])
    end
  end

  describe '#pluck_keys_from_response' do
   it 'extracts specified keys from the response' do
     data = [
       { 'businessapp_id' => 18, 'name' => 'Business Service1', 'app_type_id' => 1 },
       { 'businessapp_id' => 19, 'name' => 'Business Service2', 'app_type_id' => 1 }
     ]
     result = service.send(:pluck_keys_from_response, data, %w[businessapp_id name])
     expect(result).to eq([{ 'businessapp_id' => 18, 'name' => 'Business Service1' }, { 'businessapp_id' => 19, 'name' => 'Business Service2' }])
   end

   it 'returns an empty array if no keys match' do
     data = [
       { 'businessapp_id' => 18, 'name' => 'Business Service1', 'app_type_id' => 1 },
       { 'businessapp_id' => 19, 'name' => 'Business Service2', 'app_type_id' => 1 }
     ]
     result = service.send(:pluck_keys_from_response, data, [:nonexistent_key])
     expect(result).to eq([{}, {}])
   end
 end

  describe '#endpoint' do
    it 'returns the correct endpoint symbol' do
      expect(service.endpoint).to eq(:business_services)
    end
  end

  describe '#empty_collection' do
    it 'returns the correct empty collection structure' do
      expect(service.send(:empty_collection)).to eq({ businessapps: [] })
    end
  end

  describe 'constants and configuration' do
    it 'has correct ENDPOINTS configuration' do
      expect(described_class::ENDPOINTS[:business_services]).to eq('/api/channel/itam/businessservices/')
    end

    it 'has correct DEFAULT_PAGINATE_OPTIONS' do
      expect(described_class::DEFAULT_PAGINATE_OPTIONS[:page]).to eq(1)
      expect(described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]).to eq(1000)
    end
  end

  describe 'private methods' do
    describe '#build_query' do
      it 'builds query with default pagination when options is empty hash' do
        query = service.send(:build_query, {})
        expect(query[:page]).to eq(described_class::DEFAULT_PAGINATE_OPTIONS[:page])
        expect(query[:per_page]).to eq(described_class::DEFAULT_PAGINATE_OPTIONS[:per_page])
      end

      it 'uses provided pagination options' do
        query = service.send(:build_query, page: 3, per_page: 100)
        expect(query[:page]).to eq(3)
        expect(query[:per_page]).to eq(100)
      end

      it 'includes filter when provided' do
        query = service.send(:build_query, filter: 'name~test')
        expect(query[:filter]).to eq('name~test')
      end

      it 'excludes filter when not provided' do
        query = service.send(:build_query, {})
        expect(query).not_to have_key(:filter)
      end

      it 'includes filter even when blank' do
        query = service.send(:build_query, filter: '')
        expect(query[:filter]).to eq('')
      end

      it 'excludes filter when filter is nil' do
        query = service.send(:build_query, filter: nil)
        expect(query).not_to have_key(:filter)
      end
    end

    describe '#build_filter_string' do
      it 'builds filter string for single values' do
        filters = { name: 'test', app_type: 'In Service' }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('name = "test" AND app_type = "In Service"')
      end

      it 'builds filter string for array values' do
        filters = { id: [1, 2, 3], app_type_id: [1, 2] }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('id in (1, 2, 3) AND app_type_id in (1, 2)')
      end

      it 'handles mixed single and array values' do
        filters = { id: [1, 2], name: 'test' }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('id in (1, 2) AND name = "test"')
      end

      it 'skips blank values' do
        filters = { name: 'test', empty_field: '', nil_field: nil }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('name = "test"')
      end

      it 'returns empty string for all blank values' do
        filters = { empty_field: '', nil_field: nil, blank_array: [] }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('')
      end

      it 'handles empty hash' do
        result = service.send(:build_filter_string, {})
        expect(result).to eq('')
      end
    end
  end
end
