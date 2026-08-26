# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Utils::Utf8::SequenceValidation do

  let(:invalid_description) { "hi \255".dup }

  describe 'SequenceValidation' do

    it 'Should return success response if the description is valid without error string' do
      obj = described_class.new(description: 'Sample description'.dup)
      expect(obj.validate?).to be_truthy
      expect(obj.error).to be_nil
    end

    it 'Should return default error response if the description is invalid ' do
      obj = described_class.new(description: invalid_description)
      expect(obj.validate?).to be_falsey
      expect(obj.error).to be_eql("invalid byte sequence")
    end

    it 'Should return customized error response if the description is invalid ' do
      sample_error_string = 'Invalid UTF8 Sequence'
      obj = described_class.new(description: invalid_description, return_error_string: sample_error_string )
      expect(obj.validate?).to be_falsey
      expect(obj.error).to be_eql(sample_error_string)
    end

    it 'Should return customized error response if an Encoding::UndefinedConversionError error is raised ' do
      sample_error_string = 'Invalid UTF8 Sequence'
      allow_any_instance_of(String).to receive(:valid_encoding?).and_raise(Encoding::UndefinedConversionError.new)
      obj = described_class.new(description: invalid_description, return_error_string: sample_error_string )
      expect(obj.validate?).to be_falsey
      expect(obj.error).to be_eql(sample_error_string)
    end

    it 'Should return customized error response if an ArgumentError error is raised ' do
      sample_error_string = 'Invalid UTF8 Sequence'
      allow_any_instance_of(String).to receive(:valid_encoding?).and_raise(ArgumentError.new)
      obj = described_class.new(description: invalid_description, return_error_string: sample_error_string )
      expect(obj.validate?).to be_falsey
      expect(obj.error).to be_eql(sample_error_string)
    end

    it 'Should return default error response if an ArgumentError error is raised ' do
      allow_any_instance_of(String).to receive(:valid_encoding?).and_raise(ArgumentError.new)
      obj = described_class.new(description: invalid_description)
      expect(obj.validate?).to be_falsey
      expect(obj.error).to be_eql("invalid byte sequence")
    end

    it 'Should return default error response if an Encoding::UndefinedConversionError error is raised ' do
      allow_any_instance_of(String).to receive(:valid_encoding?).and_raise(Encoding::UndefinedConversionError.new)
      obj = described_class.new(description: invalid_description)
      expect(obj.validate?).to be_falsey
      expect(obj.error).to be_eql("invalid byte sequence")
    end

    it 'Should return success if description is blank' do
      obj = described_class.new(description: nil)
      expect(obj.validate?).to be_truthy
    end

    it 'Should return false if description is not valid encoding' do
      allow_any_instance_of(String).to receive(:valid_encoding?).and_return(false)
      obj = described_class.new(description: +'invalid utf8 sequence')
      expect(obj.validate?).to be_falsey
    end
  end
end
