# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Validations::FieldValidator do

  describe '#valid?' do

    context '#custom_text' do
      context 'when length of string is less than 255' do
        it 'returns true' do
          field = double('field', field_type: 'custom_text')
          value = 'Surya'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when length of string is more than 255' do
        it 'returns false' do
          field = double('field', field_type: 'custom_text')
          value = 'A' * 260
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
      context 'when input is of type integer' do
        it 'returns false' do
          field = double('field', field_type: 'custom_text')
          value = 123
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
    end

    context '#custom_paragraph' do
      context 'when length of string is less than 65536' do
        it 'returns true' do
          field = double('field', field_type: 'custom_paragraph')
          value = 'Surya'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when length of string is more than 65536' do
        it 'returns false' do
          field = double('field', field_type: 'custom_paragraph')
          value = 'A' * 66536
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
      context 'when input is of type integer' do
        it 'returns false' do
          field = double('field', field_type: 'custom_paragraph')
          value = 123
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
    end

    context '#custom_number' do
      context 'when value is a decimal' do
        it 'returns false' do
          field = double('field', field_type: 'custom_number')
          value = '123.45'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
      context 'when input is of type string but the value is numerical' do
        it 'returns true' do
          field = double('field', field_type: 'custom_number')
          value = "123"
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when input is of type integer' do
        it 'returns true' do
          field = double('field', field_type: 'custom_number')
          value = 123
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
    end

    context '#custom_decimal' do
      context 'when value is a decimal' do
        it 'returns true' do
          field = double('field', field_type: 'custom_decimal')
          value = '123.45'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when input is of type string but the value is numerical' do
        it 'returns true' do
          field = double('field', field_type: 'custom_decimal')
          value = "123"
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when input is of type integer' do
        it 'returns true' do
          field = double('field', field_type: 'custom_decimal')
          value = 123
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
    end

    context '#custom_checkbox' do
      context 'when value is true' do
        it 'returns true' do
          field = double('field', field_type: 'custom_checkbox')
          value = 'true'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when value is false' do
        it 'returns false' do
          field = double('field', field_type: 'custom_checkbox')
          value = 'false'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
    end

    context '#custom_date' do
      context 'when value is valid iso8601 date' do
        it 'returns true' do
          field = double('field', field_type: 'custom_date')
          value = '2023-07-14T19:18:18+05:30'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when value is of invalid date' do
        it 'returns false' do
          field = double('field', field_type: 'custom_date')
          value = '30th april'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
    end

    context '#custom_url' do
      context 'when value is valid url' do
        it 'returns true' do
          field = double('field', field_type: 'custom_url')
          value = 'https://www.freshworks.com'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when value is of invalid url' do
        it 'returns false' do
          field = double('field', field_type: 'custom_url')
          value = 'freshworks.com'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
      context 'when uri parse throws error' do
        it 'adds invalid_url error' do
          field = double('field', field_type: 'custom_url')
          value = 'freshworks.com'
          validator = ServiceBot::Validations::FieldValidator.new(field: field, value: value)
          allow(URI).to receive(:parse).and_raise(URI::InvalidURIError)
          expect(validator).not_to be_valid
          expect(validator.errors).to be_of_kind(:value, :invalid_url)
        end
      end
    end

    context '#custom_dropdown' do
      context 'when value is present in the field choices' do
        it 'returns true' do
          choices = [double(value: 'india'), double(value: 'china')]
          field = double('field', field_type: 'custom_dropdown', choices: choices)
          value = 'india'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(true)
        end
      end
      context 'when value is not present in the field choices' do
        it 'returns false' do
          choices = [double(value: 'india'), double(value: 'china')]
          field = double('field', field_type: 'custom_dropdown', choices: choices)
          value = 'pakistan'
          expect(ServiceBot::Validations::FieldValidator.new(field: field, value: value).valid?).to eq(false)
        end
      end
    end
  end
end
