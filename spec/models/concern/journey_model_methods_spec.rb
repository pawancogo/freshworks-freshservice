# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JourneyModelMethods, type: :model do
  describe 'Journey' do
    describe '._query_by_sql' do
      it 'returns empty array when args have no extractable IDs' do
        expect(Journey._query_by_sql('SELECT * FROM journeys')).to eq([])
      end

      it 'returns empty array when model does not respond to build' do
        first_arg = double('ArelNode', value_before_type_cast: 123)
        args = [double('SelectManager', ast: double(cores: [double(wheres: [double(right: first_arg)])]))]
        allow(Journey).to receive(:get_first_arg).and_return(first_arg)
        allow(Journey).to receive(:respond_to?).and_call_original
        allow(Journey).to receive(:respond_to?).with(:build, true).and_return(false)

        result = Journey._query_by_sql(*args)

        expect(result).to eq([])
      end

      it 'calls build with extracted IDs when first_arg has value_before_type_cast' do
        first_arg = double('ArelNode', value_before_type_cast: 123)
        args = [double('SelectManager', ast: double(cores: [double(wheres: [double(right: first_arg)])]))]
        mock_journey = double('Journey')
        allow(Journey).to receive(:get_first_arg).and_return(first_arg)
        allow(Journey).to receive(:build).with([123]).and_return([mock_journey])

        result = Journey._query_by_sql(*args)

        expect(result).to eq([mock_journey])
      end

      it 'returns empty array when build returns nil' do
        first_arg = double('ArelNode', value_before_type_cast: 456)
        args = [double('SelectManager', ast: double(cores: [double(wheres: [double(right: first_arg)])]))]
        allow(Journey).to receive(:get_first_arg).and_return(first_arg)
        allow(Journey).to receive(:build).with([456]).and_return(nil)

        result = Journey._query_by_sql(*args)

        expect(result).to eq([])
      end

      it 'exercises get_first_arg chain through _query_by_sql' do
        right_node = double('Right', value_before_type_cast: 789)
        ast = double(cores: [double(wheres: [double(right: right_node)])])
        args = [double(ast: ast)]
        mock_journey = Journey.new(id: 789, title: 'From Arel')
        allow(Journey).to receive(:build).with([789]).and_return([mock_journey])

        result = Journey._query_by_sql(*args)

        expect(result).to eq([mock_journey])
      end
    end

    describe '._load_from_sql' do
      it 'returns rows as-is' do
        rows = [Journey.new(id: 1, title: 'Test')]
        expect(Journey._load_from_sql(rows)).to eq(rows)
      end
    end

    describe '.where' do
      it 'returns empty array when condition[:id] is blank' do
        expect(Journey.where(id: nil)).to eq([])
        expect(Journey.where(id: [])).to eq([])
      end

      it 'calls build with ids from condition' do
        mock_journeys = [Journey.new(id: 123, title: 'Test')]
        allow(Journey).to receive(:build).with([123]).and_return(mock_journeys)

        result = Journey.where(id: 123)

        expect(result).to eq(mock_journeys)
      end

      it 'handles array of ids' do
        mock_journeys = [Journey.new(id: 1), Journey.new(id: 2)]
        allow(Journey).to receive(:build).with([1, 2]).and_return(mock_journeys)

        result = Journey.where(id: [1, 2])

        expect(result).to eq(mock_journeys)
      end
    end

    describe '.get_first_arg' do
      it 'returns nil for nil args' do
        expect(Journey.get_first_arg(nil)).to be_nil
      end

      it 'returns nil when first arg does not respond to :ast' do
        expect(Journey.get_first_arg([123])).to be_nil
        expect(Journey.get_first_arg([Object.new])).to be_nil
      end

      it 'returns nil when ast is nil' do
        args = [double(ast: nil)]
        expect(Journey.get_first_arg(args)).to be_nil
      end

      it 'returns nil when ast.cores is nil' do
        ast = double(cores: nil)
        args = [double(ast: ast)]
        expect(Journey.get_first_arg(args)).to be_nil
      end

      it 'returns nil when ast.cores is empty' do
        ast = double(cores: [])
        args = [double(ast: ast)]
        expect(Journey.get_first_arg(args)).to be_nil
      end

      it 'returns nil when core.wheres is nil' do
        ast = double(cores: [double(wheres: nil)])
        args = [double(ast: ast)]
        expect(Journey.get_first_arg(args)).to be_nil
      end

      it 'returns nil when core.wheres is empty' do
        ast = double(cores: [double(wheres: [])])
        args = [double(ast: ast)]
        expect(Journey.get_first_arg(args)).to be_nil
      end

      it 'returns nil when where.right is nil' do
        ast = double(cores: [double(wheres: [double(right: nil)])])
        args = [double(ast: ast)]
        expect(Journey.get_first_arg(args)).to be_nil
      end

      it 'extracts right side from Arel AST when full chain is present' do
        right_node = double('Right', value_before_type_cast: 456)
        ast = double(cores: [double(wheres: [double(right: right_node)])])
        args = [double(ast: ast)]
        expect(Journey.get_first_arg(args)).to eq(right_node)
      end
    end

    describe '.extract_ids_from_arg' do
      it 'returns empty array for blank first_arg' do
        expect(Journey.extract_ids_from_arg(nil)).to eq([])
      end

      it 'extracts values from Array of Arel nodes' do
        node1 = double(value: 1)
        node2 = double(value: 2)
        expect(Journey.extract_ids_from_arg([node1, node2])).to eq([1, 2])
      end

      it 'extracts from Arel::Nodes::Equality' do
        right = double(value_before_type_cast: 99)
        equality = double(right: right)
        allow(equality).to receive(:is_a?).and_return(false, true) # Array -> false, Equality -> true
        expect(Journey.extract_ids_from_arg(equality)).to eq([99])
      end

      it 'extracts from node with value_before_type_cast when present' do
        node = double(value_before_type_cast: 42, present?: true, blank?: false)
        allow(node).to receive(:respond_to?).with(:value_before_type_cast).and_return(true)
        expect(Journey.extract_ids_from_arg(node)).to eq([42])
      end

      it 'returns empty array when node does not respond to value_before_type_cast' do
        expect(Journey.extract_ids_from_arg(Object.new)).to eq([])
      end

      it 'returns empty array when value_before_type_cast is blank' do
        node = double(value_before_type_cast: '', blank?: false)
        allow(node).to receive(:respond_to?).with(:value_before_type_cast).and_return(true)
        expect(Journey.extract_ids_from_arg(node)).to eq([])
      end

      it 'returns empty array when value_before_type_cast is nil' do
        node = double(value_before_type_cast: nil, blank?: false)
        allow(node).to receive(:respond_to?).with(:value_before_type_cast).and_return(true)
        expect(Journey.extract_ids_from_arg(node)).to eq([])
      end
    end

    describe '.extract_ids_from_condition' do
      it 'returns condition[:id]' do
        expect(Journey.extract_ids_from_condition(id: 123)).to eq(123)
      end
    end

    describe '#method_missing' do
      it 'logs error when undefined method is called' do
        journey = Journey.new(id: 1)
        expect(Rails.logger).to receive(:error).with(/Method missing called for Journey#undefined_method/)
        journey.undefined_method
      end
    end
  end

  describe 'JourneyConfig' do
    describe '.where' do
      it 'returns empty array when condition[:id] is blank' do
        expect(JourneyConfig.where(id: nil)).to eq([])
      end

      it 'calls build with ids from condition' do
        mock_configs = [JourneyConfig.new(id: 1, name: 'Config')]
        allow(JourneyConfig).to receive(:build).with([1]).and_return(mock_configs)

        result = JourneyConfig.where(id: 1)

        expect(result).to eq(mock_configs)
      end
    end

    describe '.extract_ids_from_condition' do
      it 'returns condition[:id]' do
        expect(JourneyConfig.extract_ids_from_condition(id: 456)).to eq(456)
      end
    end
  end

  describe 'JourneyRequestActivity' do
    describe '.where' do
      it 'returns empty array when id is blank' do
        expect(JourneyRequestActivity.where(id: nil)).to eq([])
      end

      it 'uses id when present' do
        mock_activities = [JourneyRequestActivity.new(id: 1, title: 'Activity')]
        allow(JourneyRequestActivity).to receive(:build).with([1]).and_return(mock_activities)

        result = JourneyRequestActivity.where(id: 1)

        expect(result).to eq(mock_activities)
      end

      it 'returns empty array when filtering by display_id only (uses base extract_ids_from_condition)' do
        result = JourneyRequestActivity.where(display_id: 100)

        expect(result).to eq([])
      end
    end

    describe '.extract_ids_from_condition' do
      it 'returns condition[:id] when present' do
        expect(JourneyRequestActivity.extract_ids_from_condition(id: 10, display_id: 20)).to eq(10)
      end

      it 'returns nil when id is blank (inherits base behavior)' do
        expect(JourneyRequestActivity.extract_ids_from_condition(id: nil, display_id: 20)).to be_nil
      end
    end
  end
end
