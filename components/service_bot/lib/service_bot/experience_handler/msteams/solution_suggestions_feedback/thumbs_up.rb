# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module SolutionSuggestionsFeedback
        class ThumbsUp
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
          include TeamsFeedbackDelivery

          def initialize(params:)
            @params = params.with_indifferent_access
          end

          def call
            set_locale
            delete_feedback_buttons
            post_feedback_message
          end

          private

          def payload
            scope.eql?('DM') ? thumbs_up_payload.teams_dm_payload : thumbs_up_payload.teams_channel_payload
          end

          def thumbs_up_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id, user_email: email_id },
              template: :text_message,
              template_params: { message: I18n.t("answer_bot.templates.thanks_for_feedback_msg")}
            )
          end
        end
      end
    end
  end
end
