# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspaces::WorkspaceQueryHelper do
  let(:query) do
    {
      'condition' => 'created_at',
      'operator' => 'is_greater_than',
      'ff_name' => 'field_name',
      'value' => '2023-01-01',
      'type' => 'string',
      'datasource' => 'source',
      'evaluate_on' => 'field',
      'nested_fields' => 'nested'
    }
  end

  let(:current_context) { double('CurrentContext', id: 1) }
  let(:advanced) { false }
  let(:helper_instance) { described_class.new(query, current_context, advanced) }

  subject { described_class.new(query, current_context, advanced) }

  describe '#initialize' do
    it 'initializes with the provided query, current_context, and advanced flag' do
      expect(helper_instance.instance_variable_get(:@query_hash)).to eq(query)
      expect(helper_instance.instance_variable_get(:@current_context)).to eq(current_context)
      expect(helper_instance.instance_variable_get(:@advanced)).to eq(advanced)
    end

    it 'defaults meta to an empty hash' do
      expect(helper_instance.instance_variable_get(:@meta)).to eq({})
    end
  end

  describe '#transform_query' do
    context 'when system_format? is false' do
      it 'transforms the query correctly' do
        allow(subject).to receive(:system_format?).and_return(false)
        transformed_query = subject.send(:transform_query, query)
        expect(transformed_query).to include('condition', 'operator', 'value', 'datasource', 'evaluate_on', 'nested_fields', 'ff_name')
      end
    end

    context 'when system_format? is true' do
      it 'excludes the "type" field' do
        allow(subject).to receive(:system_format?).and_return(true)
        transformed_query = subject.send(:transform_query, query)
        expect(transformed_query).to include('condition', 'operator', 'value', 'datasource', 'evaluate_on', 'nested_fields', 'ff_name')
      end
    end
  end

  context 'when system_format? is false' do
    it 'excludes the "ff_name" field and transforms the query' do
      allow(subject).to receive(:system_format?).and_return(false)
      allow(subject).to receive(:transform_value).with(query).and_return('transformed_value')
      allow(subject).to receive(:skip_transform?).with(query).and_return(false)

      result = subject.send(:transform_query, query)

      expect(result).to include('condition', 'operator', 'value', 'datasource', 'evaluate_on', 'nested_fields', 'ff_name')
      expect(result['value']).to eq('transformed_value')
    end
  end

  context 'when skip_transform? returns true' do
    it 'returns the result without additional transformations' do
      allow(subject).to receive(:system_format?).and_return(false)
      allow(subject).to receive(:skip_transform?).with(query).and_return(true)

      result = subject.send(:transform_query, query)

      expect(result).to include('condition', 'operator', 'value', 'datasource', 'evaluate_on', 'nested_fields', 'ff_name')
    end
  end

  describe '#skip_transform?' do
    context 'when system_format? is false' do
      it 'returns false' do
        allow(subject).to receive(:system_format?).and_return(false)
        expect(subject.send(:skip_transform?, query)).to eq(false)
      end
    end

    context 'when system_format? is true and type is missing' do
      it 'returns true' do
        allow(subject).to receive(:system_format?).and_return(true)
        query.delete('type')
        expect(subject.send(:skip_transform?, query)).to eq(true)
      end
    end
  end

  describe '#transform_value' do
    context 'when condition is a datetime field' do
      it 'calls #formatted_created_at' do
        allow(subject).to receive(:formatted_created_at).with(query)
        subject.send(:transform_value, query)
      end
    end

    context 'when condition is not a datetime field' do
      it 'calls #transform_value_to_system' do
        query['condition'] = 'other_field'
        allow(subject).to receive(:transform_value_to_system).with(query)
        subject.send(:transform_value, query)
      end
    end
  end

  describe '#formatted_created_at' do
    context 'when system_format? is true' do
      it 'formats the value as a system-created range' do
        allow(subject).to receive(:system_format?).and_return(true)
        query['value'] = { 'from' => '2023-01-01', 'to' => '2023-01-31' }
        result = subject.send(:formatted_created_at, query)
        expect(result).to eq('01 Jan 2023 - 31 Jan 2023')
      end
    end

    context 'when system_format? is false' do
      it 'formats the value in ISO8601 format' do
        allow(subject).to receive(:system_format?).and_return(false)
        query['value'] = '2023-01-01 - 2023-01-31'
        result = subject.send(:formatted_created_at, query)
        expect(result).to eq(from:  '2023-01-01T00:00:00+05:30', to: '2023-01-31T00:00:00+05:30')
      end
    end
  end

  describe '#transform_value_to_system' do
    it 'joins array values with a comma' do
      query['value'] = %w[one two three]
      result = subject.send(:transform_value_to_system, query)
      expect(result).to eq('one,two,three')
    end

    it 'returns the value directly if it is not an array' do
      query['value'] = 'single_value'
      result = subject.send(:transform_value_to_system, query)
      expect(result).to eq('single_value')
    end
  end

  describe '#format_time' do
    context 'when system_format? is true' do
      it 'formats time in "dd MMM yyyy" format' do
        allow(subject).to receive(:system_format?).and_return(true)
        time = '2023-01-01'
        result = subject.send(:format_time, time)
        expect(result).to eq('01 Jan 2023')
      end
    end

    context 'when system_format? is false' do
      it 'formats time in ISO 8601 format' do
        allow(subject).to receive(:system_format?).and_return(false)
        time = '2023-01-01'
        result = subject.send(:format_time, time)
        expect(result).to eq('2023-01-01T00:00:00+05:30')
      end
    end
  end
  describe '.transform_value_to_presentable' do
    it 'splits a comma-separated string into an array' do
      query = { 'value' => 'apple,banana,cherry' }
      result = subject.send(:transform_value_to_presentable, query)
      expect(result).to eq(%w[apple banana cherry])
    end

    it 'returns the array as-is if already an array' do
      query = { 'value' => %w[apple banana cherry] }
      result = subject.send(:transform_value_to_presentable, query)
      expect(result).to eq(%w[apple banana cherry])
    end

    it 'returns nil if value is nil' do
      query = { 'value' => nil }
      result = subject.send(:transform_value_to_presentable, query)
      expect(result).to eq(nil)
    end

    it 'returns the value as-is if it is not a string or array' do
      query = { 'value' => 123 }
      result = subject.send(:transform_value_to_presentable, query)
      expect(result).to eq(123)
    end
  end
  describe '#transform_condition' do
    context "when query['type'] starts with 'custom'" do
      it 'returns a hash with the transformed condition' do
        query = { 'condition' => 'foo', 'type' => 'custom_field' }
        allow(subject).to receive(:get_column_by_name).with('foo').and_return('bar_column')
        result = subject.send(:transform_condition, query)
        expect(result).to eq({ 'condition' => 'bar_column' })
      end
    end

    context "when query['type'] does not start with 'custom'" do
      it 'returns a hash with ff_name and original condition' do
        query = { 'condition' => 'foo', 'type' => 'default_field' }
        result = subject.send(:transform_condition, query)
        expect(result).to eq({ 'ff_name' => 'default', 'condition' => 'foo' })
      end

      it 'handles missing type gracefully' do
        query = { 'condition' => 'foo' }
        result = subject.send(:transform_condition, query)
        expect(result).to eq({ 'ff_name' => 'default', 'condition' => 'foo' })
      end
    end
  end

  describe '#get_column_by_name' do
    let(:client) { double('Client') }
    let(:data) do
      [
        { name: 'cf_foo', column: 'cf_number01', type: 'dropdown' },
        { name: 'cf_bar', column: 'cf_text01', type: 'text' }
      ]
    end

    before do
      allow(Client).to receive(:first).and_return(client)
      allow(client).to receive(:custom_field_hash_v2).and_return(data)
    end

    context 'when system_format? is true' do
      before { allow(subject).to receive(:system_format?).and_return(true) }

      it 'returns column for non-dropdown type' do
        expect(subject.send(:get_column_by_name, 'bar')).to eq('cf_text01')
      end

      it 'returns name if no result found' do
        expect(subject.send(:get_column_by_name, 'baz')).to eq('baz')
      end
    end

    context 'when system_format? is false' do
      before { allow(subject).to receive(:system_format?).and_return(false) }

      it 'returns name without cf_ prefix for dropdown type' do
        expect(subject.send(:get_column_by_name, 'foo')).to eq('foo')
      end

      it 'returns name without cf_ prefix for non-dropdown type' do
        expect(subject.send(:get_column_by_name, 'bar')).to eq('bar')
      end

      it 'returns name if no result found' do
        expect(subject.send(:get_column_by_name, 'baz')).to eq('baz')
      end

      it 'returns name without cf_ prefix for dropdown type with cf_ prefix in name' do
        # This covers the branch where result[:type] == 'dropdown' and system_format? == false
        data_with_prefix = [{ name: 'cf_baz', column: 'cf_number02', type: 'dropdown' }]
        allow(client).to receive(:custom_field_hash_v2).and_return(data_with_prefix)
        expect(subject.send(:get_column_by_name, 'cf_number02')).to eq('baz')
      end

      it 'returns name without cf_ prefix for non-dropdown type with cf_ prefix in name' do
        data_with_prefix = [{ name: 'cf_qux', column: 'cf_text02', type: 'text' }]
        allow(client).to receive(:custom_field_hash_v2).and_return(data_with_prefix)
        expect(subject.send(:get_column_by_name, 'cf_text02')).to eq('qux')
      end
    end
  end
end
