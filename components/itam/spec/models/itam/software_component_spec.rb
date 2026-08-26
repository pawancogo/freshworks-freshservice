# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::SoftwareComponent, type: :model do
  let(:software_data) do
    {
      'id' => 18,
      'name' => 'Software 18 Inc.'
    }
  end

  let(:softwares_reader) { instance_double(Itam::Services::Cmdb::SoftwareComponentsReader) }

  before do
    allow(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:new).and_return(softwares_reader)
  end

  describe '.find' do
    context 'when software exists' do
      it 'returns a new Software instance with data from SoftwaresReader' do
        allow(softwares_reader).to receive(:find).with(18).and_return({ 'software' => software_data })

        software = described_class.find(18)

        expect(software).to be_a(Itam::SoftwareComponent)
        expect(software.id).to eq(18)
        expect(software.name).to eq('Software 18 Inc.')
      end
    end

    context 'when SoftwaresReader returns nil' do
      it 'returns nil' do
        allow(softwares_reader).to receive(:find).with(999).and_return(nil)

        software = described_class.find(999)

        expect(software).to be_nil
      end
    end

    context 'when SoftwaresReader returns blank data' do
      it 'returns nil' do
        allow(softwares_reader).to receive(:find).with(999).and_return({})

        software = described_class.find(999)

        expect(software).to be_nil
      end
    end
  end

  describe '.filter' do
    let(:filter_params) { { id: [18, 19] } }
    let(:softwares_response) { { 'software' => [software_data] } }

    context 'with valid filter response' do
      it 'returns filtered softwares' do
        allow(softwares_reader).to receive(:filter).and_return(softwares_response)

        softwares = described_class.filter(filter_params, nil, 2)

        expect(softwares).to be_an(Array)
        expect(softwares.size).to eq(1)
        expect(softwares.first).to be_a(described_class)
        expect(softwares.first.id).to eq(18)
      end

      it 'passes correct parameters to SoftwaresReader#filter' do
        expect(softwares_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2
        ).and_return(softwares_response)

        described_class.filter(filter_params, nil, 2)
      end

      it 'handles different filter combinations' do
        complex_filters = { id: [18, 19], 'id': 909 }
        expect(softwares_reader).to receive(:filter).with(
          filters: complex_filters,
          page: 1,
          per_page: 10
        ).and_return(softwares_response)

        described_class.filter(complex_filters, 1, 10)
      end
    end

    context 'with empty or invalid filter response' do
      it 'returns empty array when response is nil' do
        allow(softwares_reader).to receive(:filter).and_return(nil)

        softwares = described_class.filter(filter_params)

        expect(softwares).to eq([])
      end

      it 'returns empty array when response is blank' do
        allow(softwares_reader).to receive(:filter).and_return('')

        softwares = described_class.filter(filter_params)

        expect(softwares).to eq([])
      end

      it 'returns empty array when software key is empty' do
        allow(softwares_reader).to receive(:filter).and_return({ 'software' => [] })

        softwares = described_class.filter(filter_params)

        expect(softwares).to eq([])
      end
    end
  end

  describe '#id' do
    it 'returns the id' do
      software = described_class.new(id: 18, name: 'Test Software')

      expect(software.id).to eq(18)
    end

    it 'returns nil when id is not set' do
      software = described_class.new(name: 'Test Software')

      expect(software.id).to be_nil
    end
  end

  describe '#try' do
    let(:software) { described_class.new(id: 18, name: 'Test Software') }

    context 'when method exists' do
      it 'calls the method and returns the result' do
        result = software.try(:name)

        expect(result).to eq('Test Software')
      end

      it 'calls method with nil value' do
        result = software.try(:notes)

        expect(result).to be_nil
      end

      it 'returns id via try(:id)' do
        expect(software.try(:id)).to eq(18)
      end
    end

    context 'when method does not exist' do
      it 'returns nil' do
        result = software.try(:non_existent_method)

        expect(result).to be_nil
      end
    end
  end

  describe '#as_json' do
    it 'returns the attribute hash' do
      software = described_class.new(
        id: 42,
        name: 'Test Software'
      )

      json = software.as_json

      expect(json).to include(
        'id' => 42,
        'name' => 'Test Software'
      )
    end
  end

  describe 'model attributes' do
    it 'allows setting and getting all attributes' do
      software = described_class.new(
        id: 123,
        name: 'Test Software'
      )

      expect(software.id).to eq(123)
      expect(software.name).to eq('Test Software')
    end
  end
end
