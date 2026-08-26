# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Catalog::CustomValidationFieldValidator, type: :model do
  describe '#initialize' do
    it 'sets field with indifferent access' do
      field = { 'type' => 1001, 'label' => 'Test Field' }
      validator = described_class.new(field)
      expect(validator.field).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(validator.field['type']).to eq(1001)
      expect(validator.field[:type]).to eq(1001)
    end

    it 'initializes error as nil' do
      field = { 'type' => 1001 }
      validator = described_class.new(field)
      expect(validator.error).to be_nil
    end
  end

  describe '#field_label' do
    context 'when field is a content field' do
      let(:field_type) { Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] }
      let(:field) do
        {
          'type' => field_type,
          'field_options' => { 'content_name' => 'Content Name' }
        }
      end
      let(:validator) { described_class.new(field) }

      it 'returns content_name from field_options' do
        expect(validator.field_label).to eq('Content Name')
      end

      it 'handles nil field_options' do
        field['field_options'] = nil
        validator = described_class.new(field)
        expect(validator.field_label).to be_nil
      end

      it 'handles missing field_options' do
        field.delete('field_options')
        validator = described_class.new(field)
        expect(validator.field_label).to be_nil
      end
    end

    context 'when field is not a content field' do
      let(:field) do
        {
          'type' => 1001,
          'label' => 'Regular Field Label',
          'field_options' => {}
        }
      end
      let(:validator) { described_class.new(field) }

      it 'returns label from field' do
        expect(validator.field_label).to eq('Regular Field Label')
      end
    end
  end

  describe '#valid?' do
    context 'when no custom validation keys are present' do
      let(:field) { { 'type' => 1001, 'field_options' => {} } }
      let(:validator) { described_class.new(field) }

      it 'returns true without validation' do
        expect(validator.valid?).to be true
        expect(validator.error).to be_nil
      end
    end

    context 'when custom validation keys are present' do
      let(:field) do
        {
          'type' => 1001,
          'field_options' => {
            'validation_constraint' => '> 0',
            'validation_error_message' => 'Must be greater than 0',
            'validation_type' => 'custom'
          }
        }
      end

      context 'when field type is supported' do
        before do
          # Use actual field type code for custom_text (1001) which is in CUSTOM_VALIDATION_FIELD_TYPES_SUPPORTED
          allow(Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1001).and_return(:custom_text)
        end

        context 'when error message is blank' do
          let(:field) do
            {
              'type' => 1001,
              'label' => 'Test Field',
              'field_options' => {
                'validation_constraint' => '> 0',
                'validation_error_message' => '',
                'validation_type' => 'custom'
              }
            }
          end

          it 'returns false and sets validation_error_message_required error' do
            validator = described_class.new(field)
            expect(validator.valid?).to be false
            expect(validator.error[:type]).to eq(:validation_error_message_required)
            expect(validator.error[:params][:field_label]).to eq('Test Field')
          end
        end

        context 'when error message length is within limit' do
          it 'returns true' do
            validator = described_class.new(field)
            expect(validator.valid?).to be true
            expect(validator.error).to be_nil
          end
        end

        context 'when error message length exceeds limit' do
          let(:long_message) { 'a' * 256 }
          let(:field) do
            {
              'type' => 1001,
              'label' => 'Test Field',
              'field_options' => {
                'validation_constraint' => '> 0',
                'validation_error_message' => long_message,
                'validation_type' => 'custom'
              }
            }
          end

          it 'returns false and sets error' do
            validator = described_class.new(field)
            expect(validator.valid?).to be false
            expect(validator.error[:type]).to eq(:validation_error_message_length_exceeded)
            expect(validator.error[:params][:field_label]).to eq('Test Field')
          end
        end
      end

      context 'when field is a formula field' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Formula Field',
            'field_options' => {
              'formula' => 'true',
              'validation_constraint' => '> 0'
            }
          }
        end

        it 'returns false and sets unsupported error' do
          validator = described_class.new(field)
          expect(validator.valid?).to be false
          expect(validator.error[:type]).to eq(:custom_validation_not_supported)
          expect(validator.error[:params][:field_label]).to eq('Formula Field')
        end
      end

      context 'when field type is not supported' do
        let(:field) do
          {
            'type' => 1014, # custom_attachment (not in CUSTOM_VALIDATION_FIELD_TYPES_SUPPORTED)
            'label' => 'Attachment Field',
            'field_options' => {
              'validation_constraint' => '> 0'
            }
          }
        end

        before do
          # custom_attachment is not in CUSTOM_VALIDATION_FIELD_TYPES_SUPPORTED, so no need to stub
          allow(Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1014).and_return(:custom_attachment)
        end

        it 'returns false and sets unsupported error' do
          validator = described_class.new(field)
          expect(validator.valid?).to be false
          expect(validator.error[:type]).to eq(:custom_validation_not_supported)
          expect(validator.error[:params][:field_label]).to eq('Attachment Field')
        end
      end

      context 'when field_type is not present in tokens map' do
        let(:field) do
          {
            'type' => 9999,
            'label' => 'Unknown Field',
            'field_options' => {
              'validation_constraint' => '> 0',
              'validation_error_message' => 'Must be greater than 0',
            }
          }
        end

        before do
          allow(Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(9999).and_return(nil)
        end

        it 'returns true when field_type is nil' do
          validator = described_class.new(field)
          expect(validator.valid?).to be true
          expect(validator.error).to be_nil
        end
      end
    end
  end

  describe '#content_field?' do
    let(:validator) { described_class.new(field) }

    context 'when field type is custom_static_rich_text' do
      let(:field_type) { Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] }
      let(:field) { { 'type' => field_type } }

      it 'returns true' do
        expect(validator.send(:content_field?)).to be true
      end
    end

    context 'when field type is not custom_static_rich_text' do
      let(:field) { { 'type' => 1001 } }

      it 'returns false' do
        expect(validator.send(:content_field?)).to be false
      end
    end
  end

  describe '#set_unsupported_error' do
    let(:field) do
      {
        'type' => 1001,
        'label' => 'Test Field',
        'field_options' => {}
      }
    end
    let(:validator) { described_class.new(field) }

    it 'sets error with correct type and params' do
      result = validator.send(:set_unsupported_error)
      expect(result).to be false
      expect(validator.error[:type]).to eq(:custom_validation_not_supported)
      expect(validator.error[:params][:field_label]).to eq('Test Field')
    end
  end

  describe '#validate_error_message' do
    let(:field) do
      {
        'type' => 1001,
        'label' => 'Test Field',
        'field_options' => {}
      }
    end
    let(:validator) { described_class.new(field) }

    context 'when validation_error_message is blank' do
      context 'when validation_error_message is not present' do
        it 'returns false and sets validation_error_message_required error' do
          result = validator.send(:validate_error_message)
          expect(result).to be false
          expect(validator.error[:type]).to eq(:validation_error_message_required)
          expect(validator.error[:params][:field_label]).to eq('Test Field')
        end
      end

      context 'when validation_error_message is empty string' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Test Field',
            'field_options' => {
              'validation_error_message' => ''
            }
          }
        end

        it 'returns false and sets validation_error_message_required error' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be false
          expect(validator.error[:type]).to eq(:validation_error_message_required)
          expect(validator.error[:params][:field_label]).to eq('Test Field')
        end
      end

      context 'when validation_error_message is whitespace only' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Test Field',
            'field_options' => {
              'validation_error_message' => '   '
            }
          }
        end

        it 'returns false and sets validation_error_message_required error' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be false
          expect(validator.error[:type]).to eq(:validation_error_message_required)
          expect(validator.error[:params][:field_label]).to eq('Test Field')
        end
      end

      context 'when field is a content field' do
        let(:field_type) { Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] }
        let(:field) do
          {
            'type' => field_type,
            'field_options' => {
              'content_name' => 'Content Field Name',
              'validation_error_message' => ''
            }
          }
        end

        it 'uses content_name in error message' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be false
          expect(validator.error[:type]).to eq(:validation_error_message_required)
          expect(validator.error[:params][:field_label]).to eq('Content Field Name')
        end
      end
    end

    context 'when validation_error_message is present and not blank' do
      context 'when length is within limit' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Test Field',
            'field_options' => {
              'validation_error_message' => 'Valid error message'
            }
          }
        end

        it 'returns true' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be true
          expect(validator.error).to be_nil
        end
      end

      context 'when length equals limit (255 characters)' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Test Field',
            'field_options' => {
              'validation_error_message' => 'a' * 255
            }
          }
        end

        it 'returns true' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be true
          expect(validator.error).to be_nil
        end
      end

      context 'when length exceeds limit (256 characters)' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Test Field',
            'field_options' => {
              'validation_error_message' => 'a' * 256
            }
          }
        end

        it 'returns false and sets validation_error_message_length_exceeded error' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be false
          expect(validator.error[:type]).to eq(:validation_error_message_length_exceeded)
          expect(validator.error[:params][:field_label]).to eq('Test Field')
        end
      end

      context 'when length significantly exceeds limit' do
        let(:field) do
          {
            'type' => 1001,
            'label' => 'Test Field',
            'field_options' => {
              'validation_error_message' => 'a' * 500
            }
          }
        end

        it 'returns false and sets validation_error_message_length_exceeded error' do
          validator = described_class.new(field)
          result = validator.send(:validate_error_message)
          expect(result).to be false
          expect(validator.error[:type]).to eq(:validation_error_message_length_exceeded)
          expect(validator.error[:params][:field_label]).to eq('Test Field')
        end
      end
    end
  end
end
