# frozen_string_literal: true

require 'ostruct'
require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: NestedFields comparison step
# Impact: Validates category/nested field structure consistency
RSpec.describe Problem::Formserv::ComparisonSteps::NestedFields, type: :feature do
  describe '.call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Nested fields match
    # Impact: Confirms nested structure integrity
    context 'when nested fields match' do
      it 'returns pass' do
        formserv = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("nested_fields_match")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Nested field count mismatch
    # Impact: Detects missing nested levels
    context 'when nested field counts differ' do
      it 'returns fail' do
        formserv = [{ id: '1', fields: [{ id: 'n1' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("nested_count")
      end
    end

    # Classification: Medium Importance
    # Type: Negative Path
    # Scenario: Nested field ID mismatch
    # Impact: Detects wrong nested field references
    context 'when nested field IDs differ' do
      it 'returns fail with missing/extra info' do
        formserv = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n3' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("missing=n2")
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Fields without nested children are skipped
    # Impact: No false failures for flat fields
    context 'when fields have no nested children' do
      it 'returns pass' do
        formserv = [{ id: '1' }]
        expected = [{ id: '1' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Formserv uses sub_level:: prefix for nested field IDs
    # Impact: Avoids false mismatches from ID format differences
    context 'when Formserv nested IDs have sub_level:: prefix' do
      it 'strips the prefix and matches correctly' do
        formserv = [{ id: '1', fields: [{ id: 'sub_level::11' }] }]
        expected = [{ id: '1', fields: [{ id: '11' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("nested_fields_match")
      end
    end

    context 'when nested fields are only on Formserv (extra nested ids)' do
      it 'returns fail including extra nested ids' do
        # Same count as expected so we pass nested_count and hit nested_ids (not nested_count).
        formserv = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n9' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('extra=n9')
        expect(result[:diff]).to include('missing=n2')
      end
    end

    context 'when nested children use string key fields on hashes' do
      it 'reads nested rows from string keys' do
        formserv = [{ 'id' => '1', 'fields' => [{ 'id' => 'n1' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when parent field responds to :fields' do
      it 'extracts nested rows from the object' do
        child = double('NestedField', id: 'n1')
        parent = double('Field', id: '1', fields: [child])
        expected = [{ id: '1', fields: [{ id: 'n1' }] }]

        result = described_class.call([parent], expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when one side has only empty nested list and the other has children' do
      it 'compares counts' do
        formserv = [{ id: '1', fields: [] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('nested_count')
      end
    end

    context 'when expected lists a parent field id not present on Formserv' do
      it 'skips that field (next [] unless formserv_field)' do
        formserv = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]
        expected = [
          { id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] },
          { id: 'ghost-parent', fields: [{ id: 'n1' }] }
        ]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('nested_fields_match')
      end
    end

    context 'when nested_ids diff has only missing (no extra)' do
      it 'omits the extra= segment (missing.any? true, extra.any? false)' do
        formserv = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n1' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('missing=n2')
        expect(result[:diff]).not_to include('extra=')
      end
    end

    context 'when nested_ids diff has only extra (no missing)' do
      it 'omits the missing= segment (extra.any? true, missing.any? false)' do
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n1' }] }]
        formserv = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n3' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('extra=n3')
        expect(result[:diff]).not_to include('missing=')
      end
    end

    context 'when index_by_id receives parent rows without usable id' do
      it 'ignores blank ids and still indexes keyed rows' do
        formserv = [
          OpenStruct.new(id: nil, fields: [{ id: 'n1' }]),
          { id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }
        ]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n2' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when parent row is not a Hash and has no :fields reader' do
      it 'treats nested children as empty via extract_nested else branch' do
        bare_parent = Struct.new(:id).new('1')
        formserv = [bare_parent]
        expected = [{ id: '1' }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when a nested child has nil id' do
      it 'normalizes nil id to nil and drops it from the id set (compact)' do
        # Same array length on both sides; nil id is compacted out so id sets still match {n1}.
        formserv = [{ id: '1', fields: [{ id: nil }, { id: 'n1' }] }]
        expected = [{ id: '1', fields: [{ id: 'n1' }, { id: 'n1' }] }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('nested_fields_match')
      end
    end

    describe 'private helpers (branch coverage)' do
      let(:step) { described_class.new([], []) }

      it 'read_attr returns nil when object lacks the attribute and is not a Hash' do
        expect(step.send(:read_attr, Object.new, :id)).to be_nil
      end
    end
  end
end
