# frozen_string_literal: false
require 'rails_helper'

module Csat
  RSpec.describe TriggerConditionProcessor do
    setup :activate_authlogic
    let(:subject) { Class.new.include(described_class) }

    describe '#update_condition_with_custom_field' do

      let(:custom_field) { OpenStruct.new(name: 'CustomFieldName', field_type: 'unknown_type') }
      let(:condition) { { field_type: 'unknown_type', value: 'some_value' } }

      it 'only updates the :name field when :field_type is unhandled' do
        initial_condition = condition.dup
        subject.new.send(:update_condition_with_custom_field, condition, custom_field)
        condition.delete(:name)
        expect(condition).to eq(initial_condition)
      end
    end

    describe '#process_multi_lookup_field' do
      let(:condition) { { field_type: 'custom_multi_lookup' } }
      let(:custom_field) { { field_options: { 'data_source' => data_source } } }

      before do
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', { 1 => 'data_source_token' })
      end

      context 'when data_source starts with "bo_"' do
        let(:data_source) { 'bo_example' }
        it 'sets data_source directly from custom_field' do
          subject.new.send(:process_multi_lookup_field, condition, custom_field)
          expect(condition[:data_source]).to eq('bo_example')
        end
      end

      context 'when data_source does not start with "bo_"' do
        let(:data_source) { '1' }
        it 'sets data_source using the lookup constant' do
          subject.new.send(:process_multi_lookup_field, condition, custom_field)
          expect(condition[:data_source]).to eq('data_source_token')
        end
      end
    end

    describe '#map_custom_field_values' do

      let(:choices_hash) { { '1' => 'Choice A', '2' => 'Choice B' } }

      it 'returns value unmodified if choices_hash is blank' do
        result = subject.new.send(:map_custom_field_values, ['Choice A', 'Choice B'], {})
        expect(result).to eq(['Choice A', 'Choice B'])
      end

      it 'returns value unmodified if value is blank' do
        result = subject.new.send(:map_custom_field_values, [], choices_hash)
        expect(result).to eq([])
      end

      it 'maps values correctly when both choices_hash and value are present' do
        result = subject.new.send(:map_custom_field_values, ['Choice A', 'Choice B'], choices_hash)
        expect(result).to eq(%w[1 2])
      end
    end

    it 'should return success when condition data has deleted custom field alone' do
      condition_data = { 'any': [{ 'name': "cf_#{Time.now.to_i}", 'operator': 'is', 'value': 1 }] }
      result = subject.new.send(:process_condition_data, condition_data)
      expect(result).to be_falsey
    end
  end
end
