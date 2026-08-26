# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      class AgentShowRequestedTickets
        def initialize(params:)
          @params = params
        end

        def call
          ServiceBot::Msteams::MyTickets.new(params: @params, status: status, scope: scope).call
        end

        private

        def status
          @params.dig(:action_block, :payload, :value, :status).to_sym
        end

        def scope
          status.eql?(:resolved) ? :resolved_and_closed_tickets : :unresolved
        end
      end
    end
  end
end
