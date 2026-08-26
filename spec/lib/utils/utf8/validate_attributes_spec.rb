# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Utils::Utf8::ValidateAttributes do
  let(:dummy_class) do
    Class.new do
      include ActiveModel::Validations
      include Utils::Utf8::ValidateAttributes

      attr_accessor :name, :description

      def initialize(name, description)
        @name = name
        @description = description
      end

      def self.name
        'DummyClass'
      end
    end
  end

  let(:dummy_instance) { dummy_class.new('Test Name', 'Test Description') }

  describe '.validate_utf8_attrs' do
    it 'sets utf8_attrs and adds a validation' do
      dummy_class.validate_utf8_attrs(attrs: [{ name: :description, field: 'Description' }])
      expect(dummy_class.utf8_attrs).to eq([{ name: :description, field: 'Description' }])
    end
  end

  describe '#utf8_invalid_sequences' do
    before do
      dummy_class.validate_utf8_attrs(attrs: [{ name: :description, field: 'Description' }])
    end

    context 'when there are no invalid UTF-8 sequences' do
      it 'does not add errors' do
        utf8_seq_obj = instance_double('Utils::Utf8::SequenceValidation', validate?: true)
        allow(Utils::Utf8::SequenceValidation).to receive(:new).and_return(utf8_seq_obj)
        dummy_instance.valid?(:create)
        expect(dummy_instance.errors).to be_empty
      end

      it 'does not add error when already an error is present' do
        utf8_seq_obj = instance_double('Utils::Utf8::SequenceValidation', validate?: false)
        allow(Utils::Utf8::SequenceValidation).to receive(:new).and_return(utf8_seq_obj)
        dummy_instance.errors.add(:base, 'Some error')
        allow(dummy_instance.errors).to receive(:clear).and_return(true)
        dummy_instance.valid?(:create)
        expect(dummy_instance.errors[:base]).to include('Some error')
        expect(dummy_instance.errors[:base]).not_to include('Invalid byte sequence: The Description input is not a valid UTF-8 string')
      end
    end

    context 'when there are invalid UTF-8 sequences' do
      it 'adds errors' do
        utf8_seq_obj = instance_double('Utils::Utf8::SequenceValidation', validate?: false)
        allow(Utils::Utf8::SequenceValidation).to receive(:new).and_return(utf8_seq_obj)
        dummy_instance.valid?(:create)
        expect(dummy_instance.errors[:base]).to include('Invalid byte sequence: The Description input is not a valid UTF-8 string')
      end
    end
  end
end
