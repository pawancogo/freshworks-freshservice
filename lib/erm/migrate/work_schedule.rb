# frozen_string_literal: true

module Erm
  module Migrate
    class WorkSchedule
      def self.post_execute!(args = {})
        current_account = Account.current
        seed_default_workschedule(current_account)
        agent_ids = fetch_agents_without_workschedule(current_account)
        assign_default_schedule(current_account, agent_ids)
        true
      rescue => ex
        Rails.logger.error("WorkSchedule migration failed for account #{current_account.id}: #{ex.message}")
        false
      end

      private

      def self.seed_default_workschedule(current_account)
        return if  current_account.default_work_schedule
        Seeds::FixtureHandler.seed(:account, ['work_schedule'])
        current_account.reload
      end

      def self.fetch_agents_without_workschedule(account)
        account.all_users.technicians.where(work_schedule_id: nil).ids
      end

      def self.assign_default_schedule(account, agent_ids)
        return if agent_ids.empty?
        ServiceObjects::User::AssignWorkSchedule
          .new(account: account, agent_user_ids: agent_ids)
          .seed_data
      end
    end
  end
end
