# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::PartsReader, type: :service do
  let(:user) { User.first }
  let(:part_id) { 18 }
  let(:part_ids) { [18, 19, 20] }
  let(:options) { { page: 1, per_page: 50, filter: 'name~test' } }
  let(:api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:parts_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:parts] }

  before do
    user.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client)
  end

  describe 'initialization and inheritance' do
    it 'inherits from BaseReader' do
      expect(described_class.superclass).to eq(Itam::Services::Cmdb::BaseReader)
    end

    it 'initializes with correct endpoint' do
      reader = described_class.new
      expect(reader.endpoint).to eq(:parts)
    end

    it 'includes required modules' do
      expect(described_class.ancestors).to include(Itam::AuthGateway::Device42Core::Constants)
      expect(described_class.ancestors).to include(Itam::Constants)
    end

    it 'responds to all BaseReader public methods' do
      reader = described_class.new
      expect(reader).to respond_to(:find)
      expect(reader).to respond_to(:index)
      expect(reader).to respond_to(:filter)
      expect(reader).to respond_to(:endpoint)
    end

    it 'overrides empty_collection method correctly' do
      reader = described_class.new
      expect(reader.send(:empty_collection)).to eq({ parts: [] })
      # Verify it's different from BaseReader's default
      base_reader = Itam::Services::Cmdb::BaseReader.new(endpoint: :test)
      expect(base_reader.send(:empty_collection)).to eq({})
    end
  end

  describe '#find' do
    let(:part_data) { build_d42_part_data }

    context 'when part exists' do
      it 'returns part data from API' do
        expect(api_client).to receive(:get)
          .with({}, "#{parts_endpoint}/#{part_id}")
          .and_return(part_data)

        result = described_class.new.find(part_id)

        expect(result).to eq(part_data)
      end

      it 'calls API with correct endpoint path' do
        expect(api_client).to receive(:get)
          .with({}, "#{parts_endpoint}/#{part_id}")
          .and_return(part_data)

        described_class.new.find(part_id)
      end
    end

    context 'when part not found' do
      it 'returns nil when API returns nil' do
        expect(api_client).to receive(:get).and_return(nil)

        result = described_class.new.find(part_id)

        expect(result).to be_nil
      end

      it 'returns empty hash when API returns empty response' do
        expect(api_client).to receive(:get).and_return({})

        result = described_class.new.find(part_id)

        expect(result).to eq({})
      end

      it 'returns empty string when API returns empty string' do
        expect(api_client).to receive(:get).and_return('')

        result = described_class.new.find(part_id)

        expect(result).to eq('')
      end

      it 'returns whitespace when API returns whitespace' do
        expect(api_client).to receive(:get).and_return('   ')

        result = described_class.new.find(part_id)

        expect(result).to eq('   ')
      end
    end

    context 'with different part ID types' do
      [1, 999, 'string_id', 0, -1].each do |test_part_id|
        it "handles part_id: #{test_part_id}" do
          expect(api_client).to receive(:get)
                                  .with({}, "#{parts_endpoint}/#{test_part_id}")
                                  .and_return(part_data)

          result = described_class.new.find(test_part_id)
          expect(result).to eq(part_data)
        end
      end
    end

    context 'with edge case part IDs' do
      [Float::INFINITY, 'special/chars', 'unicode-тест'].each do |edge_case_id|
        it "handles edge case part_id: #{edge_case_id}" do
          expect(api_client).to receive(:get)
                                  .with({}, "#{parts_endpoint}/#{edge_case_id}")
                                  .and_return(part_data)

          result = described_class.new.find(edge_case_id)
          expect(result).to eq(part_data)
        end
      end
    end

    context 'when API errors occur' do
      it 'allows errors to bubble up' do
        expect(api_client).to receive(:get).and_raise(StandardError, 'API Error')

        expect { described_class.new.find(part_id) }.to raise_error(StandardError, 'API Error')
      end
    end

    context 'integration with BaseReader methods' do
      it 'calls ApiClientService with correct endpoint from ENDPOINTS constant' do
        expected_endpoint = "#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:parts]}/#{part_id}"
        expect(api_client).to receive(:get)
                                 .with({}, expected_endpoint)
                                 .and_return(part_data)

        described_class.new.find(part_id)
      end

      it 'uses inherited find method from BaseReader' do
        allow(api_client).to receive(:get).and_return(part_data)
        reader = described_class.new

        # Verify it's calling the BaseReader's find method
        expect(reader.method(:find).owner).to eq(Itam::Services::Cmdb::BaseReader)
      end
    end
  end

  describe '#index' do
    let(:parts_response) { build_d42_parts_index_response }

    context 'with default parameters' do
      it 'returns parts index with default pagination' do
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]
        }

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        result = described_class.new.index

        expect(result).to eq(parts_response)
      end
    end

    context 'with custom options' do
      it 'returns parts index with provided pagination' do
        custom_options = { page: 2, per_page: 25 }
        expected_params = custom_options

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        result = described_class.new.index(custom_options)

        expect(result).to eq(parts_response)
      end

      it 'includes filter parameter when provided' do
        filter_options = { page: 1, per_page: 50, filter: 'name~test' }

        expect(api_client).to receive(:get)
          .with(filter_options, parts_endpoint)
          .and_return(parts_response)

        result = described_class.new.index(filter_options)

        expect(result).to eq(parts_response)
      end

      it 'excludes nil values from query parameters' do
        options_with_nils = { page: 1, per_page: nil, filter: 'test' }
        expected_params = { page: 1, per_page: 1000, filter: 'test' }

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        described_class.new.index(options_with_nils)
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

      it 'passes array values as-is to API client' do
        expect(api_client).to receive(:get)
                                 .with(expected_params, parts_endpoint)
                                 .and_return(parts_response)

        result = described_class.new.index(array_options)
        expect(result).to eq(parts_response)
      end
    end

    context 'when API response is empty' do
      it 'returns nil when API returns nil' do
        expect(api_client).to receive(:get).and_return(nil)

        result = described_class.new.index(options)

        expect(result).to be_nil
      end

      it 'returns empty response when API returns empty hash' do
        expect(api_client).to receive(:get).and_return({})

        result = described_class.new.index(options)

        expect(result).to eq({})
      end

      it 'returns empty string when API returns empty string' do
        expect(api_client).to receive(:get).and_return('')

        result = described_class.new.index(options)

        expect(result).to eq('')
      end

      it 'returns whitespace when API returns whitespace' do
        expect(api_client).to receive(:get).and_return('   ')

        result = described_class.new.index(options)

        expect(result).to eq('   ')
      end
    end

    context 'when API errors occur' do
      it 'allows errors to bubble up' do
        expect(api_client).to receive(:get).and_raise(StandardError, 'API Error')

        expect { described_class.new.index(options) }.to raise_error(StandardError, 'API Error')
      end
    end

    context 'integration with BaseReader methods' do
      it 'uses build_query method internally' do
        reader = described_class.new
        expect(reader).to receive(:build_query).with(options).and_call_original
        allow(api_client).to receive(:get).and_return(parts_response)

        reader.index(options)
      end

      it 'calls ApiClientService with correct endpoint from ENDPOINTS constant' do
        expected_endpoint = Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:parts]
        expect(api_client).to receive(:get)
                                 .with(anything, expected_endpoint)
                                 .and_return(parts_response)

        described_class.new.index
      end
    end
  end

  describe '#filter' do
    let(:filter_params) { { id: [18, 19], 'model.id': 123 } }
    let(:parts_response) { build_d42_parts_index_response }

    context 'with valid filter hash' do
      it 'builds filter string and calls index with correct parameters' do
        expected_filter = 'id in (18, 19) AND model.id = 123'
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter
        }

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        result = described_class.new.filter(filters: filter_params)

        expect(result).to eq(parts_response)
      end

      it 'includes custom pagination parameters' do
        expected_filter = 'id in (18, 19) AND model.id = 123'
        expected_params = {
          page: 2,
          per_page: 25,
          filter: expected_filter
        }

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: filter_params, page: 2, per_page: 25)
      end

      it 'includes include_cols parameter when provided' do
        expected_filter = 'id in (18, 19) AND model.id = 123'
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter,
          include_cols: 'part_id,serial_no,partmodel_id'
        }

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: filter_params, include_cols: 'part_id,serial_no,partmodel_id')
      end

      it 'includes include_cols with custom pagination parameters' do
        expected_filter = 'id in (18, 19) AND model.id = 123'
        expected_params = {
          page: 2,
          per_page: 25,
          filter: expected_filter,
          include_cols: 'part_id,serial_no'
        }

        expect(api_client).to receive(:get)
          .with(expected_params, parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: filter_params, page: 2, per_page: 25, include_cols: 'part_id,serial_no')
      end
    end

    context 'with different filter value types' do
      it 'handles array values correctly' do
        filters = { id: [1, 2, 3] }
        expected_filter = 'id in (1, 2, 3)'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles single values correctly' do
        filters = { 'model.id': 123, status: 'active' }
        expected_filter = 'model.id = 123 AND status = "active"'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: filters)
      end

      it 'skips blank values' do
        filters = { id: [1, 2], empty_field: '', nil_field: nil }
        expected_filter = 'id in (1, 2)'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: filters)
      end
    end

    context 'with nested filters structure' do
      it 'extracts filters from nested hash' do
        nested_filters = { filters: { id: [18, 19] }, page: 1 }
        expected_filter = 'id in (18, 19)'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return(parts_response)

        described_class.new.filter(filters: nested_filters, page: 1)
      end
    end

    context 'when filters are empty or blank' do
      it 'returns empty collection for empty hash' do
        result = described_class.new.filter(filters: {})

        expect(result).to eq({ parts: [] })
      end

      it 'returns empty collection when all filter values are blank' do
        filters = { field1: '', field2: nil, field3: [] }

        result = described_class.new.filter(filters: filters)

        expect(result).to eq({ parts: [] })
      end
    end

    context 'with invalid filter parameters' do
      it 'raises ArgumentError when filters is not a Hash' do
        expect do
          described_class.new.filter(filters: 'invalid')
        end.to raise_error(ArgumentError, 'filters must be a Hash')
      end

      it 'raises ArgumentError when filters is nil' do
        expect do
          described_class.new.filter(filters: nil)
        end.to raise_error(ArgumentError, 'filters must be a Hash')
      end

      it 'raises ArgumentError when filters is an array' do
        expect do
          described_class.new.filter(filters: [1, 2, 3])
        end.to raise_error(ArgumentError, 'filters must be a Hash')
      end
    end

    context 'error handling and edge cases' do
      it 'handles API client exceptions in filter method' do
        expect(api_client).to receive(:get)
                                .and_raise(RestClient::BadRequest)

        expect { described_class.new.filter(filters: filter_params) }
          .to raise_error(RestClient::BadRequest)
      end

      it 'handles empty filters hash' do
        result = described_class.new.filter(filters: {})
        expect(result).to eq({ parts: [] })
      end

      it 'handles filters with only blank values' do
        blank_filters = { name: '', id: nil, status: [] }
        result = described_class.new.filter(filters: blank_filters)
        expect(result).to eq({ parts: [] })
      end
    end

    context 'integration with index method' do
      it 'calls index method with correct parameters' do
        expected_filter_string = 'id in (18, 19) AND model.id = 123'
        reader = described_class.new

        expect(reader).to receive(:index)
                             .with(page: 2, per_page: 25, filter: expected_filter_string, include_cols: nil, order_by: nil, order_type: nil)
                             .and_return(parts_response)

        reader.filter(filters: filter_params, page: 2, per_page: 25)
      end
    end
  end

  describe '#endpoint' do
    it 'returns the correct endpoint symbol' do
      reader = described_class.new
      expect(reader.endpoint).to eq(:parts)
    end
  end

  describe 'constants and configuration' do
    it 'has correct ENDPOINTS configuration' do
      expect(described_class::ENDPOINTS[:parts]).to eq('/api/channel/itam/parts')
    end

    it 'has correct DEFAULT_PAGINATE_OPTIONS' do
      expect(described_class::DEFAULT_PAGINATE_OPTIONS[:page]).to eq(1)
      expect(described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]).to eq(1000)
    end
  end

  describe 'private methods' do
    describe '#empty_collection' do
      it 'returns hash with empty parts array' do
        reader = described_class.new

        result = reader.send(:empty_collection)

        expect(result).to eq({ parts: [] })
      end
    end

    describe '#build_query' do
      let(:reader) { described_class.new }

      it 'builds query with default pagination when options is empty hash' do
        query = reader.send(:build_query, {})
        expect(query[:page]).to eq(described_class::DEFAULT_PAGINATE_OPTIONS[:page])
        expect(query[:per_page]).to eq(described_class::DEFAULT_PAGINATE_OPTIONS[:per_page])
      end

      it 'uses provided pagination options' do
        query = reader.send(:build_query, page: 3, per_page: 100)
        expect(query[:page]).to eq(3)
        expect(query[:per_page]).to eq(100)
      end

      it 'includes filter when provided' do
        query = reader.send(:build_query, filter: 'name~test')
        expect(query[:filter]).to eq('name~test')
      end

      it 'excludes filter when not provided' do
        query = reader.send(:build_query, {})
        expect(query).not_to have_key(:filter)
      end

      it 'includes filter even when blank' do
        query = reader.send(:build_query, filter: '')
        expect(query[:filter]).to eq('')
      end

      it 'excludes filter when filter is nil' do
        query = reader.send(:build_query, filter: nil)
        expect(query).not_to have_key(:filter)
      end

      it 'includes include_cols when provided' do
        query = reader.send(:build_query, include_cols: 'part_id,serial_no')
        expect(query[:include_cols]).to eq('part_id,serial_no')
      end

      it 'excludes include_cols when not provided' do
        query = reader.send(:build_query, {})
        expect(query).not_to have_key(:include_cols)
      end

      it 'excludes include_cols when nil' do
        query = reader.send(:build_query, include_cols: nil)
        expect(query).not_to have_key(:include_cols)
      end
    end

    describe '#build_filter_string' do
      let(:reader) { described_class.new }

      it 'builds filter string for single values' do
        filters = { name: 'test', status: 'active' }
        result = reader.send(:build_filter_string, filters)
        expect(result).to eq('name = "test" AND status = "active"')
      end

      it 'builds filter string for array values' do
        filters = { id: [1, 2, 3], type: %w[virtual physical] }
        result = reader.send(:build_filter_string, filters)
        expect(result).to eq('id in (1, 2, 3) AND type in ("virtual", "physical")')
      end

      it 'handles mixed single and array values' do
        filters = { id: [1, 2], name: 'test', status: %w[active inactive] }
        result = reader.send(:build_filter_string, filters)
        expect(result).to eq('id in (1, 2) AND name = "test" AND status in ("active", "inactive")')
      end

      it 'skips blank values' do
        filters = { name: 'test', empty_field: '', nil_field: nil, status: 'active' }
        result = reader.send(:build_filter_string, filters)
        expect(result).to eq('name = "test" AND status = "active"')
      end

      it 'returns empty string for all blank values' do
        filters = { empty_field: '', nil_field: nil, blank_array: [] }
        result = reader.send(:build_filter_string, filters)
        expect(result).to eq('')
      end

      it 'handles empty hash' do
        result = reader.send(:build_filter_string, {})
        expect(result).to eq('')
      end
    end
  end

  describe 'comprehensive error handling and edge cases' do
    context 'when API client raises various errors' do
      it 'propagates network errors' do
        expect(api_client).to receive(:get).and_raise(Errno::ECONNREFUSED)

        expect do
          described_class.new.index
        end.to raise_error(Errno::ECONNREFUSED)
      end

      it 'propagates timeout errors' do
        expect(api_client).to receive(:get).and_raise(Timeout::Error)

        expect do
          described_class.new.find(part_id)
        end.to raise_error(Timeout::Error)
      end

      it 'propagates RestClient errors' do
        expect(api_client).to receive(:get).and_raise(RestClient::InternalServerError)

        expect do
          described_class.new.filter(filters: { id: [1, 2] })
        end.to raise_error(RestClient::InternalServerError)
      end
    end

    context 'with complex filter combinations' do
      it 'handles multiple field types correctly' do
        complex_filters = {
          id: [1, 2, 3],
          'model.id': 123,
          status: 'active',
          'device.name': 'server-01'
        }
        expected_filter = 'id in (1, 2, 3) AND model.id = 123 AND status = "active" AND device.name = "server-01"'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return({ parts: [] })

        described_class.new.filter(filters: complex_filters)
      end

      it 'handles deeply nested field names' do
        nested_filters = {
          'partmodel.manufacturer.name': 'Cisco',
          'device.hardware.model': 'Server-X1'
        }
        expected_filter = 'partmodel.manufacturer.name = "Cisco" AND device.hardware.model = "Server-X1"'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return({ parts: [] })

        described_class.new.filter(filters: nested_filters)
      end
    end

    context 'with various data types in filters' do
      it 'handles numeric values correctly' do
        filters = { id: 123, count: [1, 2, 3], price: 99.99 }
        expected_filter = 'id = 123 AND count in (1, 2, 3) AND price = 99.99'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return({ parts: [] })

        described_class.new.filter(filters: filters)
      end

      it 'handles boolean values correctly' do
        filters = { active: true }
        expected_filter = 'active = true'

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return({ parts: [] })

        described_class.new.filter(filters: filters)
      end

      it 'handles false boolean values as blank' do
        # Note: false is considered blank in Ruby's blank? method
        filters = { active: true, deprecated: false }
        expected_filter = 'active = true'  # false values are skipped

        expect(api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), parts_endpoint)
          .and_return({ parts: [] })

        described_class.new.filter(filters: filters)
      end
    end
  end

  private

  def build_d42_part_data
    {
      'resource' => '',
      'resource_id' => nil,
      'device' => 'AAX01-A3F01.optiver.com',
      'last_updated' => '2025-05-15T12:25:05.403662Z',
      'part_slot_id' => nil,
      'first_added' => '2024-11-11T05:35:10.557764Z',
      'date_changed' => nil,
      'count' => 1,
      'description' => '',
      'assignment' => 'device',
      'part_slot' => nil,
      'asset_no' => '',
      'slot' => '',
      'custom_fields' => [],
      'firmware' => '',
      'partmodel' => build_partmodel_data,
      'serial_no' => 'ART2024F2YZ',
      'part_id' => 18,
      'device_id' => 10,
      'tags' => [],
      'change_perm' => 'yes'
    }
  end

  def build_partmodel_data
    {
      'media_type' => nil,
      'location' => '',
      'modelno' => 'PWR-C45-6000ACV',
      'total_count' => 2,
      'in_storage_rooms' => 0,
      'connectivity' => nil,
      'notes' => '',
      'connector_type' => nil,
      'partmodel_id' => 4,
      'manufacturer' => 'Cisco',
      'name' => '',
      'height' => nil,
      'in_transit' => 0,
      'used' => 2,
      'description' => '',
      'available' => 0,
      'port_template' => '{{port.prefix}}{{slot.number}}/{{port.number}}',
      'custom_fields' => [],
      'in_devices' => 2,
      'port_prefix' => '',
      'width' => nil,
      'in_storage_racks' => 0,
      'length' => '',
      'type' => 'psu',
      'partno' => '',
      'in_rma' => 0
    }
  end

  def build_d42_parts_index_response
    {
      'parts' => [build_d42_part_data],
      'total_count' => 1,
      'page' => 1,
      'per_page' => 50
    }
  end
end
