# frozen_string_literal: true

module Problem
  class FormservWriteReconciliationWorker < BaseWorker
    sidekiq_options queue: :formserv_reconciliation, retry: 1

    LOG_TAG = 'ProblemFormservWriteReconciliationWorker'

    def perform(args)
      @args = args.symbolize_keys
      @account_id = @args[:current_account_id]
      @use_case = @args[:use_case] || 'seed'
      @form_scope = @args[:form_scope]
      @service_form_id = @args[:service_form_id]
      @workspace_id = @args[:workspace_id]
      @field_ids = @args[:field_ids]

      Sharding.admin_select_shard_of(@account_id) do
        set_current
        execute_reconciliation
      end
    rescue StandardError => e
      Formserv::ReconciliationLogger.log_job_error(
        account_id: @account_id,
        use_case: @use_case,
        error: e,
        jid: jid
      )
    end

    private

    def set_current
      @account = Account.fetch_by_id(@account_id).make_current
      return if @workspace_id.blank?
      Account.current.workspaces_from_cache_by_display_ids[@workspace_id.to_i]&.make_current

    end

    def execute_reconciliation
      return skip_reconciliation('reconciliation_disabled') unless reconciliation_enabled?

      log_context = build_log_context

      Formserv::ReconciliationLogger.log_job_start(**log_context)

      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      formserv_fields = fetch_formserv_data
      return if formserv_fields.nil?

      expected_fields = fetch_expected_data

      runner = Formserv::ComparisonRunner.new(log_context: log_context)
      result = runner.run(formserv_fields: formserv_fields, expected_fields: expected_fields)

      duration_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time) * 1000).round

      Formserv::ReconciliationLogger.log_job_end(
        **log_context,
        overall: result[:overall],
        steps_run: result[:steps_run],
        steps_passed: result[:steps_passed],
        steps_failed: result[:steps_failed],
        drn_ms: duration_ms
      )
    end

    def reconciliation_enabled?
      return false unless @account.itsm_problem_formserv_migration?

      config = @account.formserv_module_configuration_from_cache('Itil::ProblemField')
      config&.write_mode_formserv? || false
    end

    def skip_reconciliation(reason)
      Formserv::ReconciliationLogger.log_config_skip(
        account_id: @account_id,
        use_case: @use_case,
        reason: reason
      )
    end

    def fetch_formserv_data
      fetcher = Formserv::FormservDataFetcher.new
      fields = fetcher.fetch(form_scope: @form_scope, workspace_id: @workspace_id)

      if fields.nil?
        Formserv::ReconciliationLogger.log_fetch_formserv_fail(
          account_id: @account_id,
          use_case: @use_case,
          form_scope: @form_scope,
          service_form_id: @service_form_id,
          error: 'form_not_found'
        )
      end

      fields
    rescue StandardError => e
      Formserv::ReconciliationLogger.log_fetch_formserv_fail(
        account_id: @account_id,
        use_case: @use_case,
        form_scope: @form_scope,
        service_form_id: @service_form_id,
        error: e.message,
        code: e.try(:code)
      )
      nil
    end

    def fetch_expected_data
      fetcher = Formserv::ExpectedPayloadFetcher.new
      fetcher.fetch(form_scope: @form_scope, workspace_id: @workspace_id)
    end

    def build_log_context
      ctx = {
        account_id: @account_id,
        use_case: @use_case,
        form_scope: @form_scope,
        service_form_id: @service_form_id,
        jid: jid,
        wid: @workspace_id
      }
      ctx[:field_ids] = @field_ids.join(',') if @field_ids.present?
      ctx.compact
    end
  end
end
