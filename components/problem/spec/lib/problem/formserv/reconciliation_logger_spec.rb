# frozen_string_literal: true

require 'spec_helper'

# Classification: Medium Importance
# Type: Unit
# Scenario: Structured logging for FormServ reconciliation
# Impact: ELK observability for reconciliation events
RSpec.describe Problem::Formserv::ReconciliationLogger, type: :feature do
  describe '.reconciliation_log' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Log line contains required key=value pairs
    # Impact: ELK parsing depends on this format
    it 'logs a structured key=value line with the correct prefix' do
      expect(Rails.logger).to receive(:info).with(
        a_string_matching(/\[Formserv WriteReconciliation\] tag=formserv_write_reconciliation,event=job_start/)
      )

      described_class.log_job_start(
        account_id: 123,
        use_case: "seed",
        form_scope: "global",
        service_form_id: "fs-xyz"
      )
    end
  end

  describe '.sanitize' do
    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Values with commas and equals are sanitized
    # Impact: Prevents ELK parsing breakage
    it 'replaces commas and equals with underscores' do
      result = described_class.sanitize("value,with=special")
      expect(result).to eq("value_with_special")
    end

    it 'truncates values longer than MAX_VALUE_LENGTH' do
      long_value = "a" * 600
      result = described_class.sanitize(long_value)
      expect(result.length).to eq(500)
    end

    it 'returns nil for nil input' do
      expect(described_class.sanitize(nil)).to be_nil
    end
  end

  describe '.log_fetch_formserv_fail' do
    # Classification: High Importance
    # Type: Negative Path
    # Scenario: FormServ fetch failure is logged for ELK
    # Impact: Covers log_fetch_formserv_fail / reconciliation_log (line 33+)
    it 'logs fetch_formserv_fail with error and optional code' do
      expect(Rails.logger).to receive(:info).with(
        include('event=fetch_formserv_fail', 'err=form_not_found', 'code=404')
      )

      described_class.log_fetch_formserv_fail(
        account_id: 123,
        use_case: 'seed',
        form_scope: 'global',
        service_form_id: 'fs-xyz',
        error: 'form_not_found',
        code: '404'
      )
    end

    it 'logs fetch_formserv_fail without code when omitted' do
      expect(Rails.logger).to receive(:info).with(
        include('event=fetch_formserv_fail', 'err=timeout')
      )

      described_class.log_fetch_formserv_fail(
        account_id: 123,
        use_case: 'field_create',
        form_scope: 'workspace',
        service_form_id: 'fs-ws',
        error: 'timeout'
      )
    end
  end

  describe '.log_config_skip' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Config skip event logged correctly
    # Impact: Observability for skipped reconciliations
    it 'logs config_skip event with reason' do
      expect(Rails.logger).to receive(:info).with(
        a_string_matching(/event=config_skip.*reason=reconciliation_disabled/)
      )

      described_class.log_config_skip(
        account_id: 123,
        use_case: "seed",
        reason: "reconciliation_disabled"
      )
    end
  end

  describe '.log_comparison_step' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Comparison step result logged
    # Impact: Per-step observability in ELK
    it 'logs pass=1 for passing step' do
      expect(Rails.logger).to receive(:info).with(
        a_string_matching(/event=comparison_step.*step=field_count.*pass=1/)
      )

      described_class.log_comparison_step(
        account_id: 123,
        use_case: "seed",
        form_scope: "global",
        service_form_id: "fs-xyz",
        step: "field_count",
        result: { pass: true, message: "fields_match" }
      )
    end

    it 'logs pass=0 for failing step with diff' do
      expect(Rails.logger).to receive(:info).with(
        a_string_matching(/pass=0.*diff=/)
      )

      described_class.log_comparison_step(
        account_id: 123,
        use_case: "seed",
        form_scope: "global",
        service_form_id: "fs-xyz",
        step: "field_count",
        result: { pass: false, message: "mismatch", expected: 10, actual: 8, diff: "count_off" }
      )
    end
  end

  describe '.log_job_end' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Job end event captures overall result
    # Impact: Dashboard aggregation
    it 'logs job_end event with overall and step counts' do
      expect(Rails.logger).to receive(:info).with(
        a_string_matching(/event=job_end.*overall=pass.*steps_run=6.*steps_passed=6.*steps_failed=0/)
      )

      described_class.log_job_end(
        account_id: 123,
        use_case: "seed",
        form_scope: "global",
        service_form_id: "fs-xyz",
        overall: "pass",
        steps_run: 6,
        steps_passed: 6,
        steps_failed: 0,
        drn_ms: 250
      )
    end
  end

  describe '.log_job_error' do
    # Classification: High Importance
    # Type: Negative Path
    # Scenario: Job error event logged
    # Impact: Error observability
    it 'logs job_error event with error class and message' do
      error = RuntimeError.new("something broke")

      expect(Rails.logger).to receive(:info).with(
        a_string_matching(/event=job_error.*err=RuntimeError_something broke/)
      )

      described_class.log_job_error(
        account_id: 123,
        use_case: "seed",
        error: error
      )
    end
  end
end
