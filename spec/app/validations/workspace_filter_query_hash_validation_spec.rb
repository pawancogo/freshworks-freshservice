# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceFilterQueryHashValidation do
  let(:custom_field_names) { %w[cf_age cf_location cf_name] }
  let(:default_conditional_fields) { WorkspaceFilterConstants.default_conditional_fields }
  let(:all_operators) { WorkspaceFilterConstants.all_operators }
  let(:query_type_options) { WorkspaceFilterConstants.query_type_options }
  let(:array_valued_operators) { WorkspaceFilterConstants.array_valued_operators }

  before do
    allow(WorkspaceFilterConstants).to receive(:default_conditional_fields).and_return(default_conditional_fields)
    allow(WorkspaceFilterConstants).to receive(:all_operators).and_return(all_operators)
    allow(WorkspaceFilterConstants).to receive(:query_type_options).and_return(query_type_options)
    allow(WorkspaceFilterConstants).to receive(:array_valued_operators).and_return(array_valued_operators)
  end

  describe 'validations' do
    context 'with valid default type' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'operator' => all_operators.first,
          'type' => 'default',
          'value' => ['foo']
        }
      end

      it 'is valid' do
        v = described_class.new(query, custom_field_names)
        expect(v).to be_valid
      end
    end

    context 'with valid custom_field type' do
      let(:query) do
        {
          'condition' => custom_field_names.first,
          'operator' => all_operators.first,
          'type' => 'custom_field',
          'value' => ['foo']
        }
      end

      it 'is valid' do
        v = described_class.new(query, custom_field_names)
        expect(v).to be_valid
      end
    end

    context 'when condition is missing' do
      let(:query) do
        {
          'operator' => all_operators.first,
          'type' => 'default',
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:condition]).to be_present
      end
    end

    context 'when operator is missing' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'type' => 'default',
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:operator]).to be_present
      end
    end

    context 'when operator is invalid' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'operator' => 'invalid_op',
          'type' => 'default',
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:operator]).to be_present
      end
    end

    context 'when type is missing' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'operator' => all_operators.first,
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:type]).to be_present
      end
    end

    context 'when type is invalid' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'operator' => all_operators.first,
          'type' => 'invalid_type',
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:type]).to be_present
      end
    end

    context 'when value is missing' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'operator' => all_operators.first,
          'type' => 'default'
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:value]).to be_present
      end
    end

    context 'when operator is array-valued and value is not array' do
      let(:query) do
        {
          'condition' => default_conditional_fields.first,
          'operator' => array_valued_operators.first,
          'type' => 'default',
          'value' => 'not_an_array'
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:value]).to be_present
      end
    end

    context 'when type is default and condition is not in default_conditional_fields' do
      let(:query) do
        {
          'condition' => 'not_in_default',
          'operator' => all_operators.first,
          'type' => 'default',
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:condition]).to be_present
      end
    end

    context 'when type is custom_field and condition is not in custom_field_names' do
      let(:query) do
        {
          'condition' => 'not_a_custom_field',
          'operator' => all_operators.first,
          'type' => 'custom_field',
          'value' => ['foo']
        }
      end

      it 'is invalid' do
        v = described_class.new(query, custom_field_names)
        expect(v).not_to be_valid
        expect(v.errors[:condition]).to be_present
      end
    end

    context 'when date_field? is false' do
      let(:query) do
        {
          'condition' => 'not_a_date_field',
          'operator' => 'is_greater_than',
          'type' => 'default',
          'value' => 'not_a_hash'
        }
      end

      before do
        allow(ParamsHelper).to receive(:hash_like?).and_return(false)
        allow_any_instance_of(WorkspaceFilterQueryHashValidation).to receive(:date_field?).and_return(false)
      end

      it 'does not add date_field_value error' do
        v = described_class.new(query, custom_field_names)
        v.valid?
        expect(v.errors[:value]).not_to include(:query_hash_dependent_value_missing)
      end
    end
  end
  describe '#date_field_value' do
    let(:custom_field_names) { [] }
    let(:query) do
      {
        'condition' => 'created_at',
        'operator' => 'is_greater_than',
        'type' => 'default',
        'value' => value
      }
    end

    subject { described_class.new(query, custom_field_names) }

    context 'when value is missing from/to' do
      let(:value) { { 'from' => nil, 'to' => nil } }

      it 'adds an error on value' do
        subject.valid?
        expect(subject.errors[:value]).to include(" 'from' and 'to' values should not be blank")
      end
    end

    context 'when value has from and to' do
      let(:value) { { 'from' => '2024-01-01', 'to' => '2024-01-31' } }

      it 'does not add an error on value' do
        subject.valid?
        expect(subject.errors[:value]).to be_blank
      end
    end
  end
  describe '#field_condition_and_type' do
    let(:custom_field_names) { %w[cf_age cf_location] }

    context "when type is 'custom_field' and condition is valid" do
      let(:query) { { 'condition' => 'cf_age', 'operator' => 'is', 'type' => 'custom_field', 'value' => ['foo'] } }

      it 'does not add a condition error' do
        v = described_class.new(query, custom_field_names)
        v.send(:field_condition_and_type)
        expect(v.errors[:condition]).to be_blank
      end
    end

    context "when type is 'custom_field' and condition is invalid" do
      let(:query) { { 'condition' => 'not_a_custom_field', 'operator' => 'is', 'type' => 'custom_field', 'value' => ['foo'] } }

      it 'adds a condition error' do
        v = described_class.new(query, custom_field_names)
        v.send(:field_condition_and_type)
        expect(v.errors[:condition]).to be_present
      end

      it 'adds a type error and does not call validate_default_condition or validate_custom_field_condition' do
        query = { 'condition' => 'not_a_custom_field', 'operator' => 'is', 'type' => 'special_field', 'value' => ['foo'] }
        v = described_class.new(query, custom_field_names)
        expect(v).not_to receive(:validate_default_condition)
        expect(v).not_to receive(:validate_custom_field_condition)
        v.send(:field_condition_and_type)
      end
    end
  end
end
