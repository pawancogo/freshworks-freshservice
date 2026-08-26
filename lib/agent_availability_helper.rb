# frozen_string_literal: true
module AgentAvailabilityHelper
  class << self
    def show_availability_toggle?(user)
      agent_availability_enabled?(user) || user_in_round_robin_groups?(user)
    end

    private

    def agent_availability_enabled?(user)
      user&.agent? && Account.current&.itsm_agent_availability?
    end

    def user_in_round_robin_groups?(user)
      Account.current&.features_included?(:round_robin) && user&.in_round_robin?
    end
  end
end
