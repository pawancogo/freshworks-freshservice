# frozen_string_literal: true

require 'spec_helper'

describe FormService::Formula::PublicApiFieldValidator, type: :unit do
  let(:default_operands) { [] }
  let(:referenced_fields) { Set.new }
  let(:action) { 'update' }

  describe '#supported_field_type?' do
    context 'when field type is supported' do
      it 'returns true if field type is in SUPPORTED_FIELD_TYPES' do
        field = { 'field_type' => 'custom_text' }  # Use actual supported type
        validator = described_class.new(field, action, referenced_fields, nil, default_operands)

        # Don't mock - test actual behavior
        expect(validator.supported_field_type?).to be_truthy
      end
    end

    context 'when field type is not supported' do
      it 'returns false if field type is not in SUPPORTED_FIELD_TYPES' do
        field = { 'field_type' => 'unsupported_type' }
        validator = described_class.new(field, action, referenced_fields, nil, default_operands)

        expect(validator.supported_field_type?).to be_falsey
      end
    end
  end

  describe '#match_expression' do
    # Covers line 20: return set_error(:formula_modification_not_allowed) if param_expression.blank?
    context 'when param_expression is blank' do
      it 'returns error when expr key is missing' do
        field = { 'field_options' => {} }
        validator = described_class.new(field, action, referenced_fields, nil, default_operands)

        result = validator.send(:match_expression, field)
        expect(result).to be_falsey
        expect(validator.error[:type]).to eq(:formula_modification_not_allowed)
      end

      it 'returns error when expr is nil' do
        field = { 'field_options' => { 'expr' => nil } }
        validator = described_class.new(field, action, referenced_fields, nil, default_operands)

        result = validator.send(:match_expression, field)
        expect(result).to be_falsey
        expect(validator.error[:type]).to eq(:formula_modification_not_allowed)
      end

      it 'returns error when expr is empty string' do
        field = { 'field_options' => { 'expr' => '' } }
        validator = described_class.new(field, action, referenced_fields, nil, default_operands)

        result = validator.send(:match_expression, field)
        expect(result).to be_falsey
        expect(validator.error[:type]).to eq(:formula_modification_not_allowed)
      end
    end

    context 'when expression matches' do
      it 'returns true' do
        field = {
          'id' => '123',
          'field_options' => { 'expr' => 'test_expr' }
        }

        mock_item = double('item')
        mock_field = double('field', id: 123, field_options: { 'expr' => 'test_expr' })
        allow(mock_item).to receive(:flat_fields).and_return([mock_field])
        validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

        result = validator.send(:match_expression, field)
        expect(result).to be_truthy
      end
    end
  end

  describe '#existing_field_expression' do
    # Covers line 29: return nil if item.blank?
    it 'returns nil when item is nil' do
      field = { 'id' => '123' }
      validator = described_class.new(field, action, referenced_fields, nil, default_operands)

      result = validator.send(:existing_field_expression, field)
      expect(result).to be_nil
    end

    # Covers line 32: return nil if field_id.blank?
    it 'returns nil when field id is missing' do
      field = {}
      mock_item = double('item')
      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

      result = validator.send(:existing_field_expression, field)
      expect(result).to be_nil
    end

    it 'returns nil when field id is nil' do
      field = { 'id' => nil }
      mock_item = double('item')
      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

      result = validator.send(:existing_field_expression, field)
      expect(result).to be_nil
    end

    it 'returns nil when original field options are nil' do
      field = { 'id' => '123' }
      mock_field = double('field', id: 123, field_options: nil)
      mock_item = double('item', flat_fields: [mock_field])
      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

      result = validator.send(:existing_field_expression, field)
      expect(result).to be_nil
    end

    # Covers line 35: original_field&.field_options&.dig('expr')
    it 'returns expression when field is found' do
      field = { 'id' => '123' }
      mock_field = double('field', id: 123, field_options: { 'expr' => 'my_expression' })
      mock_item = double('item', flat_fields: [mock_field])
      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

      result = validator.send(:existing_field_expression, field)
      expect(result).to eq('my_expression')
    end

    it 'returns error when expr key value is empty' do
      field = { 'id' => '123' }
      mock_field = double('field', id: 123, field_options: { 'expr' => '' })
      mock_item = double('item', flat_fields: [mock_field])
      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

      result = validator.send(:match_expression, field)
      expect(result).to be_falsey
      expect(validator.error[:type]).to eq(:formula_modification_not_allowed)
    end

    it 'returns error when existing expression does not match the input' do
      field = {
        'id' => '123',
        'field_options' => { 'expr' => 'changed_expr' }
      }

      mock_item = double('item')
      mock_field = double('field', id: 123, field_options: { 'expr' => 'test_expr' })
      allow(mock_item).to receive(:flat_fields).and_return([mock_field])
      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)

      result = validator.send(:match_expression, field)
      expect(result).to be_falsey
      expect(validator.error[:type]).to eq(:formula_expression_mismatch)
    end

    context 'when original_field and expr exist' do
      it 'returns the expr value' do
        field = { 'id' => '123' }

        mock_field = double('field', id: 123, field_options: { 'expr' => 'a + b' })
        mock_item = double('item', flat_fields: [mock_field])
        allow(mock_item).to receive(:flat_fields).and_return([mock_field])

        validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)
        expect(validator.send(:existing_field_expression, field)).to eq('a + b')
      end
    end

    it 'calls match_expression with field' do
      field = { 'id' => '123' }

      mock_field = double('field', id: 123, field_options: { 'expr' => 'a + b' })
      mock_item = double('item', flat_fields: [mock_field])
      allow(mock_item).to receive(:flat_fields).and_return([mock_field])

      validator = described_class.new(field, action, referenced_fields, mock_item, default_operands)
      allow(validator).to receive(:field).and_return(field)

      expect(validator).to receive(:match_expression).with(field).and_return(true)
      validator.send(:validate_expression)
    end
  end
end
