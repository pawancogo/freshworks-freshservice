# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Formula::ValidationSupport, type: :unit do
  let(:host_class) do
    Class.new do
      include FormService::Formula::ValidationSupport

      attr_accessor :flat_fields
    end
  end

  let(:instance) { host_class.new }

  let(:text_field) do
    double('TextField', id: 1, name: 'cf_text',
           formula_field?: false, rich_text_field?: false, attachment_field?: false)
  end

  let(:formula_field) do
    double('FormulaField', id: 2, name: 'cf_formula',
           formula_field?: true, rich_text_field?: false, attachment_field?: false)
  end

  let(:rich_text_field) do
    double('RichTextField', id: 3, name: 'cf_rich',
           formula_field?: false, rich_text_field?: true, attachment_field?: false)
  end

  let(:attachment_field) do
    double('AttachmentField', id: 4, name: 'cf_attach',
           formula_field?: false, rich_text_field?: false, attachment_field?: true)
  end

  before do
    instance.flat_fields = [text_field, formula_field, rich_text_field, attachment_field]
  end

  describe '#flat_fields_by_id' do
    it 'returns a hash of fields indexed by id' do
      result = instance.flat_fields_by_id
      expect(result[1]).to eq(text_field)
      expect(result[2]).to eq(formula_field)
      expect(result[3]).to eq(rich_text_field)
      expect(result[4]).to eq(attachment_field)
    end

    it 'memoizes the result' do
      first_call = instance.flat_fields_by_id
      expect(instance.flat_fields_by_id).to equal(first_call)
    end
  end

  describe '#valid_formula_operand_field_names_set' do
    it 'returns a Set of field names excluding formula, rich text, and attachment fields' do
      result = instance.valid_formula_operand_field_names_set
      expect(result).to be_a(Set)
      expect(result).to include('cf_text')
      expect(result).not_to include('cf_formula')
      expect(result).not_to include('cf_rich')
      expect(result).not_to include('cf_attach')
    end

    it 'memoizes the result' do
      first_call = instance.valid_formula_operand_field_names_set
      expect(instance.valid_formula_operand_field_names_set).to equal(first_call)
    end

    it 'returns an empty set when all fields are excluded types' do
      instance.flat_fields = [formula_field, rich_text_field, attachment_field]
      expect(instance.valid_formula_operand_field_names_set).to be_empty
    end
  end
end
