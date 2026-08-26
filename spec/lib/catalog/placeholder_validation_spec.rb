# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Catalog::PlaceholderValidation, type: :model do
  let(:dummy_class) do
    Class.new do
      include Catalog::PlaceholderValidation

      public :validate_service_catalog_placeholders
    end
  end

  let(:dummy) { dummy_class.new }

  describe '#validate_service_catalog_placeholders' do
    it 'returns success without calling ExpressionPlaceholderValidationService when expr is blank (line 9)' do
      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
      result = dummy.validate_service_catalog_placeholders(expr: nil)
      expect(result).to eq({ success: true, errors: [] })
    end

    it 'returns success without calling ExpressionPlaceholderValidationService when expr is empty string (line 9)' do
      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
      result = dummy.validate_service_catalog_placeholders(expr: '')
      expect(result).to eq({ success: true, errors: [] })
    end

    it 'returns success without calling ExpressionPlaceholderValidationService when expr is whitespace only (line 9)' do
      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
      result = dummy.validate_service_catalog_placeholders(expr: '   ')
      expect(result).to eq({ success: true, errors: [] })
    end

    it 'covers line 9: early return when expr is blank (tabs and newline)' do
      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
      result = dummy.validate_service_catalog_placeholders(expr: "  \t\n  ")
      expect(result).to eq({ success: true, errors: [] })
    end

    it 'passes validate_field_name in options when validate_field_name is present (line 16)' do
      expect(::ExpressionPlaceholderValidationService).to receive(:call).with(
        expr: '{{cf_x}}',
        options: hash_including(
          validation_type: 'hard',
          module_name: 'service_catalog',
          validate_field_name: 'cf_my_field'
        )
      ).and_return({ success: true, errors: [] })
      dummy.validate_service_catalog_placeholders(
        expr: '{{cf_x}}',
        catalog_item_id: 1,
        validate_field_name: 'cf_my_field'
      )
    end
  end
end
