# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ItTasksHelper, type: :helper do
  let(:helper_instance) do
    Class.new do
      include Itil::ItTasksHelper
    end.new
  end

  describe '#resolved_key_for' do
    it 'returns bo-prefixed key when lookup_id starts with bo_' do
      expect(helper_instance.resolved_key_for('bo_123', 45)).to eq('bo_123_45')
    end

    it 'returns value_id when lookup_id is not bo_' do
      expect(helper_instance.resolved_key_for(99, 12)).to eq(12)
    end
  end

  describe '#compute_lookup_field_values' do
    it 'builds resolved_data for non-bo lookups using integer keys' do
      lookup_fields = { 99 => [1, 2] }
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(99, [1, 2]).and_return([[1, 'One'], [2, 'Two']])

      result = helper_instance.compute_lookup_field_values(lookup_fields)

      expect(result).to eq({
        1 => { id: 1, value: 'One' },
        2 => { id: 2, value: 'Two' }
      })
    end

    it 'builds resolved_data for bo lookups using bo_{id}_{value_id} keys' do
      lookup_fields = { 'bo_123' => [1, 2] }
      allow(helper_instance).to receive(:bo_source_values)
        .with('123', [1, 2]).and_return([[1, 'One'], [2, 'Two']])

      result = helper_instance.compute_lookup_field_values(lookup_fields)

      expect(result).to eq({
        'bo_123_1' => { id: 1, value: 'One' },
        'bo_123_2' => { id: 2, value: 'Two' }
      })
    end
  end

  describe '#update_lookup_items' do
    it 'skips non-lookup or non-hash values (guards at line 183)' do
      resolved_data = { 1 => { id: 1, value: 'One' } }
      original_field = { type: 'text', value: 'plain' }
      task_custom_fields = { 20 => [original_field.dup] }

      helper_instance.update_lookup_items(resolved_data, task_custom_fields)

      expect(task_custom_fields[20].first).to eq(original_field)
    end

    it 'skips when lookup data is blank (guard at line 187)' do
      resolved_data = { 1 => { id: 1, value: 'One' } }
      original_field = { type: 'lookup_bigint', value: { id: 99, value: nil } }
      task_custom_fields = { 21 => [original_field.deep_dup] }

      helper_instance.update_lookup_items(resolved_data, task_custom_fields)

      expect(task_custom_fields[21].first).to eq(original_field)
    end

    it 'replaces single non-bo lookup value using integer key' do
      resolved_data = { 1 => { id: 1, value: 'One' } }
      task_custom_fields = {
        10 => [
          { type: 'lookup_bigint', value: { id: 99, value: 1 } }
        ]
      }

      helper_instance.update_lookup_items(resolved_data, task_custom_fields)

      expect(task_custom_fields[10].first[:value]).to eq({ id: 1, value: 'One' })
    end

    it 'replaces multi non-bo lookup values using integer keys' do
      resolved_data = {
        1 => { id: 1, value: 'One' },
        2 => { id: 2, value: 'Two' }
      }
      task_custom_fields = {
        11 => [
          { type: 'multi_lookup', value: { id: 99, value: [1, 2] } }
        ]
      }

      helper_instance.update_lookup_items(resolved_data, task_custom_fields)

      expect(task_custom_fields[11].first[:value]).to eq([
        { id: 1, value: 'One' },
        { id: 2, value: 'Two' }
      ])
    end

    it 'replaces single bo lookup value using bo_{id}_{value_id} key' do
      resolved_data = { 'bo_123_2' => { id: 2, value: 'Two' } }
      task_custom_fields = {
        12 => [
          { type: 'lookup_bigint', value: { id: 'bo_123', value: 2 } }
        ]
      }

      helper_instance.update_lookup_items(resolved_data, task_custom_fields)

      expect(task_custom_fields[12].first[:value]).to eq({ id: 2, value: 'Two' })
    end

    it 'replaces multi bo lookup values using bo_{id}_{value_id} keys' do
      resolved_data = {
        'bo_123_1' => { id: 1, value: 'One' },
        'bo_123_2' => { id: 2, value: 'Two' }
      }
      task_custom_fields = {
        13 => [
          { type: 'multi_lookup', value: { id: 'bo_123', value: [1, 2] } }
        ]
      }

      helper_instance.update_lookup_items(resolved_data, task_custom_fields)

      expect(task_custom_fields[13].first[:value]).to eq([
        { id: 1, value: 'One' },
        { id: 2, value: 'Two' }
      ])
    end
  end
end
