# frozen_string_literal: true

module Problem
  module Formserv
    module ReconciliationLogger
      TAG = "formserv_write_reconciliation"
      LOG_PREFIX = "[Formserv WriteReconciliation]"
      MAX_VALUE_LENGTH = 500

      module_function

      def log_job_start(account_id:, use_case:, form_scope:, service_form_id:, **extra)
        reconciliation_log(
          event: "job_start",
          account_id: account_id,
          use_case: use_case,
          form_scope: form_scope,
          service_form_id: service_form_id,
          **extra
        )
      end

      def log_config_skip(account_id:, use_case:, reason:)
        reconciliation_log(
          event: "config_skip",
          account_id: account_id,
          use_case: use_case,
          reason: reason
        )
      end

      def log_fetch_formserv_fail(account_id:, use_case:, form_scope:, service_form_id:, error:, code: nil)
        reconciliation_log(
          event: "fetch_formserv_fail",
          account_id: account_id,
          use_case: use_case,
          form_scope: form_scope,
          service_form_id: service_form_id,
          err: sanitize(error),
          code: code
        )
      end

      def log_comparison_step(account_id:, use_case:, form_scope:, service_form_id:, step:, result:)
        reconciliation_log(
          event: "comparison_step",
          account_id: account_id,
          use_case: use_case,
          form_scope: form_scope,
          service_form_id: service_form_id,
          step: step,
          pass: result[:pass] ? 1 : 0,
          msg: result[:message],
          expected: result[:expected],
          actual: result[:actual],
          diff: result[:diff],
          field_id: result[:field_id]
        )
      end

      def log_job_end(account_id:, use_case:, form_scope:, service_form_id:, overall:,
                      steps_run:, steps_passed:, steps_failed:, drn_ms: nil, **extra)
        reconciliation_log(
          event: "job_end",
          account_id: account_id,
          use_case: use_case,
          form_scope: form_scope,
          service_form_id: service_form_id,
          overall: overall,
          steps_run: steps_run,
          steps_passed: steps_passed,
          steps_failed: steps_failed,
          drn_ms: drn_ms,
          **extra
        )
      end

      def log_job_error(account_id:, use_case:, error:, jid: nil)
        reconciliation_log(
          event: "job_error",
          account_id: account_id,
          use_case: use_case,
          err: "#{error.class}_#{sanitize(error.message)}",
          jid: jid
        )
      end

      def reconciliation_log(event:, account_id:, use_case:, form_scope: nil,
                             service_form_id: nil, **extra)
        line = build_log_line(
          event: event, account_id: account_id, use_case: use_case,
          form_scope: form_scope, service_form_id: service_form_id, **extra
        )
        Rails.logger.info("#{LOG_PREFIX} #{line}")
      end

      def build_log_line(event:, account_id:, use_case:, form_scope: nil,
                         service_form_id: nil, **extra)
        base = {
          tag: TAG,
          event: event,
          ts: Time.current.utc.iso8601(3),
          a: account_id,
          use_case: use_case
        }
        base[:form_scope] = form_scope if form_scope
        base[:sfid] = service_form_id if service_form_id
        merged = base.merge(extra).compact
        merged.map { |k, v| "#{k}=#{sanitize(v)}" }.join(",")
      end

      def sanitize(value)
        return nil if value.nil?

        value.to_s.tr(",=", "_").slice(0, MAX_VALUE_LENGTH)
      end
    end
  end
end
