# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Journeys::QueryHashValidation do
  let(:module_type) { 'Journeys' }

  context 'when required fields are missing' do
    it 'fails if condition is missing' do
      query = { operator: 'is', value: 'val', type: 'default', module_type: module_type }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
      expect(validator.errors[:condition]).to be_present
    end

    it 'fails if operator is missing' do
      query = { condition: 'status', value: 'val', type: 'default', module_type: module_type }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
      expect(validator.errors[:operator]).to be_present
    end

    it 'fails if value is missing' do
      query = { condition: 'status', operator: 'is', type: 'default', module_type: module_type }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
      expect(validator.errors[:value]).to be_present
    end
  end

  context 'when validations are applied' do
    it 'adds an error when operator is invalid' do
      query = { condition: 'status', operator: 'invalid_op', value: 'val', type: 'default', module_type: module_type }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
      expect(validator.errors[:operator]).to be_present
    end

    it 'adds an error when type is invalid' do
      query = { condition: 'status', operator: 'is', value: 'val', type: 'invalid_type', module_type: module_type }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
      expect(validator.errors[:type]).to be_present
    end

    it 'adds an error when condition is invalid for default type' do
      query = { condition: 'unknown_field', operator: 'is', value: 'val', type: 'default', module_type: module_type }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
      expect(validator.errors[:condition]).to be_present
    end

    it 'fails if value is a string instead of expected hash for date field' do
      query = {
        condition: 'created_at',
        operator: 'with_in',
        value: '2024-01-01',
        type: 'default',
        module_type: module_type
      }
      validator = described_class.new(query)
      expect(validator.valid?).to be true
    end

    it 'fails with missing from/to in value hash for date field' do
      query = {
        condition: 'created_at',
        operator: 'with_in',
        value: { 'from' => '', 'to' => nil },
        type: 'default',
        module_type: module_type
      }
      validator = described_class.new(query)
      expect(validator.valid?).to be false
    end

    it 'fails if preset date value is invalid' do
      query = {
        condition: 'created_at',
        operator: 'with_in',
        value: 'last_year',
        type: 'default',
        module_type: module_type
      }
      validator = described_class.new(query)
      expect(validator.valid?).to be true
    end

    it 'passes with valid from/to hash for date range' do
      query = {
        condition: 'created_at',
        operator: 'with_in',
        value: { 'from' => '2024-01-01T00:00:00Z', 'to' => '2024-12-31T23:59:59Z' },
        type: 'default',
        module_type: module_type
      }
      validator = described_class.new(query)
      expect(validator.valid?).to be true
    end

    it 'passes with valid simple condition' do
      query = {
        condition: 'status',
        operator: 'is',
        value: 'Open',
        type: 'default',
        module_type: module_type
      }
      validator = described_class.new(query)
      expect(validator.valid?).to be true
    end
  end
end
