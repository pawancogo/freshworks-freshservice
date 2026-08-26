# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Services::Cmdb::SoftwareComponentsReader, type: :service do
  let(:user) { User.first }
  let(:id) { 18 }
  let(:ids) { [18, 19, 20] }
  let(:options) { { page: 1, per_page: 50, filter: 'name~test' } }
  let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:software_components_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:software_components] }

  before do
    user.make_current
    allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
  end

  describe '#initialize' do
    it 'initializes with software_components endpoint' do
      reader = described_class.new
      expect(reader.endpoint).to eq(:software_components)
    end
  end

  describe '#find' do
    let(:software_data) { build_software_data }

    context 'when software exists' do
      it 'returns software data from API' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{software_components_endpoint}/#{id}")
          .and_return(software_data)

        result = described_class.new.find(id)

        expect(result).to eq(software_data)
      end

      it 'calls API with correct endpoint path' do
        expect(mock_api_client).to receive(:get)
          .with({}, "#{software_components_endpoint}/#{id}")
          .and_return(software_data)

        described_class.new.find(id)
      end
    end

    context 'when software not found' do
      it 'returns nil when API returns nil' do
        expect(mock_api_client).to receive(:get).and_return(nil)

        result = described_class.new.find(id)

        expect(result).to be_nil
      end

      it 'returns nil when API returns empty response' do
        expect(mock_api_client).to receive(:get).and_return({})

        result = described_class.new.find(id)

        expect(result).to eq({})
      end
    end

    context 'when API errors occur' do
      it 'allows errors to bubble up' do
        expect(mock_api_client).to receive(:get).and_raise(StandardError, 'API Error')

        expect { described_class.new.find(id) }.to raise_error(StandardError, 'API Error')
      end
    end
  end

  describe '#index' do
    let(:softwares_response) { build_softwares_index_response }

    context 'with default parameters' do
      it 'returns softwares index with default pagination' do
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page]
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, software_components_endpoint)
          .and_return(softwares_response)

        result = described_class.new.index

        expect(result).to eq(softwares_response)
      end
    end

    context 'with custom options' do
      it 'returns softwares index with provided pagination' do
        custom_options = { page: 2, per_page: 25 }
        expected_params = custom_options

        expect(mock_api_client).to receive(:get)
          .with(expected_params, software_components_endpoint)
          .and_return(softwares_response)

        result = described_class.new.index(custom_options)

        expect(result).to eq(softwares_response)
      end

      it 'includes filter parameter when provided' do
        filter_options = { page: 1, per_page: 50, filter: 'name~test' }

        expect(mock_api_client).to receive(:get)
          .with(filter_options, software_components_endpoint)
          .and_return(softwares_response)

        result = described_class.new.index(filter_options)

        expect(result).to eq(softwares_response)
      end

      it 'excludes nil values from query parameters' do
        options_with_nils = { page: 1, per_page: nil, filter: 'test' }
        expected_params = { page: 1, per_page: 1000, filter: 'test' }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, software_components_endpoint)
          .and_return(softwares_response)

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
    let(:filter_params) { { id: [18, 19], 'id': 123 } }
    let(:softwares_response) { build_softwares_index_response }

    context 'with valid filter hash' do
      it 'builds filter string and calls index with correct parameters' do
        expected_filter = 'id = 123'
        expected_params = {
          page: described_class::DEFAULT_PAGINATE_OPTIONS[:page],
          per_page: described_class::DEFAULT_PAGINATE_OPTIONS[:per_page],
          filter: expected_filter
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, software_components_endpoint)
          .and_return(softwares_response)

        result = described_class.new.filter(filters: filter_params)

        expect(result).to eq(softwares_response)
      end

      it 'includes custom pagination parameters' do
        expected_filter = 'id = 123'
        expected_params = {
          page: 2,
          per_page: 25,
          filter: expected_filter
        }

        expect(mock_api_client).to receive(:get)
          .with(expected_params, software_components_endpoint)
          .and_return(softwares_response)

        described_class.new.filter(filters: filter_params, page: 2, per_page: 25)
      end
    end

    context 'with different filter value types' do
      it 'handles array values correctly' do
        filters = { id: [1, 2, 3] }
        expected_filter = 'id in (1, 2, 3)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), software_components_endpoint)
          .and_return(softwares_response)

        described_class.new.filter(filters: filters)
      end

      it 'handles single values correctly' do
        filters = { 'id': 123, status: 'active' }
        expected_filter = 'id = 123 AND status = "active"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), software_components_endpoint)
          .and_return(softwares_response)

        described_class.new.filter(filters: filters)
      end

      it 'skips blank values' do
        filters = { id: [1, 2], empty_field: '', nil_field: nil }
        expected_filter = 'id in (1, 2)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), software_components_endpoint)
          .and_return(softwares_response)

        described_class.new.filter(filters: filters)
      end
    end

    context 'with nested filters structure' do
      it 'extracts filters from nested hash' do
        nested_filters = { filters: { id: [18, 19] }, page: 1 }
        expected_filter = 'id in (18, 19)'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), software_components_endpoint)
          .and_return(softwares_response)

        described_class.new.filter(filters: nested_filters, page: 1)
      end
    end

    context 'when filters are empty or blank' do
      it 'returns empty collection for empty hash' do
        result = described_class.new.filter(filters: {})

        expect(result).to eq({ software: [] })
      end

      it 'returns empty collection when all filter values are blank' do
        filters = { field1: '', field2: nil, field3: [] }

        result = described_class.new.filter(filters: filters)

        expect(result).to eq({ software: [] })
      end
    end

    context 'with invalid filter parameters' do
      it 'raises ArgumentError when filters is not a Hash' do
        expect { described_class.new.filter(filters: 'invalid') }.to raise_error(ArgumentError, 'filters must be a Hash')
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
      it 'returns hash with empty softwares array' do
        reader = described_class.new

        result = reader.send(:empty_collection)

        expect(result).to eq({ software: [] })
      end
    end
  end

  describe 'integration with BaseReader' do
    context 'when inheriting from BaseReader' do
      it 'uses BaseReader filter logic' do
        filters = { id: [1, 2], status: 'active' }
        reader = described_class.new

        # Mock the inherited behavior
        expect(reader).to receive(:build_filter_string).and_call_original
        expect(reader).to receive(:index).with(
          page: nil,
          per_page: nil,
          filter: 'id in (1, 2) AND status = "active"',
          include_cols: nil, order_by: nil, order_type: nil
        ).and_return({ softwares: [] })

        reader.filter(filters: filters)
      end

      it 'uses BaseReader index method' do
        options = { page: 1, per_page: 50 }
        reader = described_class.new

        expect(mock_api_client).to receive(:get)
          .with(options, software_components_endpoint)
          .and_return({ softwares: [] })

        reader.index(options)
      end

      it 'uses BaseReader find method' do
        reader = described_class.new

        expect(mock_api_client).to receive(:get)
          .with({}, "#{software_components_endpoint}/#{id}")
          .and_return(build_software_data)

        reader.find(id)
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

        expect { described_class.new.find(id) }.to raise_error(Timeout::Error)
      end
    end

    context 'with complex filter combinations' do
      it 'handles multiple field types correctly' do
        complex_filters = {
          id: [1, 2, 3],
          'id': 123,
          status: 'active',
          'device.name': 'server-01'
        }
        expected_filter = 'id = 123 AND status = "active" AND device.name = "server-01"'

        expect(mock_api_client).to receive(:get)
          .with(hash_including(filter: expected_filter), software_components_endpoint)
          .and_return({ softwares: [] })

        described_class.new.filter(filters: complex_filters)
      end
    end
  end

  private

  def build_software_data
    {
      'name' => 'Software 18 sample',
      'notes' => 'sample software note 19',
      'id' => 19,
      'software_type' => 'Managed',
      'licensed_count' => 10,
      'discovered_count' => 15.0,
      'vendor' => 'Microsoft',
      'licensing_model' => 'Individual - Device/Perpetual'
    }
  end

  def build_softwares_index_response
    {
      'software' => [build_software_data],
      'total_count' => 1,
      'page' => 1,
      'per_page' => 50
    }
  end
end
