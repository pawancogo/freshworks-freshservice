# frozen_string_literal: true
module ServiceObjects
  module Agent
    class RoundRobinCacheUpdater
      BATCH_SIZE = 100

      attr_reader :agent, :account

      def initialize(agent:, account: ::Account.current)
        @agent = agent
        @account = account
      end

      def call
        return unless round_robin_feature_enabled?

        agent_groups.find_in_batches(batch_size: BATCH_SIZE) do |agent_groups_batch|
          agent_groups_batch.each do |agent_group|
            update_group_cache(agent_group.group)
          end
        end
      end

      private

      def update_group_cache(group)
        return unless round_robin_group?(group)

        group.add_or_remove_agent(agent.user_id, add_agent?)
      rescue => e
        log_error(e)
      end

      def round_robin_feature_enabled?
        account.features_included?(:round_robin)
      end

      def round_robin_group?(group)
        group.ticket_assign_type == Group::TICKET_ASSIGN_TYPE[:round_robin]
      end

      def agent_groups
        agent.agent_groups.where(observer: false).includes(:group)
      end

      def add_agent?
        agent.available?
      end

      def log_error(err)
        TaggedLogWriter.error(
          msg: "Error while updating round robin cache for agent #{agent.id}: #{err.message}- #{err.backtrace.join("\n")}",
          tag: "AgentRoundRobinCacheUpdate - #{account.id}"
        )
      end
    end
  end
end
