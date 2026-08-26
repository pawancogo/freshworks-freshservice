# frozen_string_literal: true
module ServiceObjects
  module Agent
    class AvailabilityUpdater
      attr_reader :agent, :user, :account, :availability_checker, :cache_updater

      def initialize(agent:, account: ::Account.current, availability_checker: AgentAvailabilityChecker, cache_updater: RoundRobinCacheUpdater)
        @account = account
        @agent = agent
        @user = agent.user
        @availability_checker = availability_checker
        @cache_updater = cache_updater
      end

      def call
        update_availability
        update_round_robin_cache
        push_agent_to_central
      end

      private

      def update_availability
        agent.update_columns(available: available?, updated_at: Time.zone.now, active_since: Time.zone.now)
      end

      def push_agent_to_central
        # This will be handled in agent central publishable sync callback
        # agent.send(:push_to_central_v2)
      end

      def update_round_robin_cache
        cache_updater.new(agent: agent).call
      end

      def available?
        availability_checker.new(agent: agent).call
      end
    end
  end
end
