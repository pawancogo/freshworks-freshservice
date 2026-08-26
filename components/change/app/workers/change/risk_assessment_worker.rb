# frozen_string_literal: true

module Change
  class RiskAssessmentWorker < BaseWorker
    sidekiq_options queue: :change_risk_assessment, retry: 1, backtrace: 10

    def perform(args)
      args.deep_symbolize_keys!
      change = Account.current.itil_changes.find_by(id: args[:change_id])
      return if change.nil? || change.closed? || change.deleted?
      Change::RiskAssessmentService.new(change, enqueued_at: args[:enqueued_at]).call
    rescue StandardError => e
      Rails.logger.error("[RiskAssessmentWorker] account=#{Account.current.id} change=#{args[:change_id]} error=#{e.message}")
      raise
    end
  end
end
