# frozen_string_literal: true

require "#{ROOT}/lib/itil_business_rule_core/validation_result.rb"

RSpec.describe ItilBusinessRuleCore::ValidationResult, type: :unit do
  let(:controller_util) { class_double('ItilBusinessRuleCore::ControllerUtil') }

  before do
    stub_const('ItilBusinessRuleCore::ControllerUtil', controller_util)
    allow(controller_util).to receive(:populate_br_errors).and_return({})
    Array.class_eval do
      def blank?
        empty?
      end
    end
  end

  describe '#initialize' do
    it 'initializes with success' do
      result = described_class.new(success: true)
      expect(result.success).to be true
    end

    it 'initializes with response' do
      response = { saved_entity: {}, modified_entity: {} }
      result = described_class.new(success: true, response: response)
      expect(result.response).to eq(response)
    end

    it 'converts response to hash' do
      result = described_class.new(success: true, response: nil)
      expect(result.response).to eq({})
    end

    it 'initializes with errors' do
      errors = ['Error message']
      result = described_class.new(success: false, errors: errors)
      expect(result.errors).to eq(errors)
    end

    it 'defaults errors to empty array' do
      result = described_class.new(success: true)
      expect(result.errors).to eq([])
    end

    it 'initializes with private_api' do
      result = described_class.new(success: true, private_api: false)
      expect(result.private_api).to be false
    end

    it 'defaults private_api to true' do
      result = described_class.new(success: true)
      expect(result.private_api).to be true
    end
  end

  describe '#success?' do
    it 'returns true when success is true' do
      result = described_class.new(success: true)
      expect(result.success?).to be true
    end

    it 'returns false when success is false' do
      result = described_class.new(success: false)
      expect(result.success?).to be false
    end
  end

  describe '#formatted_errors' do
    context 'when errors are present' do
      it 'calls ControllerUtil.populate_br_errors' do
        errors = ['Error message']
        formatted = { errors: ['Formatted error'] }
        allow(controller_util).to receive(:populate_br_errors).and_return(formatted)

        result = described_class.new(success: false, errors: errors, private_api: true)

        expect(controller_util).to have_received(:populate_br_errors).with(errors, true)
        expect(result.formatted_errors).to eq(formatted)
      end

      it 'passes private_api to ControllerUtil' do
        errors = ['Error message']
        allow(controller_util).to receive(:populate_br_errors).and_return({})

        described_class.new(success: false, errors: errors, private_api: false)

        expect(controller_util).to have_received(:populate_br_errors).with(errors, false)
      end
    end

    context 'when errors are blank' do
      it 'returns nil' do
        result = described_class.new(success: true, errors: [])
        expect(result.formatted_errors).to be_nil
      end

      it 'returns nil when errors is nil' do
        result = described_class.new(success: true)
        expect(result.formatted_errors).to be_nil
      end
    end
  end
end
