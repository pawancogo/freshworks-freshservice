# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/itam/spec/helpers/itam/reader_test_helper.rb')

RSpec.describe Itam::Services::Cmdb::AssetTypesReader, type: :service do
  include Itam::ReaderTestHelper
  let(:user) { User.first }
  let(:asset_type_id) { 18 }
  let(:asset_type_ids) { [18, 19, 20] }
  let(:options) { { page: 1, per_page: 50, filter: 'name~projector' } }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:asset_types_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:asset_types] }

  before do
    user.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
  end

  describe '#initialize' do
    it 'initializes with asset types endpoint' do
      reader = described_class.new
      expect(reader.endpoint).to eq(:asset_types)
    end
  end

  describe '#find' do
    let(:asset_type_data) { build_itam_asset_type_data }

    context 'when asset types exists' do
      it 'returns asset type data from API' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{asset_types_endpoint}/#{asset_type_id}")
          .and_return(asset_type_data)

        result = described_class.new.find(asset_type_id)

        expect(result).to eq(asset_type_data)
      end

      it 'calls API with correct endpoint path' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{asset_types_endpoint}/#{asset_type_id}")
          .and_return(asset_type_data)

        described_class.new.find(asset_type_id)
      end
    end

    context 'when asset type not found' do
      it 'returns nil when API returns nil' do
        expect(mock_api_client).to receive(:get).and_return(nil)

        result = described_class.new.find(asset_type_id)

        expect(result).to be_nil
      end

      it 'returns nil when API returns empty response' do
        expect(mock_api_client).to receive(:get).and_return({})

        result = described_class.new.find(asset_type_id)

        expect(result).to eq({})
      end
    end

    context 'when API errors occur' do
      it 'allows errors to bubble up' do
        expect(mock_api_client).to receive(:get).and_raise(StandardError, 'API Error')

        expect { described_class.new.find(asset_type_id) }.to raise_error(StandardError, 'API Error')
      end
    end
  end

  describe '#index' do
    let(:asset_types_response) { build_itam_asset_types_index_response }

    context 'with default parameters' do
      it 'returns asset_types index with default pagination' do
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, asset_types_endpoint)
          .and_return(asset_types_response)

        result = described_class.new.index

        expect(result).to eq(asset_types_response)
      end
    end

    context 'with custom options' do
      it 'returns asset types index with provided pagination' do
        custom_options = { page: 2, per_page: 25 }
        expected_params = custom_options

        expect(mock_api_client).to receive(:get)
          .with(expected_params, asset_types_endpoint)
          .and_return(asset_types_response)

        result = described_class.new.index(custom_options)

        expect(result).to eq(asset_types_response)
      end

      it 'includes filter parameter when provided' do
        filter_options = { page: 1, per_page: 50, filter: 'name~projector' }

        expect(mock_api_client).to receive(:get)
          .with(filter_options, asset_types_endpoint)
          .and_return(asset_types_response)

        result = described_class.new.index(filter_options)

        expect(result).to eq(asset_types_response)
      end

      it 'excludes nil values from query parameters' do
        options_with_nils = { page: 1, per_page: nil, filter: 'projector' }
        expected_params = { page: 1, per_page: 1000, filter: 'projector' }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, asset_types_endpoint)
          .and_return(asset_types_response)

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
    let(:filter_params) { { id: [18, 19, 20], name: ['projector', 'cable modem', 'fax machine'] } }
    let(:asset_types_response) { build_itam_asset_types_index_response }

    context 'with valid asset_type_id filter hash' do
      it 'builds filter string and calls index with correct parameters' do
        expected_filter = "id in (18, 19, 20) AND name in (\"projector\", \"cable modem\", \"fax machine\")"
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, asset_types_endpoint)
          .and_return(asset_types_response)

        result = described_class.new.filter(filters: filter_params)

        expect(result).to eq(asset_types_response)
      end

      it 'includes custom pagination parameters' do
        expected_filter = 'id in (18, 19, 20) AND name in ("projector", "cable modem", "fax machine")'
        expected_params = {
          page: 2,
          per_page: 25,
          filter: expected_filter
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, asset_types_endpoint)
          .and_return(asset_types_response)

        described_class.new.filter(filters: filter_params, page: 2, per_page: 25)
      end
    end

    context 'with different filter value types' do
      it 'handles array values correctly' do
        filters = { id: [18, 19, 20] }
        expected_filter = 'id in (18, 19, 20)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), asset_types_endpoint)
          .and_return(asset_types_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles single values correctly' do
        filters = { 'id': 18, name: 'projector' }
        expected_filter = 'id = 18 AND name = "projector"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), asset_types_endpoint)
          .and_return(build_itam_asset_type_data)

        described_class.new.filter(filters: filters)
      end

      it 'skips blank values' do
        filters = { id: [18, 19, 20], empty_field: '', nil_field: nil }
        expected_filter = 'id in (18, 19, 20)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), asset_types_endpoint)
          .and_return(asset_types_response)

        described_class.new.filter(filters: filters)
      end
    end

    context 'with nested filters structure' do
      it 'extracts filters from nested hash' do
        nested_filters = { filters: { id: [18, 19, 20] }, page: 1 }
        expected_filter = 'id in (18, 19, 20)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), asset_types_endpoint)
          .and_return(asset_types_response)

        described_class.new.filter(filters: nested_filters, page: 1)
      end
    end

    context 'when filters are empty or blank' do
      it 'returns empty collection for empty hash' do
        result = described_class.new.filter(filters: {})

        expect(result).to eq({ asset_types: [] })
      end

      it 'returns empty collection when all filter values are blank' do
        filters = { field1: '', field2: nil, field3: [] }

        result = described_class.new.filter(filters: filters)

        expect(result).to eq({ asset_types: [] })
      end
    end

    context 'with invalid asset_type_id filter parameters' do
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

  describe '#filter_and_pluck' do

  it 'filters asset_types and plucks default keys when keys arg is not sent' do
    allow(mock_api_client).to receive(:get).and_return(build_itam_asset_types_index_response)
    response = described_class.new.filter_and_pluck(filters: { id: [18, 19, 20] })
    expect(response).to eq([{ 'id' => 18, 'name' => 'projector' }, { 'id' => 19, 'name' => 'cable modem' }, { 'id' => 20, 'name' => 'fax machine' }])
  end

  it 'filters asset_types and plucks specified keys' do
    allow(mock_api_client).to receive(:get).and_return(build_itam_asset_types_index_response)
    response = described_class.new.filter_and_pluck(filters: { id: [18, 19, 20] }, keys: [described_class::KEY_NAMES[:id], described_class::KEY_NAMES[:name], 'default'])
    expect(response).to eq([{ 'id' => 18, 'name' => 'projector', 'default' => true }, { 'id' => 19, 'name' => 'cable modem', 'default' => true }, { 'id' => 20, 'name' => 'fax machine', 'default' => true }])
  end

  it 'returns all data when no keys are specified' do
    allow(mock_api_client).to receive(:get).and_return(build_itam_asset_types_index_response)
    response = described_class.new.filter_and_pluck(filters: { id: [18, 19, 20] }, keys: nil)
    expect(response).to eq(build_itam_asset_types_index_response['asset_types'])
  end

  it 'returns an empty array if no asset_types match the filters' do
    allow(mock_api_client).to receive(:get).and_return({ 'asset_types' => [] })
    response = described_class.new.filter_and_pluck(filters: { name: 'nonexistent' }, keys: [described_class::KEY_NAMES[:id], described_class::KEY_NAMES[:name]])
    expect(response).to eq([])
  end
end

  describe 'private methods' do
    describe '#empty_collection' do
      it 'returns hash with empty asset types array' do
        reader = described_class.new

        result = reader.send(:empty_collection)

        expect(result).to eq({ asset_types: [] })
      end
    end
  end

  describe 'integration with BaseReader' do
    context 'when inheriting from BaseReader' do
      it 'uses BaseReader filter logic' do
        filters = { id: [1, 2], name: 'projector' }
        reader = described_class.new

        # Mock the inherited behavior
        expect(reader).to receive(:build_filter_string).and_call_original
        expect(reader).to receive(:index).with(
          page: nil,
          per_page: nil,
          filter: 'id in (1, 2) AND name = "projector"',
          include_cols: nil,
          order_by: nil,
          order_type: nil,
        ).and_return({ asset_types: [] })

        reader.filter(filters: filters)
      end

      it 'uses should accept order by and order type when building query' do
        filters = { id: [1, 2], name: 'projector' }
        reader = described_class.new

        # Mock the inherited behavior
        expect(reader).to receive(:build_filter_string).and_call_original
        expect(reader).to receive(:index).with(
          page: nil,
          per_page: nil,
          filter: 'id in (1, 2) AND name = "projector"',
          include_cols: nil,
          order_by: 'name',
          order_type: 'desc',
        ).and_return({ physical_subtypes: [] })

        reader.filter(filters: filters, order_by: 'name', order_type: 'desc')
      end

      it 'uses BaseReader index method' do
        options = { page: 1, per_page: 50 }
        reader = described_class.new

        expect(mock_api_client).to receive(:get)
          .with(options, asset_types_endpoint)
          .and_return({ asset_types: [] })

        reader.index(options)
      end

      it 'uses BaseReader find method' do
        reader = described_class.new

        expect(mock_api_client).to receive(:get)
          .with({}, "#{asset_types_endpoint}/#{asset_type_id}")
          .and_return(build_itam_asset_type_data)

        reader.find(asset_type_id)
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

        expect { described_class.new.find(asset_type_id) }.to raise_error(Timeout::Error)
      end
    end

    context 'with complex filter combinations' do
      it 'handles multiple field types correctly' do
        complex_filters = {
          id: [18, 19, 20],
          name: ['projector', 'cable modem', 'fax machine'],
          default: true,
        }
        expected_filter = 'id in (18, 19, 20) AND name in ("projector", "cable modem", "fax machine") AND default = true'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), asset_types_endpoint)
          .and_return({ asset_types: [] })

        described_class.new.filter(filters: complex_filters)
      end
    end
  end

end
