# frozen_string_literal: true

module AnalyticsSync
  extend ActiveSupport::Concern

  APPROVAL_ASSOCIATIONS = %w[Ticket Change].freeze
  TIME_SHEET_ASSOCIATIONS = %w[Problem Change Release].freeze # when the PCR also migrated to TT, we can remove this check.
  TT_MIGRATED_MODULES = %w(Ticket).freeze

  included do
    after_commit :analytics_sync_child_models, on: [:update], if: :workspace_change?
  end

  private

  def workspace_change?
    @model_changes[:workspace_id].present? rescue false
  end

  # We can't use type Service Request check in approval count query
  # if SR with approvals converted into Ticket and then workspace changed, approvals which are attached to the ticket
  # will not be synced so records will be mismatched in analytics
  # the same case, if that ticket again converted as SR approvals will be retained in product also records will be mismatched in analytics
  def analytics_sync?(parent_name)
    (TIME_SHEET_ASSOCIATIONS.include?(parent_name) && time_sheets.any?) ||
        (APPROVAL_ASSOCIATIONS.include?(parent_name) && approvals.any?) || (TT_MIGRATED_MODULES.include?(parent_name) && time_sheets_exists?)
  end

  def analytics_sync_child_models
    parent_name = self.class.name.demodulize
    return unless analytics_sync?(parent_name)
    params = {model_name: parent_name, id: id}
    SidekiqWorker.enqueue(Central::AnalyticsSyncWorker, params)
  end
end
