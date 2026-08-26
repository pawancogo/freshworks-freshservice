# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: FormServ seed reconciliation worker
# Impact: Validates FormServ write consistency for Problem module
RSpec.describe Problem::FormservWriteReconciliationWorker, type: :feature do
  let(:account) { double('Account', id: 1) }
  let(:config) { double('FormservModuleConfiguration') }
  let(:workspace) { double('Workspace') }
  let(:workspace_map) { { 5 => workspace } }
  let(:global_form) { double('GlobalProblemForm', service_form_id: 'fs-global-123') }
  let(:workspace_form) { double('WorkspaceProblemForm', service_form_id: 'fs-ws-456') }
  let(:formserv_fields) { [double('Field', id: '1', name: 'status')] }
  let(:expected_fields) { [{ id: '1', name: 'status' }] }

  let(:args) do
    {
      current_account_id: 1,
      use_case: 'seed',
      form_scope: 'global',
      service_form_id: 'fs-global-123'
    }
  end

  before do
    allow(Sharding).to receive(:admin_select_shard_of).and_yield
    allow(Account).to receive(:fetch_by_id).with(1).and_return(account)
    allow(account).to receive(:make_current).and_return(account)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspace_map)
    allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
    allow(account).to receive(:formserv_module_configuration_from_cache)
      .with('Itil::ProblemField').and_return(config)
    allow(config).to receive(:write_mode_formserv?).and_return(true)
  end

  describe 'class configuration' do
    # Classification: Low Importance
    # Type: Happy Path
    # Scenario: Verify Sidekiq configuration
    # Impact: Correct queue and retry settings
    it 'inherits from BaseWorker' do
      expect(described_class.superclass).to eq(BaseWorker)
    end

    it 'uses the formserv_reconciliation queue' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:formserv_reconciliation)
    end

    it 'retries once' do
      expect(described_class.sidekiq_options_hash['retry']).to eq(1)
    end
  end

  describe '#perform' do
    let(:formserv_fetcher) { double('FormservDataFetcher') }
    let(:expected_fetcher) { double('ExpectedPayloadFetcher') }
    let(:comparison_runner) { double('ComparisonRunner') }
    let(:runner_result) { { steps_run: 6, steps_passed: 6, steps_failed: 0, overall: 'pass' } }

    before do
      allow(Problem::Formserv::FormservDataFetcher).to receive(:new).and_return(formserv_fetcher)
      allow(Problem::Formserv::ExpectedPayloadFetcher).to receive(:new).and_return(expected_fetcher)
      allow(Problem::Formserv::ComparisonRunner).to receive(:new).and_return(comparison_runner)
      allow(formserv_fetcher).to receive(:fetch).and_return(formserv_fields)
      allow(expected_fetcher).to receive(:fetch).and_return(expected_fields)
      allow(comparison_runner).to receive(:run).and_return(runner_result)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Successful reconciliation run
    # Impact: Core reconciliation flow
    it 'selects the correct shard' do
      expect(Sharding).to receive(:admin_select_shard_of).with(1).and_yield
      described_class.new.perform(args)
    end

    it 'sets the current account' do
      expect(Account).to receive(:fetch_by_id).with(1).and_return(account)
      expect(account).to receive(:make_current)
      described_class.new.perform(args)
    end

    it 'fetches formserv data' do
      expect(formserv_fetcher).to receive(:fetch).with(form_scope: 'global', workspace_id: nil)
      described_class.new.perform(args)
    end

    it 'fetches expected data' do
      expect(expected_fetcher).to receive(:fetch).with(form_scope: 'global', workspace_id: nil)
      described_class.new.perform(args)
    end

    it 'runs comparison steps' do
      expect(comparison_runner).to receive(:run).with(
        formserv_fields: formserv_fields,
        expected_fields: expected_fields
      )
      described_class.new.perform(args)
    end

    it 'logs job_start and job_end' do
      expect(Problem::Formserv::ReconciliationLogger).to receive(:log_job_start).once
      expect(Problem::Formserv::ReconciliationLogger).to receive(:log_job_end).once
      described_class.new.perform(args)
    end

    context 'with workspace form scope' do
      let(:args) do
        {
          current_account_id: 1,
          use_case: 'seed',
          form_scope: 'workspace',
          service_form_id: 'fs-ws-456',
          workspace_id: 5
        }
      end

      before do
        allow(workspace).to receive(:make_current)
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Workspace reconciliation sets workspace context
      # Impact: Correct multi-tenant workspace handling
      it 'sets the current workspace' do
        expect(workspace).to receive(:make_current)
        described_class.new.perform(args)
      end

      it 'passes workspace_id to fetchers' do
        expect(formserv_fetcher).to receive(:fetch).with(form_scope: 'workspace', workspace_id: 5)
        expect(expected_fetcher).to receive(:fetch).with(form_scope: 'workspace', workspace_id: 5)
        described_class.new.perform(args)
      end
    end

    context 'when workspace_id is set but workspace is missing from cache' do
      let(:args) do
        {
          current_account_id: 1,
          use_case: 'seed',
          form_scope: 'workspace',
          service_form_id: 'fs-ws-456',
          workspace_id: 99
        }
      end

      # Classification: Medium Importance
      # Type: Edge Case
      # Scenario: workspaces_from_cache_by_display_ids has no entry for display_id
      # Impact: Line 36 safe-navigation — no make_current when lookup is nil
      it 'does not raise when cache lookup returns nil (&.make_current short-circuit)' do
        expect(workspace).not_to receive(:make_current)
        expect(formserv_fetcher).to receive(:fetch).with(form_scope: 'workspace', workspace_id: 99).and_return(formserv_fields)
        expect(expected_fetcher).to receive(:fetch).with(form_scope: 'workspace', workspace_id: 99).and_return(expected_fields)
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end

    context 'when reconciliation is disabled' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(false)
      end

      # Classification: High Importance
      # Type: Negative Path
      # Scenario: Disabled feature flag skips reconciliation
      # Impact: No unnecessary processing
      it 'logs config_skip and does not run comparisons' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_config_skip).with(
          account_id: 1,
          use_case: 'seed',
          reason: 'reconciliation_disabled'
        )
        expect(comparison_runner).not_to receive(:run)
        described_class.new.perform(args)
      end
    end

    context 'when formserv config is nil' do
      before do
        allow(account).to receive(:formserv_module_configuration_from_cache)
          .with('Itil::ProblemField').and_return(nil)
      end

      # Classification: Medium Importance
      # Type: Edge Case
      # Scenario: Missing module configuration
      # Impact: Graceful skip
      it 'skips reconciliation' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_config_skip)
        expect(comparison_runner).not_to receive(:run)
        described_class.new.perform(args)
      end
    end

    context 'when formserv fetch returns nil' do
      before do
        allow(formserv_fetcher).to receive(:fetch).and_return(nil)
      end

      # Classification: High Importance
      # Type: Negative Path
      # Scenario: FormServ form not found
      # Impact: Logs failure, does not crash
      it 'logs fetch failure and does not run comparisons' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_fetch_formserv_fail)
        expect(comparison_runner).not_to receive(:run)
        described_class.new.perform(args)
      end
    end

    context 'when formserv fetch raises an error' do
      before do
        allow(formserv_fetcher).to receive(:fetch).and_raise(StandardError, 'connection_timeout')
      end

      # Classification: High Importance
      # Type: Negative Path
      # Scenario: FormServ API error
      # Impact: Graceful error handling, no re-raise
      it 'logs fetch failure and does not crash' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_fetch_formserv_fail)
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end

    context 'with field_ids for field CRUD use cases' do
      let(:args) do
        {
          current_account_id: 1,
          use_case: 'field_create',
          form_scope: 'global',
          service_form_id: 'fs-global-123',
          field_ids: [101, 202]
        }
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: field_ids are included in log context
      # Impact: ELK observability for field-level reconciliation
      it 'includes field_ids in job_start log' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_job_start).with(
          hash_including(field_ids: '101,202')
        )
        described_class.new.perform(args)
      end

      it 'runs comparison steps for field CRUD use case' do
        expect(comparison_runner).to receive(:run).with(
          formserv_fields: formserv_fields,
          expected_fields: expected_fields
        )
        described_class.new.perform(args)
      end
    end

    context 'when Sharding.admin_select_shard_of raises before reconciliation' do
      before do
        allow(Sharding).to receive(:admin_select_shard_of).and_raise(StandardError, 'shard unavailable')
      end

      # Classification: Medium Importance
      # Type: Negative Path
      # Scenario: Shard selection fails
      # Impact: perform rescue logs job_error (worker line 23)
      it 'logs job_error and does not re-raise' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_job_error)
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end

    context 'when an unexpected error occurs' do
      before do
        # Errors inside fetch_formserv_data are rescued there (log_fetch_formserv_fail).
        # fetch_expected_data has no inner rescue, so failures surface to perform's rescue.
        allow(expected_fetcher).to receive(:fetch).and_raise(RuntimeError, 'unexpected')
      end

      # Classification: High Importance
      # Type: Negative Path
      # Scenario: Unexpected exception in perform
      # Impact: Worker must never re-raise
      it 'logs job_error and does not re-raise' do
        expect(Problem::Formserv::ReconciliationLogger).to receive(:log_job_error)
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end
  end
end
