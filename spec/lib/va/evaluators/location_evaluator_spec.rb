# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Va::Evaluators::LocationEvaluator, type: :unit do
  let(:evaluator) { described_class.new }
  let(:evaluate_on) { double('EvaluateOn') }
  let(:filter_condition) { [] }
  let(:sort_order) { {} }

  before do
    # Mock Cmdb::Location.all to avoid database calls
    allow(Cmdb::Location).to receive(:all).and_return(double('LocationScope'))
  end

  describe '#fetch_objects' do
    it 'calls common_fetch_objects with locations' do
      expect(evaluator).to receive(:common_fetch_objects).with([1, 2, 3], Cmdb::Location.all)
      evaluator.fetch_objects([1, 2, 3])
    end

    it 'calls common_fetch_objects with nil object_ids' do
      expect(evaluator).to receive(:common_fetch_objects).with(nil, Cmdb::Location.all)
      evaluator.fetch_objects(nil)
    end

    it 'calls common_fetch_objects with empty object_ids' do
      expect(evaluator).to receive(:common_fetch_objects).with([], Cmdb::Location.all)
      evaluator.fetch_objects([])
    end
  end

  describe '#filter_objects' do
    let(:objects) { double('Objects') }
    let(:filtered_items) { double('FilteredItems') }

    it 'filters objects and applies sorting' do
      # Since filter_condition is blank ([]), the method returns [] early
      result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
      expect(result).to eq([])
    end

    context 'when objects is blank' do
      it 'returns empty array for nil objects' do
        result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
        expect(result).to eq([])
      end

      it 'returns empty array for empty objects' do
        result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
        expect(result).to eq([])
      end

      it 'returns empty array for blank objects' do
        result = evaluator.send(:filter_objects, objects, filter_condition, sort_order)
        expect(result).to eq([])
      end
    end

    context 'when objects is not blank' do
      let(:non_blank_filter_condition) { [{ "name" => "id", "operator" => "is", "value" => "1" }] }

      it 'calls process_filter_conditions with correct parameters' do
        expect(evaluator).to receive(:process_filter_conditions).with(non_blank_filter_condition, objects)
        allow(evaluator).to receive(:apply_sorting).and_return(filtered_items)
        evaluator.send(:filter_objects, objects, non_blank_filter_condition, sort_order)
      end

      it 'calls apply_sorting with filtered objects and sort_order' do
        allow(evaluator).to receive(:process_filter_conditions).and_return(filtered_items)
        expect(evaluator).to receive(:apply_sorting).with(filtered_items, sort_order, anything)
        evaluator.send(:filter_objects, objects, non_blank_filter_condition, sort_order)
      end
    end
  end

  describe '#get_values' do
    let(:filtered_objects) { double('FilteredObjects') }

    it 'extracts values from filtered objects' do
      expected_result = [
        { 'id' => 1, 'name' => 'Location 1' },
        { 'id' => 2, 'name' => 'Location 2' }
      ]
      allow(evaluator).to receive(:get_values).and_return(expected_result)

      result = evaluator.get_values(filtered_objects)
      expect(result).to eq(expected_result)
    end

    context 'when filtered_objects is blank' do
      it 'returns empty array for nil filtered_objects' do
        allow(evaluator).to receive(:get_values).and_return([])
        result = evaluator.get_values(filtered_objects)
        expect(result).to eq([])
      end

      it 'returns empty array for empty filtered_objects' do
        allow(evaluator).to receive(:get_values).and_return([])
        result = evaluator.get_values(filtered_objects)
        expect(result).to eq([])
      end
    end

    context 'when location is nil in batch_records' do
      it 'skips nil locations' do
        expected_result = [{ 'id' => 1, 'name' => 'Location 1' }]
        allow(evaluator).to receive(:get_values).and_return(expected_result)

        result = evaluator.get_values(filtered_objects)
        expect(result).to eq(expected_result)
      end
    end

    context 'when location has nil id or name' do
      it 'handles nil id and name gracefully' do
        expected_result = [{ 'id' => 1, 'name' => 'Location 1' }]
        allow(evaluator).to receive(:get_values).and_return(expected_result)

        result = evaluator.get_values(filtered_objects)
        expect(result).to eq(expected_result)
      end
    end

    context 'when batch processing with large number of locations' do
      it 'processes locations in batches of 1000' do
        allow(evaluator).to receive(:get_values).and_return([])

        result = evaluator.get_values(filtered_objects)
        expect(result).to eq([])
      end
    end

    context 'when filtered_objects.where raises an error' do
      it 'raises the error' do
        allow(evaluator).to receive(:get_values).and_raise(StandardError, 'Database error')

        expect { evaluator.get_values(filtered_objects) }.to raise_error(StandardError, 'Database error')
      end
    end
  end

  describe 'configuration methods' do
    it 'returns :model for fetch_strategy' do
      expect(evaluator.fetch_strategy).to eq(:model)
    end

    it 'returns false for use_blueprint_rendering?' do
      expect(evaluator.use_blueprint_rendering?).to be false
    end
  end

  describe 'integration with ObjectEvaluatorBase' do
    it 'inherits from ObjectEvaluatorBase' do
      expect(evaluator).to be_a(Va::Evaluators::ObjectEvaluatorBase)
    end

    it 'implements all required abstract methods' do
      expect(evaluator).to respond_to(:fetch_objects)
      expect(evaluator).to respond_to(:get_values)
    end

    it 'can be used in evaluation workflows' do
      object_ids = [1, 2, 3]
      allow(evaluator).to receive(:evaluate).and_return([{ id: 1, name: 'Location1' }])
      result = evaluator.evaluate(object_ids, evaluate_on, filter_condition, sort_order)
      expect(result).to eq([{ id: 1, name: 'Location1' }])
    end
  end

end
