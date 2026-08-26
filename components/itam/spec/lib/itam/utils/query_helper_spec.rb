# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Utils::QueryHelper, type: :unit do
  # Test double that includes the module to exercise private methods
  let(:helper) do
    Class.new do
      include Itam::Utils::QueryHelper

      def build_query_params(args, columns, options)
        super(args, columns, options)
      end

      def format_query(query)
        super(query)
      end

      def construct_filter_query(args)
        super(args)
      end

      def build_filter_condition(field, value)
        super(field, value)
      end

      def operator_value?(value)
        super(value)
      end

      def build_operator_condition(field, op_spec)
        super(field, op_spec)
      end

      def format_array_values(value)
        super(value)
      end

      def format_value(value)
        super(value)
      end

      def add_double_quotes(value)
        super(value)
      end
    end.new
  end

  describe '#build_query_params' do
    context 'when args has no :filter key' do
      it 'merges args with include_cols, page, and per_page from options or defaults' do
        result = helper.build_query_params({ usage_type: 'Loaner' }, [:device_id, :name], {})

        expect(result[:usage_type]).to eq('Loaner')
        expect(result[:include_cols]).to eq('device_id,name')
        expect(result[:page]).to eq(Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:page])
        expect(result[:per_page]).to eq(Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:per_page])
      end

      it 'uses options page and per_page when provided' do
        result = helper.build_query_params({}, [], { page: 2, per_page: 50 })

        expect(result[:page]).to eq(2)
        expect(result[:per_page]).to eq(50)
      end

      it 'omits include_cols when columns are blank' do
        result = helper.build_query_params({ foo: 'bar' }, [], {})

        expect(result).not_to have_key(:include_cols)
        expect(result[:foo]).to eq('bar')
      end
    end

    context 'when args has :filter key' do
      it 'builds filter string from filter hash and merges with pagination' do
        args = { filter: { name: 'Device1', id: [1, 2, 3] } }
        result = helper.build_query_params(args, [:device_id], { page: 1 })

        expect(result[:filter]).to eq('name="Device1" AND id IN (1,2,3)')
        expect(result[:include_cols]).to eq('device_id')
        expect(result[:page]).to eq(1)
      end
    end
  end

  describe '#format_query' do
    it 'joins array values with comma' do
      query = { page: 1, ids: [1, 2, 3], name: 'x' }
      result = helper.format_query(query)

      expect(result[:ids]).to eq('1,2,3')
      expect(result[:name]).to eq('x')
      expect(result[:page]).to eq(1)
    end

    it 'leaves non-array values unchanged' do
      query = { page: 1, filter: 'name=test' }
      result = helper.format_query(query)

      expect(result[:page]).to eq(1)
      expect(result[:filter]).to eq('name=test')
    end
  end

  describe '#construct_filter_query' do
    it 'builds single condition' do
      args = { filter: { name: 'Device1' } }
      result = helper.construct_filter_query(args.dup)

      expect(result[:filter]).to eq('name="Device1"')
    end

    it 'joins multiple conditions with AND' do
      args = { filter: { name: 'Device1', id: [1, 2] } }
      result = helper.construct_filter_query(args.dup)

      expect(result[:filter]).to eq('name="Device1" AND id IN (1,2)')
    end
  end

  describe '#build_filter_condition' do
    it 'formats scalar value as field=value with string in double quotes' do
      expect(helper.build_filter_condition('name', 'Device1')).to eq('name="Device1"')
    end

    it 'formats scalar numeric as field=value without quotes' do
      expect(helper.build_filter_condition('id', 42)).to eq('id=42')
    end

    it 'formats array as field IN (v1,v2)' do
      expect(helper.build_filter_condition('id', [1, 2, 3])).to eq('id IN (1,2,3)')
    end

    it 'formats contains operator' do
      expect(helper.build_filter_condition('name', { op: 'contains', value: 'ARzKa' }))
        .to eq('name CONTAINS ("ARzKa")')
    end

    it 'formats contains operator with string keys' do
      expect(helper.build_filter_condition('name', { 'op' => 'contains', 'value' => 'test' }))
        .to eq('name CONTAINS ("test")')
    end

    it 'formats not_in operator' do
      expect(helper.build_filter_condition('id', { op: 'not_in', value: [41, 42] }))
        .to eq('id NOT IN (41,42)')
    end

    it 'formats not_in with single value array' do
      expect(helper.build_filter_condition('id', { op: 'not_in', value: [41] }))
        .to eq('id NOT IN (41)')
    end
  end

  describe '#operator_value?' do
    it 'returns true for hash with :op and :value' do
      expect(helper.operator_value?({ op: 'contains', value: 'x' })).to be true
    end

    it 'returns true for hash with string keys op and value' do
      expect(helper.operator_value?({ 'op' => 'not_in', 'value' => [] })).to be true
    end

    it 'returns false for plain hash without op/value' do
      expect(helper.operator_value?({ name: 'x' })).to be false
    end

    it 'returns false for non-hash' do
      expect(helper.operator_value?('x')).to be false
      expect(helper.operator_value?([1, 2])).to be false
      expect(helper.operator_value?(42)).to be false
    end
  end

  describe '#build_operator_condition' do
    it 'builds CONTAINS condition' do
      expect(helper.build_operator_condition('name', { op: 'contains', value: 'ARzKa' }))
        .to eq('name CONTAINS ("ARzKa")')
    end

    it 'builds NOT IN condition' do
      expect(helper.build_operator_condition('id', { op: 'not_in', value: [41, 42] }))
        .to eq('id NOT IN (41,42)')
    end

    it 'falls back to field=value for unknown operator' do
      expect(helper.build_operator_condition('status', { op: 'eq', value: 'active' }))
        .to eq('status="active"')
    end

    it 'handles symbol op normalized to lowercase' do
      expect(helper.build_operator_condition('name', { op: 'CONTAINS', value: 'x' }))
        .to eq('name CONTAINS ("x")')
    end
  end

  describe '#format_array_values' do
    it 'wraps values in parentheses and joins with comma' do
      expect(helper.format_array_values([1, 2, 3])).to eq('(1,2,3)')
    end

    it 'quotes string values' do
      expect(helper.format_array_values(['a', 'b'])).to eq('("a","b")')
    end
  end

  describe '#format_value' do
    it 'wraps string in double quotes' do
      expect(helper.format_value('hello')).to eq('"hello"')
    end

    it 'converts non-string to string without quotes' do
      expect(helper.format_value(42)).to eq('42')
      expect(helper.format_value(1.5)).to eq('1.5')
    end
  end

  describe '#add_double_quotes' do
    it 'prepends and appends double quotes' do
      expect(helper.add_double_quotes('value')).to eq('"value"')
    end
  end
end
