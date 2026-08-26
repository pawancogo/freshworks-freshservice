# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::HardwareModel, type: :model do
  let(:hardware_model_data) do
    {
      'hardware_id' => 18,
      'name' => 'Hardware 18 Inc.'
    }
  end

  let(:hardware_models_reader) { instance_double(Itam::Services::Cmdb::HardwareModelsReader) }

  before do
    allow(Itam::Services::Cmdb::HardwareModelsReader).to receive(:new).and_return(hardware_models_reader)
  end

  describe '.find' do
    context 'when hardware model exists' do
      it 'returns a new HardwareModel instance with data from HardwareModelsReader' do
        allow(hardware_models_reader).to receive(:find).with(18).and_return(hardware_model_data)

        hardware_model = described_class.find(18)

        expect(hardware_model).to be_a(Itam::HardwareModel)
        expect(hardware_model.hardware_id).to eq(18)
        expect(hardware_model.name).to eq('Hardware 18 Inc.')
      end
    end

    context 'when HardwareModelsReader returns nil' do
      it 'returns nil' do
        allow(hardware_models_reader).to receive(:find).with('999').and_return(nil)

        hardware_model = described_class.find('999')

        expect(hardware_model).to be_nil
      end
    end

    context 'when HardwareModelsReader returns blank data' do
      it 'returns nil' do
        allow(hardware_models_reader).to receive(:find).with(999).and_return({})

        hardware_model = described_class.find(999)

        expect(hardware_model).to be_nil
      end
    end
  end

  describe '.filter' do
    let(:filter_params) { { id: [18, 19] } }
    let(:hardware_models_response) { { 'hardware_models' => [hardware_model_data] } }

    context 'with valid filter response' do
      it 'returns filtered hardware models' do
        allow(hardware_models_reader).to receive(:filter).and_return(hardware_models_response)

        hardware_models = described_class.filter(filter_params, nil, 2)

        expect(hardware_models).to be_an(Array)
        expect(hardware_models.size).to eq(1)
        expect(hardware_models.first).to be_a(described_class)
        expect(hardware_models.first.hardware_id).to eq(18)
      end

      it 'passes correct parameters to HardwareModelsReader#filter' do
        expect(hardware_models_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2
        ).and_return(hardware_models_response)

        described_class.filter(filter_params, nil, 2)
      end

      it 'handles different filter combinations' do
        complex_filters = { id: [18, 19], 'id': 909 }
        expect(hardware_models_reader).to receive(:filter).with(
          filters: complex_filters,
          page: 1,
          per_page: 10
        ).and_return(hardware_models_response)

        described_class.filter(complex_filters, 1, 10)
      end
    end

    context 'with empty or invalid filter response' do
      it 'returns empty array when response is nil' do
        allow(hardware_models_reader).to receive(:filter).and_return(nil)

        hardware_models = described_class.filter(filter_params)

        expect(hardware_models).to eq([])
      end

      it 'returns empty array when response is blank' do
        allow(hardware_models_reader).to receive(:filter).and_return('')

        hardware_models = described_class.filter(filter_params)

        expect(hardware_models).to eq([])
      end

      it 'returns empty array when hardware key is empty' do
        allow(hardware_models_reader).to receive(:filter).and_return({ 'hardware_models' => [] })

        hardware_models = described_class.filter(filter_params)

        expect(hardware_models).to eq([])
      end
    end
  end

  describe '#id' do
    it 'returns the hardware_id' do
      hardware_model = described_class.new(hardware_id: 18, name: 'Test Hardware Model')

      expect(hardware_model.id).to eq(18)
    end

    it 'returns nil when hardware_id is not set' do
      hardware_model = described_class.new(name: 'Test Hardware Model')

      expect(hardware_model.id).to be_nil
    end
  end

  describe '#try' do
    let(:hardware_model) { described_class.new(hardware_id: 18, name: 'Test Hardware Model') }

    context 'when method exists' do
      it 'calls the method and returns the result' do
        result = hardware_model.try(:name)

        expect(result).to eq('Test Hardware Model')
      end

      it 'calls method with nil value' do
        result = hardware_model.try(:notes)

        expect(result).to be_nil
      end

      it 'returns id via try(:id)' do
        expect(hardware_model.try(:id)).to eq(18)
      end
    end

    context 'when method does not exist' do
      it 'returns nil' do
        result = hardware_model.try(:non_existent_method)

        expect(result).to be_nil
      end
    end
  end

  describe '#as_json' do
    it 'returns the attribute hash' do
      hardware_model = described_class.new(
        hardware_id: 42,
        name: 'Test Hardware Model'
      )

      json = hardware_model.as_json

      expect(json).to include(
        'hardware_id' => 42,
        'name' => 'Test Hardware Model'
      )
    end
  end

  describe 'model attributes' do
    it 'allows setting and getting all attributes' do
      hardware_model = described_class.new(
        hardware_id: 123,
        name: 'Test Hardware Model'
      )

      expect(hardware_model.hardware_id).to eq(123)
      expect(hardware_model.name).to eq('Test Hardware Model')
    end
  end
end
