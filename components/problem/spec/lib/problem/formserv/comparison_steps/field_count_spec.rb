# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: FieldCount comparison step
# Impact: Quick check for field list consistency
RSpec.describe Problem::Formserv::ComparisonSteps::FieldCount, type: :feature do
  describe '.call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Field counts match
    # Impact: Confirms no fields lost or added
    context 'when counts match' do
      it 'returns pass' do
        formserv = [{ id: '1' }, { id: '2' }]
        expected = [{ id: '1' }, { id: '2' }]
        result = described_class.call(formserv, expected)

        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("fields_match")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Field counts differ
    # Impact: Detects partial seed or extra fields
    context 'when counts differ' do
      it 'returns fail with expected and actual counts' do
        formserv = [{ id: '1' }]
        expected = [{ id: '1' }, { id: '2' }, { id: '3' }]
        result = described_class.call(formserv, expected)

        expect(result[:pass]).to eq(false)
        expect(result[:message]).to eq("field_count_mismatch")
        expect(result[:expected]).to eq(3)
        expect(result[:actual]).to eq(1)
      end
    end
  end
end
