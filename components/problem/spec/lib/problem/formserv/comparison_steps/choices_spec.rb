# frozen_string_literal: true

require 'ostruct'
require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: Choices comparison step
# Impact: Validates dropdown/status/priority choices consistency
RSpec.describe Problem::Formserv::ComparisonSteps::Choices, type: :feature do
  describe '.call' do
    let(:choice1) { { id: 'c1', value: 'Open', position: 1 } }
    let(:choice2) { { id: 'c2', value: 'Closed', position: 2 } }

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Choices match for all fields
    # Impact: Confirms choice data consistency
    context 'when choices match' do
      it 'returns pass' do
        formserv = [{ id: '1', choices: [choice1, choice2] }]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("choices_match")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Choice count mismatch
    # Impact: Detects missing or extra choices
    context 'when choice counts differ' do
      it 'returns fail' do
        formserv = [{ id: '1', choices: [choice1] }]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("choices_count")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Choice attribute mismatch
    # Impact: Detects corrupted choice values
    context 'when choice attributes differ' do
      it 'returns fail with diff details' do
        bad_choice = { id: 'c1', value: 'Opened', position: 1 }
        formserv = [{ id: '1', choices: [bad_choice, choice2] }]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("value")
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Fields without choices are skipped
    # Impact: No false failures for non-dropdown fields
    context 'when fields have no choices' do
      it 'returns pass' do
        formserv = [{ id: '1' }]
        expected = [{ id: '1' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Default fields (priority/impact) have choices in Formserv but not in DB picklist_values
    # Impact: Avoids false failures for constant-based choices
    context 'when expected has no choices but formserv does (default field)' do
      it 'skips comparison and returns pass' do
        formserv = [{ id: '1', choices: [choice1, choice2] }]
        expected = [{ id: '1' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("choices_match")
      end
    end

    context 'when a choice id is missing on Formserv' do
      it 'returns fail' do
        # Same count as expected so we pass count check and hit missing_choice_ids (not choices_count).
        wrong_id_stand_in = { id: 'c9', value: 'Open', position: 1 }
        formserv = [{ id: '1', choices: [wrong_id_stand_in, choice2] }]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('missing_choice_ids')
        expect(result[:diff]).to include('c1')
      end
    end

    context 'when choices are read from objects responding to :choices' do
      it 'compares using object readers' do
        nested_choice = double('Choice', id: 'c1', value: 'Open', position: 1)
        formserv_field = double('Field', id: '1', choices: [nested_choice, choice2])
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call([formserv_field], expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when choices use string keys on hash payloads' do
      it 'reads choices from string key' do
        formserv = [{ 'id' => '1', 'choices' => [choice1, choice2] }]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when choice position differs' do
      it 'returns fail' do
        bad_pos = { id: 'c1', value: 'Open', position: 9 }
        formserv = [{ id: '1', choices: [bad_pos, choice2] }]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('attr=position')
      end
    end

    context 'when expected lists a field id not present on Formserv' do
      it 'skips choice diff for that field (collect_choice_diffs next [] unless formserv_field)' do
        formserv = [{ id: '1', choices: [choice1, choice2] }]
        expected = [
          { id: '1', choices: [choice1, choice2] },
          { id: 'missing-field', choices: [choice1] }
        ]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('choices_match')
      end
    end

    context 'when index_by_id receives rows without usable id' do
      it 'ignores blank ids and still indexes keyed rows' do
        # Non-Hash row: read_attr yields nil for :id so id&.to_s is nil and row is skipped (line 87 if id).
        formserv = [
          OpenStruct.new(choices: [choice1]),
          { id: '1', choices: [choice1, choice2] }
        ]
        expected = [{ id: '1', choices: [choice1, choice2] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when a field row is not a Hash and has no :choices reader' do
      it 'treats choices as empty via extract_choices else branch' do
        bare_field = Struct.new(:id).new('1')
        formserv = [{ id: '1', choices: [choice1, choice2] }]
        expected = [bare_field]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    describe 'private helpers (branch coverage)' do
      let(:step) { described_class.new([], []) }

      it 'choice_attribute_diffs skips when formserv_by_id maps a choice id to nil' do
        diffs = step.send(
          :choice_attribute_diffs,
          '1',
          { 'c1' => choice1, 'c2' => choice2 },
          { 'c1' => choice1, 'c2' => nil }
        )
        expect(diffs).to eq([])
      end

      it 'read_attr returns nil for non-Hash object without the attribute reader' do
        expect(step.send(:read_attr, Object.new, :id)).to be_nil
      end

      it 'read_attr reads symbol attr from string-keyed hashes' do
        expect(step.send(:read_attr, { 'value' => 'x' }, :value)).to eq('x')
      end
    end
  end
end
