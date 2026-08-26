# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/itam/spec/helpers/itam/reader_test_helper.rb')

RSpec.describe Itam::Services::Cmdb::DevicesReader, type: :service do
  include Itam::ReaderTestHelper
  let(:user) { User.first }
  let(:device_id) { 18 }
  let(:device_ids) { [18, 19, 20] }
  let(:service) { described_class.new }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:itam_device_data) { build_itam_device_data }
  let(:itam_devices_index_response) { build_itam_devices_index_response }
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
      expect(service.endpoint).to eq(:devices)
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
      expect(service.send(:empty_collection)).to eq({ devices: [] })
      # Verify it's different from BaseReader's default
      base_reader = Itam::Services::Cmdb::BaseReader.new(endpoint: :test)
      expect(base_reader.send(:empty_collection)).to eq({})
    end
  end

  describe '#find' do
    shared_examples 'returns nil for error responses' do
      it 'returns nil when response is blank' do
        expect(service.find(device_id)).to be_nil
      end
    end

    context 'when device exists' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .with({}, "#{described_class::ENDPOINTS[:devices]}/#{device_id}")
                                    .and_return(itam_device_data)
      end

      it 'returns device data from itam service' do
        result = service.find(device_id)
        expect(result).to eq(itam_device_data)
        expect(result['device_id']).to eq(18)
        expect(result['name']).to eq('WIN10WD01FL1084')
      end

      it 'calls API client with correct parameters' do
        expect(mock_api_client).to receive(:get)
                                     .with({}, "#{described_class::ENDPOINTS[:devices]}/#{device_id}")
                                     .and_return(itam_device_data)

        service.find(device_id)
      end
    end

    context 'when device not found' do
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
        result = service.find(device_id)
        expect(result).to eq('')
      end
    end

    context 'when response is empty hash' do
      before do
        allow(mock_api_client).to receive(:get).and_return({})
      end

      it 'returns empty hash' do
        result = service.find(device_id)
        expect(result).to eq({})
      end
    end

    context 'when response is whitespace string' do
      before do
        allow(mock_api_client).to receive(:get).and_return('   ')
      end

      it 'returns whitespace response as-is' do
        result = service.find(device_id)
        expect(result).to eq('   ')
      end
    end

    context 'with different device ID types' do
      [1, 999, 'string_id'].each do |test_device_id|
        it "handles device_id: #{test_device_id}" do
          allow(mock_api_client).to receive(:get)
                                      .with({}, "#{described_class::ENDPOINTS[:devices]}/#{test_device_id}")
                                      .and_return(itam_device_data)

          result = service.find(test_device_id)
          expect(result).to eq(itam_device_data)
        end
      end
    end

    context 'when API client raises exception' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .and_raise(StandardError.new('API Error'))
      end

      it 'allows exception to bubble up' do
        expect { service.find(device_id) }.to raise_error(StandardError, 'API Error')
      end
    end

    context 'integration with BaseReader methods' do
      it 'calls ApiClientService with correct endpoint from ENDPOINTS constant' do
        expected_endpoint = "#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:devices]}/#{device_id}"
        expect(mock_api_client).to receive(:get)
                                     .with({}, expected_endpoint)
                                     .and_return(itam_device_data)

        service.find(device_id)
      end

      it 'uses inherited find method from BaseReader' do
        allow(mock_api_client).to receive(:get).and_return(itam_device_data)
        # Verify it's calling the BaseReader's find method
        expect(service.method(:find).owner).to eq(Itam::Services::Cmdb::BaseReader)
      end
    end

    context 'with edge case device IDs' do
      [0, -1, Float::INFINITY, 'special/chars', 'unicode-тест'].each do |edge_case_id|
        it "handles edge case device_id: #{edge_case_id}" do
          allow(mock_api_client).to receive(:get)
                                      .with({}, "#{described_class::ENDPOINTS[:devices]}/#{edge_case_id}")
                                      .and_return(itam_device_data)

          result = service.find(edge_case_id)
          expect(result).to eq(itam_device_data)
        end
      end
    end
  end

  describe '#index' do
    let(:default_query_params) { build_default_query_params }

    context 'when devices exist' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .with(default_query_params, described_class::ENDPOINTS[:devices])
                                    .and_return(itam_devices_index_response)
      end

      it 'returns devices index from itam service' do
        result = service.index
        expect(result).to eq(itam_devices_index_response)
        expect(result['devices']).to be_an(Array)
        expect(result['devices'].size).to eq(3)
      end

      it 'calls API client with default parameters' do
        expect(mock_api_client).to receive(:get)
                                     .with(default_query_params, described_class::ENDPOINTS[:devices])

        service.index
      end
    end

    context 'with custom options' do
      let(:custom_query_params) { build_custom_query_params }

      before do
        allow(mock_api_client).to receive(:get)
                                    .with(custom_query_params, described_class::ENDPOINTS[:devices])
                                    .and_return(itam_devices_index_response)
      end

      it 'uses custom pagination and filter options' do
        expect(mock_api_client).to receive(:get)
                                     .with(custom_query_params, described_class::ENDPOINTS[:devices])

        service.index(options)
      end

      it 'returns devices with custom options' do
        result = service.index(options)
        expect(result).to eq(itam_devices_index_response)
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
                                    .with(expected_params, described_class::ENDPOINTS[:devices])
                                    .and_return(itam_devices_index_response)
      end

      it 'passes array values as-is to API client' do
        expect(mock_api_client).to receive(:get)
                                     .with(expected_params, described_class::ENDPOINTS[:devices])

        service.index(array_options)
      end
    end

    context 'with nil and empty options' do
      context 'when options is empty hash' do
        it 'handles empty hash options' do
          allow(mock_api_client).to receive(:get)
                                      .with(default_query_params, described_class::ENDPOINTS[:devices])
                                      .and_return(itam_devices_index_response)

          result = service.index({})
          expect(result).to eq(itam_devices_index_response)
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
        allow(mock_api_client).to receive(:get).and_return(itam_devices_index_response)

        service.index(options)
      end

      it 'calls ApiClientService with correct endpoint from ENDPOINTS constant' do
        expected_endpoint = Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:devices]
        expect(mock_api_client).to receive(:get)
                                     .with(anything, expected_endpoint)
                                     .and_return(itam_devices_index_response)

        service.index
      end
    end
  end

  describe '#list with args, columns and options' do
    it 'should return devices from itam service with all columns when no column is requested' do
      User.first.make_current
      itam_devices_response = { 'devices' => [ { 'device_id' => 1, 'name' => 'test-device1' }, { 'device_id' => 2, 'name' => 'test-device2' }, { 'device_id' => 3, 'name' => 'test-device3' } ] }
      allow(mock_api_client).to receive(:get).and_return(itam_devices_response)
      response = described_class.new.list({ usage_type: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s, physicalsubtype_id: rand(10) }, [:device_id, :name])
      expect(response.first).to include(itam_devices_response['devices'].first)
    end

    it 'should log error if an error occurs while communicating with itam service' do
      User.first.make_current
      allow(mock_api_client).to receive(:get).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(a_string_including('Error while communicating to D42 to fetch devices for the account'))
      described_class.new.list({ usage_type: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s, physicalsubtype_id: rand(10) }, [:device_id, :name])
    end
  end

  describe '#filter' do
    let(:filters_hash) { { id: [18, 19, 20], 'name': 'test_device' } }
    let(:expected_filter_string) { 'id in (18, 19, 20) AND name = "test_device"' }
    let(:filter_options) { { page: 2, per_page: 25, filter: expected_filter_string } }

    context 'when filters is a valid hash' do
      before do
        allow(mock_api_client).to receive(:get)
                                    .with(filter_options, described_class::ENDPOINTS[:devices])
                                    .and_return(itam_devices_index_response)
      end

      it 'builds filter string and calls index with correct parameters' do
        expect(mock_api_client).to receive(:get)
                                     .with(filter_options, described_class::ENDPOINTS[:devices])

        result = service.filter(filters: filters_hash, page: 2, per_page: 25)
        expect(result).to eq(itam_devices_index_response)
      end

      it 'uses default pagination when not provided' do
        default_filter_options = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter_string
        }

        allow(mock_api_client).to receive(:get)
                                    .with(default_filter_options, described_class::ENDPOINTS[:devices])
                                    .and_return(itam_devices_index_response)

        expect(mock_api_client).to receive(:get)
                                     .with(default_filter_options, described_class::ENDPOINTS[:devices])

        service.filter(filters: filters_hash)
      end

      it 'handles nested filters hash' do
        nested_filters = { filters: filters_hash }

        expect(mock_api_client).to receive(:get)
                                     .with(filter_options, described_class::ENDPOINTS[:devices])

        service.filter(filters: nested_filters, page: 2, per_page: 25)
      end
    end

    context 'when filters result in blank filter string' do
      let(:blank_filters) { { name: '', id: nil } }

      it 'returns empty collection for blank filters' do
        result = service.filter(filters: blank_filters)
        expect(result).to eq({ devices: [] })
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
          id: [1, 2, 3],
          'hardware.manufacturer': 'Dell',
          'software.name': %w[Windows Linux],
          status: 'active'
        }
      end
      let(:expected_complex_filter) do
        'id in (1, 2, 3) AND hardware.manufacturer = "Dell" AND software.name in ("Windows", "Linux") AND status = "active"'
      end

      it 'handles complex filter combinations correctly' do
        complex_filter_options = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_complex_filter
        }

        allow(mock_api_client).to receive(:get)
                                    .with(complex_filter_options, described_class::ENDPOINTS[:devices])
                                    .and_return(itam_devices_index_response)

        expect(mock_api_client).to receive(:get)
                                     .with(complex_filter_options, described_class::ENDPOINTS[:devices])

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
        expect(result).to eq({ devices: [] })
      end

      it 'handles filters with only blank values' do
        blank_filters = { name: '', id: nil, status: [] }
        result = service.filter(filters: blank_filters)
        expect(result).to eq({ devices: [] })
      end
    end

    context 'integration with index method' do
      it 'calls index method with correct parameters' do
        expect(service).to receive(:index)
                             .with(page: 2, per_page: 25, filter: expected_filter_string, include_cols: nil, order_by: nil, order_type: nil)
                             .and_return(itam_devices_index_response)

        service.filter(filters: filters_hash, page: 2, per_page: 25)
      end
    end
  end

  describe '#filter_and_pluck' do

    it 'filters devices and plucks default keys when keys arg is not sent' do
      allow(mock_api_client).to receive(:get).and_return(itam_devices_index_response)
      response = service.filter_and_pluck(filters: { id: [18, 19, 20] })
      expect(response).to eq([{ 'device_id' => 18, 'name' => 'WIN10WD01FL1084' }, { 'device_id' => 19, 'name' => 'SERVER01' }, { 'device_id' => 20, 'name' => 'LAPTOP01' }])
    end

    it 'filters devices and plucks specified keys' do
      allow(mock_api_client).to receive(:get).and_return(itam_devices_index_response)
      response = service.filter_and_pluck(filters: { id: [18, 19, 20] }, keys: [described_class::KEY_NAMES[:id], described_class::KEY_NAMES[:name], 'type'])
      expect(response).to eq([{ 'device_id' => 18, 'name' => 'WIN10WD01FL1084', 'type' => 'virtual' }, { 'device_id' => 19, 'name' => 'SERVER01', 'type' => 'physical' }, { 'device_id' => 20, 'name' => 'LAPTOP01', 'type' => 'laptop' }])
    end

    it 'returns all data when no keys are specified' do
      allow(mock_api_client).to receive(:get).and_return(itam_devices_index_response)
      response = service.filter_and_pluck(filters: { id: [18, 19, 20] }, keys: nil)
      expect(response).to eq(itam_devices_index_response['devices'])
    end

    it 'returns an empty array if no devices match the filters' do
      allow(mock_api_client).to receive(:get).and_return({ 'devices' => [] })
      response = service.filter_and_pluck(filters: { name: 'nonexistent' })
      expect(response).to eq([])
    end
  end

  describe '#pluck_keys_from_response' do
   it 'extracts specified keys from the response' do
     data = [
       { 'device_id' => 18, 'name' => 'WIN10WD01FL1084', 'type' => 'virtual' },
       { 'device_id' => 19, 'name' => 'SERVER01', 'type' => 'physical' }
     ]
     result = service.send(:pluck_keys_from_response, data, %w[device_id name])
     expect(result).to eq([{ 'device_id' => 18, 'name' => 'WIN10WD01FL1084'}, { 'device_id' => 19, 'name' => 'SERVER01' }])
   end

   it 'returns an empty array if no keys match' do
     data = [
       { 'device_id' => 18, 'name' => 'WIN10WD01FL1084', 'type' => 'virtual' },
       { 'device_id' => 19, 'name' => 'SERVER01', 'type' => 'physical' }
     ]
     result = service.send(:pluck_keys_from_response, data, [:nonexistent_key])
     expect(result).to eq([{}, {}])
   end
 end

  describe '#endpoint' do
    it 'returns the correct endpoint symbol' do
      expect(service.endpoint).to eq(:devices)
    end
  end

  describe '#empty_collection' do
    it 'returns the correct empty collection structure' do
      expect(service.send(:empty_collection)).to eq({ devices: [] })
    end
  end

  describe 'constants and configuration' do
    it 'has correct ENDPOINTS configuration' do
      expect(described_class::ENDPOINTS[:devices]).to eq('/api/channel/itam/devices')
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

      it 'includes include_cols when provided' do
        query = service.send(:build_query, include_cols: 'device_id,name')
        expect(query[:include_cols]).to eq('device_id,name')
      end

      it 'excludes include_cols when not provided' do
        query = service.send(:build_query, {})
        expect(query).not_to have_key(:include_cols)
      end

      it 'excludes include_cols when nil' do
        query = service.send(:build_query, include_cols: nil)
        expect(query).not_to have_key(:include_cols)
      end
    end

    describe '#build_filter_string' do
      it 'builds filter string for single values' do
        filters = { name: 'test', status: 'active' }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('name = "test" AND status = "active"')
      end

      it 'builds filter string for array values' do
        filters = { id: [1, 2, 3], type: %w[virtual physical] }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('id in (1, 2, 3) AND type in ("virtual", "physical")')
      end

      it 'handles mixed single and array values' do
        filters = { id: [1, 2], name: 'test', status: %w[active inactive] }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('id in (1, 2) AND name = "test" AND status in ("active", "inactive")')
      end

      it 'skips blank values' do
        filters = { name: 'test', empty_field: '', nil_field: nil, status: 'active' }
        result = service.send(:build_filter_string, filters)
        expect(result).to eq('name = "test" AND status = "active"')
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
