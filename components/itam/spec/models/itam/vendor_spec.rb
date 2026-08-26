# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Vendor, type: :model do
  include Cmdb::VendorHelper
  let(:vendor_data) do
    {
      'account_no' => 'ACC0018',
      'custom_fields' => [],
      'escalation_2' => 'yes',
      'name' => 'Oracle 18',
      'contact_info' => 'Oracle Corporation',
      'home_page' => 'wwwDOToracleDOTcom',
      'notes' => 'Sample vendor 18 for Oracle products',
      'aliases' => 'Oracle Corporation;Oracle Corp;ORCL',
      'vendor_id' => 18,
      'tags' => [
        'Oracle Database',
        'Java',
        'MySQL',
        'Oracle Cloud'
      ],
      'escalation_1' => 'no',
      'is_vendor' => true
    }
  end

  let(:vendors_reader) { instance_double(Itam::Services::Cmdb::VendorsReader) }

  before do
    allow(Itam::Services::Cmdb::VendorsReader).to receive(:new).and_return(vendors_reader)
  end

  describe '.filter' do
    let(:filter_params) { { id: [18, 19] } }
    let(:vendors_response) { { 'vendors' => [vendor_data, vendor_data.merge('vendor_id' => 19, 'name' => 'Oracle 19')] } }

    context 'with valid filter response' do
      it 'returns filtered vendors' do
        allow(vendors_reader).to receive(:filter).and_return(vendors_response)

        vendors = described_class.filter(filter_params)

        expect(vendors).to be_an(Array)
        expect(vendors.size).to eq(2)
        expect(vendors.first).to be_a(described_class)
        expect(vendors.first.vendor_id).to eq('18')
        expect(vendors.last.vendor_id).to eq('19')
      end

      it 'passes correct parameters to VendorsReader#filter' do
        expect(vendors_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: nil
        ).and_return(vendors_response)

        described_class.filter(filter_params)
      end

      it 'passes page and per_page parameters to VendorsReader#filter' do
        expect(vendors_reader).to receive(:filter).with(
          filters: filter_params,
          page: 2,
          per_page: 10
        ).and_return(vendors_response)

        described_class.filter(filter_params, 2, 10)
      end

      it 'returns array of Vendor instances' do
        allow(vendors_reader).to receive(:filter).and_return(vendors_response)

        vendors = described_class.filter(filter_params)

        vendors.each do |vendor|
          expect(vendor).to be_a(Itam::Vendor)
        end
      end
    end

    context 'with empty or invalid filter response' do
      it 'returns empty array when response is nil' do
        allow(vendors_reader).to receive(:filter).and_return(nil)

        vendors = described_class.filter(filter_params)

        expect(vendors).to eq([])
      end

      it 'returns empty array when response is blank' do
        allow(vendors_reader).to receive(:filter).and_return('')

        vendors = described_class.filter(filter_params)

        expect(vendors).to eq([])
      end

      it 'returns empty array when vendors key is empty' do
        allow(vendors_reader).to receive(:filter).and_return({ 'vendors' => [] })

        vendors = described_class.filter(filter_params)

        expect(vendors).to eq([])
      end

      it 'returns empty array when vendors key is nil' do
        allow(vendors_reader).to receive(:filter).and_return({ 'vendors' => nil })

        vendors = described_class.filter(filter_params)

        expect(vendors).to eq([])
      end

      it 'returns empty array when vendors key is missing' do
        allow(vendors_reader).to receive(:filter).and_return({})

        vendors = described_class.filter(filter_params)

        expect(vendors).to eq([])
      end
    end

    context 'with default parameters' do
      it 'uses empty hash for filters when not provided' do
        expect(vendors_reader).to receive(:filter).with(
          filters: {},
          page: nil,
          per_page: nil
        ).and_return({ 'vendors' => [] })

        described_class.filter
      end
    end
  end

  describe '.find' do
    context 'when vendor exists with data' do
      it 'returns a new Vendor instance with data from VendorsReader' do
        allow(vendors_reader).to receive(:find).with(18).and_return(vendor_data)

        vendor = described_class.find(18)

        expect(vendor).to be_a(Itam::Vendor)
        expect(vendor.vendor_id).to eq('18')
        expect(vendor.name).to eq('Oracle 18')
        expect(vendor.is_vendor).to be true
      end

      it 'returns vendor with is_vendor set to false' do
        non_vendor_data = vendor_data.merge('is_vendor' => false)
        allow(vendors_reader).to receive(:find).with(99).and_return(non_vendor_data)

        vendor = described_class.find(99)

        expect(vendor).to be_a(Itam::Vendor)
        expect(vendor.is_vendor).to be false
      end

      it 'returns vendor with is_vendor as nil when not provided' do
        data_without_flag = vendor_data.except('is_vendor')
        allow(vendors_reader).to receive(:find).with(100).and_return(data_without_flag)

        vendor = described_class.find(100)

        expect(vendor).to be_a(Itam::Vendor)
        expect(vendor.is_vendor).to be_nil
      end
    end

    context 'when VendorsReader returns nil' do
      it 'returns nil' do
        allow(vendors_reader).to receive(:find).with(999).and_return(nil)

        vendor = described_class.find(999)

        expect(vendor).to be_nil
      end
    end

    context 'when VendorsReader returns blank data' do
      it 'returns nil for empty hash' do
        allow(vendors_reader).to receive(:find).with(999).and_return({})

        vendor = described_class.find(999)

        expect(vendor).to be_nil
      end

      it 'returns nil for empty string' do
        allow(vendors_reader).to receive(:find).with(999).and_return('')

        vendor = described_class.find(999)

        expect(vendor).to be_nil
      end

      it 'returns nil for whitespace' do
        allow(vendors_reader).to receive(:find).with(999).and_return('   ')

        vendor = described_class.find(999)

        expect(vendor).to be_nil
      end
    end
  end

  describe 'initialize' do
    context 'with string keys' do
      it 'filters known attributes from string keys' do
        attributes = {
          'vendor_id' => '123',
          'name' => 'Test Vendor',
          'is_vendor' => true,
          'unknown_attribute' => 'should be filtered',
          'another_unknown' => 'also filtered'
        }

        vendor = described_class.new(attributes)

        expect(vendor.vendor_id).to eq('123')
        expect(vendor.name).to eq('Test Vendor')
        expect(vendor.is_vendor).to be true
        expect(vendor).not_to respond_to(:unknown_attribute)
        expect(vendor).not_to respond_to(:another_unknown)
      end
    end

    context 'with symbol keys' do
      it 'filters known attributes from symbol keys' do
        attributes = {
          vendor_id: '456',
          name: 'Symbol Vendor',
          is_vendor: false,
          unknown_symbol: 'filtered',
          another_unknown_symbol: 'also filtered'
        }

        vendor = described_class.new(attributes)

        expect(vendor.vendor_id).to eq('456')
        expect(vendor.name).to eq('Symbol Vendor')
        expect(vendor.is_vendor).to be false
        expect(vendor).not_to respond_to(:unknown_symbol)
        expect(vendor).not_to respond_to(:another_unknown_symbol)
      end
    end

    context 'with mixed string and symbol keys' do
      it 'merges both string and symbol attributes correctly' do
        attributes = {
          'vendor_id' => '789',
          name: 'Mixed Keys Vendor',
          'is_vendor' => true,
          'unknown_string' => 'filtered',
          unknown_symbol: 'also filtered'
        }

        vendor = described_class.new(attributes)

        expect(vendor.vendor_id).to eq('789')
        expect(vendor.name).to eq('Mixed Keys Vendor')
        expect(vendor.is_vendor).to be true
      end
    end

    context 'with duplicate keys (string and symbol)' do
      it 'symbol values override string values' do
        attributes = {
          'vendor_id' => 'string_value',
          vendor_id: 'symbol_value',
          'name' => 'String Name',
          name: 'Symbol Name',
          'is_vendor' => false,
          is_vendor: true
        }

        vendor = described_class.new(attributes)

        expect(vendor.vendor_id).to eq('symbol_value')
        expect(vendor.name).to eq('Symbol Name')
        expect(vendor.is_vendor).to be true
      end
    end

    context 'with nil attributes' do
      it 'raises NoMethodError when attributes is nil' do
        expect { described_class.new(nil) }.to raise_error(NoMethodError, /undefined method.*slice.*for nil/)
      end
    end

    context 'with empty hash' do
      it 'handles empty hash attributes' do
        vendor = described_class.new({})

        expect(vendor.vendor_id).to be_nil
        expect(vendor.name).to be_nil
      end
    end

    context 'with only unknown attributes' do
      it 'filters out all unknown attributes' do
        attributes = {
          'completely_unknown' => 'value1',
          unknown_symbol: 'value2',
          'another_unknown' => 'value3'
        }

        vendor = described_class.new(attributes)

        expect(vendor.vendor_id).to be_nil
        expect(vendor.name).to be_nil
      end
    end
  end

  describe '#id' do
    it 'returns the vendor_id' do
      vendor = described_class.new(vendor_id: '18', name: 'Test Vendor')

      expect(vendor.id).to eq('18')
    end

    it 'returns nil when vendor_id is not set' do
      vendor = described_class.new(name: 'Test Vendor')

      expect(vendor.id).to be_nil
    end

    it 'returns empty string when vendor_id is empty string' do
      vendor = described_class.new(vendor_id: '', name: 'Test Vendor')

      expect(vendor.id).to eq('')
    end
  end

  describe '#as_json' do
    it 'returns the attributes hash' do
      vendor = described_class.new(vendor_data)

      json = vendor.as_json

      expect(json).to include(
                        'vendor_id' => '18',
                        'name' => 'Oracle 18',
                        'is_vendor' => true
                      )
    end

    it 'ignores options parameter' do
      vendor = described_class.new(vendor_id: '123', name: 'Test')

      json_with_options = vendor.as_json(only: [:name])
      json_without_options = vendor.as_json

      expect(json_with_options).to eq(json_without_options)
    end

    it 'returns all attributes including nil values' do
      vendor = described_class.new(vendor_id: '123')

      json = vendor.as_json

      expect(json).to have_key('vendor_id')
      expect(json).to have_key('name')
      expect(json).to have_key('is_vendor')
      expect(json['vendor_id']).to eq('123')
      expect(json['name']).to be_nil
      expect(json['is_vendor']).to be_nil
    end

    it 'includes is_vendor in json when set to true' do
      vendor = described_class.new(vendor_id: '123', name: 'Test', is_vendor: true)

      json = vendor.as_json

      expect(json['is_vendor']).to be true
    end

    it 'includes is_vendor in json when set to false' do
      vendor = described_class.new(vendor_id: '123', name: 'Test', is_vendor: false)

      json = vendor.as_json

      expect(json['is_vendor']).to be false
    end
  end

  describe '#try' do
    let(:vendor) { described_class.new(vendor_id: '18', name: 'Test Vendor', is_vendor: true) }

    context 'when method exists' do
      it 'calls the method and returns the result' do
        result = vendor.try(:name)

        expect(result).to eq('Test Vendor')
      end

      it 'calls method with nil value' do
        vendor_with_nil = described_class.new(vendor_id: '18')
        result = vendor_with_nil.try(:name)

        expect(result).to be_nil
      end

      it 'returns id via try(:id)' do
        expect(vendor.try(:id)).to eq('18')
      end

      it 'calls vendor_id method' do
        expect(vendor.try(:vendor_id)).to eq('18')
      end

      it 'calls is_vendor method and returns boolean' do
        expect(vendor.try(:is_vendor)).to be true
      end

      it 'returns nil for is_vendor when not set' do
        vendor_without_flag = described_class.new(vendor_id: '18')
        expect(vendor_without_flag.try(:is_vendor)).to be_nil
      end
    end

    context 'when method does not exist' do
      it 'returns nil for non-existent method' do
        result = vendor.try(:non_existent_method)

        expect(result).to be_nil
      end

      it 'returns nil for private methods' do
        result = vendor.try(:initialize)

        expect(result).to be_nil
      end
    end

    context 'when respond_to? returns false' do
      it 'returns nil without calling the method' do
        # Mock both possible respond_to? calls
        allow(vendor).to receive(:respond_to?).and_call_original
        allow(vendor).to receive(:respond_to?).with(:some_method).and_return(false)
        allow(vendor).to receive(:respond_to?).with(:some_method, true).and_return(false)

        # Don't stub the actual method since we want to verify it's not called
        # and respond_to? returns false anyway

        result = vendor.try(:some_method)

        expect(result).to be_nil
        # We can't verify the method wasn't called since it doesn't exist
        # The test passes if result is nil, which proves the try method worked correctly
      end
    end
  end

  describe 'attribute handling' do
    it 'handles all defined attributes' do
      all_attributes = {
        vendor_id: '123',
        name: 'Complete Vendor',
        is_vendor: true
      }

      vendor = described_class.new(all_attributes)

      expect(vendor.vendor_id).to eq('123')
      expect(vendor.name).to eq('Complete Vendor')
      expect(vendor.is_vendor).to be true
    end

    it 'coerces non-string values to strings for string attributes' do
      vendor = described_class.new(vendor_id: 999, name: 123)

      expect(vendor.vendor_id).to eq('999')
      expect(vendor.name).to eq('123')
    end
  end

  describe '#is_vendor' do
    context 'when is_vendor is true' do
      it 'returns true' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: true)

        expect(vendor.is_vendor).to be true
      end

      it 'returns true when passed as string "true"' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: 'true')

        expect(vendor.is_vendor).to be true
      end

      it 'returns true when passed as string "1"' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: '1')

        expect(vendor.is_vendor).to be true
      end
    end

    context 'when is_vendor is false' do
      it 'returns false' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: false)

        expect(vendor.is_vendor).to be false
      end

      it 'returns false when passed as string "false"' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: 'false')

        expect(vendor.is_vendor).to be false
      end

      it 'returns false when passed as string "0"' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: '0')

        expect(vendor.is_vendor).to be false
      end
    end

    context 'when is_vendor is nil' do
      it 'returns nil when not provided' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor')

        expect(vendor.is_vendor).to be_nil
      end

      it 'returns nil when explicitly set to nil' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor', is_vendor: nil)

        expect(vendor.is_vendor).to be_nil
      end
    end

    context 'with string keys' do
      it 'accepts is_vendor with string key' do
        vendor = described_class.new('vendor_id' => '123', 'is_vendor' => true)

        expect(vendor.is_vendor).to be true
      end
    end

    context 'with symbol keys' do
      it 'accepts is_vendor with symbol key' do
        vendor = described_class.new(vendor_id: '123', is_vendor: false)

        expect(vendor.is_vendor).to be false
      end
    end

    context 'when is_vendor is not provided' do
      it 'returns nil' do
        vendor = described_class.new(vendor_id: '123', name: 'Test Vendor')

        expect(vendor.is_vendor).to be_nil
      end
    end
  end

  describe 'class methods' do
    describe '.find' do
      it 'handles string vendor_id' do
        allow(vendors_reader).to receive(:find).with('18').and_return(vendor_data)

        vendor = described_class.find('18')

        expect(vendor).to be_a(Itam::Vendor)
        expect(vendor.vendor_id).to eq('18')
      end

      it 'handles numeric vendor_id' do
        allow(vendors_reader).to receive(:find).with(18).and_return(vendor_data)

        vendor = described_class.find(18)

        expect(vendor).to be_a(Itam::Vendor)
        expect(vendor.vendor_id).to eq('18')
      end
    end
  end

  describe 'edge cases' do
    it 'handles vendor creation with partial data' do
      partial_data = { 'vendor_id' => '999' }

      vendor = described_class.new(partial_data)

      expect(vendor.vendor_id).to eq('999')
      expect(vendor.name).to be_nil
    end

    it 'filters attributes case-sensitively' do
      attributes = {
        'Vendor_Id' => '123',  # Wrong case
        'vendor_id' => '456',  # Correct case
        'NAME' => 'Wrong Case Name',  # Wrong case
        'name' => 'Correct Name'      # Correct case
      }

      vendor = described_class.new(attributes)

      expect(vendor.vendor_id).to eq('456')
      expect(vendor.name).to eq('Correct Name')
    end
  end

  describe '.search' do
    let(:account_id) { @account.id }
    let(:search_string) { 'test vendor' }
    let(:page) { 1 }
    let(:per_page) { 30 }

    context 'when ar_results is false and results are not empty' do
      it 'returns elasticsearch results directly without converting to ActiveRecord relation' do
        mock_results = [create_itil_vendor(name: "test vendor #{Faker::Lorem.word}")]
        expect_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(mock_results)
        result = Itil::Vendor.search(account_id, search_string, page, nil, per_page, false)
        expect(result).to eq(mock_results)
        expect(result).to be_an(Array)
        expect(result).not_to be_an(ActiveRecord::Relation)
      end
    end

    context 'when ar_results is true and results are not empty' do
      it 'returns ActiveRecord relation created from elasticsearch results' do
        mock_results = [create_itil_vendor(name: "test vendor #{Faker::Lorem.word}")]
        expect_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(mock_results)
        result = Itil::Vendor.search(account_id, search_string, page, nil, per_page, true)
        expect(result).to be_an(ActiveRecord::Relation)
        expect(result.to_a.map(&:id)).to include(mock_results.first.id)
      end
    end
  end
end
