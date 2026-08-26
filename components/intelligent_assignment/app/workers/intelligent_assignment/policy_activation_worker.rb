# frozen_string_literal: true

module IntelligentAssignment
  class PolicyActivationWorker < BaseWorker
    sidekiq_options queue: :route_iq, retry: 1

    def perform(args)
      IntelligentAssignment::PolicyActivationService.new(args: args).call
    rescue => e
      Rails.logger.error("SkillBasedRoutingPolicyToggleWorker failed for args: #{args}, account: #{Account.current.id}, error: #{e.message}")
      raise e
    end
  end
end
