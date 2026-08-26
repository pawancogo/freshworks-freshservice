# frozen_string_literal: true

require 'ostruct'
require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: DerivedFields comparison step
# Impact: Validates workspace field derivation from global form
RSpec.describe Problem::Formserv::ComparisonSteps::DerivedFields, type: :feature do
  describe '.call' do
    let(:reference) { { form_id: 'fs-global-123', field_id: '1' } }

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Derived flag and references match
    # Impact: Confirms workspace-global link
    context 'when derived attributes match' do
      it 'returns pass' do
        formserv = [{ id: '1', derived: true, reference: { 'form_id' => 'fs-global-123', 'field_id' => '1' } }]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq("derived_fields_match")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Derived flag mismatch
    # Impact: Detects fields not properly derived
    context 'when derived flag differs' do
      it 'returns fail' do
        formserv = [{ id: '1', derived: false, reference: { 'form_id' => 'fs-global-123', 'field_id' => '1' } }]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("derived")
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Reference form_id mismatch
    # Impact: Detects wrong global form linkage
    context 'when reference form_id differs' do
      it 'returns fail' do
        formserv = [{ id: '1', derived: true, reference: { 'form_id' => 'fs-wrong', 'field_id' => '1' } }]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include("ref.form_id")
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Reference is a JSON string
    # Impact: Handles both string and hash references
    context 'when reference is a JSON string' do
      it 'parses and compares correctly' do
        json_ref = '{"form_id":"fs-global-123","field_id":"1"}'
        formserv = [{ id: '1', derived: true, reference: json_ref }]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when reference field_id differs' do
      it 'returns fail' do
        formserv = [{ id: '1', derived: true, reference: { 'form_id' => 'fs-global-123', 'field_id' => '99' } }]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
        expect(result[:diff]).to include('ref.field_id')
      end
    end

    context 'when reference JSON is invalid' do
      it 'treats parse errors as empty reference and fails comparison' do
        formserv = [{ id: '1', derived: true, reference: 'not-json{' }]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(false)
      end
    end

    context 'when field exposes reference via reader' do
      it 'reads reference from the object' do
        ref = { 'form_id' => 'fs-global-123', 'field_id' => '1' }
        field = double('Field', id: '1', derived: true, reference: ref)
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call([field], expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when expected lists a field id not present on Formserv' do
      it 'skips that field (next unless formserv_field)' do
        formserv = [{ id: '1', derived: true, reference: { 'form_id' => 'fs-global-123', 'field_id' => '1' } }]
        expected = [
          { id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } },
          { id: 'missing-on-formserv', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }
        ]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('derived_fields_match')
      end
    end

    context 'when index_by_id receives rows without usable id' do
      it 'ignores blank ids and still indexes keyed rows' do
        formserv = [
          OpenStruct.new(id: nil, derived: true, reference: { 'form_id' => 'fs-global-123', 'field_id' => '1' }),
          { id: '1', derived: true, reference: { 'form_id' => 'fs-global-123', 'field_id' => '1' } }
        ]
        expected = [{ id: '1', derived: true, reference: { form_id: 'fs-global-123', field_id: '1' } }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when read_reference gets neither :reference reader nor a Hash' do
      it 'treats reference as {} and still matches another row built the same way' do
        row_class = Class.new do
          attr_reader :id, :derived

          def initialize(id, derived)
            @id = id
            @derived = derived
          end
        end

        formserv = [row_class.new('1', true)]
        expected = [row_class.new('1', true)]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
        expect(result[:message]).to eq('derived_fields_match')
      end
    end

    context 'when reference on a Hash is stored under symbol key only' do
      it 'normalizes symbol-keyed reference hashes via transform_keys' do
        formserv = [{
          id: '1',
          derived: true,
          reference: { form_id: 'fs-global-123', field_id: '1' }
        }]
        expected = [{
          id: '1',
          derived: true,
          reference: { form_id: 'fs-global-123', field_id: '1' }
        }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    context 'when a Hash field has no reference key' do
      it 'uses empty reference (case ref else {}) and compares equal to another empty ref' do
        formserv = [{ id: '1', derived: true }]
        expected = [{ id: '1', derived: true }]

        result = described_class.call(formserv, expected)
        expect(result[:pass]).to eq(true)
      end
    end

    describe 'private helpers (branch coverage)' do
      let(:step) { described_class.new([], []) }

      it 'read_attr returns nil when object lacks the attribute and is not a Hash' do
        expect(step.send(:read_attr, Object.new, :derived)).to be_nil
      end
    end
  end
end
