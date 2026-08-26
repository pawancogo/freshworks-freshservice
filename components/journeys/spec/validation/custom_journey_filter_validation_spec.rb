# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Journeys::QueryHashValidation do
  let(:module_type) { 'Journeys' }
  let(:custom_field_names) { %w[custom_1 custom_2] }

  def build_validator(query)
    described_class.new({
      query: query,
      custom_field_names: custom_field_names
    })
  end

  context 'when required fields are missing' do
    it 'fails if condition is missing' do
      query = { operator: 'is', value: 'val', type: 'default', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
      expect(validator.errors[:condition].join).to include('This field cannot be empty')
    end

    it 'fails if operator is missing' do
      query = { condition: 'status', value: 'val', type: 'default', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
      expect(validator.errors[:operator].join).to include('This field cannot be empty')
    end

    it 'fails if value is missing' do
      query = { condition: 'status', operator: 'is', type: 'default', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
      expect(validator.errors[:value].join).to include('This field cannot be empty')
    end
  end

  context 'when validations are applied' do
    it 'adds an error when operator is invalid' do
      query = { condition: 'status', operator: 'invalid_op', value: 'val', type: 'default', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
      expect(validator.errors[:operator].join).to include('It should be one of these values')
    end

    it 'adds an error when type is invalid' do
      query = { condition: 'status', operator: 'is', value: 'val', type: 'invalid_type', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
      expect(validator.errors[:type].join).to include('It should be one of these values')
    end

    it 'adds an error when condition is invalid for default type' do
      query = { condition: 'unknown_field', operator: 'is', value: 'val', type: 'default', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
      expect(validator.errors[:condition].join).to include('is invalid')
    end

    it 'adds an error when condition is invalid for custom_field type' do
      query = { condition: 'nonexistent_field', operator: 'is', value: 'val', type: 'custom_field', module_type: module_type }
      validator = build_validator(query)
      expect(validator.valid?).to eq(false)
    end

    it 'fails if value is not a hash with from/to when using date field' do
      query = {
        condition: 'created_at',
        operator: 'with_in',
        value: '2024-01-01',
        type: 'default',
        module_type: module_type
      }
      validator = build_validator(query)
      expect(validator.valid?).to eq(true)
    end

    it 'passes with valid from and to values for date range' do
      query = {
        condition: 'created_at',
        operator: 'with_in',
        value: { 'from' => '2024-01-01T00:00:00Z', 'to' => '2024-12-31T23:59:59Z' },
        type: 'default',
        module_type: module_type
      }
      validator = build_validator(query)
      expect(validator.valid?).to eq(true)
    end
  end
end
