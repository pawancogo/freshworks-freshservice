# frozen_string_literal: true
module ServiceObjects
  module User
    class AssignWorkSchedule < ApplicationService
      attr_reader :account, :work_schedule_id, :agent_user_ids
      def initialize(account: , agent_user_ids: nil, work_schedule_id: nil )
        @account = account
        @agent_user_ids = agent_user_ids || account.all_users.technicians.ids
        @work_schedule_id = work_schedule_id || account.work_schedules.default.pick(:id)
      end

      def seed_data
        reset_technician_schedules
        clear_agent_cache
        reset_requester_pm_schedules
      rescue => ex
        Rails.logger.error("Error in seeding work_schedule_id for agents #{account.id} => #{ex.message}")
      end

      private

      def reset_technician_schedules
        set_work_schedule_id(agent_user_ids)
      end

      def clear_agent_cache
        MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agents, account.id))
      end

      def reset_requester_pm_schedules
        requester_pm_user_ids = BaseRedis.smembers(
          Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id }
        )

        return unless requester_pm_user_ids
        set_work_schedule_id(requester_pm_user_ids)
      end

      def set_work_schedule_id(user_ids)
        updates_hash = { work_schedule_id:  work_schedule_id}
        account.all_users.update_all_in_batches( updates_hash, { id: user_ids}, update_batch_agent_options)
      end

      def update_batch_agent_options
        return {} unless account.itsm_agent_availability?
        {
          exec_method_name: { update_agent_availability: nil, push_to_central_v2: nil }
        }
      end
    end
  end
end
