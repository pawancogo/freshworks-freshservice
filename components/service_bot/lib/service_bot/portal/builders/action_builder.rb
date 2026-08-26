# frozen_string_literal: true

module ServiceBot
  module Portal
    module Builders
      class ActionBuilder
        include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
        def initialize(params:, template_params:)
          @params = params
          @template_params = template_params
        end
        def build
          action_payload
        end

        private

        def include_raise_a_ticket_action?
          @template_params[:raise_a_ticket].present?
        end

        def action_payload
          actions = []

          if include_raise_a_ticket_action?
            conv_summary_from_freddy
            if include_search_action?
              actions << ServiceBot::Portal::Builders::SearchAction.new(
                params: @params
              ).build
            end
            actions << ServiceBot::Portal::Builders::RaiseTicketAction.new(
              params: @params
            ).build
          end
          actions
        end

        def include_search_action?
          return true unless chat_ai_agent_deployed_in_account_level?

          @params[:preview] != true
        end

        def conv_summary_from_freddy
          return if chat_ai_agent_deployed_in_account_level?

          ServiceBot::Freddy::ConvSummary.new(params: @params).call
        end
      end
    end
  end
end
