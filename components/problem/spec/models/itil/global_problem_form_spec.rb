# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::GlobalProblemForm, type: :model do
  subject(:form) { described_class.new }

  describe 'class hierarchy' do
    it 'inherits from ServiceForm' do
      expect(described_class.superclass).to eq(ServiceForm)
    end
  end

  describe 'constants' do
    describe 'PROBLEM_FORM_FIELD_CLASS' do
      it 'is set to Itil::ProblemFormField' do
        expect(described_class::PROBLEM_FORM_FIELD_CLASS).to eq('Itil::ProblemFormField')
      end
    end

    describe 'PROBLEM_FORM_FORM_ID' do
      it 'is set to service_form_id' do
        expect(described_class::PROBLEM_FORM_FORM_ID).to eq('service_form_id')
      end
    end

    describe 'CUSTOM_FIELDS_SUPPORTED' do
      let(:expected_fields) do
        %i[
          custom_text custom_paragraph custom_dropdown custom_number
          custom_checkbox custom_decimal custom_url custom_date
        ]
      end

      it 'contains exactly the expected field types' do
        expect(described_class::CUSTOM_FIELDS_SUPPORTED).to eq(expected_fields)
      end

      it 'is frozen' do
        expect(described_class::CUSTOM_FIELDS_SUPPORTED).to be_frozen
      end
    end

    describe 'CUSTOM_DB_COLUMNS' do
      subject(:columns) { described_class::CUSTOM_DB_COLUMNS }

      it 'is frozen' do
        expect(columns).to be_frozen
      end

      it 'defines all 8 column types' do
        # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
        expected_keys = %i[varchar_255 integer_11 date_time date tiny_int_1 text decimal bigint]
        # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
        expect(columns.keys).to match_array(expected_keys)
      end

      it 'uses gf_ prefix for all column names' do
        columns.each_value do |config|
          expect(config[:column_name]).to start_with('gf_')
        end
      end

      it 'shares the same column name for date and date_time' do
        expect(columns[:date][:column_name]).to eq(columns[:date_time][:column_name])
      end

      # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      {
        varchar_255: { column_name: 'gf_string_',   column_limits: 30 },
        integer_11:  { column_name: 'gf_long_',     column_limits: 10 },
        date_time:   { column_name: 'gf_datetime_', column_limits: 10 },
        date:        { column_name: 'gf_datetime_', column_limits: 10 },
        tiny_int_1:  { column_name: 'gf_boolean_',  column_limits: 5 },
        text:        { column_name: 'gf_text_',     column_limits: 10 },
        decimal:     { column_name: 'gf_decimal_',  column_limits: 10 },
        bigint:      { column_name: 'gf_bigint_',   column_limits: 10 }
        # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
      }.each do |type, expected|
        it "maps #{type} to column '#{expected[:column_name]}' with limit #{expected[:column_limits]}" do
          expect(columns[type]).to eq(expected)
        end
      end
    end
  end

  describe 'BaseGlobalForm behavior' do
    describe '#global_field?' do
      it 'returns true' do
        expect(form.global_field?).to be true
      end
    end

    describe '#workspace_id' do
      it 'returns the global workspace display id' do
        expect(form.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
    end

    describe '#blueprint' do
      it 'returns Itil::CustomFormFieldBlueprint' do
        expect(form.blueprint).to eq(Itil::CustomFormFieldBlueprint)
      end
    end
  end

  describe '#config_field_module_type (private)' do
    it 'returns :ProblemFieldConfiguration' do
      expect(form.send(:config_field_module_type)).to eq(:ProblemFieldConfiguration)
    end
  end
end
