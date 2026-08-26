# frozen_string_literal: true

require_relative '../../../spec_helper'

# Classification: High
# Type: Happy Path / Edge Case
# Scenario: Escalation model config getter/setter parsing and edge cases
# Impact: Ensures escalation_config handles hashes, JSON strings, nil, and malformed input
RSpec.describe Policy::Escalation, type: :model do
  describe '#escalation_config getter' do
    let(:escalation) { described_class.new }

    # Classification: High
    # Type: Happy Path
    # Scenario: Hash value returns indifferent access hash
    # Impact: Ensures config is accessible by string or symbol keys
    it 'returns indifferent hash for a hash value' do
      escalation[:escalation_config] = { 'level_1' => { 'time' => 60 } }
      result = escalation.escalation_config

      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(result['level_1'][:time]).to eq(60)
    end

    # Classification: High
    # Type: Happy Path
    # Scenario: Valid JSON string is parsed into indifferent hash
    # Impact: Ensures JSON column strings are transparently parsed
    it 'parses a JSON string value' do
      escalation[:escalation_config] = '{"level_1": {"time": 120}}'
      result = escalation.escalation_config

      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(result['level_1']['time']).to eq(120)
    end

    # Classification: Medium
    # Type: Edge Case
    # Scenario: nil config returns empty hash
    # Impact: Ensures nil is safely handled without crash
    it 'returns empty hash when blank' do
      escalation[:escalation_config] = nil
      expect(escalation.escalation_config).to eq({})
    end

    # Classification: Low
    # Type: Edge Case
    # Scenario: Empty hash stored returns empty indifferent hash
    # Impact: Ensures empty config is preserved without conversion errors
    it 'returns empty hash when empty hash stored' do
      escalation[:escalation_config] = {}
      expect(escalation.escalation_config).to eq({})
    end
  end

  describe '#escalation_config= setter' do
    let(:escalation) { described_class.new }

    # Classification: High
    # Type: Happy Path
    # Scenario: Hash assigned directly is stored as-is
    # Impact: Ensures hash config bypasses JSON parsing
    it 'stores a hash value as-is' do
      escalation.escalation_config = { 'level_1' => { 'time' => 60 } }
      expect(escalation[:escalation_config]).to be_a(Hash)
    end

    # Classification: High
    # Type: Happy Path
    # Scenario: Valid JSON string is parsed and stored as hash
    # Impact: Ensures string-to-hash conversion works in setter
    it 'parses a valid JSON string into a hash' do
      escalation.escalation_config = '{"level_1": {"time": 60}}'
      expect(escalation[:escalation_config]).to be_a(Hash)
      expect(escalation[:escalation_config]['level_1']['time']).to eq(60)
    end

    # Classification: Medium
    # Type: Edge Case
    # Scenario: nil assigned stores empty hash
    # Impact: Ensures nil is normalized to {} in setter
    it 'stores empty hash for nil value' do
      escalation.escalation_config = nil
      expect(escalation[:escalation_config]).to eq({})
    end

    # Classification: High
    # Type: Edge Case
    # Scenario: Malformed JSON is not silently stored as raw string
    # Impact: Ensures invalid JSON is either rejected or safely handled
    it 'does not silently store malformed JSON as raw string' do
      bad_json = '{"level_1": 60'
      begin
        escalation.escalation_config = bad_json
        expect(escalation[:escalation_config]).not_to eq(bad_json)
      rescue JSON::ParserError
        # Expected: setter raises on invalid JSON
      end
    end
  end
end
