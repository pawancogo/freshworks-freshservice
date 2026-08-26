# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: ComparisonRunner orchestrates comparison steps
# Impact: Core runner that aggregates step results
RSpec.describe Problem::Formserv::ComparisonRunner, type: :feature do
  let(:log_context) do
    {
      account_id: 1,
      use_case: "seed",
      form_scope: "global",
      service_form_id: "fs-xyz"
    }
  end

  let(:formserv_fields) { [{ id: '1', name: 'status' }] }
  let(:expected_fields) { [{ id: '1', name: 'status' }] }

  subject(:runner) { described_class.new(log_context: log_context) }

  before do
    allow(Problem::Formserv::ReconciliationLogger).to receive(:log_comparison_step)
  end

  describe '#run' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: All steps pass
    # Impact: Confirms healthy reconciliation
    context 'when all steps pass' do
      it 'returns overall pass with correct step counts' do
        result = runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)

        expect(result[:overall]).to eq("pass")
        expect(result[:steps_run]).to eq(6)
        expect(result[:steps_passed]).to eq(6)
        expect(result[:steps_failed]).to eq(0)
      end
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: A step fails
    # Impact: Detects and reports failure
    context 'when a step fails' do
      let(:formserv_fields) { [{ id: '1', name: 'status' }, { id: '2', name: 'priority' }] }
      let(:expected_fields) { [{ id: '1', name: 'status' }] }

      it 'returns overall fail' do
        result = runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)

        expect(result[:overall]).to eq("fail")
        expect(result[:steps_failed]).to be > 0
      end
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Passing steps are not logged
    # Impact: Reduces log noise; only failures are logged
    it 'does not log comparison steps when all pass' do
      expect(Problem::Formserv::ReconciliationLogger).not_to receive(:log_comparison_step)
      runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)
    end

    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Only failing steps are logged
    # Impact: ELK observability focused on mismatches
    it 'logs only the failing comparison steps' do
      mismatched_formserv = [{ id: '1', name: 'status' }, { id: '2', name: 'priority' }]
      mismatched_expected = [{ id: '1', name: 'status' }]

      expect(Problem::Formserv::ReconciliationLogger).to receive(:log_comparison_step).at_least(:once) do |args|
        expect(args[:result][:pass]).to be false
      end

      runner.run(formserv_fields: mismatched_formserv, expected_fields: mismatched_expected)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Workspace scope includes derived_fields step
    # Impact: Workspace reconciliation is more thorough
    context 'with workspace form scope' do
      let(:log_context) do
        {
          account_id: 1,
          use_case: "seed",
          form_scope: "workspace",
          service_form_id: "fs-ws"
        }
      end

      it 'runs 7 steps including derived_fields' do
        result = runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)

        expect(result[:steps_run]).to eq(7)
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Single field mode scopes comparison to specific fields
    # Impact: Field CRUD reconciliation only checks affected fields
    it 'skips unknown step keys without counting them as run steps' do
      runner = described_class.new(log_context: log_context)
      allow(runner).to receive(:resolve_steps).and_return(
        %i[form_present not_a_registered_step field_ids]
      )

      result = runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)

      expect(result[:steps_run]).to be < 6
      expect(result[:overall]).to eq("pass")
    end

    context 'with field_ids (single field mode)' do
      let(:log_context) do
        {
          account_id: 1,
          use_case: "field_create",
          form_scope: "global",
          service_form_id: "fs-xyz",
          field_ids: "1"
        }
      end

      let(:formserv_fields) do
        [{ id: '1', name: 'status' }, { id: '2', name: 'priority' }]
      end
      let(:expected_fields) do
        [{ id: '1', name: 'status' }, { id: '2', name: 'priority' }]
      end

      it 'runs only single-field steps (no field_count or field_ids)' do
        result = runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)

        expect(result[:steps_run]).to eq(4)
      end

      it 'only compares the targeted field' do
        mismatched_formserv = [
          { id: '1', name: 'status' },
          { id: '2', name: 'wrong_name' }
        ]
        mismatched_expected = [
          { id: '1', name: 'status' },
          { id: '2', name: 'priority' }
        ]

        result = runner.run(formserv_fields: mismatched_formserv, expected_fields: mismatched_expected)

        expect(result[:overall]).to eq("pass")
      end
    end
  end
end
