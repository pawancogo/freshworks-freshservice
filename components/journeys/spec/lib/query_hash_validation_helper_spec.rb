# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Journeys::QueryHashValidationHelper do
  let(:dummy_class) do
    Class.new do
      include ActiveModel::Validations
      include Journeys::QueryHashValidationHelper

      attr_accessor :query_hash, :module_type

      def initialize(query_hash, module_type)
        @query_hash = query_hash
        @module_type = module_type
      end

      def validate!
        validate_request_filter_query_hash(query_hash, :query_hash, module_type)
      end
    end
  end

  let(:module_type) { 'journey' }

  before do
    stub_const('DummyValidator', dummy_class)
  end

  context 'when all query_hash items are valid' do
    it 'does not add errors' do
      query_hash = [
        { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
      ]
      validator = DummyValidator.new(query_hash, module_type)

      allow(Journeys::QueryHashValidation)
        .to receive(:new)
        .and_return(instance_double(Journeys::QueryHashValidation, valid?: true))

      validator.validate!
      expect(validator.errors).to be_empty
    end
  end

  context 'when some query_hash items are invalid' do
    it 'adds formatted errors to the object' do
      query_hash = [
        { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
      ]
      validator = DummyValidator.new(query_hash, module_type)

      invalid_validator = instance_double(
        Journeys::QueryHashValidation,
        valid?: false,
        errors: { condition: ['invalid value'] },
        error_options: {}
      )

      formatted_error = OpenStruct.new(field: 'condition', message: 'invalid value')

      allow(Journeys::QueryHashValidation).to receive(:new).and_return(invalid_validator)
      allow(ErrorHelper).to receive(:format_error).and_return([formatted_error])

      validator.validate!
    end
  end
end
