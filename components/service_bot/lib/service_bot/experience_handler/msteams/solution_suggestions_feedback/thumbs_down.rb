# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module SolutionSuggestionsFeedback
        class ThumbsDown
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
          include TeamsFeedbackDelivery

          def initialize(params:)
            @params = params.with_indifferent_access
          end

          def call
            conv_summary_from_freddy
            set_locale
            post_feedback_message
            delete_feedback_buttons
          end

          private

          def payload
            scope.eql?('DM') ? thumbs_down_payload.teams_dm_payload : thumbs_down_payload.teams_channel_payload
          end

          def thumbs_down_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id, user_email: email_id },
              template: :simple_message_msteams,
              template_params: template_params
            )
          end

          def template_params
            {
              message: I18n.t("answer_bot.templates.not_helpful_feedback"),
              show_button: true,
              button_name: I18n.t("answer_bot.templates.raise_a_ticket"),
              action_id: "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_#{scope}",
              description: payload_value['query_text'],
              trace_id: payload_value['trace_id'],
              conversation_id: payload_value['conversation_id'],
              channel_unique_id: payload_value['channel_unique_id'],
              weight: 'Default'
            }
          end

          def conv_summary_from_freddy
            return if chat_ai_agent_deployed_in_account_level?
            ServiceBot::Freddy::ConvSummary.new( params: @params.merge(conversation_id: payload_value['conversation_id']) ).call
          end
        end
      end
    end
  end
end
