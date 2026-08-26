# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: FieldIds comparison step
# Impact: Detects missing or extra fields by ID
RSpec.describe Problem::Formserv::ComparisonSteps::FieldIds, type: :feature do
  describe '.call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: All field IDs match
    # Impact: Confirms correct field set
    context 'when field IDs match' do
      it 'returns pass' do
        formserv = [{ id: '1' }, { id: '2' }]
        expected = [{ id: '2' }, { id: '1' }]
        result = described_class.call(formserv, expected)

        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("field_ids_match")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Missing and extra field IDs
    # Impact: Detects field set drift
    context 'when field IDs differ' do
      it 'returns fail with missing and extra IDs' do
        formserv = [{ id: '1' }, { id: '3' }]
        expected = [{ id: '1' }, { id: '2' }]
        result = described_class.call(formserv, expected)

        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("missing_ids=2")
        expect(result[:diff]).to include("extra_ids=3")
      end

      it 'returns fail with only extra IDs when expected is a subset' do
        formserv = [{ id: '1' }, { id: '2' }, { id: '9' }]
        expected = [{ id: '1' }, { id: '2' }]
        result = described_class.call(formserv, expected)

        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('extra_ids=9')
        expect(result[:diff]).not_to include('missing_ids')
      end

      it 'returns fail with only missing IDs when Formserv is a subset' do
        formserv = [{ id: '1' }]
        expected = [{ id: '1' }, { id: '2' }]
        result = described_class.call(formserv, expected)

        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('missing_ids=2')
        expect(result[:diff]).not_to include('extra_ids')
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Works with objects that respond to :id
    # Impact: Handles FormServ field objects
    context 'with objects responding to :id' do
      it 'extracts IDs correctly' do
        obj1 = double('Field', id: '10')
        obj2 = double('Field', id: '20')
        expected = [{ id: '10' }, { id: '20' }]
        result = described_class.call([obj1, obj2], expected)

        expect(result[:pass]).to eq(true)
      end
    end
  end
end
