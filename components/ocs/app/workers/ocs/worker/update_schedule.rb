# frozen_string_literal: true
module Ocs
  module Worker
    class UpdateSchedule < BaseWorker
      sidekiq_options queue: :ocs_schedule_sync, retry: 1

      # this worker gets called from two places:
      # 1. When an agent is removed from AgentGroup model, as an update and delete callback.
      # all the args will be available in this case.
      # 2. When group name gets changed from Group model, as an update callback.
      def perform(args) # test this out
        args.delete(:current_user_id)
        remove_agent_from_schedule(args) if args[:action].to_sym == :remove_agent
        sync_group_name_to_ocs(args) if args[:action].to_sym == :sync_group_name
      end

      def self.enqueue(args)
        SidekiqWorker.enqueue(self, args)
      end

      private

      def remove_agent_from_schedule(args)
        Oncall::Api::Schedule.remove_agent(args[:schedule_id], args[:user_removed], Account.current.id)
      end

      def sync_group_name_to_ocs(args)
        Oncall::Api::Schedule.sync_group_name(args[:schedule_id], args[:group_name], Account.current.id)
      end
    end
  end
end
