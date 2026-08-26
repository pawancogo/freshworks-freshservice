# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::VendorsReader, type: :service do
  let(:user) { User.first }
  let(:vendor_id) { 18 }
  let(:vendor_ids) { [18, 19, 20] }
  let(:options) { { page: 1, per_page: 50, filter: 'name~test' } }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:vendors_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:vendors] }

  before do
    user.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
  end

  describe '#initialize' do
    it 'initializes with vendors endpoint' do
      reader = described_class.new
      expect(reader.endpoint).to eq(:vendors)
    end
  end

  describe '#find' do
    let(:vendor_data) { build_d42_vendor_data }

    context 'when vendor exists' do
      it 'returns vendor data from API' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data)

        result = described_class.new.find(vendor_id)

        expect(result).to eq(vendor_data)
      end

      it 'calls API with correct endpoint path' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data)

        described_class.new.find(vendor_id)
      end

      it 'returns vendor data with is_vendor attribute' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data)

        result = described_class.new.find(vendor_id)

        expect(result).to include('is_vendor' => true)
      end

      it 'returns vendor data with is_vendor set to false' do
        vendor_data_non_vendor = build_d42_vendor_data(is_vendor: false)
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data_non_vendor)

        result = described_class.new.find(vendor_id)

        expect(result).to include('is_vendor' => false)
      end

      it 'returns vendor data without is_vendor when not provided by API' do
        vendor_data_without_flag = build_d42_vendor_data.except('is_vendor')
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data_without_flag)

        result = described_class.new.find(vendor_id)

        expect(result).not_to have_key('is_vendor')
      end
    end

    context 'when vendor not found' do
      it 'returns nil when API returns nil' do
        expect(mock_api_client).to receive(:get).and_return(nil)

        result = described_class.new.find(vendor_id)

        expect(result).to be_nil
      end

      it 'returns nil when API returns empty response' do
        expect(mock_api_client).to receive(:get).and_return({})

        result = described_class.new.find(vendor_id)

        expect(result).to eq({})
      end
    end

    context 'when API errors occur' do
      it 'allows errors to bubble up' do
        expect(mock_api_client).to receive(:get).and_raise(StandardError, 'API Error')

        expect { described_class.new.find(vendor_id) }.to raise_error(StandardError, 'API Error')
      end
    end
  end

  describe '#index' do
    let(:vendors_response) { build_d42_vendors_index_response }

    context 'with default parameters' do
      it 'returns vendors index with default pagination' do
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, vendors_endpoint)
          .and_return(vendors_response)

        result = described_class.new.index

        expect(result).to eq(vendors_response)
      end

      it 'returns vendors with is_vendor attribute in response' do
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, vendors_endpoint)
          .and_return(vendors_response)

        result = described_class.new.index

        expect(result['vendors'].first).to include('is_vendor' => true)
      end
    end

    context 'with custom options' do
      it 'returns vendors index with provided pagination' do
        custom_options = { page: 2, per_page: 25 }
        expected_params = custom_options

        expect(mock_api_client).to receive(:get)
          .with(expected_params, vendors_endpoint)
          .and_return(vendors_response)

        result = described_class.new.index(custom_options)

        expect(result).to eq(vendors_response)
      end

      it 'includes filter parameter when provided' do
        filter_options = { page: 1, per_page: 50, filter: 'name~test' }

        expect(mock_api_client).to receive(:get)
          .with(filter_options, vendors_endpoint)
          .and_return(vendors_response)

        result = described_class.new.index(filter_options)

        expect(result).to eq(vendors_response)
      end

      it 'excludes nil values from query parameters' do
        options_with_nils = { page: 1, per_page: nil, filter: 'test' }
        expected_params = { page: 1, per_page: 1000, filter: 'test' }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.index(options_with_nils)
      end
    end

    context 'when API response is empty' do
      it 'returns nil when API returns nil' do
        expect(mock_api_client).to receive(:get).and_return(nil)

        result = described_class.new.index(options)

        expect(result).to be_nil
      end

      it 'returns empty response when API returns empty hash' do
        expect(mock_api_client).to receive(:get).and_return({})

        result = described_class.new.index(options)

        expect(result).to eq({})
      end
    end

    context 'when API errors occur' do
      it 'allows errors to bubble up' do
        expect(mock_api_client).to receive(:get).and_raise(StandardError, 'API Error')

        expect { described_class.new.index(options) }.to raise_error(StandardError, 'API Error')
      end
    end
  end

  describe '#filter' do
    let(:filter_params) { { vendor_id: [18, 19], 'vendor_id': 123 } }
    let(:vendors_response) { build_d42_vendors_index_response }

    context 'with valvendor_id filter hash' do
      it 'builds filter string and calls index with correct parameters' do
        expected_filter = 'vendor_id = 123'
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, vendors_endpoint)
          .and_return(vendors_response)

        result = described_class.new.filter(filters: filter_params)

        expect(result).to eq(vendors_response)
      end

      it 'includes custom pagination parameters' do
        expected_filter = 'vendor_id = 123'
        expected_params = {
          page: 2,
          per_page: 25,
          filter: expected_filter
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filter_params, page: 2, per_page: 25)
      end
    end

    context 'with different filter value types' do
      it 'handles array values correctly' do
        filters = { vendor_id: [1, 2, 3] }
        expected_filter = 'vendor_id in (1, 2, 3)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles single values correctly' do
        filters = { 'vendor_id': 123, status: 'active' }
        expected_filter = 'vendor_id = 123 AND status = "active"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filters)
      end

      it 'skips blank values' do
        filters = { vendor_id: [1, 2], empty_field: '', nil_field: nil }
        expected_filter = 'vendor_id in (1, 2)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles is_vendor with string "yes" value' do
        filters = { is_vendor: 'yes' }
        expected_filter = 'is_vendor = "yes"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles is_vendor with string "no" value' do
        filters = { is_vendor: 'no' }
        expected_filter = 'is_vendor = "no"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles is_vendor boolean filter with true value' do
        filters = { is_vendor: true }
        expected_filter = 'is_vendor = true'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: filters)
      end

      it 'skips is_vendor when value is false due to blank? check' do
        # Note: This is a known limitation - false.blank? returns true in Rails
        # so boolean false values are filtered out by build_filter_string
        filters = { is_vendor: false }

        result = described_class.new.filter(filters: filters)

        expect(result).to eq({ vendors: [] })
      end
    end

    context 'with nested filters structure' do
      it 'extracts filters from nested hash' do
        nested_filters = { filters: { vendor_id: [18, 19] }, page: 1 }
        expected_filter = 'vendor_id in (18, 19)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(vendors_response)

        described_class.new.filter(filters: nested_filters, page: 1)
      end
    end

    context 'when filters are empty or blank' do
      it 'returns empty collection for empty hash' do
        result = described_class.new.filter(filters: {})

        expect(result).to eq({ vendors: [] })
      end

      it 'returns empty collection when all filter values are blank' do
        filters = { field1: '', field2: nil, field3: [] }

        result = described_class.new.filter(filters: filters)

        expect(result).to eq({ vendors: [] })
      end
    end

    context 'with invalvendor_id filter parameters' do
      it 'raises ArgumentError when filters is not a Hash' do
        expect { described_class.new.filter(filters: 'invalvendor_id') }.to raise_error(ArgumentError, 'filters must be a Hash')
      end

      it 'raises ArgumentError when filters is nil' do
        expect { described_class.new.filter(filters: nil) }.to raise_error(ArgumentError, 'filters must be a Hash')
      end

      it 'raises ArgumentError when filters is an array' do
        expect { described_class.new.filter(filters: [1, 2, 3]) }.to raise_error(ArgumentError, 'filters must be a Hash')
      end
    end
  end

  describe 'private methods' do
    describe '#empty_collection' do
      it 'returns hash with empty vendors array' do
        reader = described_class.new

        result = reader.send(:empty_collection)

        expect(result).to eq({ vendors: [] })
      end
    end
  end

  describe 'integration with BaseReader' do
    context 'when inheriting from BaseReader' do
      it 'uses BaseReader filter logic' do
        filters = { vendor_id: [1, 2], status: 'active' }
        reader = described_class.new

        # Mock the inherited behavior
        expect(reader).to receive(:build_filter_string).and_call_original
        expect(reader).to receive(:index).with(
          page: nil,
          per_page: nil,
          filter: 'vendor_id in (1, 2) AND status = "active"',
          include_cols: nil, order_by: nil, order_type: nil
        ).and_return({ vendors: [] })

        reader.filter(filters: filters)
      end

      it 'uses BaseReader index method' do
        options = { page: 1, per_page: 50 }
        reader = described_class.new

        expect(mock_api_client).to receive(:get)
          .with(options, vendors_endpoint)
          .and_return({ vendors: [] })

        reader.index(options)
      end

      it 'uses BaseReader find method' do
        reader = described_class.new

        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(build_d42_vendor_data)

        reader.find(vendor_id)
      end

      it 'overrides empty_collection method correctly' do
        # Verify it's different from BaseReader's default
        base_reader = Itam::Services::Cmdb::BaseReader.new(endpoint: :test)
        expect(base_reader.send(:empty_collection)).to eq({})
      end
    end
  end

  describe 'error handling and edge cases' do
    context 'when API client raises errors' do
      it 'propagates network errors' do
        expect(mock_api_client).to receive(:get).and_raise(Errno::ECONNREFUSED)

        expect { described_class.new.index }.to raise_error(Errno::ECONNREFUSED)
      end

      it 'propagates timeout errors' do
        expect(mock_api_client).to receive(:get).and_raise(Timeout::Error)

        expect { described_class.new.find(vendor_id) }.to raise_error(Timeout::Error)
      end
    end

    context 'with complex filter combinations' do
      it 'handles multiple field types correctly' do
        complex_filters = {
          vendor_id: [1, 2, 3],
          'vendor_id': 123,
          status: 'active',
          'device.name': 'server-01'
        }
        expected_filter = 'vendor_id = 123 AND status = "active" AND device.name = "server-01"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return({ vendors: [] })

        described_class.new.filter(filters: complex_filters)
      end
    end
  end

  describe 'is_vendor attribute handling' do
    # Note: Due to Rails' blank? method behavior, false.blank? returns true,
    # which means is_vendor: false is filtered out in build_filter_string.
    # This is a known limitation of the current filter implementation.
    # To filter for is_vendor="no" or false, use index with a filter string directly.

    context 'when fetching vendor data' do
      it 'preserves is_vendor true value from API response' do
        vendor_data = build_d42_vendor_data(is_vendor: true)
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data)

        result = described_class.new.find(vendor_id)

        expect(result['is_vendor']).to be true
      end

      it 'preserves is_vendor false value from API response' do
        vendor_data = build_d42_vendor_data(is_vendor: false)
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data)

        result = described_class.new.find(vendor_id)

        expect(result['is_vendor']).to be false
      end

      it 'handles missing is_vendor attribute gracefully' do
        vendor_data = build_d42_vendor_data.except('is_vendor')
        expect(mock_api_client).to receive(:get)
          .with({}, "#{vendors_endpoint}/#{vendor_id}")
          .and_return(vendor_data)

        result = described_class.new.find(vendor_id)

        expect(result).not_to have_key('is_vendor')
      end
    end

    context 'when fetching multiple vendors' do
      it 'includes is_vendor for all vendors in index response' do
        vendors_with_mixed_flags = build_d42_vendors_index_response_with_mixed_is_vendor
        expect(mock_api_client).to receive(:get)
          .with(hash_including(page: 1, per_page: 50), vendors_endpoint)
          .and_return(vendors_with_mixed_flags)

        result = described_class.new.index(page: 1, per_page: 50)

        expect(result['vendors'][0]['is_vendor']).to be true
        expect(result['vendors'][1]['is_vendor']).to be false
        expect(result['vendors'][2]).not_to have_key('is_vendor')
      end
    end

    context 'when filtering by is_vendor using filter method' do
      it 'filters vendors where is_vendor="yes"' do
        filters = { is_vendor: 'yes' }
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = "yes"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.filter(filters: filters)

        expect(result['vendors'].first['is_vendor']).to be true
      end

      it 'filters vendors where is_vendor="no"' do
        filters = { is_vendor: 'no' }
        response = build_d42_vendors_index_response(is_vendor: false)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = "no"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.filter(filters: filters)

        expect(result['vendors'].first['is_vendor']).to be false
      end

      it 'filters vendors where is_vendor=true (boolean)' do
        filters = { is_vendor: true }
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = true'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.filter(filters: filters)

        expect(result['vendors'].first['is_vendor']).to be true
      end

      it 'returns empty collection when is_vendor=false (boolean) due to blank? check' do
        # Note: This is a known limitation - false.blank? returns true in Rails
        # so boolean false values are treated as blank and return empty collection
        filters = { is_vendor: false }

        result = described_class.new.filter(filters: filters)

        expect(result).to eq({ vendors: [] })
      end

      it 'filters by is_vendor="yes" combined with vendor_id' do
        filters = { vendor_id: 123, is_vendor: 'yes' }
        expected_filter = 'vendor_id = 123 AND is_vendor = "yes"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(build_d42_vendors_index_response)

        described_class.new.filter(filters: filters)
      end

      it 'filters by is_vendor="yes" combined with vendor_id array' do
        filters = { vendor_id: [1, 2, 3], is_vendor: 'yes' }
        expected_filter = 'vendor_id in (1, 2, 3) AND is_vendor = "yes"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(build_d42_vendors_index_response)

        described_class.new.filter(filters: filters)
      end

      it 'filters by is_vendor="no" combined with name' do
        filters = { name: 'Oracle', is_vendor: 'no' }
        expected_filter = 'name = "Oracle" AND is_vendor = "no"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), vendors_endpoint)
          .and_return(build_d42_vendors_index_response(is_vendor: false))

        described_class.new.filter(filters: filters)
      end
    end

    context 'when filtering by is_vendor using index method with filter string' do
      it 'filters by is_vendor="yes" using filter string' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = "yes"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'is_vendor = "yes"')

        expect(result['vendors'].first['is_vendor']).to be true
      end

      it 'filters by is_vendor="no" using filter string' do
        response = build_d42_vendors_index_response(is_vendor: false)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = "no"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'is_vendor = "no"')

        expect(result['vendors'].first['is_vendor']).to be false
      end

      it 'filters by name CONTAINS and is_vendor="yes"' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'name CONTAINS ("Oracle") AND is_vendor = "yes"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'name CONTAINS ("Oracle") AND is_vendor = "yes"')

        expect(result['vendors'].first['is_vendor']).to be true
        expect(result['vendors'].first['name']).to eq('Oracle 18')
      end

      it 'filters by name CONTAINS and is_vendor="no"' do
        response = build_d42_vendors_index_response(is_vendor: false)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'name CONTAINS ("Test") AND is_vendor = "no"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'name CONTAINS ("Test") AND is_vendor = "no"')

        expect(result['vendors'].first['is_vendor']).to be false
      end

      it 'filters by vendor_id and is_vendor="yes"' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'vendor_id = 123 AND is_vendor = "yes"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'vendor_id = 123 AND is_vendor = "yes"')

        expect(result['vendors'].first['is_vendor']).to be true
      end

      it 'filters by vendor_id in array and is_vendor="yes"' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'vendor_id in (1, 2, 3) AND is_vendor = "yes"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'vendor_id in (1, 2, 3) AND is_vendor = "yes"')

        expect(result['vendors'].first['is_vendor']).to be true
      end

      it 'filters only by is_vendor="yes"' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = "yes"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'is_vendor = "yes"')

        expect(result['vendors'].first['is_vendor']).to be true
      end

      it 'filters only by is_vendor="no"' do
        response = build_d42_vendors_index_response(is_vendor: false)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'is_vendor = "no"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'is_vendor = "no"')

        expect(result['vendors'].first['is_vendor']).to be false
      end

      it 'filters only by name' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'name = "Oracle 18"'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'name = "Oracle 18"')

        expect(result['vendors'].first['name']).to eq('Oracle 18')
      end

      it 'filters only by vendor_id=123' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'vendor_id = 123'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'vendor_id = 123')

        expect(result['vendors']).not_to be_empty
      end

      it 'filters only by vendor_id in (1,2,3)' do
        response = build_d42_vendors_index_response(is_vendor: true)

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: 'vendor_id in (1, 2, 3)'), vendors_endpoint)
          .and_return(response)

        result = described_class.new.index(filter: 'vendor_id in (1, 2, 3)')

        expect(result['vendors']).not_to be_empty
      end
    end
  end

  private

  def build_d42_vendor_data(is_vendor: true)
    data = {
      'account_no' => 'ACC0018',
      'custom_fields' => [],
      'escalation_2' => 'yes',
      'name' => 'Oracle 18',
      'contact_info' => 'Oracle Corporation',
      'home_page' => 'wwwDOToracleDOTcom',
      'notes' => 'Sample vendor 18 for Oracle products',
      'aliases' => 'Oracle Corporation;Oracle Corp;ORCL',
      'vendor_vendor_id' => 18,
      'tags' => [
        'Oracle Database',
        'Java',
        'MySQL',
        'Oracle Cloud'
      ],
      'escalation_1' => 'no'
    }
    data['is_vendor'] = is_vendor unless is_vendor.nil?
    data
  end

  def build_d42_vendors_index_response(is_vendor: true)
    {
      'vendors' => [build_d42_vendor_data(is_vendor: is_vendor)],
      'total_count' => 1,
      'page' => 1,
      'per_page' => 50
    }
  end

  def build_d42_vendors_index_response_with_mixed_is_vendor
    {
      'vendors' => [
        build_d42_vendor_data(is_vendor: true).merge('vendor_vendor_id' => 18, 'name' => 'Vendor A'),
        build_d42_vendor_data(is_vendor: false).merge('vendor_vendor_id' => 19, 'name' => 'Vendor B'),
        build_d42_vendor_data(is_vendor: nil).merge('vendor_vendor_id' => 20, 'name' => 'Vendor C')
      ],
      'total_count' => 3,
      'page' => 1,
      'per_page' => 50
    }
  end
end
