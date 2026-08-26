# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Slack
      class GetAgentLiveHelp
        include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

        SERVICE_BOT_APPS = {
          SLACK: {
            action_id: -> (params) { params.dig(:action_block, :action_id) },
          }
        }.with_indifferent_access

        def initialize(params:)
          @params = params.with_indifferent_access
        end

        def call
          send_feedback_to_freddy
        end

        private

        def send_feedback_to_freddy
          trace = button_action_value['trace_id'] || payload_value['trace_id']
          ServiceBot::Freddy::Feedback.new(trace_id: trace, params: feedback_params, property: :agent_live_help_clicked).call
        end

        def feedback_params
          { event_source: ServiceBot::EVENT_SOURCE[@params[:channel_type].downcase.to_sym], is_helpful: !helpful?, conversation_id: button_action_value['conversation_id']}
        end

        def action_id
          SERVICE_BOT_APPS[@params[:channel_type]][:action_id].call(@params)
        end

        def helpful?
          action_id.in?(%w(FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM))
        end
      end
    end
  end
end
