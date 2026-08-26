# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: FormPresent comparison step
# Impact: Gate check - all subsequent steps depend on form being present
RSpec.describe Problem::Formserv::ComparisonSteps::FormPresent, type: :feature do
  describe '.call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: FormServ fields is a valid array
    # Impact: Allows subsequent comparisons to proceed
    context 'when formserv_fields is a valid array' do
      it 'returns pass' do
        result = described_class.call([{ id: '1' }], [{ id: '1' }])
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("form_present")
      end
    end

    context 'when formserv_fields is an empty array' do
      it 'returns pass' do
        result = described_class.call([], [])
        expect(result[:pass]).to eq(true)
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: FormServ data is nil
    # Impact: Detects missing form
    context 'when formserv_fields is nil' do
      it 'returns fail with form_data_nil message' do
        result = described_class.call(nil, [{ id: '1' }])
        expect(result[:pass]).to eq(false)
        expect(result[:message]).to eq("form_data_nil")
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: FormServ data is not an array
    # Impact: Detects corrupted form structure
    context 'when formserv_fields is not an array' do
      it 'returns fail with fields_not_array message' do
        result = described_class.call("invalid", [{ id: '1' }])
        expect(result[:pass]).to eq(false)
        expect(result[:message]).to eq("fields_not_array")
      end
    end
  end
end
