# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::Formula::ModelMethods, type: :model do
  # Test class that includes the module
  let(:test_class) do
    Class.new do
      include FormService::Formula::ModelMethods
    end
  end

  let(:test_instance) { test_class.new }

  describe '#get_formula_value' do
    let(:field) { double('field', column_name: 'formula_str_ri_01') }

    context 'when model is nil' do
      it 'returns nil' do
        result = test_instance.get_formula_value(nil, field)
        expect(result).to be_nil
      end
    end

    context 'when model formulas is nil' do
      it 'returns nil' do
        model = double('model', formulas: nil)
        result = test_instance.get_formula_value(model, field)
        expect(result).to be_nil
      end
    end

    context 'when formula value exists' do
      it 'returns the value from formulas hash' do
        model = double('model', formulas: { 'formula_str_ri_01' => 'computed_value' })
        result = test_instance.get_formula_value(model, field)
        expect(result).to eq('computed_value')
      end
    end

    context 'when formula key does not exist' do
      it 'returns nil' do
        model = double('model', formulas: { 'other_column' => 'value' })
        result = test_instance.get_formula_value(model, field)
        expect(result).to be_nil
      end
    end
  end

  describe '#store_formula_field_value' do
    let(:field) { double('field', column_name: 'formula_str_ri_01') }

    context 'when model formulas is nil' do
      it 'initializes formulas hash and stores value' do
        formulas_hash = nil
        model = double('model')
        # Simulate real behavior: formulas returns current value, formulas= updates it
        allow(model).to receive(:formulas) { formulas_hash }
        allow(model).to receive(:formulas=) { |h| formulas_hash = h }

        test_instance.store_formula_field_value(model, field, 'new_value')

        expect(formulas_hash).to be_a(Hash)
        expect(formulas_hash['formula_str_ri_01']).to eq('new_value')
      end
    end

    context 'when model formulas exists' do
      it 'stores value in existing hash via reassignment' do
        formulas_hash = { 'existing_key' => 'existing_value' }
        model = double('model', formulas: formulas_hash)
        allow(model).to receive(:formulas=)

        test_instance.store_formula_field_value(model, field, 'new_value')

        expect(model).to have_received(:formulas=).with(
          { 'existing_key' => 'existing_value', 'formula_str_ri_01' => 'new_value' }
        )
      end
    end

    context 'when value is nil' do
      it 'stores nil value via reassignment' do
        formulas_hash = {}
        model = double('model', formulas: formulas_hash)
        allow(model).to receive(:formulas=)

        test_instance.store_formula_field_value(model, field, nil)

        expect(model).to have_received(:formulas=).with(
          { 'formula_str_ri_01' => nil }
        )
      end
    end
  end

  describe '#construct_formula_model_changes' do
    context 'when formula_model is nil' do
      it 'returns empty hash' do
        result = test_instance.construct_formula_model_changes(nil)
        expect(result).to eq({})
      end
    end

    context 'when previous_changes does not include formulas' do
      it 'returns empty hash' do
        model = double('model', previous_changes: { other_field: %w[old new] })
        result = test_instance.construct_formula_model_changes(model)
        expect(result).to eq({})
      end
    end

    context 'when previous_changes is nil' do
      it 'returns empty hash' do
        model = double('model', previous_changes: nil)
        result = test_instance.construct_formula_model_changes(model)
        expect(result).to eq({})
      end
    end

    context 'when formulas changed' do
      it 'returns hash of changed formula values' do
        model = double('model', previous_changes: {
          formulas: [
            { 'formula_str_ri_01' => 'old_value' },
            { 'formula_str_ri_01' => 'new_value' }
          ]
        })

        result = test_instance.construct_formula_model_changes(model)

        expect(result.size).to eq(1)
        expect(result['formula_str_ri_01'.to_sym]).to eq(%w[old_value new_value])
      end

      it 'only includes changed values' do
        model = double('model', previous_changes: {
          formulas: [
            { 'formula_str_ri_01' => 'same', 'formula_str_ri_02' => 'old' },
            { 'formula_str_ri_01' => 'same', 'formula_str_ri_02' => 'new' }
          ]
        })

        result = test_instance.construct_formula_model_changes(model)

        expect(result.size).to eq(1)
        expect(result['formula_str_ri_02'.to_sym]).to eq(%w[old new])
        expect(result.key?('formula_str_ri_01'.to_sym)).to be false
      end

      it 'handles multiple changed formulas' do
        model = double('model', previous_changes: {
          formulas: [
            { 'formula_str_ri_01' => 'old1', 'formula_str_ri_02' => 'old2' },
            { 'formula_str_ri_01' => 'new1', 'formula_str_ri_02' => 'new2' }
          ]
        })

        result = test_instance.construct_formula_model_changes(model)

        expect(result.size).to eq(2)
        expect(result['formula_str_ri_01'.to_sym]).to eq(%w[old1 new1])
        expect(result['formula_str_ri_02'.to_sym]).to eq(%w[old2 new2])
      end
    end

    context 'when old_formulas is nil' do
      it 'treats nil as empty hash for old values' do
        model = double('model', previous_changes: {
          formulas: [nil, { 'formula_str_ri_01' => 'new_value' }]
        })

        result = test_instance.construct_formula_model_changes(model)

        expect(result.size).to eq(1)
        expect(result['formula_str_ri_01'.to_sym]).to eq([nil, 'new_value'])
      end
    end

    context 'when new_formulas is nil' do
      it 'returns empty hash (no new values to track)' do
        model = double('model', previous_changes: {
          formulas: [{ 'formula_str_ri_01' => 'old_value' }, nil]
        })

        result = test_instance.construct_formula_model_changes(model)

        expect(result).to eq({})
      end
    end
  end

  describe '#formula_sync_retry_delay_at' do
    let(:now) { Time.zone.parse('2026-02-18 12:00:00') }

    before do
      allow(Time).to receive(:current).and_return(now)
      allow(now).to receive(:+).and_call_original
    end

    context 'when retry_after_seconds is positive' do
      it 'returns a time at least retry_after_seconds + 30s from now' do
        allow(test_instance).to receive(:rand).with(30..90).and_return(30)
        result = test_instance.formula_sync_retry_delay_at(60)
        expect(result).to eq(now + 90.seconds)
      end

      it 'returns a time at most retry_after_seconds + 90s from now' do
        allow(test_instance).to receive(:rand).with(30..90).and_return(90)
        result = test_instance.formula_sync_retry_delay_at(60)
        expect(result).to eq(now + 150.seconds)
      end

      it 'converts string argument to integer' do
        allow(test_instance).to receive(:rand).with(30..90).and_return(45)
        result = test_instance.formula_sync_retry_delay_at('20')
        expect(result).to eq(now + 65.seconds)
      end
    end

    context 'when retry_after_seconds is zero' do
      it 'returns a time between 1 and 5 minutes from now' do
        allow(test_instance).to receive(:rand).with(1..5).and_return(3)
        result = test_instance.formula_sync_retry_delay_at(0)
        expect(result).to eq(now + 3.minutes)
      end
    end

    context 'when retry_after_seconds is negative' do
      it 'falls back to random 1-5 minutes from now' do
        allow(test_instance).to receive(:rand).with(1..5).and_return(1)
        result = test_instance.formula_sync_retry_delay_at(-10)
        expect(result).to eq(now + 1.minute)
      end
    end

    context 'when retry_after_seconds is nil' do
      it 'converts nil to 0 and falls back to random 1-5 minutes from now' do
        allow(test_instance).to receive(:rand).with(1..5).and_return(5)
        result = test_instance.formula_sync_retry_delay_at(nil)
        expect(result).to eq(now + 5.minutes)
      end
    end
  end
end
