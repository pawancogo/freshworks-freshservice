# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: FieldAttributes comparison step
# Impact: Detects per-field attribute mismatches
RSpec.describe Problem::Formserv::ComparisonSteps::FieldAttributes, type: :feature do
  describe '.call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: All field attributes match
    # Impact: Confirms field data consistency
    context 'when all attributes match' do
      it 'returns pass' do
        formserv = [{ id: '1', name: 'status', label: 'Status', type: 5, position: 1, required: true, deleted: false, column_name: 'cf_str01' }]
        expected = [{ id: '1', name: 'status', label: 'Status', type: 5, position: 0, required: true, deleted: false, column_name: 'cf_str01' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("field_attributes_match")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Attribute mismatch detected
    # Impact: Identifies specific drifted attributes
    context 'when attributes differ' do
      it 'returns fail with diff details' do
        formserv = [{ id: '1', name: 'status', label: 'Statuses', type: 5, position: 1, required: true, deleted: false }]
        expected = [{ id: '1', name: 'status', label: 'Status', type: 5, position: 0, required: true, deleted: false }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("label")
        expect(result[:diff]).to include("status")
        expect(result[:diff]).to include("statuses")
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Fields with symbol vs string type normalization
    # Impact: Avoids false positives from type differences
    context 'with symbol values normalized to strings' do
      it 'treats symbol and string as equal' do
        formserv = [{ id: '1', name: :status }]
        expected = [{ id: '1', name: 'status' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Field exists only in expected (ID not in FormServ)
    # Impact: Skips fields not present in FormServ (handled by FieldIds step)
    context 'when field exists only in expected' do
      it 'skips comparison for unmatched fields' do
        formserv = [{ id: '1', name: 'status' }]
        expected = [{ id: '1', name: 'status' }, { id: '2', name: 'priority' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when expected lists a field id not present on Formserv' do
      it 'skips that field (next unless formserv_field)' do
        formserv = [{ id: '1', name: 'status', label: 'Status', type: 5, position: 1, required: true, deleted: false, column_name: 'cf_str01' }]
        expected = [
          { id: '1', name: 'status', label: 'Status', type: 5, position: 0, required: true, deleted: false, column_name: 'cf_str01' },
          { id: 'ghost-field', name: 'priority', label: 'Priority', type: 5, position: 0, required: false, deleted: false, column_name: 'cf_str02' }
        ]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('field_attributes_match')
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Label case differs between DB and Formserv (e.g. "impact" vs "Impact")
    # Impact: Avoids false failures for case-only label differences
    context 'when label differs only in case' do
      it 'treats them as equal (case-insensitive)' do
        formserv = [{ id: '1', name: 'impact', label: 'Impact', position: 1 }]
        expected = [{ id: '1', name: 'impact', label: 'impact', position: 0 }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Name case differs between DB and Formserv
    # Impact: Avoids false failures for case-only name differences
    context 'when name differs only in case' do
      it 'treats them as equal (case-insensitive)' do
        formserv = [{ id: '1', name: 'Status', label: 'status', position: 1 }]
        expected = [{ id: '1', name: 'status', label: 'status', position: 0 }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when a hash field omits id' do
      it 'ignores that entry when indexing' do
        formserv = [{ name: 'orphan' }, { id: '1', name: 'status', position: 1 }]
        expected = [{ id: '1', name: 'status', position: 0 }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when read_attr uses string keys on hashes' do
      it 'reads comparable attributes' do
        formserv = [{ 'id' => '1', 'name' => 'status', 'position' => 1 }]
        expected = [{ id: '1', name: 'status', position: 0 }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when Formserv field responds to comparable attrs (read_attr if branch)' do
      it 'reads attributes via public_send, expected stays Hash (elsif branch)' do
        formserv_field = double(
          'FormservField',
          id: '1',
          name: 'status',
          label: 'Status',
          position: 1,
          required: true,
          deleted: false,
          column_name: 'cf_str01'
        )
        expected = [{
          id: '1',
          name: 'status',
          label: 'Status',
          position: 0,
          required: true,
          deleted: false,
          column_name: 'cf_str01'
        }]

        result = described_class.call([formserv_field], expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('field_attributes_match')
      end
    end

    context 'when expected field responds to comparable attrs (read_attr if branch)' do
      it 'reads expected via public_send, formserv stays Hash (elsif branch)' do
        expected_field = double(
          'ExpectedField',
          id: '1',
          name: 'status',
          label: 'Status',
          position: 0,
          required: true,
          deleted: false,
          column_name: 'cf_str01'
        )
        formserv = [{
          id: '1',
          name: 'status',
          label: 'Status',
          position: 1,
          required: true,
          deleted: false,
          column_name: 'cf_str01'
        }]

        result = described_class.call(formserv, [expected_field])
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('field_attributes_match')
      end
    end

    context 'when a hash has only string keys (read_attr Hash || fallback)' do
      it 'uses field[attr.to_s] when symbol key lookup is nil' do
        formserv = [{
          'id' => '1',
          'name' => 'status',
          'label' => 'Status',
          'position' => 1,
          'required' => true,
          'deleted' => false,
          'column_name' => 'cf_str01'
        }]
        expected = [{
          id: '1',
          name: 'status',
          label: 'Status',
          position: 0,
          required: true,
          deleted: false,
          column_name: 'cf_str01'
        }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    describe 'private read_attr (branch coverage)' do
      let(:step) { described_class.new([], []) }

      it 'returns nil when field does not respond to attr and is not a Hash' do
        expect(step.send(:read_attr, Object.new, :id)).to be_nil
      end
    end
  end
end
