# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::PartModel, type: :model do
  let(:part_model_data) do
    {
      'part_model_id' => 18,
      'name' => 'Part Model 18 Inc.'
    }
  end

  let(:part_models_reader) { instance_double(Itam::Services::Cmdb::PartModelsReader) }

  before do
    allow(Itam::Services::Cmdb::PartModelsReader).to receive(:new).and_return(part_models_reader)
  end

  describe '.find' do
    context 'when part model exists' do
      it 'returns a new PartModel instance with data from PartModelsReader' do
        allow(part_models_reader).to receive(:find).with(18).and_return(part_model_data)

        part_model = described_class.find(18)

        expect(part_model).to be_a(Itam::PartModel)
        expect(part_model.part_model_id).to eq(18)
        expect(part_model.name).to eq('Part Model 18 Inc.')
      end
    end

    context 'when PartModelsReader returns nil' do
      it 'returns nil' do
        allow(part_models_reader).to receive(:find).with('999').and_return(nil)

        part_model = described_class.find('999')

        expect(part_model).to be_nil
      end
    end

    context 'when PartModelsReader returns blank data' do
      it 'returns nil' do
        allow(part_models_reader).to receive(:find).with(999).and_return({})

        part_model = described_class.find(999)

        expect(part_model).to be_nil
      end
    end
  end

  describe '.filter' do
    let(:filter_params) { { id: [18, 19] } }
    let(:part_models_response) { { 'part_models' => [part_model_data] } }

    context 'with valid filter response' do
      it 'returns filtered part models' do
        allow(part_models_reader).to receive(:filter).and_return(part_models_response)

        part_models = described_class.filter(filter_params, nil, 2)

        expect(part_models).to be_an(Array)
        expect(part_models.size).to eq(1)
        expect(part_models.first).to be_a(described_class)
        expect(part_models.first.part_model_id).to eq(18)
      end

      it 'passes correct parameters to PartModelsReader#filter' do
        expect(part_models_reader).to receive(:filter).with(
          filters: filter_params,
          page: nil,
          per_page: 2
        ).and_return(part_models_response)

        described_class.filter(filter_params, nil, 2)
      end

      it 'handles different filter combinations' do
        complex_filters = { id: [18, 19], 'id': 909 }
        expect(part_models_reader).to receive(:filter).with(
          filters: complex_filters,
          page: 1,
          per_page: 10
        ).and_return(part_models_response)

        described_class.filter(complex_filters, 1, 10)
      end
    end

    context 'with empty or invalid filter response' do
      it 'returns empty array when response is nil' do
        allow(part_models_reader).to receive(:filter).and_return(nil)

        part_models = described_class.filter(filter_params)

        expect(part_models).to eq([])
      end

      it 'returns empty array when response is blank' do
        allow(part_models_reader).to receive(:filter).and_return('')

        part_models = described_class.filter(filter_params)

        expect(part_models).to eq([])
      end

      it 'returns empty array when part key is empty' do
        allow(part_models_reader).to receive(:filter).and_return({ 'part_models' => [] })

        part_models = described_class.filter(filter_params)

        expect(part_models).to eq([])
      end
    end
  end

  describe '#id' do
    it 'returns the part_model_id' do
      part_model = described_class.new(part_model_id: 18, name: 'Test Part Model')

      expect(part_model.id).to eq(18)
    end

    it 'returns nil when part_model_id is not set' do
      part_model = described_class.new(name: 'Test Part Model')

      expect(part_model.id).to be_nil
    end
  end

  describe '#try' do
    let(:part_model) { described_class.new(part_model_id: 18, name: 'Test Part Model') }

    context 'when method exists' do
      it 'calls the method and returns the result' do
        result = part_model.try(:name)

        expect(result).to eq('Test Part Model')
      end

      it 'calls method with nil value' do
        result = part_model.try(:notes)

        expect(result).to be_nil
      end

      it 'returns id via try(:id)' do
        expect(part_model.try(:id)).to eq(18)
      end
    end

    context 'when method does not exist' do
      it 'returns nil' do
        result = part_model.try(:non_existent_method)

        expect(result).to be_nil
      end
    end
  end

  describe '#as_json' do
    it 'returns the attribute hash' do
      part_model = described_class.new(
        part_model_id: 42,
        name: 'Test Part Model'
      )

      json = part_model.as_json

      expect(json).to include(
        'part_model_id' => 42,
        'name' => 'Test Part Model'
      )
    end
  end

  describe 'model attributes' do
    it 'allows setting and getting all attributes' do
      part_model = described_class.new(
        part_model_id: 123,
        name: 'Test Part Model'
      )

      expect(part_model.part_model_id).to eq(123)
      expect(part_model.name).to eq('Test Part Model')
    end
  end
end
