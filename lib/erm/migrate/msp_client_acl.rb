# frozen_string_literal: true
module Erm
  module Migrate
    class MspClientAcl
      def self.post_execute!(_args = {})
        begin
          account = Account.current

          clear_workspace_agent_cache
          clear_ticket_tasks_filters_boards_cache
          Rails.logger.info "MSP::CLIENT::ACL::ERM post migration:: Account:#{account.id}: successfully"
          true
        rescue StandardError => e
          Rails.logger.error("MSP::CLIENT::ACL::ERM post migration failed for account #{account.id}: #{e.message}")
          false
        end
      end

      private

      def self.clear_workspace_agent_cache
        account = Account.current
        # Loop through all workspaces in current account
        existing_workspace = Workspace.current
        account.workspaces.each do |workspace|
          workspace.make_current
          workspace.clear_workspace_agents_from_cache

          Rails.logger.info "MSP::CLIENT::ACL::ERM cleared workspace agent cache for workspace #{workspace.display_id} in account #{account.id}"
        end
        Rails.logger.info "MSP::CLIENT::ACL::ERM cleared workspace agent cache for account #{account.id}"
      ensure
        existing_workspace&.make_current
      end

      def self.clear_ticket_tasks_filters_boards_cache
        account = Account.current
        account.agents_from_cache.each do |agent|
          ticket_filters_key = MemcacheKeys.multi_key(:user_ticket_filters, account.id, agent.user_id)
          ticket_boards_key = MemcacheKeys.multi_key(:user_ticket_boards, account.id, agent.user_id)
          task_filters_key = MemcacheKeys.multi_key(:user_custom_task_filters, account.id, agent.user_id)
          MemcacheKeys.delete_from_cache(ticket_filters_key)
          MemcacheKeys.delete_from_cache(ticket_boards_key)
          MemcacheKeys.delete_from_cache(task_filters_key)
        end
      end
    end
  end
end
