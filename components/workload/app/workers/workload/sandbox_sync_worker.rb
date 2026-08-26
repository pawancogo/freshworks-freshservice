# frozen_string_literal: true

module Workload
  class SandboxSyncWorker < BaseWorker
    sidekiq_options queue: :workload_migration

    include PlanningFieldsHelperMethods

    def perform(args)

      Sharding.select_shard_of(args[:sync_acc_id]) do
        account = Account.fetch_by_id(args[:sync_acc_id])
        return if account.blank?

        account.make_current
        handle_workload_management_impact
      end
    end

    private

    def handle_workload_management_impact
      begin
        handle_ticket_field_duplication

        update_planning_fields_state(Account.current.workload_management_enabled?)
      rescue => e
        Rails.logger.error "Error while handling sandbox impact on planning fields for account: #{Account.current.id} - #{e.inspect}"
      end
    end

    def handle_ticket_field_duplication
      PLANNING_FIELDS.each do |field_name|
        planning_field = Account.current.ticket_fields.unscope(where: :state).where(name: field_name)
        planning_field.last.destroy if planning_field.length > 1
      end

      Account.current.clear_ticket_fields_from_cache
    end

    def account
      @account ||= Account.current
    end
  end
end
