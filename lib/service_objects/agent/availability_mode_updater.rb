# frozen_string_literal: true
module ServiceObjects
  module Agent
    class AvailabilityModeUpdater
      attr_reader :agent, :availability_mode, :availability_checker

      def initialize(agent:, availability_mode:, availability_checker: AgentAvailabilityChecker)
        @agent = agent
        @availability_mode = availability_mode
        @availability_checker = availability_checker
      end

      def call
        assign_availability_mode
        assign_availability if switched_to_schedule_based_update_mode?
        agent.save!
      end

      def assign_availability_mode
        agent.availability_mode = availability_mode
      end

      def assign_availability
        agent.assign_attributes(available: available?, active_since: Time.zone.now )
      end

      def available?
        availability_checker.new(agent: agent).call
      end

      def switched_to_schedule_based_update_mode?
        availability_mode == ::Agent::AVAILABILITY_UPDATE_MODES[:scheduled]
      end
    end
  end
end
