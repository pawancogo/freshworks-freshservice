# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itam::Cache::SoftwareComponent, type: :unit do
  let(:software_response) do
    [
      { 'id' => 19, 'name' => 'Software 18 sample', 'software_type' => 'Managed', 'vendor' => 'Microsoft' },
      { 'id' => 20, 'name' => 'Another Software', 'software_type' => 'Unmanaged', 'vendor' => 'Oracle' }
    ]
  end

  let(:index_response) do
    { 'software' => software_response, 'total_count' => 2, 'page' => 1, 'per_page' => 50 }.with_indifferent_access
  end

  let(:single_software) do
    { 'software' => { 'id' => 19, 'name' => 'Software 18 sample', 'software_type' => 'Managed', 'vendor' => 'Microsoft' }}.with_indifferent_access
  end

  describe '.find' do
    it 'delegates to reader.find and returns the software data' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:find).with(19).and_return(single_software)

      result = described_class.find(19)
      expect(result).to eq(single_software)
    end

    it 'accepts a custom reader instance' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(reader).to receive(:find).with(19).and_return(single_software)

      result = described_class.find(19, reader: reader)
      expect(result).to eq(single_software)
    end

    it 'returns empty hash when reader.find returns empty response' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:find).with(999).and_return({})

      result = described_class.find(999, reader: reader)
      expect(result).to eq({})
    end
  end

  describe '.index' do
    before { RequestStore.clear! }

    it 'delegates to reader.index and returns the response' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:index).with({}).and_return(index_response)

      result = described_class.index({})
      expect(result).to eq(index_response)
    end

    it 'stores software names in RequestStore[:item_data] when response includes software' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:index).with({}).and_return(index_response)

      described_class.index({})
      expect(RequestStore.store[:item_data]).to be_present
      softwares_data = RequestStore.store[:item_data]['softwares'] || RequestStore.store[:item_data][:softwares]
      expect(softwares_data[19][:name]).to eq('Software 18 sample')
      expect(softwares_data[20][:name]).to eq('Another Software')
    end

    it 'passes options through to reader.index' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(reader)
      options = { page: 2, per_page: 25, filter: 'name~test' }
      allow(reader).to receive(:index).with(options).and_return(index_response)

      result = described_class.index(options, reader: reader)
      expect(result).to eq(index_response)
    end

    it 'accepts a custom reader instance' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(reader).to receive(:index).with({}).and_return(index_response)

      result = described_class.index({}, reader: reader)
      expect(result).to eq(index_response)
    end

    it 'returns empty hash when reader.index returns empty response' do
      reader = instance_double(Itam::Services::Cmdb::SoftwareComponentsReader)
      allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(reader)
      allow(reader).to receive(:index).with({}).and_return({})

      result = described_class.index({})
      expect(result).to eq({})
    end
  end

  describe '.collect_data_from_response' do
    it 'collects requested fields from the response under softwares category' do
      fields = [:name, :vendor]
      result = described_class.send(:collect_data_from_response, software_response, fields)
      expected_inner = {
        19 => { name: 'Software 18 sample', vendor: 'Microsoft' },
        20 => { name: 'Another Software', vendor: 'Oracle' }
      }
      expect(result['softwares'] || result[:softwares]).to eq(expected_inner)
    end
  end
end
